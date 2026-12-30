extends Node

signal config_changed(has_url: bool)
signal room_created(code: String, room_data: Dictionary)
signal room_joined(code: String, room_data: Dictionary)
signal room_updated(room_data: Dictionary)
signal room_error(message: String)
signal room_left(reason: String)
signal host_disconnected(reason: String)
signal guest_disconnected(player_id: String, player_name: String)

const BUNDLED_CONFIG_PATH: String = "res://config/online_config.json"
const USER_CONFIG_PATH: String = "user://online_config.json"
const USER_PROFILE_PATH: String = "user://player_profile.json"

const POLL_INTERVAL_SEC: float = 0.45
const HEARTBEAT_INTERVAL_SEC: float = 3.5
const DISCONNECT_TIMEOUT_SEC: float = 20.0
const MAX_CREATE_RETRIES: int = 5
const MAX_PUSH_RETRIES: int = 2
const SETTINGS_LOCK_MS: int = 1800
const HOST_STATE_LOCK_MS: int = 2500

var player_id: String = ""
var player_name: String = "Oyuncu"
var appearance_id: int = 0

var is_in_room: bool = false
var is_host: bool = false
var room_code: String = ""
var current_room_data: Dictionary = {}

var _bundled_db_url: String = ""
var _custom_db_url: String = ""

var _poll_http: HTTPRequest
var _hb_http: HTTPRequest
var _push_http: HTTPRequest

var _poll_timer: float = 0.0
var _hb_timer: float = 0.0
var _poll_in_flight: bool = false
var _hb_in_flight: bool = false
var _push_in_flight: bool = false

var _pending_room_patch: Dictionary = {}
var _active_push_patch: Dictionary = {}
var _push_retry_count: int = 0
var _room_session_gen: int = 0

var _my_hb: int = 1
var _input_seq: int = 0
var _emote_seq: int = 0
var _hb_tracker: Dictionary = {}
var _local_settings_override: Dictionary = {}
var _settings_lock_until_ms: int = 0
var _host_state_lock_until_ms: int = 0


func _ready() -> void:
	randomize()
	player_id = _generate_player_id()
	_load_configs()
	_load_profile()
	_setup_http_nodes()


func _setup_http_nodes() -> void:
	_poll_http = HTTPRequest.new()
	_poll_http.name = "PollHTTP"
	_poll_http.timeout = 6.0
	_poll_http.request_completed.connect(_on_poll_completed)
	add_child(_poll_http)

	_hb_http = HTTPRequest.new()
	_hb_http.name = "HeartbeatHTTP"
	_hb_http.timeout = 5.0
	_hb_http.request_completed.connect(_on_heartbeat_completed)
	add_child(_hb_http)

	_push_http = HTTPRequest.new()
	_push_http.name = "PushHTTP"
	_push_http.timeout = 6.0
	_push_http.request_completed.connect(_on_push_completed)
	add_child(_push_http)


func _process(delta: float) -> void:
	if not is_in_room or room_code.is_empty() or not has_database_url():
		return

	_poll_timer += delta
	if _poll_timer >= POLL_INTERVAL_SEC and not _poll_in_flight:
		_poll_timer = 0.0
		_start_poll()

	_hb_timer += delta
	if _hb_timer >= HEARTBEAT_INTERVAL_SEC and not _hb_in_flight:
		_hb_timer = 0.0
		_send_heartbeat()

	if not _push_in_flight and not _pending_room_patch.is_empty():
		_flush_push_queue()


func _generate_player_id() -> String:
	var hex_chars: String = "0123456789abcdef"
	var out: String = "p_"
	for _i in range(8):
		out += hex_chars[randi() % 16]
	return out


func _json_parse(raw_text: String) -> Dictionary:
	if raw_text.is_empty():
		return {"ok": true, "data": null}
	var parser := JSON.new()
	var err: int = parser.parse(raw_text)
	if err != OK:
		return {"ok": false, "data": null}
	return {"ok": true, "data": parser.data}


func _load_json_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var text: String = f.get_as_text()
	f.close()
	var parsed: Dictionary = _json_parse(text)
	if parsed["ok"] and parsed["data"] is Dictionary:
		return parsed["data"] as Dictionary
	return {}


func _save_json_file(path: String, data: Dictionary) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return true


func _load_configs() -> void:
	var bundled: Dictionary = _load_json_file(BUNDLED_CONFIG_PATH)
	_bundled_db_url = normalize_database_url(str(bundled.get("firebase_db_url", "")))
	var custom: Dictionary = _load_json_file(USER_CONFIG_PATH)
	_custom_db_url = normalize_database_url(str(custom.get("firebase_db_url", "")))


func _load_profile() -> void:
	var data: Dictionary = _load_json_file(USER_PROFILE_PATH)
	var loaded_name: String = str(data.get("player_name", "Oyuncu")).strip_edges()
	if loaded_name.is_empty():
		loaded_name = "Oyuncu"
	if loaded_name.length() > 14:
		loaded_name = loaded_name.substr(0, 14)
	player_name = loaded_name
	appearance_id = clampi(int(data.get("appearance_id", 0)), 0, 5)


func set_profile(new_name: String, new_appearance_id: int) -> void:
	var clean_name: String = new_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Oyuncu"
	if clean_name.length() > 14:
		clean_name = clean_name.substr(0, 14)
	player_name = clean_name
	appearance_id = clampi(new_appearance_id, 0, 5)
	_save_json_file(USER_PROFILE_PATH, {
		"player_name": player_name,
		"appearance_id": appearance_id,
	})
	if is_in_room and str(current_room_data.get("status", "")) == "lobby":
		_send_oneshot(
			HTTPClient.METHOD_PATCH,
			"/rooms/%s/players/%s.json" % [room_code, player_id],
			{"name": player_name, "appearance": appearance_id},
			Callable(),
			6.0
		)


func normalize_database_url(raw_url: String) -> String:
	var url: String = raw_url.strip_edges()
	if url.is_empty():
		return ""
	# Strip query strings or fragments if pasted accidentally
	var q_idx: int = url.find("?")
	if q_idx >= 0:
		url = url.substr(0, q_idx)
	var h_idx: int = url.find("#")
	if h_idx >= 0:
		url = url.substr(0, h_idx)
	while url.ends_with("/"):
		url = url.substr(0, url.length() - 1)
	if url.ends_with(".json"):
		url = url.substr(0, url.length() - 5)
	while url.ends_with("/"):
		url = url.substr(0, url.length() - 1)
	if not url.begins_with("https://"):
		return ""
	# Require at least a host after https://
	var host_part: String = url.substr(8)
	if host_part.is_empty() or not host_part.contains("."):
		return ""
	return url


func get_bundled_database_url() -> String:
	return _bundled_db_url


func get_custom_database_url() -> String:
	return _custom_db_url


func get_database_url() -> String:
	if not _custom_db_url.is_empty():
		return _custom_db_url
	return _bundled_db_url


func has_database_url() -> bool:
	return not get_database_url().is_empty()


func set_custom_database_url(raw_url: String) -> bool:
	var clean: String = normalize_database_url(raw_url)
	if clean.is_empty():
		return false
	_custom_db_url = clean
	_save_json_file(USER_CONFIG_PATH, {"firebase_db_url": _custom_db_url})
	config_changed.emit(has_database_url())
	return true


func reset_custom_database_url() -> void:
	_custom_db_url = ""
	if FileAccess.file_exists(USER_CONFIG_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(USER_CONFIG_PATH))
	config_changed.emit(has_database_url())


func test_database_url(raw_url: String, callback: Callable) -> void:
	var target_url: String = normalize_database_url(raw_url)
	if raw_url.strip_edges().is_empty():
		target_url = get_database_url()
	if target_url.is_empty():
		if callback.is_valid():
			callback.call(false, "Geçerli bir https:// Firebase URL'si girin.")
		return

	var full_url: String = "%s/rooms/_ping.json" % target_url
	var req := HTTPRequest.new()
	req.timeout = 7.0
	add_child(req)
	req.request_completed.connect(func(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
		req.queue_free()
		if not callback.is_valid():
			return
		if result != HTTPRequest.RESULT_SUCCESS:
			callback.call(false, "Sunucuya ulaşılamadı — internet/URL kontrol et.")
		elif response_code >= 200 and response_code < 300:
			callback.call(true, "Bağlantı başarılı!")
		elif response_code == 401 or response_code == 403:
			callback.call(false, "Erişim reddedildi (%d) — Firebase kurallarını kontrol et." % response_code)
		elif response_code == 404:
			callback.call(false, "Veritabanı bulunamadı (404) — URL'yi kontrol et.")
		else:
			callback.call(false, "Sunucu hatası (HTTP %d)." % response_code)
	)
	var err: int = req.request(full_url, PackedStringArray(["Accept: application/json"]), HTTPClient.METHOD_GET, "")
	if err != OK:
		req.queue_free()
		if callback.is_valid():
			callback.call(false, "İstek başlatılamadı (kod %d)." % err)


func _send_oneshot(method: int, path: String, payload: Variant, callback: Callable = Callable(), timeout_sec: float = 8.0, base_url_override: String = "") -> void:
	var base: String = base_url_override if not base_url_override.is_empty() else get_database_url()
	if base.is_empty():
		if callback.is_valid():
			callback.call(false, 0, null)
		return

	var url: String = "%s%s" % [base, path]
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	var body_str: String = ""
	if method != HTTPClient.METHOD_GET and method != HTTPClient.METHOD_DELETE:
		body_str = JSON.stringify(payload)

	var req := HTTPRequest.new()
	req.timeout = timeout_sec
	add_child(req)
	req.request_completed.connect(func(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		if not callback.is_valid():
			return
		var text: String = body.get_string_from_utf8()
		if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
			callback.call(false, response_code, text)
			return
		var parsed: Dictionary = _json_parse(text)
		if not parsed["ok"]:
			callback.call(false, response_code, text)
			return
		callback.call(true, response_code, parsed["data"])
	)
	var err: int = req.request(url, headers, method, body_str)
	if err != OK:
		req.queue_free()
		if callback.is_valid():
			callback.call(false, 0, null)


func _format_http_error(code: int, fallback: String) -> String:
	if code == 401 or code == 403:
		return "Erişim reddedildi (%d). Firebase güvenlik kurallarını kontrol et." % code
	if code == 404:
		return "Veritabanı URL'si bulunamadı (404)."
	if code == 0:
		return "Sunucuya bağlanılamadı. İnternet bağlantını ve Firebase URL'sini kontrol et."
	return "%s (HTTP %d)" % [fallback, code]


func _default_settings(settings: Dictionary) -> Dictionary:
	return {
		"rule_mode": int(settings.get("rule_mode", 0)),
		"initial_bullets": clampi(int(settings.get("initial_bullets", 1)), 1, 3),
		"escalating_table": bool(settings.get("escalating_table", true)),
		"bar_cards_enabled": bool(settings.get("bar_cards_enabled", true)),
		"fill_bots": bool(settings.get("fill_bots", true)),
		"max_seats": clampi(int(settings.get("max_seats", 4)), 2, 6),
	}


func create_room(settings: Dictionary) -> void:
	if not has_database_url():
		room_error.emit("Önce Online Ayarlarından Firebase URL'sini girin.")
		return
	var clean_settings: Dictionary = _default_settings(settings)
	_try_create_room_attempt(clean_settings, 0)


func _try_create_room_attempt(settings: Dictionary, attempt: int) -> void:
	if attempt >= MAX_CREATE_RETRIES:
		room_error.emit("Boş oda kodu bulunamadı, lütfen tekrar dene.")
		return
	var candidate: String = "%04d" % randi_range(1000, 9999)
	_send_oneshot(
		HTTPClient.METHOD_GET,
		"/rooms/%s.json" % candidate,
		null,
		func(ok: bool, http_code: int, data: Variant) -> void:
			if not ok:
				room_error.emit(_format_http_error(http_code, "Oda oluşturulamadı"))
				return
			# Allow reusing code only if null or closed
			if data != null and data is Dictionary:
				var existing: Dictionary = data as Dictionary
				if str(existing.get("status", "")) != "closed":
					_try_create_room_attempt(settings, attempt + 1)
					return

			_my_hb = 1
			var room_payload: Dictionary = {
				"code": candidate,
				"host_id": player_id,
				"status": "lobby",
				"match_id": 0,
				"settings": settings,
				"players": {
					player_id: {
						"id": player_id,
						"name": player_name,
						"appearance": appearance_id,
						"seat": 0,
						"is_host": true,
						"hb": _my_hb,
						"left": false,
					}
				},
			}
			_send_oneshot(
				HTTPClient.METHOD_PUT,
				"/rooms/%s.json" % candidate,
				room_payload,
				func(put_ok: bool, put_code: int, _put_data: Variant) -> void:
					if not put_ok:
						room_error.emit(_format_http_error(put_code, "Oda sunucuya yazılamadı"))
						return
					_enter_room_state(candidate, true, room_payload)
					room_created.emit(candidate, current_room_data.duplicate(true))
			)
	)


func join_room(raw_code: String) -> void:
	if not has_database_url():
		room_error.emit("Önce Online Ayarlarından Firebase URL'sini girin.")
		return
	var code: String = raw_code.strip_edges()
	if code.length() != 4 or not code.is_valid_int():
		room_error.emit("Lütfen 4 haneli geçerli bir oda kodu gir.")
		return

	_send_oneshot(
		HTTPClient.METHOD_GET,
		"/rooms/%s.json" % code,
		null,
		func(ok: bool, http_code: int, data: Variant) -> void:
			if not ok:
				room_error.emit(_format_http_error(http_code, "Oda aranamadı"))
				return
			if data == null or not (data is Dictionary):
				room_error.emit("'%s' kodlu aktif bir oda bulunamadı." % code)
				return

			var room_dict: Dictionary = data as Dictionary
			var status: String = str(room_dict.get("status", ""))
			if status == "closed":
				room_error.emit("Bu oda artık kapalı.")
				return
			if status != "lobby":
				room_error.emit("Bu odada maç zaten başlamış.")
				return

			var settings_raw: Variant = room_dict.get("settings", {})
			var settings_dict: Dictionary = settings_raw if settings_raw is Dictionary else {}
			var max_seats: int = clampi(int(settings_dict.get("max_seats", 4)), 2, 6)

			var players_raw: Variant = room_dict.get("players", {})
			var players_dict: Dictionary = players_raw if players_raw is Dictionary else {}
			var used_seats: Array[int] = []
			var active_count: int = 0
			for pid_key in players_dict.keys():
				var p_val: Variant = players_dict[pid_key]
				if p_val is Dictionary:
					var pd: Dictionary = p_val as Dictionary
					if not bool(pd.get("left", false)):
						active_count += 1
						used_seats.append(int(pd.get("seat", 0)))

			if active_count >= max_seats:
				room_error.emit("Oda dolu (%d / %d)." % [active_count, max_seats])
				return

			var chosen_seat: int = 0
			for s in range(max_seats):
				if not used_seats.has(s):
					chosen_seat = s
					break

			_my_hb = 1
			var my_entry: Dictionary = {
				"id": player_id,
				"name": player_name,
				"appearance": appearance_id,
				"seat": chosen_seat,
				"is_host": false,
				"hb": _my_hb,
				"left": false,
			}
			_send_oneshot(
				HTTPClient.METHOD_PUT,
				"/rooms/%s/players/%s.json" % [code, player_id],
				my_entry,
				func(put_ok: bool, put_code: int, _put_data: Variant) -> void:
					if not put_ok:
						room_error.emit(_format_http_error(put_code, "Odaya katılınamadı"))
						return
					var updated_players: Dictionary = players_dict.duplicate(true)
					updated_players[player_id] = my_entry
					room_dict["players"] = updated_players
					_enter_room_state(code, false, room_dict)
					room_joined.emit(code, current_room_data.duplicate(true))
			)
	)


func _enter_room_state(code: String, host_flag: bool, room_data: Dictionary) -> void:
	_room_session_gen += 1
	is_in_room = true
	is_host = host_flag
	room_code = code
	current_room_data = room_data.duplicate(true)
	_poll_timer = 0.0
	_hb_timer = 0.0
	_input_seq = 0
	_emote_seq = 0
	_pending_room_patch.clear()
	_active_push_patch.clear()
	_push_retry_count = 0
	_local_settings_override.clear()
	_settings_lock_until_ms = 0
	_host_state_lock_until_ms = 0
	_hb_tracker.clear()

	var now_s: float = Time.get_ticks_msec() * 0.001
	var p_raw: Variant = current_room_data.get("players", {})
	if p_raw is Dictionary:
		var pd: Dictionary = p_raw as Dictionary
		for pid_key in pd.keys():
			var item: Variant = pd[pid_key]
			if item is Dictionary:
				_hb_tracker[str(pid_key)] = {
					"hb": int((item as Dictionary).get("hb", 0)),
					"last_change_s": now_s,
					"disconnected_reported": false,
				}


func _reset_room_state() -> void:
	_room_session_gen += 1
	is_in_room = false
	is_host = false
	room_code = ""
	current_room_data = {}
	_poll_timer = 0.0
	_hb_timer = 0.0
	_pending_room_patch.clear()
	_active_push_patch.clear()
	_push_retry_count = 0
	_local_settings_override.clear()
	_settings_lock_until_ms = 0
	_host_state_lock_until_ms = 0
	_hb_tracker.clear()


func leave_room(reason: String = "") -> void:
	if not is_in_room:
		_reset_room_state()
		room_left.emit(reason)
		return

	var code_copy: String = room_code
	var was_host: bool = is_host
	var my_pid: String = player_id
	var patch: Dictionary = {}
	if was_host:
		patch["status"] = "closed"
		patch["players/%s/left" % my_pid] = true
	else:
		patch["players/%s/left" % my_pid] = true

	_reset_room_state()
	if has_database_url() and not code_copy.is_empty():
		_send_oneshot(HTTPClient.METHOD_PATCH, "/rooms/%s.json" % code_copy, patch, Callable(), 5.0)
	room_left.emit(reason)


func update_host_settings(settings: Dictionary) -> void:
	if not is_in_room or not is_host:
		return
	var clean: Dictionary = _default_settings(settings)
	_local_settings_override = clean.duplicate(true)
	_settings_lock_until_ms = Time.get_ticks_msec() + SETTINGS_LOCK_MS
	current_room_data["settings"] = clean.duplicate(true)
	_send_oneshot(
		HTTPClient.METHOD_PATCH,
		"/rooms/%s/settings.json" % room_code,
		clean,
		Callable(),
		6.0
	)


func push_room_patch(patch: Dictionary) -> void:
	if not is_in_room or room_code.is_empty():
		return
	if is_host:
		var touched_auth_state: bool = false
		for key_name in ["status", "match_id", "game"]:
			if patch.has(key_name):
				touched_auth_state = true
				var val: Variant = patch[key_name]
				if val == null:
					current_room_data.erase(key_name)
				elif val is Dictionary:
					current_room_data[key_name] = (val as Dictionary).duplicate(true)
				else:
					current_room_data[key_name] = val
		if touched_auth_state:
			_host_state_lock_until_ms = Time.get_ticks_msec() + HOST_STATE_LOCK_MS
	for k in patch.keys():
		_pending_room_patch[k] = patch[k]
	if not _push_in_flight:
		_flush_push_queue()


func _flush_push_queue() -> void:
	if _push_in_flight or _pending_room_patch.is_empty() or not is_in_room:
		return
	_active_push_patch = _pending_room_patch.duplicate(true)
	_pending_room_patch.clear()
	_push_retry_count = 0
	_send_active_push()


func _send_active_push() -> void:
	if not is_in_room or room_code.is_empty() or not has_database_url():
		_push_in_flight = false
		return
	var url: String = "%s/rooms/%s.json" % [get_database_url(), room_code]
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	var body_str: String = JSON.stringify(_active_push_patch)
	_push_in_flight = true
	var err: int = _push_http.request(url, headers, HTTPClient.METHOD_PATCH, body_str)
	if err != OK:
		_push_in_flight = false
		_merge_retry_patch()


func _merge_retry_patch() -> void:
	if _push_retry_count < MAX_PUSH_RETRIES and is_in_room:
		_push_retry_count += 1
		# Preserve any newer keys already queued in _pending_room_patch
		for k in _active_push_patch.keys():
			if not _pending_room_patch.has(k):
				_pending_room_patch[k] = _active_push_patch[k]
		_active_push_patch.clear()
		get_tree().create_timer(0.35).timeout.connect(func() -> void:
			if is_in_room and not _push_in_flight and not _pending_room_patch.is_empty():
				_flush_push_queue()
		)
	else:
		_active_push_patch.clear()
		_push_retry_count = 0


func _on_push_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_push_in_flight = false
	if not is_in_room:
		return
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_merge_retry_patch()
		return
	_active_push_patch.clear()
	_push_retry_count = 0
	if not _pending_room_patch.is_empty():
		_flush_push_queue()


func send_player_input(match_id: int, turn_token: int, input_type: String, card_slot: int = -1, on_result: Callable = Callable()) -> void:
	if not is_in_room or room_code.is_empty():
		if on_result.is_valid():
			on_result.call(false)
		return
	_input_seq += 1
	var payload: Dictionary = {
		"seq": _input_seq,
		"match_id": match_id,
		"turn_token": turn_token,
		"player_id": player_id,
		"type": input_type,
		"card_slot": card_slot,
	}
	_send_oneshot(
		HTTPClient.METHOD_PUT,
		"/rooms/%s/input.json" % room_code,
		payload,
		func(ok: bool, _code: int, _data: Variant) -> void:
			if on_result.is_valid():
				on_result.call(ok),
		6.0
	)


func send_emote(text: String) -> void:
	if not is_in_room or room_code.is_empty():
		return
	_emote_seq += 1
	var payload: Dictionary = {
		"seq": _emote_seq,
		"name": player_name,
		"text": text,
	}
	_send_oneshot(
		HTTPClient.METHOD_PUT,
		"/rooms/%s/emotes/%s.json" % [room_code, player_id],
		payload,
		Callable(),
		5.0
	)


func remove_player_from_lobby(pid: String) -> void:
	if not is_in_room or not is_host or room_code.is_empty() or pid.is_empty():
		return
	_send_oneshot(
		HTTPClient.METHOD_DELETE,
		"/rooms/%s/players/%s.json" % [room_code, pid],
		null,
		Callable(),
		6.0
	)


func mark_player_left_by_host(pid: String) -> void:
	if not is_in_room or not is_host or room_code.is_empty() or pid.is_empty():
		return
	var p_raw: Variant = current_room_data.get("players", {})
	if p_raw is Dictionary:
		var pd: Dictionary = p_raw as Dictionary
		if pd.has(pid) and pd[pid] is Dictionary:
			var entry: Dictionary = pd[pid] as Dictionary
			entry["left"] = true
			pd[pid] = entry
			current_room_data["players"] = pd
	_send_oneshot(
		HTTPClient.METHOD_PATCH,
		"/rooms/%s/players/%s.json" % [room_code, pid],
		{"left": true},
		Callable(),
		6.0
	)


func _start_poll() -> void:
	if not is_in_room or room_code.is_empty() or not has_database_url():
		return
	var url: String = "%s/rooms/%s.json" % [get_database_url(), room_code]
	_poll_in_flight = true
	var err: int = _poll_http.request(url, PackedStringArray(["Accept: application/json"]), HTTPClient.METHOD_GET, "")
	if err != OK:
		_poll_in_flight = false


func _on_poll_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_poll_in_flight = false
	if not is_in_room:
		return
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		return

	var text: String = body.get_string_from_utf8()
	var parsed: Dictionary = _json_parse(text)
	if not parsed["ok"]:
		return

	var data: Variant = parsed["data"]
	if data == null or not (data is Dictionary):
		if not is_host:
			_reset_room_state()
			host_disconnected.emit("Oda kapatıldı veya artık mevcut değil.")
		return

	var room_dict: Dictionary = data as Dictionary
	var status: String = str(room_dict.get("status", ""))
	if status == "closed":
		if not is_host:
			_reset_room_state()
			host_disconnected.emit("Oda kurucusu (Host) odadan ayrıldı.")
		return

	# Keep Host settings steady while a settings PATCH is still propagating
	if is_host and not _local_settings_override.is_empty() and Time.get_ticks_msec() < _settings_lock_until_ms:
		room_dict["settings"] = _local_settings_override.duplicate(true)

	# Protect Host authoritative match state against stale in-flight GET polls
	if is_host and (_push_in_flight or not _pending_room_patch.is_empty() or Time.get_ticks_msec() < _host_state_lock_until_ms):
		for key_name in ["status", "match_id", "game"]:
			if current_room_data.has(key_name):
				var cur_v: Variant = current_room_data[key_name]
				room_dict[key_name] = (cur_v as Dictionary).duplicate(true) if cur_v is Dictionary else cur_v
			else:
				room_dict.erase(key_name)

	# Clock-skew-free heartbeat disconnect checks
	var now_s: float = Time.get_ticks_msec() * 0.001
	var host_id_str: String = str(room_dict.get("host_id", ""))
	var players_raw: Variant = room_dict.get("players", {})
	var players_dict: Dictionary = players_raw if players_raw is Dictionary else {}

	for pid_key in players_dict.keys():
		var pid: String = str(pid_key)
		var p_val: Variant = players_dict[pid_key]
		if not (p_val is Dictionary):
			continue
		var pd: Dictionary = p_val as Dictionary
		var hb_val: int = int(pd.get("hb", 0))
		if not _hb_tracker.has(pid):
			_hb_tracker[pid] = {
				"hb": hb_val,
				"last_change_s": now_s,
				"disconnected_reported": false,
			}
		else:
			var entry: Dictionary = _hb_tracker[pid]
			if hb_val != int(entry["hb"]):
				entry["hb"] = hb_val
				entry["last_change_s"] = now_s
				entry["disconnected_reported"] = false
			_hb_tracker[pid] = entry

	if not is_host:
		if host_id_str.is_empty() or not players_dict.has(host_id_str):
			_reset_room_state()
			host_disconnected.emit("Oda kurucusu (Host) odadan ayrıldı.")
			return
		var host_pd: Dictionary = players_dict[host_id_str] as Dictionary
		if bool(host_pd.get("left", false)):
			_reset_room_state()
			host_disconnected.emit("Oda kurucusu (Host) odadan ayrıldı.")
			return
		var host_entry: Dictionary = _hb_tracker.get(host_id_str, {"last_change_s": now_s})
		if (now_s - float(host_entry["last_change_s"])) >= DISCONNECT_TIMEOUT_SEC:
			_reset_room_state()
			host_disconnected.emit("Oda kurucusu (Host) bağlantısı koptu.")
			return
	else:
		for pid_key in players_dict.keys():
			var pid: String = str(pid_key)
			if pid == player_id:
				continue
			var p_val: Variant = players_dict[pid_key]
			if not (p_val is Dictionary):
				continue
			var pd: Dictionary = p_val as Dictionary
			var entry: Dictionary = _hb_tracker.get(pid, {"hb": 0, "last_change_s": now_s, "disconnected_reported": false})
			if bool(entry.get("disconnected_reported", false)):
				continue
			var timed_out: bool = (now_s - float(entry["last_change_s"])) >= DISCONNECT_TIMEOUT_SEC
			if bool(pd.get("left", false)) or timed_out:
				entry["disconnected_reported"] = true
				_hb_tracker[pid] = entry
				guest_disconnected.emit(pid, str(pd.get("name", "Oyuncu")))

	current_room_data = room_dict.duplicate(true)
	room_updated.emit(current_room_data.duplicate(true))


func _send_heartbeat() -> void:
	if not is_in_room or room_code.is_empty() or not has_database_url():
		return
	_my_hb += 1
	var url: String = "%s/rooms/%s/players/%s.json" % [get_database_url(), room_code, player_id]
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	var body_str: String = JSON.stringify({"hb": _my_hb})
	_hb_in_flight = true
	var err: int = _hb_http.request(url, headers, HTTPClient.METHOD_PATCH, body_str)
	if err != OK:
		_hb_in_flight = false


func _on_heartbeat_completed(_result: int, _response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_hb_in_flight = false


func get_active_players_sorted(room_data: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var p_raw: Variant = room_data.get("players", {})
	if not (p_raw is Dictionary):
		return result
	var pd: Dictionary = p_raw as Dictionary
	for pid_key in pd.keys():
		var val: Variant = pd[pid_key]
		if not (val is Dictionary):
			continue
		var entry: Dictionary = (val as Dictionary).duplicate(true)
		if bool(entry.get("left", false)):
			continue
		entry["id"] = str(entry.get("id", pid_key))
		entry["seat"] = int(entry.get("seat", 0))
		entry["appearance"] = clampi(int(entry.get("appearance", 0)), 0, 5)
		entry["name"] = str(entry.get("name", "Oyuncu"))
		entry["is_host"] = bool(entry.get("is_host", false))
		result.append(entry)

	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: int = int(a["seat"])
		var sb: int = int(b["seat"])
		if sa != sb:
			return sa < sb
		return str(a["id"]) < str(b["id"])
	)
	return result
