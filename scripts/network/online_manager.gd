extends Node

signal config_changed(has_url: bool)
signal ping_updated(ping_ms: int, synced: bool, fast_sync: bool)
signal event_received(event_data: Dictionary)
signal aim_preview_updated(actor_id: String, target_seat: int, target_id: String)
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

const FALLBACK_POLL_FAST_SEC: float = 0.25
const FALLBACK_POLL_NORMAL_SEC: float = 0.50
const SSE_SILENCE_TIMEOUT_SEC: float = 38.0
const SSE_RECONNECT_BASE_SEC: float = 0.65
const HEARTBEAT_INTERVAL_SEC: float = 3.2
const DISCONNECT_TIMEOUT_SEC: float = 20.0
const MAX_CREATE_RETRIES: int = 5
const MAX_PUSH_RETRIES: int = 2
const SETTINGS_LOCK_MS: int = 1800
const HOST_STATE_LOCK_MS: int = 2500
const MAX_EVENT_QUEUE_HISTORY: int = 8
const KA_TIMEOUT_MS: int = 6000

enum SSEState {
	IDLE = 0,
	CONNECTING = 1,
	REQUESTING = 2,
	STREAMING = 3,
	RECONNECT_WAIT = 4,
}

enum KAState {
	IDLE = 0,
	CONNECTING = 1,
	READY = 2,
	WAIT_RESPONSE = 3,
	READ_BODY = 4,
}

var player_id: String = ""
var player_name: String = "Oyuncu"
var appearance_id: int = 0
var hat_style: int = 0
var glasses_enabled: bool = false
var coat_tone: int = 0
var fast_sync_enabled: bool = true

var is_in_room: bool = false
var is_host: bool = false
var room_code: String = ""
var current_room_data: Dictionary = {}

var last_ping_ms: int = 0
var is_connection_synced: bool = false
var is_sse_live: bool = false

var _bundled_db_url: String = ""
var _custom_db_url: String = ""

# Persistent HTTPClient for Firebase REST Server-Sent Events (SSE) room stream
var _sse_client: HTTPClient = null
var _sse_state: SSEState = SSEState.IDLE
var _sse_host: String = ""
var _sse_port: int = 443
var _sse_path: String = ""
var _sse_use_tls: bool = true
var _sse_buffer: String = ""
var _sse_event_name: String = ""
var _sse_data_lines: Array[String] = []
var _sse_last_rx_s: float = 0.0
var _sse_reconnect_timer: float = 0.0
var _sse_fail_count: int = 0

# Persistent HTTPClient with Connection: keep-alive for zero-handshake PUT/PATCH/DELETE writes
var _ka_client: HTTPClient = null
var _ka_state: KAState = KAState.IDLE
var _ka_host: String = ""
var _ka_port: int = 443
var _ka_use_tls: bool = true
var _ka_queue: Array[Dictionary] = []
var _ka_active_req: Dictionary = {}
var _ka_req_start_ms: int = 0
var _ka_resp_body: PackedByteArray = PackedByteArray()
var _ka_resp_code: int = 0

# Emergency fallback HTTPRequest nodes (used only when SSE is disconnected or for pre-room create/join)
var _poll_http: HTTPRequest
var _poll_timer: float = 0.0
var _hb_timer: float = 0.0
var _poll_in_flight: bool = false
var _poll_start_ms: int = 0
var _consecutive_poll_fails: int = 0

var _pending_room_patch: Dictionary = {}
var _push_in_flight: bool = false
var _active_push_patch: Dictionary = {}
var _push_retry_count: int = 0
var _room_session_gen: int = 0

var _my_hb: int = 1
var _input_seq: int = 0
var _emote_seq: int = 0
var _aim_seq: int = 0
var _last_seen_event_seq: int = 0
var _last_seen_aim_seq: int = 0
var _last_aim_send_ms: int = 0
var _hb_tracker: Dictionary = {}
var _local_settings_override: Dictionary = {}
var _settings_lock_until_ms: int = 0
var _host_state_lock_until_ms: int = 0
var _my_ready_state: bool = false


func _ready() -> void:
	randomize()
	player_id = _generate_player_id()
	_load_configs()
	_load_profile()
	_setup_http_nodes()


func _setup_http_nodes() -> void:
	_poll_http = HTTPRequest.new()
	_poll_http.name = "FallbackPollHTTP"
	_poll_http.timeout = 5.0
	_poll_http.request_completed.connect(_on_poll_completed)
	add_child(_poll_http)


func _parse_url_parts(full_url: String) -> Dictionary:
	var use_tls: bool = full_url.begins_with("https://")
	var stripped: String = full_url.substr(8) if use_tls else (full_url.substr(7) if full_url.begins_with("http://") else full_url)
	var slash_idx: int = stripped.find("/")
	var host_port: String = stripped if slash_idx < 0 else stripped.substr(0, slash_idx)
	var base_path: String = "" if slash_idx < 0 else stripped.substr(slash_idx)
	while base_path.ends_with("/"):
		base_path = base_path.substr(0, base_path.length() - 1)
	var port: int = 443 if use_tls else 80
	var host: String = host_port
	var colon_idx: int = host_port.find(":")
	if colon_idx >= 0:
		host = host_port.substr(0, colon_idx)
		var p_str: String = host_port.substr(colon_idx + 1)
		if p_str.is_valid_int():
			port = int(p_str)
	return {
		"host": host,
		"port": port,
		"base_path": base_path,
		"use_tls": use_tls,
	}


func _process(delta: float) -> void:
	if not is_in_room or room_code.is_empty() or not has_database_url():
		return

	_step_sse_stream(delta)
	_step_keepalive_writer()

	# Only run HTTPRequest fallback poll while SSE is NOT actively streaming
	if not is_sse_live:
		_poll_timer += delta
		var poll_iv: float = FALLBACK_POLL_FAST_SEC if fast_sync_enabled else FALLBACK_POLL_NORMAL_SEC
		if _poll_timer >= poll_iv and not _poll_in_flight:
			_poll_timer = 0.0
			_start_fallback_poll()

	_hb_timer += delta
	if _hb_timer >= HEARTBEAT_INTERVAL_SEC:
		_hb_timer = 0.0
		_send_heartbeat()

	if not _push_in_flight and not _pending_room_patch.is_empty():
		_flush_push_queue()

	# Periodically check heartbeat timeouts even if no new SSE event arrived
	_check_disconnect_timeouts()


# ==============================================================================
# PERSISTENT SSE STREAM (ZERO-POLLING INSTANT PUSH OVER SINGLE TLS SOCKET)
# ==============================================================================

func _start_sse_connection(override_url: String = "") -> void:
	_close_sse_connection()
	if not is_in_room or room_code.is_empty() or not has_database_url():
		return
	var target: String = override_url if not override_url.is_empty() else ("%s/rooms/%s.json" % [get_database_url(), room_code])
	var parts: Dictionary = _parse_url_parts(target)
	_sse_host = str(parts["host"])
	_sse_port = int(parts["port"])
	_sse_use_tls = bool(parts["use_tls"])
	_sse_path = str(parts["base_path"])
	if _sse_path.is_empty():
		_sse_path = "/rooms/%s.json" % room_code
	if _sse_host.is_empty():
		return

	_sse_client = HTTPClient.new()
	var tls: TLSOptions = TLSOptions.client() if _sse_use_tls else null
	var err: int = _sse_client.connect_to_host(_sse_host, _sse_port, tls)
	if err != OK:
		_schedule_sse_reconnect()
		return
	_sse_state = SSEState.CONNECTING
	_sse_buffer = ""
	_sse_event_name = ""
	_sse_data_lines.clear()
	_sse_last_rx_s = Time.get_ticks_msec() * 0.001


func _close_sse_connection() -> void:
	if _sse_client != null:
		_sse_client.close()
		_sse_client = null
	_sse_state = SSEState.IDLE
	_sse_buffer = ""
	_sse_event_name = ""
	_sse_data_lines.clear()
	if is_sse_live:
		is_sse_live = false
		if is_in_room:
			ping_updated.emit(last_ping_ms, is_connection_synced, false)


func _schedule_sse_reconnect() -> void:
	_close_sse_connection()
	_sse_fail_count += 1
	_sse_state = SSEState.RECONNECT_WAIT
	_sse_reconnect_timer = minf(SSE_RECONNECT_BASE_SEC * float(_sse_fail_count), 3.0)


func _step_sse_stream(delta: float) -> void:
	if _sse_state == SSEState.IDLE:
		_start_sse_connection()
		return
	if _sse_state == SSEState.RECONNECT_WAIT:
		_sse_reconnect_timer -= delta
		if _sse_reconnect_timer <= 0.0:
			_start_sse_connection()
		return
	if _sse_client == null:
		_schedule_sse_reconnect()
		return

	var poll_err: int = _sse_client.poll()
	if poll_err != OK:
		_schedule_sse_reconnect()
		return

	var st: int = _sse_client.get_status()
	var now_s: float = Time.get_ticks_msec() * 0.001

	match _sse_state:
		SSEState.CONNECTING:
			if st == HTTPClient.STATUS_CONNECTED:
				var headers := PackedStringArray([
					"Accept: text/event-stream",
					"Cache-Control: no-cache",
					"Connection: keep-alive",
				])
				var req_err: int = _sse_client.request(HTTPClient.METHOD_GET, _sse_path, headers)
				if req_err != OK:
					_schedule_sse_reconnect()
					return
				_sse_state = SSEState.REQUESTING
				_sse_last_rx_s = now_s
			elif st == HTTPClient.STATUS_CANT_CONNECT or st == HTTPClient.STATUS_CANT_RESOLVE or st == HTTPClient.STATUS_TLS_HANDSHAKE_ERROR or st == HTTPClient.STATUS_CONNECTION_ERROR or st == HTTPClient.STATUS_DISCONNECTED:
				_schedule_sse_reconnect()
			elif (now_s - _sse_last_rx_s) > 8.0:
				_schedule_sse_reconnect()

		SSEState.REQUESTING:
			if st == HTTPClient.STATUS_BODY:
				var code: int = _sse_client.get_response_code()
				if code == 301 or code == 302 or code == 307 or code == 308:
					var loc: String = _get_header_ci(_sse_client.get_response_headers_as_dictionary(), "location")
					if not loc.is_empty():
						_start_sse_connection(loc)
					else:
						_schedule_sse_reconnect()
					return
				if code >= 200 and code < 300:
					_sse_state = SSEState.STREAMING
					_sse_fail_count = 0
					_consecutive_poll_fails = 0
					_sse_last_rx_s = now_s
					is_sse_live = true
					is_connection_synced = true
					ping_updated.emit(last_ping_ms, true, true)
					_read_sse_chunks()
				else:
					_schedule_sse_reconnect()
			elif st == HTTPClient.STATUS_CONNECTION_ERROR or st == HTTPClient.STATUS_DISCONNECTED or st == HTTPClient.STATUS_CANT_CONNECT:
				_schedule_sse_reconnect()
			elif (now_s - _sse_last_rx_s) > 8.0:
				_schedule_sse_reconnect()

		SSEState.STREAMING:
			if st == HTTPClient.STATUS_BODY:
				_read_sse_chunks()
				if (now_s - _sse_last_rx_s) > SSE_SILENCE_TIMEOUT_SEC:
					_schedule_sse_reconnect()
			elif st == HTTPClient.STATUS_CONNECTED:
				# Stream ended cleanly; reconnect to keep listening
				_schedule_sse_reconnect()
			else:
				_schedule_sse_reconnect()


func _get_header_ci(hdrs: Dictionary, target_lower: String) -> String:
	for k in hdrs.keys():
		if str(k).to_lower() == target_lower:
			return str(hdrs[k]).strip_edges()
	return ""


func _read_sse_chunks() -> void:
	if _sse_client == null:
		return
	var loops: int = 0
	while _sse_client.get_status() == HTTPClient.STATUS_BODY and loops < 12:
		loops += 1
		var chunk: PackedByteArray = _sse_client.read_response_body_chunk()
		if chunk.is_empty():
			break
		_sse_last_rx_s = Time.get_ticks_msec() * 0.001
		_sse_buffer += chunk.get_string_from_utf8()
		_process_sse_buffer()


func _process_sse_buffer() -> void:
	while true:
		var nl_idx: int = _sse_buffer.find("\n")
		if nl_idx < 0:
			break
		var line: String = _sse_buffer.substr(0, nl_idx)
		_sse_buffer = _sse_buffer.substr(nl_idx + 1)
		if line.ends_with("\r"):
			line = line.substr(0, line.length() - 1)
		if line.is_empty():
			if not _sse_event_name.is_empty() or not _sse_data_lines.is_empty():
				var ev_type: String = _sse_event_name
				var data_joined: String = "\n".join(_sse_data_lines)
				_sse_event_name = ""
				_sse_data_lines.clear()
				_handle_sse_event(ev_type, data_joined)
		elif line.begins_with("event:"):
			_sse_event_name = line.substr(6).strip_edges()
		elif line.begins_with("data:"):
			_sse_data_lines.append(line.substr(5).strip_edges())


func _handle_sse_event(ev_type: String, raw_data: String) -> void:
	if not is_in_room:
		return
	if ev_type == "keep-alive":
		return
	if ev_type == "cancel" or ev_type == "auth_revoked":
		_schedule_sse_reconnect()
		return
	if ev_type != "put" and ev_type != "patch":
		return

	var parsed: Dictionary = _json_parse(raw_data)
	if not parsed["ok"] or not (parsed["data"] is Dictionary):
		return
	var payload: Dictionary = parsed["data"] as Dictionary
	var rel_path: String = str(payload.get("path", "/"))
	var val: Variant = payload.get("data", null)

	var updated_room: Dictionary = current_room_data.duplicate(true)
	if rel_path == "/" or rel_path.is_empty():
		if val == null:
			if not is_host:
				_reset_room_state()
				host_disconnected.emit("Oda kapatıldı veya artık mevcut değil.")
			return
		if val is Dictionary:
			if ev_type == "put":
				updated_room = (val as Dictionary).duplicate(true)
			else:
				_apply_firebase_patch(updated_room, val as Dictionary)
	else:
		var segments: PackedStringArray = rel_path.strip_edges().trim_prefix("/").split("/", false)
		if segments.size() > 0:
			_apply_nested_path(updated_room, segments, val, ev_type == "patch")

	_apply_incoming_room_snapshot(updated_room)


func _apply_firebase_patch(dst: Dictionary, src: Dictionary) -> void:
	for raw_k in src.keys():
		var k: String = str(raw_k)
		var v: Variant = src[raw_k]
		if k.contains("/"):
			var segs: PackedStringArray = k.strip_edges().trim_prefix("/").split("/", false)
			if segs.size() > 0:
				_apply_nested_path(dst, segs, v, false)
		elif v == null:
			dst.erase(k)
		elif v is Dictionary:
			dst[k] = (v as Dictionary).duplicate(true)
		else:
			dst[k] = v


func _apply_nested_path(root: Dictionary, segments: PackedStringArray, val: Variant, is_patch: bool) -> void:
	var cursor: Dictionary = root
	for i in range(segments.size() - 1):
		var seg: String = segments[i]
		if not cursor.has(seg) or not (cursor[seg] is Dictionary):
			if val == null:
				return
			cursor[seg] = {}
		cursor = cursor[seg] as Dictionary
	var leaf: String = segments[segments.size() - 1]
	if val == null:
		cursor.erase(leaf)
	elif is_patch and val is Dictionary and cursor.has(leaf) and cursor[leaf] is Dictionary:
		_apply_firebase_patch(cursor[leaf] as Dictionary, val as Dictionary)
	elif val is Dictionary:
		cursor[leaf] = (val as Dictionary).duplicate(true)
	else:
		cursor[leaf] = val


# ==============================================================================
# PERSISTENT KEEP-ALIVE HTTPCLIENT WRITER (WARM TLS — REAL LOW PING!)
# ==============================================================================

func _init_keepalive_target() -> void:
	_close_keepalive_client()
	if not has_database_url():
		return
	var parts: Dictionary = _parse_url_parts(get_database_url())
	_ka_host = str(parts["host"])
	_ka_port = int(parts["port"])
	_ka_use_tls = bool(parts["use_tls"])


func _close_keepalive_client() -> void:
	if _ka_client != null:
		_ka_client.close()
		_ka_client = null
	_ka_state = KAState.IDLE
	_ka_queue.clear()
	_ka_active_req.clear()
	_ka_resp_body = PackedByteArray()


func _enqueue_keepalive_request(method: int, path: String, payload: Variant, callback: Callable = Callable(), measure_ping: bool = true) -> void:
	if not is_in_room or not has_database_url():
		if callback.is_valid():
			callback.call(false, 0, null)
		return
	if _ka_host.is_empty():
		_init_keepalive_target()
	var body_str: String = ""
	if method != HTTPClient.METHOD_GET and method != HTTPClient.METHOD_DELETE:
		body_str = JSON.stringify(payload)
	var parts: Dictionary = _parse_url_parts(get_database_url())
	var full_path: String = "%s%s" % [str(parts["base_path"]), path]
	_ka_queue.append({
		"method": method,
		"path": full_path,
		"body": body_str,
		"callback": callback,
		"measure_ping": measure_ping,
		"is_warm": false,
		"retried": false,
	})
	_step_keepalive_writer()


func _step_keepalive_writer() -> void:
	if _ka_client == null and _ka_queue.is_empty() and _ka_active_req.is_empty():
		return
	if _ka_host.is_empty():
		_init_keepalive_target()
		if _ka_host.is_empty():
			return

	if _ka_client == null:
		_ka_client = HTTPClient.new()
		var tls: TLSOptions = TLSOptions.client() if _ka_use_tls else null
		var err: int = _ka_client.connect_to_host(_ka_host, _ka_port, tls)
		if err != OK:
			_ka_fail_active_or_reconnect()
			return
		_ka_state = KAState.CONNECTING
		_ka_req_start_ms = Time.get_ticks_msec()
		return

	var poll_err: int = _ka_client.poll()
	if poll_err != OK:
		_ka_fail_active_or_reconnect()
		return

	var st: int = _ka_client.get_status()
	var now_ms: int = Time.get_ticks_msec()

	match _ka_state:
		KAState.CONNECTING:
			if st == HTTPClient.STATUS_CONNECTED:
				_ka_state = KAState.READY
				_ka_dispatch_next()
			elif st == HTTPClient.STATUS_CANT_CONNECT or st == HTTPClient.STATUS_CANT_RESOLVE or st == HTTPClient.STATUS_TLS_HANDSHAKE_ERROR or st == HTTPClient.STATUS_CONNECTION_ERROR or st == HTTPClient.STATUS_DISCONNECTED:
				_ka_fail_active_or_reconnect()
			elif (now_ms - _ka_req_start_ms) > KA_TIMEOUT_MS:
				_ka_fail_active_or_reconnect()

		KAState.READY:
			if st == HTTPClient.STATUS_CONNECTED:
				if not _ka_queue.is_empty():
					_ka_dispatch_next()
			else:
				# Idle keep-alive socket closed by server; reconnect cleanly when needed
				_ka_client.close()
				_ka_client = null
				_ka_state = KAState.IDLE
				if not _ka_queue.is_empty():
					_step_keepalive_writer()

		KAState.WAIT_RESPONSE:
			if st == HTTPClient.STATUS_BODY or st == HTTPClient.STATUS_CONNECTED:
				_ka_resp_code = _ka_client.get_response_code()
				_ka_resp_body = PackedByteArray()
				if st == HTTPClient.STATUS_BODY:
					_ka_state = KAState.READ_BODY
					_ka_read_body()
				else:
					_ka_finish_active(true)
			elif st == HTTPClient.STATUS_CONNECTION_ERROR or st == HTTPClient.STATUS_DISCONNECTED or st == HTTPClient.STATUS_CANT_CONNECT:
				_ka_fail_active_or_reconnect()
			elif (now_ms - _ka_req_start_ms) > KA_TIMEOUT_MS:
				_ka_fail_active_or_reconnect()

		KAState.READ_BODY:
			if st == HTTPClient.STATUS_BODY:
				_ka_read_body()
			elif st == HTTPClient.STATUS_CONNECTED:
				_ka_finish_active(true)
			else:
				_ka_finish_active(_ka_resp_code >= 200 and _ka_resp_code < 300)


func _ka_dispatch_next() -> void:
	if _ka_queue.is_empty() or _ka_client == null or _ka_client.get_status() != HTTPClient.STATUS_CONNECTED:
		return
	_ka_active_req = _ka_queue.pop_front()
	_ka_active_req["is_warm"] = true
	var method: int = int(_ka_active_req["method"])
	var path: String = str(_ka_active_req["path"])
	var body_str: String = str(_ka_active_req["body"])
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Accept: application/json",
		"Connection: keep-alive",
	])
	_ka_req_start_ms = Time.get_ticks_msec()
	var err: int = _ka_client.request(method, path, headers, body_str)
	if err != OK:
		_ka_fail_active_or_reconnect()
		return
	_ka_state = KAState.WAIT_RESPONSE


func _ka_read_body() -> void:
	if _ka_client == null:
		return
	var loops: int = 0
	while _ka_client.get_status() == HTTPClient.STATUS_BODY and loops < 8:
		loops += 1
		var chunk: PackedByteArray = _ka_client.read_response_body_chunk()
		if chunk.is_empty():
			break
		_ka_resp_body.append_array(chunk)
	if _ka_client.get_status() == HTTPClient.STATUS_CONNECTED:
		_ka_finish_active(true)


func _ka_finish_active(socket_still_open: bool) -> void:
	var req: Dictionary = _ka_active_req
	_ka_active_req = {}
	var code: int = _ka_resp_code
	var body_text: String = _ka_resp_body.get_string_from_utf8()
	_ka_resp_body = PackedByteArray()
	_ka_resp_code = 0

	var ok_resp: bool = (code >= 200 and code < 300)
	if ok_resp and is_in_room and bool(req.get("measure_ping", true)) and bool(req.get("is_warm", false)):
		_record_ping_sample(_ka_req_start_ms)

	if socket_still_open and _ka_client != null and _ka_client.get_status() == HTTPClient.STATUS_CONNECTED:
		_ka_state = KAState.READY
	else:
		if _ka_client != null:
			_ka_client.close()
			_ka_client = null
		_ka_state = KAState.IDLE

	var cb: Callable = req.get("callback", Callable())
	if cb.is_valid():
		if not ok_resp:
			cb.call(false, code, body_text)
		else:
			var parsed: Dictionary = _json_parse(body_text)
			cb.call(parsed["ok"], code, parsed["data"] if parsed["ok"] else body_text)

	if _ka_state == KAState.READY and not _ka_queue.is_empty():
		_ka_dispatch_next()


func _ka_fail_active_or_reconnect() -> void:
	if _ka_client != null:
		_ka_client.close()
		_ka_client = null
	_ka_state = KAState.IDLE

	if not _ka_active_req.is_empty():
		var req: Dictionary = _ka_active_req
		_ka_active_req = {}
		if not bool(req.get("retried", false)):
			# Transparently retry once over a fresh Keep-Alive socket (e.g. server closed idle conn)
			req["retried"] = true
			_ka_queue.push_front(req)
		else:
			var cb: Callable = req.get("callback", Callable())
			if cb.is_valid():
				cb.call(false, 0, null)


func _record_ping_sample(start_ms: int) -> void:
	if start_ms <= 0:
		return
	var sample: int = clampi(Time.get_ticks_msec() - start_ms, 1, 9999)
	if last_ping_ms <= 0:
		last_ping_ms = sample
	else:
		last_ping_ms = int(round(lerpf(float(last_ping_ms), float(sample), 0.35)))
	is_connection_synced = is_sse_live or (_consecutive_poll_fails == 0)
	ping_updated.emit(last_ping_ms, is_connection_synced, is_sse_live)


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
	if custom.has("fast_sync_enabled"):
		fast_sync_enabled = bool(custom.get("fast_sync_enabled", true))


func _save_user_config() -> void:
	_save_json_file(USER_CONFIG_PATH, {
		"firebase_db_url": _custom_db_url,
		"fast_sync_enabled": fast_sync_enabled,
	})


func _load_profile() -> void:
	var data: Dictionary = _load_json_file(USER_PROFILE_PATH)
	var loaded_name: String = str(data.get("player_name", "Oyuncu")).strip_edges()
	if loaded_name.is_empty():
		loaded_name = "Oyuncu"
	if loaded_name.length() > 14:
		loaded_name = loaded_name.substr(0, 14)
	player_name = loaded_name
	appearance_id = clampi(int(data.get("appearance_id", 0)), 0, 5)
	hat_style = clampi(int(data.get("hat_style", appearance_id % 4)), 0, 3)
	glasses_enabled = bool(data.get("glasses_enabled", hat_style == 2))
	coat_tone = clampi(int(data.get("coat_tone", appearance_id)), 0, 5)


func get_profile_dict() -> Dictionary:
	return {
		"player_name": player_name,
		"appearance_id": appearance_id,
		"hat_style": hat_style,
		"glasses_enabled": glasses_enabled,
		"coat_tone": coat_tone,
	}


func set_profile(new_name: String, new_appearance_id: int) -> void:
	var preset_hat: int = clampi(new_appearance_id, 0, 5) % 4
	var preset_glasses: bool = (preset_hat == 2)
	set_custom_profile(new_name, preset_hat, preset_glasses, clampi(new_appearance_id, 0, 5))


func set_custom_profile(new_name: String, new_hat: int, new_glasses: bool, new_coat: int) -> void:
	var clean_name: String = new_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Oyuncu"
	if clean_name.length() > 14:
		clean_name = clean_name.substr(0, 14)
	player_name = clean_name
	hat_style = clampi(new_hat, 0, 3)
	glasses_enabled = new_glasses
	coat_tone = clampi(new_coat, 0, 5)
	appearance_id = coat_tone
	_save_json_file(USER_PROFILE_PATH, get_profile_dict())
	if is_in_room and str(current_room_data.get("status", "")) == "lobby":
		_enqueue_keepalive_request(
			HTTPClient.METHOD_PATCH,
			"/rooms/%s/players/%s.json" % [room_code, player_id],
			{
				"name": player_name,
				"appearance": appearance_id,
				"hat": hat_style,
				"glasses": glasses_enabled,
				"coat": coat_tone,
			},
			Callable(),
			true
		)


func set_fast_sync_enabled(enabled: bool) -> void:
	fast_sync_enabled = enabled
	_save_user_config()
	if is_in_room:
		ping_updated.emit(last_ping_ms, is_connection_synced, is_sse_live)


func normalize_database_url(raw_url: String) -> String:
	var url: String = raw_url.strip_edges()
	if url.is_empty():
		return ""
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
	_save_user_config()
	config_changed.emit(has_database_url())
	return true


func reset_custom_database_url() -> void:
	_custom_db_url = ""
	_save_user_config()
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
	var start_ms: int = Time.get_ticks_msec()
	var req := HTTPRequest.new()
	req.timeout = 7.0
	add_child(req)
	req.request_completed.connect(func(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
		var rtt: int = maxi(1, Time.get_ticks_msec() - start_ms)
		req.queue_free()
		if not callback.is_valid():
			return
		if result != HTTPRequest.RESULT_SUCCESS:
			callback.call(false, "Sunucuya ulaşılamadı — internet/URL kontrol et.")
		elif response_code >= 200 and response_code < 300:
			callback.call(true, "Bağlantı başarılı! (İlk TLS: %d ms • Oyun içi SSE aktif)" % rtt)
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


func _send_oneshot(method: int, path: String, payload: Variant, callback: Callable = Callable(), timeout_sec: float = 7.0, base_url_override: String = "") -> void:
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
		var ok_resp: bool = (result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300)
		if not callback.is_valid():
			return
		var text: String = body.get_string_from_utf8()
		if not ok_resp:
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
			if data != null and data is Dictionary:
				var existing: Dictionary = data as Dictionary
				if str(existing.get("status", "")) != "closed":
					_try_create_room_attempt(settings, attempt + 1)
					return

			_my_hb = 1
			_my_ready_state = true
			var room_payload: Dictionary = {
				"code": candidate,
				"host_id": player_id,
				"status": "lobby",
				"match_id": 0,
				"event_seq": 0,
				"settings": settings,
				"players": {
					player_id: {
						"id": player_id,
						"name": player_name,
						"appearance": appearance_id,
						"hat": hat_style,
						"glasses": glasses_enabled,
						"coat": coat_tone,
						"seat": 0,
						"is_host": true,
						"ready": true,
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
			_my_ready_state = false
			var my_entry: Dictionary = {
				"id": player_id,
				"name": player_name,
				"appearance": appearance_id,
				"hat": hat_style,
				"glasses": glasses_enabled,
				"coat": coat_tone,
				"seat": chosen_seat,
				"is_host": false,
				"ready": false,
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


func set_local_ready(ready: bool) -> void:
	if not is_in_room or room_code.is_empty():
		return
	_my_ready_state = ready
	var p_raw: Variant = current_room_data.get("players", {})
	if p_raw is Dictionary:
		var pd: Dictionary = p_raw as Dictionary
		if pd.has(player_id) and pd[player_id] is Dictionary:
			var entry: Dictionary = pd[player_id] as Dictionary
			entry["ready"] = ready
			pd[player_id] = entry
			current_room_data["players"] = pd
	_enqueue_keepalive_request(
		HTTPClient.METHOD_PATCH,
		"/rooms/%s/players/%s.json" % [room_code, player_id],
		{"ready": ready},
		Callable(),
		true
	)


func is_local_ready() -> bool:
	return _my_ready_state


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
	_aim_seq = 0
	_last_seen_event_seq = int(room_data.get("event_seq", 0))
	_last_seen_aim_seq = 0
	_consecutive_poll_fails = 0
	is_connection_synced = true
	is_sse_live = false
	last_ping_ms = 0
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
	_init_keepalive_target()
	_start_sse_connection()
	ping_updated.emit(last_ping_ms, is_connection_synced, is_sse_live)


func _reset_room_state() -> void:
	_room_session_gen += 1
	_close_sse_connection()
	_close_keepalive_client()
	is_in_room = false
	is_host = false
	room_code = ""
	current_room_data = {}
	_poll_timer = 0.0
	_hb_timer = 0.0
	_last_seen_event_seq = 0
	_last_seen_aim_seq = 0
	_consecutive_poll_fails = 0
	is_connection_synced = false
	is_sse_live = false
	last_ping_ms = 0
	_my_ready_state = false
	_pending_room_patch.clear()
	_active_push_patch.clear()
	_push_in_flight = false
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
	_enqueue_keepalive_request(
		HTTPClient.METHOD_PATCH,
		"/rooms/%s/settings.json" % room_code,
		clean,
		Callable(),
		true
	)


func push_room_patch(patch: Dictionary) -> void:
	if not is_in_room or room_code.is_empty():
		return
	if is_host:
		var touched_auth_state: bool = false
		for key_name in ["status", "match_id", "game", "event_seq", "event_queue", "settings"]:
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


func push_lightweight_event(action: String, actor_id: String, target_id: String, seq_id: int, extra: Dictionary = {}) -> void:
	if not is_in_room or not is_host or room_code.is_empty():
		return
	var ev: Dictionary = {
		"seq": seq_id,
		"action": action,
		"actor_id": actor_id,
		"target_id": target_id,
	}
	for k in extra.keys():
		ev[k] = extra[k]
	var eq_raw: Variant = current_room_data.get("event_queue", {})
	var eq: Dictionary = (eq_raw as Dictionary).duplicate(true) if eq_raw is Dictionary else {}
	eq["e_%d" % seq_id] = ev
	var keys_arr: Array = eq.keys()
	if keys_arr.size() > MAX_EVENT_QUEUE_HISTORY:
		var seq_pairs: Array[Dictionary] = []
		for ek in keys_arr:
			var item: Variant = eq[ek]
			var s_num: int = int((item as Dictionary).get("seq", 0)) if item is Dictionary else 0
			seq_pairs.append({"k": ek, "s": s_num})
		seq_pairs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["s"]) < int(b["s"]))
		while seq_pairs.size() > MAX_EVENT_QUEUE_HISTORY:
			var oldest: Dictionary = seq_pairs.pop_front()
			eq.erase(oldest["k"])
	push_room_patch({
		"event_seq": seq_id,
		"event_queue": eq,
	})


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
	_push_in_flight = true
	var gen: int = _room_session_gen
	_enqueue_keepalive_request(
		HTTPClient.METHOD_PATCH,
		"/rooms/%s.json" % room_code,
		_active_push_patch,
		func(ok: bool, _code: int, _data: Variant) -> void:
			if gen != _room_session_gen:
				return
			_push_in_flight = false
			if not is_in_room:
				return
			if not ok:
				_merge_retry_patch()
				return
			_active_push_patch.clear()
			_push_retry_count = 0
			if not _pending_room_patch.is_empty():
				_flush_push_queue(),
		true
	)


func _merge_retry_patch() -> void:
	if _push_retry_count < MAX_PUSH_RETRIES and is_in_room:
		_push_retry_count += 1
		for k in _active_push_patch.keys():
			if not _pending_room_patch.has(k):
				_pending_room_patch[k] = _active_push_patch[k]
		_active_push_patch.clear()
		get_tree().create_timer(0.22).timeout.connect(func() -> void:
			if is_in_room and not _push_in_flight and not _pending_room_patch.is_empty():
				_flush_push_queue()
		)
	else:
		_active_push_patch.clear()
		_push_retry_count = 0


func send_player_input(match_id: int, turn_token: int, input_type: String, card_slot: int = -1, target_id: String = "", on_result: Callable = Callable()) -> void:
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
		"target_id": target_id,
	}
	_enqueue_keepalive_request(
		HTTPClient.METHOD_PUT,
		"/rooms/%s/input.json" % room_code,
		payload,
		func(ok: bool, _code: int, _data: Variant) -> void:
			if ok and is_in_room and not is_sse_live:
				_poll_timer = FALLBACK_POLL_FAST_SEC
			if on_result.is_valid():
				on_result.call(ok),
		true
	)


func send_aim_preview(target_seat: int, target_id: String) -> void:
	if not is_in_room or room_code.is_empty():
		return
	var now_ms: int = Time.get_ticks_msec()
	if target_seat >= 0 and (now_ms - _last_aim_send_ms) < 110:
		return
	_last_aim_send_ms = now_ms
	_aim_seq += 1
	var payload: Dictionary = {
		"seq": _aim_seq,
		"actor_id": player_id,
		"target_seat": target_seat,
		"target_id": target_id,
	}
	_enqueue_keepalive_request(
		HTTPClient.METHOD_PUT,
		"/rooms/%s/aim_preview.json" % room_code,
		payload,
		Callable(),
		true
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
	_enqueue_keepalive_request(
		HTTPClient.METHOD_PUT,
		"/rooms/%s/emotes/%s.json" % [room_code, player_id],
		payload,
		Callable(),
		true
	)


func remove_player_from_lobby(pid: String) -> void:
	if not is_in_room or not is_host or room_code.is_empty() or pid.is_empty():
		return
	_enqueue_keepalive_request(
		HTTPClient.METHOD_DELETE,
		"/rooms/%s/players/%s.json" % [room_code, pid],
		null,
		Callable(),
		false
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
	_enqueue_keepalive_request(
		HTTPClient.METHOD_PATCH,
		"/rooms/%s/players/%s.json" % [room_code, pid],
		{"left": true},
		Callable(),
		false
	)


func _start_fallback_poll() -> void:
	if not is_in_room or room_code.is_empty() or not has_database_url():
		return
	var url: String = "%s/rooms/%s.json" % [get_database_url(), room_code]
	_poll_in_flight = true
	_poll_start_ms = Time.get_ticks_msec()
	var err: int = _poll_http.request(url, PackedStringArray(["Accept: application/json"]), HTTPClient.METHOD_GET, "")
	if err != OK:
		_poll_in_flight = false


func _dispatch_new_events(room_dict: Dictionary) -> void:
	var eq_raw: Variant = room_dict.get("event_queue", null)
	if eq_raw is Dictionary:
		var eq: Dictionary = eq_raw as Dictionary
		var unseen: Array[Dictionary] = []
		for ek in eq.keys():
			var item: Variant = eq[ek]
			if item is Dictionary:
				var ev: Dictionary = item as Dictionary
				var seq_val: int = int(ev.get("seq", 0))
				if seq_val > _last_seen_event_seq:
					unseen.append(ev)
		if not unseen.is_empty():
			unseen.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return int(a.get("seq", 0)) < int(b.get("seq", 0))
			)
			for ev in unseen:
				_last_seen_event_seq = int(ev.get("seq", _last_seen_event_seq))
				event_received.emit(ev)

	var aim_raw: Variant = room_dict.get("aim_preview", null)
	if aim_raw is Dictionary:
		var aim_d: Dictionary = aim_raw as Dictionary
		var a_seq: int = int(aim_d.get("seq", 0))
		if a_seq != _last_seen_aim_seq:
			_last_seen_aim_seq = a_seq
			aim_preview_updated.emit(
				str(aim_d.get("actor_id", "")),
				int(aim_d.get("target_seat", -1)),
				str(aim_d.get("target_id", ""))
			)


func _on_poll_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_poll_in_flight = false
	if not is_in_room:
		return
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_consecutive_poll_fails += 1
		if _consecutive_poll_fails >= 2 and not is_sse_live:
			is_connection_synced = false
			ping_updated.emit(last_ping_ms, false, is_sse_live)
		return

	_consecutive_poll_fails = 0
	if not is_sse_live and last_ping_ms <= 0:
		_record_ping_sample(_poll_start_ms)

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

	_apply_incoming_room_snapshot(data as Dictionary)


func _apply_incoming_room_snapshot(room_dict: Dictionary) -> void:
	var status: String = str(room_dict.get("status", ""))
	if status == "closed":
		if not is_host:
			_reset_room_state()
			host_disconnected.emit("Oda kurucusu (Host) odadan ayrıldı.")
		return

	# Keep Host settings steady while a settings PATCH is still propagating
	if is_host and not _local_settings_override.is_empty() and Time.get_ticks_msec() < _settings_lock_until_ms:
		room_dict["settings"] = _local_settings_override.duplicate(true)

	# Protect Host authoritative match state against stale in-flight snapshots
	if is_host and (_push_in_flight or not _pending_room_patch.is_empty() or Time.get_ticks_msec() < _host_state_lock_until_ms):
		for key_name in ["status", "match_id", "game", "event_seq", "event_queue"]:
			if current_room_data.has(key_name):
				var cur_v: Variant = current_room_data[key_name]
				room_dict[key_name] = (cur_v as Dictionary).duplicate(true) if cur_v is Dictionary else cur_v
			else:
				room_dict.erase(key_name)

	# Update heartbeat tracker
	var now_s: float = Time.get_ticks_msec() * 0.001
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

	current_room_data = room_dict.duplicate(true)
	if not _check_disconnect_timeouts():
		return
	_dispatch_new_events(current_room_data)
	room_updated.emit(current_room_data.duplicate(true))


func _check_disconnect_timeouts() -> bool:
	if not is_in_room or current_room_data.is_empty():
		return false
	var now_s: float = Time.get_ticks_msec() * 0.001
	var host_id_str: String = str(current_room_data.get("host_id", ""))
	var players_raw: Variant = current_room_data.get("players", {})
	var players_dict: Dictionary = players_raw if players_raw is Dictionary else {}

	if not is_host:
		if host_id_str.is_empty() or not players_dict.has(host_id_str):
			_reset_room_state()
			host_disconnected.emit("Oda kurucusu (Host) odadan ayrıldı.")
			return false
		var host_pd: Dictionary = players_dict[host_id_str] as Dictionary
		if bool(host_pd.get("left", false)):
			_reset_room_state()
			host_disconnected.emit("Oda kurucusu (Host) odadan ayrıldı.")
			return false
		var host_entry: Dictionary = _hb_tracker.get(host_id_str, {"last_change_s": now_s})
		if (now_s - float(host_entry["last_change_s"])) >= DISCONNECT_TIMEOUT_SEC:
			_reset_room_state()
			host_disconnected.emit("Oda kurucusu (Host) bağlantısı koptu.")
			return false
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
	return true


func _send_heartbeat() -> void:
	if not is_in_room or room_code.is_empty() or not has_database_url():
		return
	_my_hb += 1
	_enqueue_keepalive_request(
		HTTPClient.METHOD_PATCH,
		"/rooms/%s/players/%s.json" % [room_code, player_id],
		{"hb": _my_hb},
		Callable(),
		true
	)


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
		var app: int = clampi(int(entry.get("appearance", 0)), 0, 5)
		var pid_str: String = str(entry.get("id", pid_key))
		var base_name: String = str(entry.get("name", "Oyuncu")).strip_edges()
		if base_name.is_empty():
			base_name = "Oyuncu"
		entry["id"] = pid_str
		entry["seat"] = int(entry.get("seat", 0))
		entry["appearance"] = app
		entry["hat"] = clampi(int(entry.get("hat", app % 4)), 0, 3)
		entry["glasses"] = bool(entry.get("glasses", int(entry["hat"]) == 2))
		entry["coat"] = clampi(int(entry.get("coat", app)), 0, 5)
		entry["raw_name"] = base_name
		entry["name"] = base_name
		entry["is_host"] = bool(entry.get("is_host", false))
		entry["is_local"] = (pid_str == player_id)
		entry["ready"] = bool(entry.get("ready", bool(entry["is_host"])))
		result.append(entry)

	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: int = int(a["seat"])
		var sb: int = int(b["seat"])
		if sa != sb:
			return sa < sb
		return str(a["id"]) < str(b["id"])
	)

	# Disambiguate duplicate player names automatically (e.g. "Oyuncu #1", "Oyuncu #2")
	var name_counts: Dictionary = {}
	for entry in result:
		var key: String = str(entry["raw_name"]).to_lower()
		name_counts[key] = int(name_counts.get(key, 0)) + 1

	var seen_idx: Dictionary = {}
	for i in range(result.size()):
		var entry: Dictionary = result[i]
		var key: String = str(entry["raw_name"]).to_lower()
		if int(name_counts.get(key, 0)) > 1:
			var num: int = int(seen_idx.get(key, 0)) + 1
			seen_idx[key] = num
			entry["name"] = "%s #%d" % [str(entry["raw_name"]), num]
			result[i] = entry

	return result
