extends Node
class_name MatchController

enum RuleMode {
	SPIN_EVERY_TURN = 0,
	NO_RESPIN_ESCALATING = 1,
}

enum CardType {
	WHISKEY = 0,
	REVERSE = 1,
	MAGNIFIER = 2,
}

signal match_state_updated(snapshot: Dictionary)
signal player_controls_changed(can_spin: bool, can_pull: bool, show_spin: bool)
signal player_cards_updated(cards: Array, can_use_cards: bool)
signal toast_requested(text: String, accent: String, duration: float)
signal clear_toast_requested
signal spectator_mode_changed(is_spectating: bool)
signal tension_vignette_changed(active: bool)
signal player_hit_flash_requested
signal match_ended(winner_name: String, player_won: bool, summary: Dictionary)
signal afk_timer_updated(active: bool, seconds_left: int, is_my_turn: bool)
signal remote_spectator_emote(player_name: String, text: String)

var bar_scene: BarScene
var table_camera: TableCamera
var sound_manager: SoundManager

var rule_mode: RuleMode = RuleMode.SPIN_EVERY_TURN
var initial_bullets: int = 1
var escalating_table: bool = true
var bar_cards_enabled: bool = true

var is_online_mode: bool = false
var local_player_index: int = 0

var players: Array[Dictionary] = []
var current_turn_index: int = 0
var turn_direction: int = 1
var round_number: int = 1
var turn_number: int = 0
var dry_fires_since_escalation: int = 0
var remaining_chambers_in_round: int = 6
var is_match_running: bool = false

var _match_gen: int = 0
var _waiting_for_player_spin: bool = false
var _waiting_for_player_pull: bool = false
var _player_can_use_cards: bool = false
var _gun_tween: Tween
var _tremor_active: bool = false
var _tremor_base_transform: Transform3D
var _attached_bot: NoirCharacter = null

# Online multiplayer sync state
var _online_room_data: Dictionary = {}
var _online_match_id: int = 0
var _last_applied_action_id: int = 0
var _last_processed_input_key: String = ""
var _online_phase: String = ""
var _online_turn_token: int = 0
var _online_has_spun: bool = false
var _online_peeked: bool = false
var _online_anim_busy: bool = false
var _online_game_queue: Array[Dictionary] = []
var _online_char_map: Dictionary = {}
var _seen_emote_seq: Dictionary = {}
var _emotes_seeded: bool = false

var _afk_active: bool = false
var _afk_remaining: float = 15.0
var _afk_last_int_sec: int = -1
var _afk_triggered: bool = false

var _host_game_state: Dictionary = {}
var _host_bot_thinking: bool = false

const AFK_TIMEOUT_SEC: float = 15.0
const ONLINE_BOT_NAMES: Array[String] = ["Vito", "Elena", "Marcus", "Soren", "Clara"]

const BOT_ELIM_REACTIONS: Array[String] = [
	"Eyvah...",
	"Sıradaki kim?",
	"Sert bitti.",
	"Biri daha eksildi.",
]

const BOT_SURVIVE_REACTIONS: Array[String] = [
	"Ucuz yırttım!",
	"Şanslı günümdeyim.",
	"Terledin mi?",
	"Sıra sende.",
]


func setup(bar: BarScene, cam: TableCamera, snd: SoundManager) -> void:
	bar_scene = bar
	table_camera = cam
	sound_manager = snd
	_init_roster()


func _process(delta: float) -> void:
	if is_online_mode and is_match_running and _afk_active and not _online_anim_busy:
		_afk_remaining = maxf(0.0, _afk_remaining - delta)
		var sec_left: int = clampi(int(ceil(_afk_remaining)), 0, 15)
		var is_my_turn: bool = (current_turn_index == local_player_index)
		if sec_left != _afk_last_int_sec:
			_afk_last_int_sec = sec_left
			afk_timer_updated.emit(true, sec_left, is_my_turn)
		if is_my_turn and _afk_remaining <= 0.1 and not OnlineManager.is_host:
			_waiting_for_player_spin = false
			_waiting_for_player_pull = false
			_player_can_use_cards = false
			_emit_player_cards()
			player_controls_changed.emit(false, false, rule_mode == RuleMode.SPIN_EVERY_TURN)
		if OnlineManager.is_host and _afk_remaining <= 0.0 and not _afk_triggered:
			_afk_triggered = true
			_afk_active = false
			afk_timer_updated.emit(false, 0, false)
			var roster: Array = _host_game_state.get("roster", [])
			var active_idx: int = int(_host_game_state.get("current_turn_index", 0))
			if active_idx >= 0 and active_idx < roster.size():
				var actor_dict: Dictionary = roster[active_idx] as Dictionary
				if bool(actor_dict.get("alive", false)):
					_host_handle_action(str(actor_dict.get("id", "")), "pull", -1, true)

	if not bar_scene or not bar_scene.revolver:
		return
	var rev: Revolver3D = bar_scene.revolver

	# Keep revolver locked tightly inside active bot's/remote player's articulated gloved hand (ZERO floating!)
	if _attached_bot != null and is_instance_valid(_attached_bot):
		var sock: Transform3D = _attached_bot.get_gun_socket_transform()
		rev.global_transform = Transform3D(sock.basis.scaled(Vector3.ONE * rev.heroic_scale), sock.origin)
		return

	# Subtle hand tremor on the 3D revolver when the local player pulls the trigger
	if _tremor_active:
		var t: float = Time.get_ticks_msec() * 0.001
		var jitter := Vector3(
			sin(t * 58.0) * 0.0038,
			cos(t * 67.0) * 0.0038,
			sin(t * 49.0) * 0.0020
		)
		rev.global_position = _tremor_base_transform.origin + jitter


func _init_roster() -> void:
	players.clear()
	players.append({
		"id": "local",
		"seat_index": 0,
		"name": "Sen",
		"is_bot": false,
		"alive": true,
		"dry_fires": 0,
		"cards": [],
		"appearance": OnlineManager.appearance_id,
		"character": null,
	})
	if bar_scene:
		for i in range(bar_scene.bot_characters.size()):
			var ch: NoirCharacter = bar_scene.bot_characters[i]
			players.append({
				"id": "bot_%d" % (i + 1),
				"seat_index": i + 1,
				"name": ch.character_name,
				"is_bot": true,
				"alive": true,
				"dry_fires": 0,
				"cards": [],
				"appearance": ch.appearance_id,
				"character": ch,
			})


func stop_and_return_to_menu() -> void:
	_match_gen += 1
	is_match_running = false
	is_online_mode = false
	local_player_index = 0
	_waiting_for_player_spin = false
	_waiting_for_player_pull = false
	_player_can_use_cards = false
	_tremor_active = false
	_attached_bot = null

	_online_room_data = {}
	_online_match_id = 0
	_last_applied_action_id = 0
	_last_processed_input_key = ""
	_online_phase = ""
	_online_turn_token = 0
	_online_has_spun = false
	_online_peeked = false
	_online_anim_busy = false
	_online_game_queue.clear()
	_online_char_map.clear()
	_seen_emote_seq.clear()
	_emotes_seeded = false
	_afk_active = false
	_afk_remaining = AFK_TIMEOUT_SEC
	_afk_last_int_sec = -1
	_afk_triggered = false
	_host_game_state = {}
	_host_bot_thinking = false

	if sound_manager:
		sound_manager.stop_heartbeat()
	if bar_scene:
		bar_scene.set_tension_light(false)
		bar_scene.setup_offline_bots()
		if bar_scene.revolver:
			_move_revolver_to(bar_scene.get_table_gun_transform(), 0.35)
	if table_camera:
		table_camera.focus_menu_orbit()

	tension_vignette_changed.emit(false)
	clear_toast_requested.emit()
	afk_timer_updated.emit(false, 0, false)
	spectator_mode_changed.emit(false)
	player_controls_changed.emit(false, false, false)
	player_cards_updated.emit([], false)


# ==============================================================================
# OFFLINE SINGLE-PLAYER MODE (PRESERVED 100%)
# ==============================================================================

func start_match(config: Dictionary) -> void:
	_match_gen += 1
	var gen: int = _match_gen

	is_online_mode = false
	local_player_index = 0
	_online_anim_busy = false
	_online_game_queue.clear()
	_afk_active = false
	afk_timer_updated.emit(false, 0, false)

	rule_mode = int(config.get("rule_mode", RuleMode.SPIN_EVERY_TURN)) as RuleMode
	initial_bullets = clampi(int(config.get("initial_bullets", 1)), 1, 3)
	escalating_table = bool(config.get("escalating_table", true))
	bar_cards_enabled = bool(config.get("bar_cards_enabled", true))

	if bar_scene:
		bar_scene.setup_offline_bots()

	is_match_running = true
	round_number = 1
	turn_number = 0
	dry_fires_since_escalation = 0
	current_turn_index = 0
	turn_direction = 1
	remaining_chambers_in_round = Revolver3D.CHAMBER_COUNT
	_waiting_for_player_spin = false
	_waiting_for_player_pull = false
	_player_can_use_cards = false
	_tremor_active = false
	_attached_bot = null

	if sound_manager:
		sound_manager.stop_heartbeat()
	if bar_scene:
		bar_scene.set_tension_light(false)
	tension_vignette_changed.emit(false)

	_init_roster()
	for p in players:
		if p["character"]:
			(p["character"] as NoirCharacter).reset_pose()

	if bar_cards_enabled:
		_deal_round_cards()

	spectator_mode_changed.emit(false)
	player_controls_changed.emit(false, false, rule_mode == RuleMode.SPIN_EVERY_TURN)
	_emit_player_cards()
	_emit_snapshot()

	if bar_scene and bar_scene.revolver:
		bar_scene.revolver.reload_bullets(initial_bullets)
		if sound_manager:
			sound_manager.play_reload()
		_move_revolver_to(bar_scene.get_table_gun_transform(), 0.35)
	if table_camera:
		table_camera.focus_table_overview()

	var mode_label: String = "HER TURDA ÇEVİR • %d MERMİ" % initial_bullets if rule_mode == RuleMode.SPIN_EVERY_TURN else "ARTAN GERİLİM • %d MERMİ" % initial_bullets
	toast_requested.emit(mode_label, "amber", 1.4)
	await get_tree().create_timer(0.95).timeout
	if gen != _match_gen:
		return

	if rule_mode == RuleMode.NO_RESPIN_ESCALATING and bar_scene and bar_scene.revolver:
		if sound_manager:
			sound_manager.play_cylinder_spin(1.15)
		bar_scene.revolver.spin_cylinder(2)
		await bar_scene.revolver.spin_finished
		if gen != _match_gen:
			return

	_begin_turn(gen)


func _deal_round_cards() -> void:
	for p in players:
		if not p["alive"]:
			continue
		var cards: Array = p["cards"]
		if cards.size() < 2:
			cards.append(randi() % 3)


func _emit_player_cards() -> void:
	if local_player_index < 0 or local_player_index >= players.size() or not bar_cards_enabled:
		player_cards_updated.emit([], false)
		return
	var lp: Dictionary = players[local_player_index]
	if not bool(lp.get("alive", false)):
		player_cards_updated.emit([], false)
		return
	var p_cards: Array = lp.get("cards", [])
	player_cards_updated.emit(p_cards.duplicate(), _player_can_use_cards)


func _alive_count() -> int:
	var c: int = 0
	for p in players:
		if p["alive"]:
			c += 1
	return c


func _get_next_alive_index(from_index: int) -> int:
	var n: int = players.size()
	for step in range(1, n + 1):
		var idx: int = (from_index + step * turn_direction + n * 4) % n
		if players[idx]["alive"]:
			return idx
	return -1


func _get_next_alive_in_roster(roster: Array, from_index: int, dir: int) -> int:
	var n: int = roster.size()
	if n == 0:
		return -1
	for step in range(1, n + 1):
		var idx: int = (from_index + step * dir + n * 4) % n
		if bool((roster[idx] as Dictionary).get("alive", false)):
			return idx
	return -1


func _set_active_bot_flag(active_idx: int) -> void:
	for i in range(players.size()):
		var p: Dictionary = players[i]
		var ch: Variant = p.get("character", null)
		if ch != null and is_instance_valid(ch):
			(ch as NoirCharacter).is_active_turn = (i == active_idx and bool(p["alive"]))


func _emit_snapshot() -> void:
	var active_name: String = str(players[current_turn_index]["name"]) if (current_turn_index >= 0 and current_turn_index < players.size()) else "-"
	var loaded_n: int = bar_scene.revolver.get_loaded_count() if (bar_scene and bar_scene.revolver) else initial_bullets
	var odds_denom: int = Revolver3D.CHAMBER_COUNT if rule_mode == RuleMode.SPIN_EVERY_TURN else maxi(loaded_n, remaining_chambers_in_round)
	var roster_copy: Array[Dictionary] = []
	for i in range(players.size()):
		var p: Dictionary = players[i]
		roster_copy.append({
			"id": i,
			"name": str(p["name"]),
			"alive": bool(p["alive"]),
			"dry_fires": int(p["dry_fires"]),
			"is_active": (i == current_turn_index and is_match_running),
		})
	var local_alive: bool = false
	if local_player_index >= 0 and local_player_index < players.size():
		local_alive = bool(players[local_player_index]["alive"])
	match_state_updated.emit({
		"active_name": active_name,
		"active_id": current_turn_index,
		"local_id": local_player_index,
		"player_alive": local_alive,
		"alive_count": _alive_count(),
		"total_players": players.size(),
		"round_number": round_number,
		"turn_number": turn_number,
		"direction": turn_direction,
		"odds_text": "%d / %d" % [loaded_n, odds_denom],
		"rule_mode": rule_mode,
		"roster": roster_copy,
		"is_online": is_online_mode,
	})


func _move_revolver_to(target_xform: Transform3D, duration: float = 0.42) -> void:
	if not bar_scene or not bar_scene.revolver:
		return
	_attached_bot = null
	if _gun_tween and _gun_tween.is_valid():
		_gun_tween.kill()
	var rev: Revolver3D = bar_scene.revolver
	var start_pos: Vector3 = rev.global_position
	var start_quat: Quaternion = rev.global_transform.basis.get_rotation_quaternion()
	var end_pos: Vector3 = target_xform.origin
	var end_quat: Quaternion = target_xform.basis.get_rotation_quaternion()

	_gun_tween = create_tween()
	_gun_tween.tween_method(func(weight: float) -> void:
		var p: Vector3 = start_pos.lerp(end_pos, weight)
		var q: Quaternion = start_quat.slerp(end_quat, weight)
		rev.global_transform = Transform3D(Basis(q).scaled(Vector3.ONE * rev.heroic_scale), p)
	, 0.0, 1.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _drop_revolver_to_table() -> void:
	# Snappy gravity drop onto the table center when a character is eliminated (never floats!)
	if not bar_scene or not bar_scene.revolver:
		return
	_attached_bot = null
	if _gun_tween and _gun_tween.is_valid():
		_gun_tween.kill()
	var rev: Revolver3D = bar_scene.revolver
	var target_xform: Transform3D = bar_scene.get_table_gun_transform()
	var start_pos: Vector3 = rev.global_position
	var start_quat: Quaternion = rev.global_transform.basis.get_rotation_quaternion()
	var end_pos: Vector3 = target_xform.origin
	var end_quat: Quaternion = target_xform.basis.get_rotation_quaternion()

	_gun_tween = create_tween()
	_gun_tween.tween_method(func(weight: float) -> void:
		var p: Vector3 = start_pos.lerp(end_pos, weight)
		var q: Quaternion = start_quat.slerp(end_quat, weight)
		rev.global_transform = Transform3D(Basis(q).scaled(Vector3.ONE * rev.heroic_scale), p)
	, 0.0, 1.0, 0.30).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _begin_turn(gen: int) -> void:
	if gen != _match_gen or not is_match_running:
		return
	if _alive_count() <= 1:
		_finish_match()
		return

	if not players[current_turn_index]["alive"]:
		current_turn_index = _get_next_alive_index(current_turn_index)
		if current_turn_index == -1:
			_finish_match()
			return

	turn_number += 1
	_set_active_bot_flag(current_turn_index)
	_emit_snapshot()

	var actor: Dictionary = players[current_turn_index]
	if actor["is_bot"]:
		_run_bot_turn(actor, gen)
	else:
		_run_player_turn(gen)


func _run_player_turn(gen: int) -> void:
	_player_can_use_cards = false
	_emit_player_cards()
	player_controls_changed.emit(false, false, rule_mode == RuleMode.SPIN_EVERY_TURN)

	if table_camera:
		table_camera.focus_player_turn()
	if bar_scene:
		_move_revolver_to(bar_scene.get_player_gun_hold_transform(), 0.48)

	toast_requested.emit("SIRA SENDE", "amber", 1.0)
	await get_tree().create_timer(0.50).timeout
	if gen != _match_gen:
		return

	_player_can_use_cards = bar_cards_enabled
	_emit_player_cards()

	if rule_mode == RuleMode.SPIN_EVERY_TURN:
		_waiting_for_player_spin = true
		_waiting_for_player_pull = false
		player_controls_changed.emit(true, false, true)
	else:
		_waiting_for_player_spin = false
		_waiting_for_player_pull = true
		player_controls_changed.emit(false, true, false)


func request_player_use_card(card_slot_index: int) -> void:
	if is_online_mode:
		_send_online_player_action("card", card_slot_index)
		return
	if not _player_can_use_cards or not is_match_running or current_turn_index != 0:
		return
	var cards: Array = players[0]["cards"]
	if card_slot_index < 0 or card_slot_index >= cards.size():
		return

	var gen: int = _match_gen
	var card_type: int = int(cards[card_slot_index])
	cards.remove_at(card_slot_index)
	if sound_manager:
		sound_manager.play_card_use()

	match card_type:
		CardType.WHISKEY:
			_waiting_for_player_spin = false
			_waiting_for_player_pull = false
			_player_can_use_cards = false
			player_controls_changed.emit(false, false, false)
			_emit_player_cards()
			toast_requested.emit("VİSKİ! SIRANI PAS GEÇTİN", "amber", 1.25)
			if bar_scene:
				_move_revolver_to(bar_scene.get_table_gun_transform(), 0.36)
			await get_tree().create_timer(0.75).timeout
			if gen != _match_gen:
				return
			current_turn_index = _get_next_alive_index(current_turn_index)
			_begin_turn(gen)

		CardType.REVERSE:
			turn_direction *= -1
			_emit_player_cards()
			_emit_snapshot()
			var dir_txt: String = "SAAT YÖNÜ (↻)" if turn_direction > 0 else "TERS YÖN (↺)"
			toast_requested.emit("TERS YÖN! YÖN: %s" % dir_txt, "amber", 1.25)

		CardType.MAGNIFIER:
			var is_loaded: bool = bar_scene.revolver.is_current_chamber_loaded() if (bar_scene and bar_scene.revolver) else false
			if is_loaded:
				toast_requested.emit("BÜYÜTEÇ: MEVCUT YUVA DOLU!", "red", 1.8)
			else:
				toast_requested.emit("BÜYÜTEÇ: MEVCUT YUVA BOŞ! (Çevirmeden sıkabilirsin)", "green", 2.0)
			# Allow immediate trigger pull OR spinning after peeking!
			_waiting_for_player_pull = true
			_emit_player_cards()
			player_controls_changed.emit(_waiting_for_player_spin, true, rule_mode == RuleMode.SPIN_EVERY_TURN)


func request_player_spin() -> void:
	if is_online_mode:
		_send_online_player_action("spin", -1)
		return
	if not _waiting_for_player_spin or not is_match_running:
		return
	var gen: int = _match_gen
	_waiting_for_player_spin = false
	_waiting_for_player_pull = false
	_player_can_use_cards = false
	_emit_player_cards()
	player_controls_changed.emit(false, false, true)

	if bar_scene and bar_scene.revolver:
		if sound_manager:
			sound_manager.play_cylinder_spin(1.15)
		bar_scene.revolver.spin_cylinder(3)
		await bar_scene.revolver.spin_finished
		if gen != _match_gen:
			return

	_waiting_for_player_pull = true
	_player_can_use_cards = bar_cards_enabled
	_emit_player_cards()
	player_controls_changed.emit(false, true, true)


func request_player_pull() -> void:
	if is_online_mode:
		_send_online_player_action("pull", -1)
		return
	if not _waiting_for_player_pull or not is_match_running:
		return
	var gen: int = _match_gen
	_waiting_for_player_pull = false
	_waiting_for_player_spin = false
	_player_can_use_cards = false
	_emit_player_cards()
	player_controls_changed.emit(false, false, rule_mode == RuleMode.SPIN_EVERY_TURN)

	if bar_scene and bar_scene.revolver:
		_move_revolver_to(bar_scene.get_player_gun_aim_transform(), 0.30)
		bar_scene.revolver.cock_hammer()
		bar_scene.set_tension_light(true)
	if sound_manager:
		sound_manager.play_hammer_cock()
		sound_manager.start_heartbeat()
	if table_camera:
		table_camera.set_tension_zoom(true)
	tension_vignette_changed.emit(true)

	await get_tree().create_timer(0.30).timeout
	if gen != _match_gen:
		return

	if bar_scene and bar_scene.revolver:
		_tremor_base_transform = bar_scene.revolver.global_transform
		_tremor_active = true

	await get_tree().create_timer(0.68).timeout
	_tremor_active = false
	if table_camera:
		table_camera.set_tension_zoom(false)
	if bar_scene:
		bar_scene.set_tension_light(false)
	if sound_manager:
		sound_manager.stop_heartbeat()
	tension_vignette_changed.emit(false)
	if gen != _match_gen:
		return

	await _resolve_trigger_pull(players[current_turn_index], gen)


func trigger_player_emote(text: String) -> void:
	if bar_scene:
		bar_scene.show_player_emote(text, 2.2)


func _run_bot_turn(bot_data: Dictionary, gen: int) -> void:
	_player_can_use_cards = false
	_emit_player_cards()
	player_controls_changed.emit(false, false, false)

	var ch: NoirCharacter = bot_data["character"]
	if table_camera and ch:
		table_camera.focus_bot(ch.get_head_focus_position())

	# Optional smart Bar Card usage by bot
	var skip_spin_after_peek: bool = false
	if bar_cards_enabled:
		var b_cards: Array = bot_data["cards"]
		if not b_cards.is_empty():
			if b_cards.has(CardType.WHISKEY) and randf() < 0.24:
				b_cards.erase(CardType.WHISKEY)
				if sound_manager:
					sound_manager.play_card_use()
				toast_requested.emit("%s VİSKİ ile pas geçti!" % str(bot_data["name"]), "amber", 1.3)
				if ch:
					ch.show_emote("Pas geçiyorum.", 1.6)
				await get_tree().create_timer(0.95).timeout
				if gen != _match_gen:
					return
				current_turn_index = _get_next_alive_index(current_turn_index)
				_begin_turn(gen)
				return
			elif b_cards.has(CardType.REVERSE) and randf() < 0.22:
				b_cards.erase(CardType.REVERSE)
				turn_direction *= -1
				if sound_manager:
					sound_manager.play_card_use()
				_emit_snapshot()
				toast_requested.emit("%s TERS YÖN oynadı!" % str(bot_data["name"]), "amber", 1.2)
				await get_tree().create_timer(0.65).timeout
				if gen != _match_gen:
					return
			elif b_cards.has(CardType.MAGNIFIER) and randf() < 0.38:
				b_cards.erase(CardType.MAGNIFIER)
				if sound_manager:
					sound_manager.play_card_use()
				toast_requested.emit("%s BÜYÜTEÇ ile yuvaya baktı..." % str(bot_data["name"]), "amber", 1.15)
				if bar_scene and bar_scene.revolver and not bar_scene.revolver.is_current_chamber_loaded():
					skip_spin_after_peek = true
					if ch:
						ch.show_emote("Sorun yok...", 1.5)
				await get_tree().create_timer(0.65).timeout
				if gen != _match_gen:
					return

	# Bot physically raises articulated right arm to grab revolver from table
	if ch:
		ch.set_arm_pose(NoirCharacter.ArmPose.HOLD_GUN, 0.42)
		_move_revolver_to(ch.get_gun_socket_transform(), 0.40)
	await get_tree().create_timer(0.44).timeout
	if gen != _match_gen:
		return

	# Lock revolver strictly to bot's gloved hand socket (ZERO floating!)
	_attached_bot = ch

	if rule_mode == RuleMode.SPIN_EVERY_TURN and not skip_spin_after_peek and bar_scene and bar_scene.revolver:
		if sound_manager:
			sound_manager.play_cylinder_spin(1.15)
		bar_scene.revolver.spin_cylinder(3)
		await bar_scene.revolver.spin_finished
		if gen != _match_gen:
			return
		await get_tree().create_timer(0.20).timeout
		if gen != _match_gen:
			return

	# Bot raises articulated arm to temple & cocks hammer
	if ch:
		ch.set_arm_pose(NoirCharacter.ArmPose.AIM_TEMPLE, 0.36)
	if bar_scene and bar_scene.revolver:
		bar_scene.revolver.cock_hammer()
		bar_scene.set_tension_light(true)
	if sound_manager:
		sound_manager.play_hammer_cock()
		sound_manager.start_heartbeat()

	await get_tree().create_timer(0.75).timeout
	if bar_scene:
		bar_scene.set_tension_light(false)
	if sound_manager:
		sound_manager.stop_heartbeat()
	if gen != _match_gen:
		return

	await _resolve_trigger_pull(bot_data, gen)


func _resolve_trigger_pull(actor: Dictionary, gen: int) -> void:
	if gen != _match_gen or not bar_scene or not bar_scene.revolver:
		return

	var rev: Revolver3D = bar_scene.revolver
	var is_live: bool = rev.is_current_chamber_loaded()

	if not is_live:
		rev.play_dry_fire()
		if sound_manager:
			sound_manager.play_dry_fire()
		actor["dry_fires"] = int(actor["dry_fires"]) + 1
		dry_fires_since_escalation += 1

		if rule_mode == RuleMode.NO_RESPIN_ESCALATING:
			remaining_chambers_in_round = maxi(1, remaining_chambers_in_round - 1)
			rev.advance_one_chamber()

		_emit_snapshot()

		if not actor["is_bot"]:
			toast_requested.emit("BOŞ! KURTULDUN", "green", 0.90)
		else:
			toast_requested.emit("BOŞ! %s KURTULDU" % str(actor["name"]).to_upper(), "green", 0.85)
			if int(actor["dry_fires"]) >= 2 and randf() < 0.45 and actor["character"]:
				(actor["character"] as NoirCharacter).show_emote(BOT_SURVIVE_REACTIONS.pick_random(), 1.9)

		await get_tree().create_timer(0.68).timeout
		if gen != _match_gen:
			return

		# Return bot arm cleanly to table rest & place revolver on table
		if actor["character"]:
			(actor["character"] as NoirCharacter).set_arm_pose(NoirCharacter.ArmPose.REST, 0.34)
		_move_revolver_to(bar_scene.get_table_gun_transform(), 0.34)

		await get_tree().create_timer(0.38).timeout
		if gen != _match_gen:
			return

		# Clear previous turn's dry-fire toast cleanly BEFORE next player's turn starts!
		clear_toast_requested.emit()

		# Escalating Table rule: every 6 dry fires, add +1 live bullet!
		if escalating_table and dry_fires_since_escalation >= 6:
			dry_fires_since_escalation = 0
			if rev.add_extra_bullet():
				if sound_manager:
					sound_manager.play_reload()
				toast_requested.emit("MASA KIZIŞTI! +1 MERMİ EKLENDİ", "red", 1.45)
				_emit_snapshot()
				await get_tree().create_timer(0.95).timeout
				if gen != _match_gen:
					return

		current_turn_index = _get_next_alive_index(current_turn_index)
		_begin_turn(gen)
	else:
		# LIVE BULLET FIRED!
		rev.play_live_shot()
		if sound_manager:
			sound_manager.play_gunshot()
		if table_camera:
			table_camera.trigger_shake(0.46, 0.085 if not actor["is_bot"] else 0.055)

		actor["alive"] = false
		if actor["character"]:
			# Drop revolver immediately onto table so it NEVER floats above the eliminated bot!
			_drop_revolver_to_table()
			(actor["character"] as NoirCharacter).play_eliminate_animation()
			toast_requested.emit("%s ELENDİ!" % str(actor["name"]).to_upper(), "red", 1.6)
			_trigger_random_bot_reaction(BOT_ELIM_REACTIONS)
		else:
			# Local player eliminated: crimson screen flash + hide unused cards + single clean Spectator strip!
			player_hit_flash_requested.emit()
			player_cards_updated.emit([], false)
			spectator_mode_changed.emit(true)
			_drop_revolver_to_table()

		_emit_snapshot()

		await get_tree().create_timer(1.30).timeout
		if gen != _match_gen:
			return

		if table_camera:
			table_camera.focus_table_overview()

		await get_tree().create_timer(0.65).timeout
		if gen != _match_gen:
			return

		if _alive_count() <= 1:
			_finish_match()
			return

		# Reload fresh bullets & deal 1 new Bar Card to survivors for next round
		round_number += 1
		dry_fires_since_escalation = 0
		remaining_chambers_in_round = Revolver3D.CHAMBER_COUNT
		rev.reload_bullets(initial_bullets)
		if sound_manager:
			sound_manager.play_reload()
		if bar_cards_enabled:
			_deal_round_cards()
			_emit_player_cards()

		toast_requested.emit("TUR %d • YENİ MERMİ DOLDURULDU" % round_number, "amber", 1.35)
		_emit_snapshot()

		await get_tree().create_timer(0.95).timeout
		if gen != _match_gen:
			return

		if rule_mode == RuleMode.NO_RESPIN_ESCALATING:
			if sound_manager:
				sound_manager.play_cylinder_spin(1.15)
			rev.spin_cylinder(2)
			await rev.spin_finished
			if gen != _match_gen:
				return

		current_turn_index = _get_next_alive_index(current_turn_index)
		_begin_turn(gen)


func _trigger_random_bot_reaction(lines: Array[String]) -> void:
	var alive_bots: Array[NoirCharacter] = []
	for p in players:
		if p["alive"] and p["character"]:
			alive_bots.append(p["character"] as NoirCharacter)
	if not alive_bots.is_empty():
		var chosen: NoirCharacter = alive_bots.pick_random()
		chosen.show_emote(lines.pick_random(), 2.2)


func _finish_match() -> void:
	is_match_running = false
	_attached_bot = null
	_player_can_use_cards = false
	_set_active_bot_flag(-1)
	_emit_player_cards()
	player_controls_changed.emit(false, false, false)
	if bar_scene:
		bar_scene.set_tension_light(false)
		_move_revolver_to(bar_scene.get_table_gun_transform(), 0.45)
	if table_camera:
		table_camera.focus_table_overview()
	if sound_manager:
		sound_manager.stop_heartbeat()
	tension_vignette_changed.emit(false)

	var winner_name: String = "Bilinmiyor"
	var player_won: bool = false
	for p in players:
		if p["alive"]:
			winner_name = p["name"]
			player_won = not p["is_bot"]
			break

	_emit_snapshot()
	match_ended.emit(winner_name, player_won, {
		"rounds": round_number,
		"turns": turn_number,
		"player_dry_fires": players[0]["dry_fires"] if not players.is_empty() else 0,
		"is_online": false,
		"is_host": false,
	})


# ==============================================================================
# ONLINE MULTIPLAYER MODE (HOST-AUTHORITATIVE REST SYNC)
# ==============================================================================

func enter_online_lobby(room_data: Dictionary) -> void:
	_match_gen += 1
	is_online_mode = true
	is_match_running = false
	_online_room_data = room_data.duplicate(true)
	_online_match_id = int(room_data.get("match_id", 0))
	_last_applied_action_id = 0
	_last_processed_input_key = ""
	_online_phase = "lobby"
	_online_anim_busy = false
	_online_game_queue.clear()
	_waiting_for_player_spin = false
	_waiting_for_player_pull = false
	_player_can_use_cards = false
	_tremor_active = false
	_attached_bot = null
	_afk_active = false
	_emotes_seeded = false
	_seen_emote_seq.clear()
	_host_bot_thinking = false

	if sound_manager:
		sound_manager.stop_heartbeat()
	if bar_scene:
		bar_scene.set_tension_light(false)
		if bar_scene.revolver:
			_move_revolver_to(bar_scene.get_table_gun_transform(), 0.35)
	if table_camera:
		table_camera.focus_table_overview()

	tension_vignette_changed.emit(false)
	clear_toast_requested.emit()
	afk_timer_updated.emit(false, 0, false)
	spectator_mode_changed.emit(false)
	player_controls_changed.emit(false, false, false)
	player_cards_updated.emit([], false)

	_sync_lobby_3d_seats(room_data)
	_process_online_emotes(room_data)


func _sync_lobby_3d_seats(room_data: Dictionary) -> void:
	if not bar_scene:
		return
	var active_list: Array[Dictionary] = OnlineManager.get_active_players_sorted(room_data)
	if active_list.is_empty():
		_online_char_map = bar_scene.sync_remote_characters([])
		return

	var my_idx: int = 0
	for i in range(active_list.size()):
		if str(active_list[i]["id"]) == OnlineManager.player_id:
			my_idx = i
			break

	var visual_seats: Array[int] = BarScene.get_visual_seats_for_count(active_list.size())
	var specs: Array[Dictionary] = []
	for k in range(1, active_list.size()):
		var p_idx: int = (my_idx + k) % active_list.size()
		var p: Dictionary = active_list[p_idx]
		var vs: int = visual_seats[k] if k < visual_seats.size() else k
		specs.append({
			"player_id": str(p["id"]),
			"visual_seat": vs,
			"name": str(p["name"]),
			"appearance": int(p["appearance"]),
		})

	_online_char_map = bar_scene.sync_remote_characters(specs)
	for pid_key in _online_char_map.keys():
		var ch: Variant = _online_char_map[pid_key]
		if ch != null and is_instance_valid(ch) and (ch as NoirCharacter).is_eliminated:
			(ch as NoirCharacter).reset_pose()


func _process_online_emotes(room_data: Dictionary) -> void:
	var emotes_raw: Variant = room_data.get("emotes", {})
	if not (emotes_raw is Dictionary):
		_emotes_seeded = true
		return
	var em_dict: Dictionary = emotes_raw as Dictionary

	if not _emotes_seeded:
		for pid_key in em_dict.keys():
			var ev: Variant = em_dict[pid_key]
			if ev is Dictionary:
				_seen_emote_seq[str(pid_key)] = int((ev as Dictionary).get("seq", 0))
		_emotes_seeded = true
		return

	for pid_key in em_dict.keys():
		var pid: String = str(pid_key)
		if pid == OnlineManager.player_id:
			continue
		var ev: Variant = em_dict[pid_key]
		if not (ev is Dictionary):
			continue
		var ed: Dictionary = ev as Dictionary
		var seq: int = int(ed.get("seq", 0))
		if seq > int(_seen_emote_seq.get(pid, 0)):
			_seen_emote_seq[pid] = seq
			var txt: String = str(ed.get("text", "")).strip_edges()
			var speaker: String = str(ed.get("name", "Oyuncu"))
			if txt.is_empty():
				continue
			var ch: Variant = _online_char_map.get(pid, null)
			if ch != null and is_instance_valid(ch) and not (ch as NoirCharacter).is_eliminated:
				(ch as NoirCharacter).show_emote(txt, 2.2)
			else:
				remote_spectator_emote.emit(speaker, txt)


func sync_online_room(room_data: Dictionary) -> void:
	if not is_online_mode:
		return
	_online_room_data = room_data.duplicate(true)
	var status: String = str(room_data.get("status", "lobby"))

	if status == "lobby":
		if is_match_running or _online_phase != "lobby":
			enter_online_lobby(room_data)
		else:
			_sync_lobby_3d_seats(room_data)
			_process_online_emotes(room_data)
		return

	_process_online_emotes(room_data)

	var incoming_match_id: int = int(room_data.get("match_id", 0))
	var game_raw: Variant = room_data.get("game", {})
	if not (game_raw is Dictionary):
		return
	var game_dict: Dictionary = game_raw as Dictionary
	if game_dict.is_empty():
		return

	if incoming_match_id > _online_match_id:
		_begin_new_online_match_local(incoming_match_id, status == "playing")

	# Host listens to guest input commands (composite key avoids multi-guest seq collisions)
	if OnlineManager.is_host and status == "playing" and is_match_running:
		var inp_raw: Variant = room_data.get("input", null)
		if inp_raw is Dictionary:
			var inp: Dictionary = inp_raw as Dictionary
			var inp_match_id: int = int(inp.get("match_id", -1))
			var inp_token: int = int(inp.get("turn_token", -1))
			var inp_pid: String = str(inp.get("player_id", ""))
			var inp_seq: int = int(inp.get("seq", -1))
			var inp_key: String = "%d:%d:%s:%d" % [inp_match_id, inp_token, inp_pid, inp_seq]
			if inp_match_id == _online_match_id \
					and inp_token == int(_host_game_state.get("turn_token", -2)) \
					and inp_key != _last_processed_input_key:
				_last_processed_input_key = inp_key
				_host_handle_action(
					inp_pid,
					str(inp.get("type", "")),
					int(inp.get("card_slot", -1)),
					false
				)

	var action_id: int = int(game_dict.get("action_id", 0))
	if action_id > _last_applied_action_id:
		_enqueue_online_game_state(game_dict)


func _begin_new_online_match_local(new_match_id: int, running: bool) -> void:
	_match_gen += 1
	is_online_mode = true
	_online_match_id = new_match_id
	_last_applied_action_id = 0
	_last_processed_input_key = ""
	_online_anim_busy = false
	_online_game_queue.clear()
	_waiting_for_player_spin = false
	_waiting_for_player_pull = false
	_player_can_use_cards = false
	_tremor_active = false
	_attached_bot = null
	_afk_active = false
	_afk_remaining = AFK_TIMEOUT_SEC
	_afk_last_int_sec = -1
	_afk_triggered = false
	_host_bot_thinking = false
	is_match_running = running

	if sound_manager:
		sound_manager.stop_heartbeat()
	if bar_scene:
		bar_scene.set_tension_light(false)
	tension_vignette_changed.emit(false)
	clear_toast_requested.emit()
	afk_timer_updated.emit(false, 0, false)
	spectator_mode_changed.emit(false)
	player_controls_changed.emit(false, false, false)
	player_cards_updated.emit([], false)


func _enqueue_online_game_state(game_dict: Dictionary) -> void:
	var incoming_aid: int = int(game_dict.get("action_id", 0))
	if incoming_aid <= _last_applied_action_id:
		return
	for queued in _online_game_queue:
		if int(queued.get("action_id", 0)) == incoming_aid:
			return
	_online_game_queue.append(game_dict.duplicate(true))
	_online_game_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("action_id", 0)) < int(b.get("action_id", 0))
	)
	if not _online_anim_busy:
		_drain_online_game_queue()


func _drain_online_game_queue() -> void:
	if _online_anim_busy or _online_game_queue.is_empty():
		return
	var next_state: Dictionary = _online_game_queue.pop_front()
	var aid: int = int(next_state.get("action_id", 0))
	if aid <= _last_applied_action_id:
		_drain_online_game_queue()
		return
	_apply_online_game_state(next_state, _match_gen)


func host_return_to_lobby() -> void:
	if not OnlineManager.is_in_room or not OnlineManager.is_host:
		return
	_match_gen += 1
	is_match_running = false
	_host_bot_thinking = false
	_afk_active = false
	_online_phase = "lobby"
	_host_game_state = {}
	OnlineManager.push_room_patch({
		"status": "lobby",
		"game": null,
		"input": null,
	})
	var lobby_copy: Dictionary = _online_room_data.duplicate(true)
	lobby_copy["status"] = "lobby"
	lobby_copy.erase("game")
	lobby_copy.erase("input")
	enter_online_lobby(lobby_copy)


func _pick_random_loaded_chambers(count: int) -> Array[int]:
	var clamped: int = clampi(count, 1, Revolver3D.CHAMBER_COUNT - 1)
	var pool: Array[int] = [0, 1, 2, 3, 4, 5]
	pool.shuffle()
	var out: Array[int] = []
	for i in range(clamped):
		out.append(pool[i])
	return out


func _array_to_int_array(raw: Variant) -> Array[int]:
	var out: Array[int] = []
	if raw is Array:
		for item in (raw as Array):
			out.append(int(item))
	return out


func host_start_online_match(room_data: Dictionary) -> bool:
	if not OnlineManager.is_in_room or not OnlineManager.is_host:
		return false

	var settings_raw: Variant = room_data.get("settings", {})
	var settings: Dictionary = settings_raw if settings_raw is Dictionary else {}
	var r_mode: int = int(settings.get("rule_mode", RuleMode.SPIN_EVERY_TURN))
	var init_bullets: int = clampi(int(settings.get("initial_bullets", 1)), 1, 3)
	var esc_table: bool = bool(settings.get("escalating_table", true))
	var cards_on: bool = bool(settings.get("bar_cards_enabled", true))
	var fill_bots: bool = bool(settings.get("fill_bots", true))
	var max_seats: int = clampi(int(settings.get("max_seats", 4)), 2, 6)

	var active_humans: Array[Dictionary] = OnlineManager.get_active_players_sorted(room_data)
	var roster: Array[Dictionary] = []
	var used_appearances: Array[int] = []

	for p in active_humans:
		if roster.size() >= max_seats:
			break
		var app: int = clampi(int(p.get("appearance", 0)), 0, 5)
		used_appearances.append(app)
		roster.append({
			"id": str(p["id"]),
			"name": str(p["name"]),
			"appearance": app,
			"is_bot": false,
			"alive": true,
			"dry_fires": 0,
			"cards": [randi() % 3] if cards_on else [],
		})

	if fill_bots:
		var bot_idx: int = 0
		while roster.size() < max_seats:
			var b_name: String = ONLINE_BOT_NAMES[bot_idx % ONLINE_BOT_NAMES.size()]
			var b_app: int = bot_idx % NoirCharacter.APPEARANCE_PRESETS.size()
			for try_a in range(NoirCharacter.APPEARANCE_PRESETS.size()):
				var cand_a: int = (bot_idx + try_a) % NoirCharacter.APPEARANCE_PRESETS.size()
				if not used_appearances.has(cand_a):
					b_app = cand_a
					break
			used_appearances.append(b_app)
			roster.append({
				"id": "bot_%d" % bot_idx,
				"name": b_name,
				"appearance": b_app,
				"is_bot": true,
				"alive": true,
				"dry_fires": 0,
				"cards": [randi() % 3] if cards_on else [],
			})
			bot_idx += 1

	if roster.size() < 2:
		toast_requested.emit("Başlamak için en az 2 oyuncu gerekli (veya Botla Doldur'u aç).", "amber", 2.0)
		return false

	var loaded: Array[int] = _pick_random_loaded_chambers(init_bullets)
	var init_chamber: int = (randi() % Revolver3D.CHAMBER_COUNT) if r_mode == RuleMode.NO_RESPIN_ESCALATING else 0
	var new_match_id: int = maxi(_online_match_id, int(room_data.get("match_id", 0))) + 1
	_last_processed_input_key = ""

	_host_game_state = {
		"action_id": 1,
		"turn_token": 1,
		"phase": "match_start",
		"rule_mode": r_mode,
		"initial_bullets": init_bullets,
		"escalating_table": esc_table,
		"bar_cards_enabled": cards_on,
		"round_number": 1,
		"turn_number": 0,
		"current_turn_index": 0,
		"turn_direction": 1,
		"dry_fires_since_escalation": 0,
		"remaining_chambers": Revolver3D.CHAMBER_COUNT,
		"loaded_chambers": loaded,
		"current_chamber": init_chamber,
		"has_spun_this_turn": false,
		"peeked_this_turn": false,
		"winner_id": "",
		"winner_name": "",
		"roster": roster,
		"last_event": {
			"action_id": 1,
			"type": "match_start",
			"initial_chamber": init_chamber,
		},
	}

	_online_room_data["status"] = "playing"
	_online_room_data["match_id"] = new_match_id
	_online_room_data["game"] = _host_game_state.duplicate(true)
	_begin_new_online_match_local(new_match_id, true)

	OnlineManager.push_room_patch({
		"status": "playing",
		"match_id": new_match_id,
		"game": _host_game_state.duplicate(true),
		"input": null,
	})
	_enqueue_online_game_state(_host_game_state.duplicate(true))
	return true


func _host_push_state(status_override: String = "playing") -> void:
	var patch: Dictionary = {
		"status": status_override,
		"game": _host_game_state.duplicate(true),
	}
	OnlineManager.push_room_patch(patch)
	_enqueue_online_game_state(_host_game_state.duplicate(true))


func _host_emit_turn_start(next_idx: int) -> void:
	if not OnlineManager.is_host or not is_online_mode or not is_match_running:
		return
	var roster: Array = _host_game_state.get("roster", [])
	if next_idx < 0 or next_idx >= roster.size():
		return
	if not bool((roster[next_idx] as Dictionary).get("alive", false)):
		next_idx = _get_next_alive_in_roster(roster, next_idx, int(_host_game_state.get("turn_direction", 1)))
		if next_idx < 0:
			return

	var aid: int = int(_host_game_state.get("action_id", 0)) + 1
	var tok: int = int(_host_game_state.get("turn_token", 0)) + 1
	_host_game_state["action_id"] = aid
	_host_game_state["turn_token"] = tok
	_host_game_state["phase"] = "waiting_input"
	_host_game_state["current_turn_index"] = next_idx
	_host_game_state["turn_number"] = int(_host_game_state.get("turn_number", 0)) + 1
	_host_game_state["has_spun_this_turn"] = false
	_host_game_state["peeked_this_turn"] = false

	var actor: Dictionary = roster[next_idx] as Dictionary
	_host_game_state["last_event"] = {
		"action_id": aid,
		"type": "turn_start",
		"actor_index": next_idx,
		"actor_id": str(actor.get("id", "")),
		"actor_name": str(actor.get("name", "Oyuncu")),
	}
	_host_push_state("playing")


func _host_emit_match_end(winner_id: String, winner_name: String) -> void:
	if not OnlineManager.is_host or not is_online_mode:
		return
	var aid: int = int(_host_game_state.get("action_id", 0)) + 1
	_host_game_state["action_id"] = aid
	_host_game_state["phase"] = "ended"
	_host_game_state["winner_id"] = winner_id
	_host_game_state["winner_name"] = winner_name
	_host_game_state["last_event"] = {
		"action_id": aid,
		"type": "match_end",
		"winner_id": winner_id,
		"winner_name": winner_name,
	}
	_host_push_state("ended")


func _send_online_player_action(action_type: String, card_slot: int) -> void:
	if not is_online_mode or not is_match_running:
		return
	if _online_phase != "waiting_input" or current_turn_index != local_player_index:
		return
	if action_type == "spin" and not _waiting_for_player_spin:
		return
	if action_type == "pull" and not _waiting_for_player_pull:
		return
	if action_type == "card" and not _player_can_use_cards:
		return

	var prev_spin: bool = _waiting_for_player_spin
	var prev_pull: bool = _waiting_for_player_pull
	var prev_cards: bool = _player_can_use_cards
	var sent_token: int = _online_turn_token

	_waiting_for_player_spin = false
	_waiting_for_player_pull = false
	_player_can_use_cards = false
	_emit_player_cards()
	player_controls_changed.emit(false, false, rule_mode == RuleMode.SPIN_EVERY_TURN)

	if OnlineManager.is_host:
		_host_handle_action(OnlineManager.player_id, action_type, card_slot, false)
	else:
		OnlineManager.send_player_input(
			_online_match_id,
			sent_token,
			action_type,
			card_slot,
			func(ok: bool) -> void:
				if not ok and is_online_mode and is_match_running and _online_phase == "waiting_input" and _online_turn_token == sent_token:
					_waiting_for_player_spin = prev_spin
					_waiting_for_player_pull = prev_pull
					_player_can_use_cards = prev_cards
					_emit_player_cards()
					player_controls_changed.emit(prev_spin, prev_pull, rule_mode == RuleMode.SPIN_EVERY_TURN)
					toast_requested.emit("Hamle gönderilemedi, tekrar dene.", "red", 1.3)
		)


func _host_handle_action(actor_id: String, action_type: String, card_slot: int, auto_afk: bool = false) -> void:
	if not OnlineManager.is_host or not is_online_mode or not is_match_running:
		return
	if str(_host_game_state.get("phase", "")) != "waiting_input":
		return

	var roster: Array = _host_game_state.get("roster", [])
	var active_idx: int = int(_host_game_state.get("current_turn_index", -1))
	if active_idx < 0 or active_idx >= roster.size():
		return
	var actor: Dictionary = roster[active_idx] as Dictionary
	if str(actor.get("id", "")) != actor_id or not bool(actor.get("alive", false)):
		return

	var r_mode: int = int(_host_game_state.get("rule_mode", RuleMode.SPIN_EVERY_TURN))
	var cards_on: bool = bool(_host_game_state.get("bar_cards_enabled", true))
	var esc_table: bool = bool(_host_game_state.get("escalating_table", true))
	var init_bullets: int = int(_host_game_state.get("initial_bullets", 1))
	var loaded: Array[int] = _array_to_int_array(_host_game_state.get("loaded_chambers", []))
	var cur_chamber: int = int(_host_game_state.get("current_chamber", 0))
	var actor_name: String = str(actor.get("name", "Oyuncu"))

	if action_type == "card":
		if not cards_on:
			return
		var raw_cards: Variant = actor.get("cards", [])
		var c_arr: Array = raw_cards if raw_cards is Array else []
		if card_slot < 0 or card_slot >= c_arr.size():
			return
		var ctype: int = int(c_arr[card_slot])
		c_arr.remove_at(card_slot)
		actor["cards"] = c_arr
		roster[active_idx] = actor
		_host_game_state["roster"] = roster

		var aid: int = int(_host_game_state.get("action_id", 0)) + 1
		var tok: int = int(_host_game_state.get("turn_token", 0)) + 1
		_host_game_state["action_id"] = aid
		_host_game_state["turn_token"] = tok

		if ctype == CardType.WHISKEY:
			_host_game_state["phase"] = "animating"
			_host_game_state["last_event"] = {
				"action_id": aid,
				"type": "card_whiskey",
				"actor_index": active_idx,
				"actor_id": actor_id,
				"actor_name": actor_name,
			}
		elif ctype == CardType.REVERSE:
			_host_game_state["turn_direction"] = int(_host_game_state.get("turn_direction", 1)) * -1
			_host_game_state["phase"] = "waiting_input"
			_host_game_state["last_event"] = {
				"action_id": aid,
				"type": "card_reverse",
				"actor_index": active_idx,
				"actor_id": actor_id,
				"actor_name": actor_name,
			}
		elif ctype == CardType.MAGNIFIER:
			var peek_loaded: bool = loaded.has(cur_chamber)
			_host_game_state["peeked_this_turn"] = true
			_host_game_state["phase"] = "waiting_input"
			_host_game_state["last_event"] = {
				"action_id": aid,
				"type": "card_magnifier",
				"actor_index": active_idx,
				"actor_id": actor_id,
				"actor_name": actor_name,
				"peek_loaded": peek_loaded,
			}
		_host_push_state("playing")
		return

	if action_type == "spin":
		if r_mode != RuleMode.SPIN_EVERY_TURN or bool(_host_game_state.get("has_spun_this_turn", false)):
			return
		var target_ch: int = randi() % Revolver3D.CHAMBER_COUNT
		_host_game_state["current_chamber"] = target_ch
		_host_game_state["has_spun_this_turn"] = true
		var aid_s: int = int(_host_game_state.get("action_id", 0)) + 1
		var tok_s: int = int(_host_game_state.get("turn_token", 0)) + 1
		_host_game_state["action_id"] = aid_s
		_host_game_state["turn_token"] = tok_s
		_host_game_state["phase"] = "waiting_input"
		_host_game_state["last_event"] = {
			"action_id": aid_s,
			"type": "spin",
			"actor_index": active_idx,
			"actor_id": actor_id,
			"actor_name": actor_name,
			"target_chamber": target_ch,
		}
		_host_push_state("playing")
		return

	if action_type == "pull":
		var has_spun: bool = bool(_host_game_state.get("has_spun_this_turn", false))
		var peeked: bool = bool(_host_game_state.get("peeked_this_turn", false))
		var auto_spun: bool = false
		var spin_ch: int = cur_chamber

		if r_mode == RuleMode.SPIN_EVERY_TURN and not has_spun and not peeked:
			if auto_afk:
				cur_chamber = randi() % Revolver3D.CHAMBER_COUNT
				spin_ch = cur_chamber
				auto_spun = true
				_host_game_state["current_chamber"] = cur_chamber
				_host_game_state["has_spun_this_turn"] = true
			else:
				return

		var loaded_before: Array[int] = loaded.duplicate()
		var fired_chamber: int = cur_chamber
		var is_live: bool = loaded.has(fired_chamber)
		var aid_p: int = int(_host_game_state.get("action_id", 0)) + 1
		_host_game_state["action_id"] = aid_p
		_host_game_state["phase"] = "animating"
		_afk_active = false

		if not is_live:
			actor["dry_fires"] = int(actor.get("dry_fires", 0)) + 1
			roster[active_idx] = actor
			_host_game_state["roster"] = roster

			var dry_since_esc: int = int(_host_game_state.get("dry_fires_since_escalation", 0)) + 1
			if r_mode == RuleMode.NO_RESPIN_ESCALATING:
				_host_game_state["remaining_chambers"] = maxi(1, int(_host_game_state.get("remaining_chambers", 6)) - 1)
				_host_game_state["current_chamber"] = (fired_chamber + 1) % Revolver3D.CHAMBER_COUNT

			var escalated: bool = false
			if esc_table and dry_since_esc >= 6:
				dry_since_esc = 0
				var empty_slots: Array[int] = []
				for s in range(Revolver3D.CHAMBER_COUNT):
					if not loaded.has(s):
						empty_slots.append(s)
				if empty_slots.size() > 1:
					empty_slots.shuffle()
					loaded.append(empty_slots[0])
					_host_game_state["loaded_chambers"] = loaded
					escalated = true
			_host_game_state["dry_fires_since_escalation"] = dry_since_esc

			var survive_react: String = ""
			if bool(actor.get("is_bot", false)) and int(actor["dry_fires"]) >= 2 and randf() < 0.45:
				survive_react = BOT_SURVIVE_REACTIONS.pick_random()

			_host_game_state["last_event"] = {
				"action_id": aid_p,
				"type": "pull_dry",
				"actor_index": active_idx,
				"actor_id": actor_id,
				"actor_name": actor_name,
				"auto_afk": auto_afk,
				"auto_spun": auto_spun,
				"spin_chamber": spin_ch,
				"loaded_before": loaded_before,
				"fired_chamber": fired_chamber,
				"escalated_bullet": escalated,
				"survive_reaction": survive_react,
			}
		else:
			actor["alive"] = false
			actor["cards"] = []
			roster[active_idx] = actor

			var alive_bot_ids: Array[String] = []
			var alive_indices: Array[int] = []
			for i in range(roster.size()):
				var rd: Dictionary = roster[i] as Dictionary
				if bool(rd.get("alive", false)):
					alive_indices.append(i)
					if bool(rd.get("is_bot", false)):
						alive_bot_ids.append(str(rd.get("id", "")))

			var react_id: String = ""
			var react_text: String = ""
			if not alive_bot_ids.is_empty():
				react_id = alive_bot_ids.pick_random()
				react_text = BOT_ELIM_REACTIONS.pick_random()

			var match_over: bool = (alive_indices.size() <= 1)
			var win_id: String = ""
			var win_name: String = ""
			var reloaded: bool = false
			var next_round_chamber: int = 0

			if match_over:
				if alive_indices.size() == 1:
					var wd: Dictionary = roster[alive_indices[0]] as Dictionary
					win_id = str(wd.get("id", ""))
					win_name = str(wd.get("name", "Bilinmiyor"))
				_host_game_state["winner_id"] = win_id
				_host_game_state["winner_name"] = win_name
			else:
				_host_game_state["round_number"] = int(_host_game_state.get("round_number", 1)) + 1
				_host_game_state["dry_fires_since_escalation"] = 0
				_host_game_state["remaining_chambers"] = Revolver3D.CHAMBER_COUNT
				var fresh_loaded: Array[int] = _pick_random_loaded_chambers(init_bullets)
				_host_game_state["loaded_chambers"] = fresh_loaded
				next_round_chamber = (randi() % Revolver3D.CHAMBER_COUNT) if r_mode == RuleMode.NO_RESPIN_ESCALATING else 0
				_host_game_state["current_chamber"] = next_round_chamber
				if cards_on:
					for i in range(roster.size()):
						var rd2: Dictionary = roster[i] as Dictionary
						if bool(rd2.get("alive", false)):
							var rc_raw: Variant = rd2.get("cards", [])
							var rc: Array = rc_raw if rc_raw is Array else []
							if rc.size() < 2:
								rc.append(randi() % 3)
								rd2["cards"] = rc
								roster[i] = rd2
				reloaded = true

			_host_game_state["roster"] = roster
			_host_game_state["last_event"] = {
				"action_id": aid_p,
				"type": "pull_live",
				"actor_index": active_idx,
				"actor_id": actor_id,
				"actor_name": actor_name,
				"auto_afk": auto_afk,
				"auto_spun": auto_spun,
				"spin_chamber": spin_ch,
				"loaded_before": loaded_before,
				"fired_chamber": fired_chamber,
				"bot_reaction_id": react_id,
				"bot_reaction_text": react_text,
				"match_over": match_over,
				"winner_id": win_id,
				"winner_name": win_name,
				"reloaded_for_next_round": reloaded,
				"next_round_initial_chamber": next_round_chamber,
			}

		_host_push_state("playing")


func handle_guest_disconnected(pid: String, pname: String) -> void:
	if not is_online_mode or not OnlineManager.is_host:
		return
	if _online_phase == "lobby":
		OnlineManager.remove_player_from_lobby(pid)
		toast_requested.emit("%s lobiden ayrıldı." % pname, "amber", 1.8)
		return
	# Mark disconnected guest as left even if match already ended (prevents ghost players in rematch)
	OnlineManager.mark_player_left_by_host(pid)
	if not is_match_running:
		return

	var roster: Array = _host_game_state.get("roster", [])
	var target_idx: int = -1
	for i in range(roster.size()):
		var p: Dictionary = roster[i] as Dictionary
		if str(p.get("id", "")) == pid:
			if bool(p.get("is_bot", false)):
				return
			p["is_bot"] = true
			p["name"] = "%s (Bot)" % pname
			roster[i] = p
			target_idx = i
			break

	if target_idx == -1:
		return

	_host_game_state["roster"] = roster
	var aid: int = int(_host_game_state.get("action_id", 0)) + 1
	_host_game_state["action_id"] = aid
	_host_game_state["last_event"] = {
		"action_id": aid,
		"type": "player_bot_takeover",
		"actor_index": target_idx,
		"actor_id": pid,
		"actor_name": pname,
	}
	_host_push_state("playing")

	if target_idx == int(_host_game_state.get("current_turn_index", -1)) and str(_host_game_state.get("phase", "")) == "waiting_input":
		var taken: Dictionary = roster[target_idx] as Dictionary
		if bool(taken.get("alive", false)):
			_afk_active = false
			_host_run_online_bot_turn(_match_gen)


func _host_run_online_bot_turn(gen: int) -> void:
	if _host_bot_thinking or not OnlineManager.is_host or not is_online_mode or not is_match_running:
		return
	_host_bot_thinking = true
	var my_token: int = int(_host_game_state.get("turn_token", 0))
	await get_tree().create_timer(0.65).timeout
	if gen != _match_gen or not is_match_running or str(_host_game_state.get("phase", "")) != "waiting_input":
		_host_bot_thinking = false
		return

	var roster: Array = _host_game_state.get("roster", [])
	var active_idx: int = int(_host_game_state.get("current_turn_index", -1))
	if active_idx < 0 or active_idx >= roster.size():
		_host_bot_thinking = false
		return
	var bot: Dictionary = roster[active_idx] as Dictionary
	if not bool(bot.get("is_bot", false)) or not bool(bot.get("alive", false)):
		_host_bot_thinking = false
		return

	var bot_id: String = str(bot.get("id", ""))
	var skip_spin: bool = false
	if bool(_host_game_state.get("bar_cards_enabled", true)):
		var bc_raw: Variant = bot.get("cards", [])
		var bc: Array = bc_raw if bc_raw is Array else []
		if not bc.is_empty():
			var w_idx: int = bc.find(CardType.WHISKEY)
			var r_idx: int = bc.find(CardType.REVERSE)
			var m_idx: int = bc.find(CardType.MAGNIFIER)
			if w_idx >= 0 and randf() < 0.24:
				_host_handle_action(bot_id, "card", w_idx, false)
				_host_bot_thinking = false
				return
			elif r_idx >= 0 and randf() < 0.22:
				_host_handle_action(bot_id, "card", r_idx, false)
				await _wait_until_online_idle(gen)
				await get_tree().create_timer(0.35).timeout
			elif m_idx >= 0 and randf() < 0.36:
				_host_handle_action(bot_id, "card", m_idx, false)
				await _wait_until_online_idle(gen)
				var loaded: Array[int] = _array_to_int_array(_host_game_state.get("loaded_chambers", []))
				if not loaded.has(int(_host_game_state.get("current_chamber", 0))):
					skip_spin = true
				await get_tree().create_timer(0.35).timeout

	if gen != _match_gen or not is_match_running or str(_host_game_state.get("phase", "")) != "waiting_input":
		_host_bot_thinking = false
		return
	var cur_idx_check: int = int(_host_game_state.get("current_turn_index", -1))
	if cur_idx_check != active_idx or my_token > int(_host_game_state.get("turn_token", 0)):
		_host_bot_thinking = false
		return

	if int(_host_game_state.get("rule_mode", 0)) == RuleMode.SPIN_EVERY_TURN and not skip_spin:
		_host_handle_action(bot_id, "spin", -1, false)
		await _wait_until_online_idle(gen)
		await get_tree().create_timer(0.28).timeout

	if gen != _match_gen or not is_match_running or str(_host_game_state.get("phase", "")) != "waiting_input":
		_host_bot_thinking = false
		return
	if int(_host_game_state.get("current_turn_index", -1)) != active_idx:
		_host_bot_thinking = false
		return

	_host_handle_action(bot_id, "pull", -1, false)
	_host_bot_thinking = false


func _wait_until_online_idle(gen: int) -> void:
	while (_online_anim_busy or not _online_game_queue.is_empty()) and gen == _match_gen:
		await get_tree().create_timer(0.08).timeout


func _sync_online_roster_and_chars(roster_arr: Array) -> void:
	var my_idx: int = 0
	for i in range(roster_arr.size()):
		var rd: Dictionary = roster_arr[i] as Dictionary
		if str(rd.get("id", "")) == OnlineManager.player_id:
			my_idx = i
			break
	local_player_index = my_idx

	var visual_seats: Array[int] = BarScene.get_visual_seats_for_count(roster_arr.size())
	var specs: Array[Dictionary] = []
	for k in range(1, roster_arr.size()):
		var p_idx: int = (my_idx + k) % roster_arr.size()
		var rd: Dictionary = roster_arr[p_idx] as Dictionary
		var vs: int = visual_seats[k] if k < visual_seats.size() else k
		specs.append({
			"player_id": str(rd.get("id", "")),
			"visual_seat": vs,
			"name": str(rd.get("name", "Oyuncu")),
			"appearance": int(rd.get("appearance", 0)),
		})

	if bar_scene:
		_online_char_map = bar_scene.sync_remote_characters(specs)

	players.clear()
	for i in range(roster_arr.size()):
		var rd: Dictionary = roster_arr[i] as Dictionary
		var pid: String = str(rd.get("id", ""))
		var raw_cards: Variant = rd.get("cards", [])
		var cards_copy: Array = (raw_cards as Array).duplicate() if raw_cards is Array else []
		var ch: Variant = _online_char_map.get(pid, null)
		players.append({
			"id": pid,
			"seat_index": i,
			"name": str(rd.get("name", "Oyuncu")),
			"is_bot": bool(rd.get("is_bot", false)),
			"alive": bool(rd.get("alive", true)),
			"dry_fires": int(rd.get("dry_fires", 0)),
			"cards": cards_copy,
			"appearance": int(rd.get("appearance", 0)),
			"character": ch,
		})


func _set_online_local_controls_for_phase() -> void:
	if _online_phase != "waiting_input" or current_turn_index != local_player_index:
		_waiting_for_player_spin = false
		_waiting_for_player_pull = false
		_player_can_use_cards = false
		_emit_player_cards()
		player_controls_changed.emit(false, false, false)
		return
	if local_player_index < 0 or local_player_index >= players.size() or not bool(players[local_player_index]["alive"]):
		_waiting_for_player_spin = false
		_waiting_for_player_pull = false
		_player_can_use_cards = false
		_emit_player_cards()
		player_controls_changed.emit(false, false, false)
		return

	_player_can_use_cards = bar_cards_enabled
	_emit_player_cards()
	if rule_mode == RuleMode.SPIN_EVERY_TURN:
		if _online_has_spun:
			_waiting_for_player_spin = false
			_waiting_for_player_pull = true
			player_controls_changed.emit(false, true, true)
		elif _online_peeked:
			_waiting_for_player_spin = true
			_waiting_for_player_pull = true
			player_controls_changed.emit(true, true, true)
		else:
			_waiting_for_player_spin = true
			_waiting_for_player_pull = false
			player_controls_changed.emit(true, false, true)
	else:
		_waiting_for_player_spin = false
		_waiting_for_player_pull = true
		player_controls_changed.emit(false, true, false)


func _apply_online_game_state(game_dict: Dictionary, gen: int) -> void:
	_online_anim_busy = true
	var aid: int = int(game_dict.get("action_id", 0))
	_last_applied_action_id = aid

	rule_mode = int(game_dict.get("rule_mode", RuleMode.SPIN_EVERY_TURN)) as RuleMode
	initial_bullets = clampi(int(game_dict.get("initial_bullets", 1)), 1, 3)
	escalating_table = bool(game_dict.get("escalating_table", true))
	bar_cards_enabled = bool(game_dict.get("bar_cards_enabled", true))
	round_number = int(game_dict.get("round_number", 1))
	turn_number = int(game_dict.get("turn_number", 0))
	current_turn_index = int(game_dict.get("current_turn_index", 0))
	turn_direction = int(game_dict.get("turn_direction", 1))
	dry_fires_since_escalation = int(game_dict.get("dry_fires_since_escalation", 0))
	remaining_chambers_in_round = int(game_dict.get("remaining_chambers", Revolver3D.CHAMBER_COUNT))
	_online_phase = str(game_dict.get("phase", ""))
	_online_turn_token = int(game_dict.get("turn_token", 0))
	_online_has_spun = bool(game_dict.get("has_spun_this_turn", false))
	_online_peeked = bool(game_dict.get("peeked_this_turn", false))

	var roster_raw: Variant = game_dict.get("roster", [])
	var roster_arr: Array = roster_raw if roster_raw is Array else []
	_sync_online_roster_and_chars(roster_arr)

	var ev_raw: Variant = game_dict.get("last_event", {})
	var ev: Dictionary = ev_raw if ev_raw is Dictionary else {}
	var ev_type: String = str(ev.get("type", ""))
	var actor_idx: int = int(ev.get("actor_index", current_turn_index))
	var actor_name: String = str(ev.get("actor_name", "Oyuncu"))
	var is_local_actor: bool = (actor_idx == local_player_index)
	var actor_ch: NoirCharacter = null
	if actor_idx >= 0 and actor_idx < players.size():
		actor_ch = players[actor_idx].get("character", null) as NoirCharacter

	match ev_type:
		"match_start":
			is_match_running = true
			for p in players:
				var ch_reset: NoirCharacter = p.get("character", null) as NoirCharacter
				if ch_reset and is_instance_valid(ch_reset):
					ch_reset.reset_pose()
			var loaded_init: Array[int] = _array_to_int_array(game_dict.get("loaded_chambers", []))
			var init_ch: int = int(ev.get("initial_chamber", 0))
			if bar_scene and bar_scene.revolver:
				bar_scene.revolver.sync_chamber_state(loaded_init, 0 if rule_mode == RuleMode.NO_RESPIN_ESCALATING else init_ch)
				if sound_manager:
					sound_manager.play_reload()
				_move_revolver_to(bar_scene.get_table_gun_transform(), 0.35)
			if table_camera:
				table_camera.focus_table_overview()
			spectator_mode_changed.emit(false)
			_emit_player_cards()
			_emit_snapshot()
			var m_label: String = "HER TURDA ÇEVİR • %d MERMİ" % initial_bullets if rule_mode == RuleMode.SPIN_EVERY_TURN else "ARTAN GERİLİM • %d MERMİ" % initial_bullets
			toast_requested.emit(m_label, "amber", 1.35)
			await get_tree().create_timer(0.95).timeout
			if gen != _match_gen:
				_online_anim_busy = false
				return
			if rule_mode == RuleMode.NO_RESPIN_ESCALATING and bar_scene and bar_scene.revolver:
				if sound_manager:
					sound_manager.play_cylinder_spin(1.15)
				bar_scene.revolver.spin_cylinder(2, init_ch)
				await bar_scene.revolver.spin_finished
				if gen != _match_gen:
					_online_anim_busy = false
					return
			if OnlineManager.is_host:
				await get_tree().create_timer(0.35).timeout
				if gen == _match_gen and is_match_running:
					_host_emit_turn_start(0)

		"turn_start":
			_attached_bot = null
			_set_active_bot_flag(current_turn_index)
			_emit_snapshot()
			clear_toast_requested.emit()
			if bar_scene:
				_move_revolver_to(bar_scene.get_table_gun_transform(), 0.30)

			var active_is_bot: bool = false
			if current_turn_index >= 0 and current_turn_index < players.size():
				active_is_bot = bool(players[current_turn_index]["is_bot"])

			if is_local_actor:
				_waiting_for_player_spin = false
				_waiting_for_player_pull = false
				_player_can_use_cards = false
				_emit_player_cards()
				player_controls_changed.emit(false, false, rule_mode == RuleMode.SPIN_EVERY_TURN)
				if table_camera:
					table_camera.focus_player_turn()
				if bar_scene:
					_move_revolver_to(bar_scene.get_player_gun_hold_transform(), 0.45)
				toast_requested.emit("SIRA SENDE", "amber", 1.0)
				await get_tree().create_timer(0.45).timeout
				if gen != _match_gen:
					_online_anim_busy = false
					return
				_set_online_local_controls_for_phase()
			else:
				_set_online_local_controls_for_phase()
				if table_camera and actor_ch and is_instance_valid(actor_ch):
					table_camera.focus_bot(actor_ch.get_head_focus_position())

			if not active_is_bot:
				_afk_active = true
				_afk_remaining = AFK_TIMEOUT_SEC + (0.5 if OnlineManager.is_host else 0.0)
				_afk_last_int_sec = -1
				_afk_triggered = false
			else:
				_afk_active = false
				afk_timer_updated.emit(false, 0, false)
				if OnlineManager.is_host:
					_host_run_online_bot_turn(gen)

		"card_whiskey":
			_afk_active = false
			afk_timer_updated.emit(false, 0, false)
			_waiting_for_player_spin = false
			_waiting_for_player_pull = false
			_player_can_use_cards = false
			player_controls_changed.emit(false, false, false)
			_emit_player_cards()
			if sound_manager:
				sound_manager.play_card_use()
			if is_local_actor:
				toast_requested.emit("VİSKİ! SIRANI PAS GEÇTİN", "amber", 1.25)
			else:
				toast_requested.emit("%s VİSKİ ile pas geçti!" % actor_name, "amber", 1.25)
				if actor_ch and is_instance_valid(actor_ch):
					actor_ch.show_emote("Pas geçiyorum.", 1.6)
			if bar_scene:
				_move_revolver_to(bar_scene.get_table_gun_transform(), 0.36)
			await get_tree().create_timer(0.82).timeout
			if gen != _match_gen:
				_online_anim_busy = false
				return
			if OnlineManager.is_host:
				await get_tree().create_timer(0.25).timeout
				if gen == _match_gen and is_match_running:
					var nxt_w: int = _get_next_alive_in_roster(_host_game_state.get("roster", []), current_turn_index, turn_direction)
					_host_emit_turn_start(nxt_w)

		"card_reverse":
			if sound_manager:
				sound_manager.play_card_use()
			_emit_snapshot()
			var dir_txt: String = "SAAT YÖNÜ (↻)" if turn_direction > 0 else "TERS YÖN (↺)"
			toast_requested.emit("%s TERS YÖN oynadı! (%s)" % [actor_name, dir_txt], "amber", 1.25)
			if is_local_actor:
				_set_online_local_controls_for_phase()
			_reset_afk_if_human()

		"card_magnifier":
			if sound_manager:
				sound_manager.play_card_use()
			if is_local_actor:
				var is_l: bool = bool(ev.get("peek_loaded", false))
				if is_l:
					toast_requested.emit("BÜYÜTEÇ: MEVCUT YUVA DOLU!", "red", 1.8)
				else:
					toast_requested.emit("BÜYÜTEÇ: MEVCUT YUVA BOŞ! (Çevirmeden sıkabilirsin)", "green", 2.0)
				_set_online_local_controls_for_phase()
			else:
				toast_requested.emit("%s BÜYÜTEÇ ile yuvaya baktı..." % actor_name, "amber", 1.15)
			_reset_afk_if_human()

		"spin":
			_waiting_for_player_spin = false
			_waiting_for_player_pull = false
			_player_can_use_cards = false
			_emit_player_cards()
			player_controls_changed.emit(false, false, true)
			var tgt_ch: int = int(ev.get("target_chamber", 0))
			if not is_local_actor and actor_ch and is_instance_valid(actor_ch):
				if table_camera:
					table_camera.focus_bot(actor_ch.get_head_focus_position())
				actor_ch.set_arm_pose(NoirCharacter.ArmPose.HOLD_GUN, 0.38)
				_move_revolver_to(actor_ch.get_gun_socket_transform(), 0.36)
				await get_tree().create_timer(0.40).timeout
				if gen != _match_gen:
					_online_anim_busy = false
					return
				_attached_bot = actor_ch
			if bar_scene and bar_scene.revolver:
				if sound_manager:
					sound_manager.play_cylinder_spin(1.15)
				bar_scene.revolver.spin_cylinder(3, tgt_ch)
				await bar_scene.revolver.spin_finished
				if gen != _match_gen:
					_online_anim_busy = false
					return
			if is_local_actor:
				_set_online_local_controls_for_phase()
			_reset_afk_if_human()

		"pull_dry", "pull_live":
			_afk_active = false
			afk_timer_updated.emit(false, 0, false)
			_waiting_for_player_spin = false
			_waiting_for_player_pull = false
			_player_can_use_cards = false
			_emit_player_cards()
			player_controls_changed.emit(false, false, rule_mode == RuleMode.SPIN_EVERY_TURN)

			if bool(ev.get("auto_afk", false)):
				toast_requested.emit("%s süresi doldu — otomatik tetik!" % actor_name, "amber", 1.1)

			if is_local_actor:
				if bool(ev.get("auto_spun", false)) and bar_scene and bar_scene.revolver:
					if sound_manager:
						sound_manager.play_cylinder_spin(0.95)
					bar_scene.revolver.spin_cylinder(2, int(ev.get("spin_chamber", 0)))
					await bar_scene.revolver.spin_finished
					if gen != _match_gen:
						_online_anim_busy = false
						return
				if bar_scene and bar_scene.revolver:
					_move_revolver_to(bar_scene.get_player_gun_aim_transform(), 0.30)
					bar_scene.revolver.cock_hammer()
					bar_scene.set_tension_light(true)
				if sound_manager:
					sound_manager.play_hammer_cock()
					sound_manager.start_heartbeat()
				if table_camera:
					table_camera.set_tension_zoom(true)
				tension_vignette_changed.emit(true)
				await get_tree().create_timer(0.30).timeout
				if gen != _match_gen:
					_online_anim_busy = false
					return
				if bar_scene and bar_scene.revolver:
					_tremor_base_transform = bar_scene.revolver.global_transform
					_tremor_active = true
				await get_tree().create_timer(0.65).timeout
				_tremor_active = false
				if table_camera:
					table_camera.set_tension_zoom(false)
				if bar_scene:
					bar_scene.set_tension_light(false)
				if sound_manager:
					sound_manager.stop_heartbeat()
				tension_vignette_changed.emit(false)
				if gen != _match_gen:
					_online_anim_busy = false
					return
			else:
				if actor_ch and is_instance_valid(actor_ch):
					if table_camera:
						table_camera.focus_bot(actor_ch.get_head_focus_position())
					if _attached_bot != actor_ch:
						actor_ch.set_arm_pose(NoirCharacter.ArmPose.HOLD_GUN, 0.36)
						_move_revolver_to(actor_ch.get_gun_socket_transform(), 0.34)
						await get_tree().create_timer(0.38).timeout
						if gen != _match_gen:
							_online_anim_busy = false
							return
						_attached_bot = actor_ch
					if bool(ev.get("auto_spun", false)) and bar_scene and bar_scene.revolver:
						if sound_manager:
							sound_manager.play_cylinder_spin(0.95)
						bar_scene.revolver.spin_cylinder(2, int(ev.get("spin_chamber", 0)))
						await bar_scene.revolver.spin_finished
						if gen != _match_gen:
							_online_anim_busy = false
							return
					actor_ch.set_arm_pose(NoirCharacter.ArmPose.AIM_TEMPLE, 0.36)
				if bar_scene and bar_scene.revolver:
					bar_scene.revolver.cock_hammer()
					bar_scene.set_tension_light(true)
				if sound_manager:
					sound_manager.play_hammer_cock()
					sound_manager.start_heartbeat()
				await get_tree().create_timer(0.72).timeout
				if bar_scene:
					bar_scene.set_tension_light(false)
				if sound_manager:
					sound_manager.stop_heartbeat()
				if gen != _match_gen:
					_online_anim_busy = false
					return

			var loaded_before: Array[int] = _array_to_int_array(ev.get("loaded_before", []))
			var fired_ch: int = int(ev.get("fired_chamber", 0))
			if bar_scene and bar_scene.revolver:
				bar_scene.revolver.sync_chamber_state(loaded_before, fired_ch)

			if ev_type == "pull_dry":
				if bar_scene and bar_scene.revolver:
					bar_scene.revolver.play_dry_fire()
					if rule_mode == RuleMode.NO_RESPIN_ESCALATING:
						bar_scene.revolver.advance_one_chamber()
				if sound_manager:
					sound_manager.play_dry_fire()
				_emit_snapshot()
				if is_local_actor:
					toast_requested.emit("BOŞ! KURTULDUN", "green", 0.90)
				else:
					toast_requested.emit("BOŞ! %s KURTULDU" % actor_name.to_upper(), "green", 0.85)
					var s_react: String = str(ev.get("survive_reaction", ""))
					if not s_react.is_empty() and actor_ch and is_instance_valid(actor_ch):
						actor_ch.show_emote(s_react, 1.9)

				await get_tree().create_timer(0.68).timeout
				if gen != _match_gen:
					_online_anim_busy = false
					return
				if actor_ch and is_instance_valid(actor_ch):
					actor_ch.set_arm_pose(NoirCharacter.ArmPose.REST, 0.34)
				if bar_scene:
					_move_revolver_to(bar_scene.get_table_gun_transform(), 0.34)
				await get_tree().create_timer(0.38).timeout
				if gen != _match_gen:
					_online_anim_busy = false
					return
				clear_toast_requested.emit()

				if bool(ev.get("escalated_bullet", false)) and bar_scene and bar_scene.revolver:
					bar_scene.revolver.sync_chamber_state(_array_to_int_array(game_dict.get("loaded_chambers", [])), int(game_dict.get("current_chamber", 0)))
					if sound_manager:
						sound_manager.play_reload()
					toast_requested.emit("MASA KIZIŞTI! +1 MERMİ EKLENDİ", "red", 1.45)
					_emit_snapshot()
					await get_tree().create_timer(0.95).timeout
					if gen != _match_gen:
						_online_anim_busy = false
						return

				if OnlineManager.is_host:
					await get_tree().create_timer(0.25).timeout
					if gen == _match_gen and is_match_running:
						var nxt_d: int = _get_next_alive_in_roster(_host_game_state.get("roster", []), current_turn_index, turn_direction)
						_host_emit_turn_start(nxt_d)
			else:
				# pull_live
				if bar_scene and bar_scene.revolver:
					bar_scene.revolver.play_live_shot()
				if sound_manager:
					sound_manager.play_gunshot()
				if table_camera:
					table_camera.trigger_shake(0.46, 0.085 if is_local_actor else 0.055)

				if is_local_actor:
					player_hit_flash_requested.emit()
					player_cards_updated.emit([], false)
					spectator_mode_changed.emit(true)
					_drop_revolver_to_table()
				else:
					_drop_revolver_to_table()
					if actor_ch and is_instance_valid(actor_ch):
						actor_ch.play_eliminate_animation()
					toast_requested.emit("%s ELENDİ!" % actor_name.to_upper(), "red", 1.6)
					var r_id: String = str(ev.get("bot_reaction_id", ""))
					var r_txt: String = str(ev.get("bot_reaction_text", ""))
					if not r_id.is_empty() and not r_txt.is_empty():
						var react_ch: Variant = _online_char_map.get(r_id, null)
						if react_ch != null and is_instance_valid(react_ch) and not (react_ch as NoirCharacter).is_eliminated:
							(react_ch as NoirCharacter).show_emote(r_txt, 2.2)

				_emit_snapshot()
				await get_tree().create_timer(1.25).timeout
				if gen != _match_gen:
					_online_anim_busy = false
					return
				if table_camera:
					table_camera.focus_table_overview()
				await get_tree().create_timer(0.60).timeout
				if gen != _match_gen:
					_online_anim_busy = false
					return

				if bool(ev.get("match_over", false)):
					if OnlineManager.is_host:
						_host_emit_match_end(str(ev.get("winner_id", "")), str(ev.get("winner_name", "Bilinmiyor")))
				elif bool(ev.get("reloaded_for_next_round", false)):
					var fresh_loaded: Array[int] = _array_to_int_array(game_dict.get("loaded_chambers", []))
					var next_ch: int = int(ev.get("next_round_initial_chamber", 0))
					if bar_scene and bar_scene.revolver:
						bar_scene.revolver.sync_chamber_state(fresh_loaded, 0 if rule_mode == RuleMode.NO_RESPIN_ESCALATING else next_ch)
					if sound_manager:
						sound_manager.play_reload()
					if bar_cards_enabled:
						_emit_player_cards()
					toast_requested.emit("TUR %d • YENİ MERMİ DOLDURULDU" % round_number, "amber", 1.35)
					_emit_snapshot()
					await get_tree().create_timer(0.90).timeout
					if gen != _match_gen:
						_online_anim_busy = false
						return
					if rule_mode == RuleMode.NO_RESPIN_ESCALATING and bar_scene and bar_scene.revolver:
						if sound_manager:
							sound_manager.play_cylinder_spin(1.15)
						bar_scene.revolver.spin_cylinder(2, next_ch)
						await bar_scene.revolver.spin_finished
						if gen != _match_gen:
							_online_anim_busy = false
							return
					if OnlineManager.is_host:
						await get_tree().create_timer(0.30).timeout
						if gen == _match_gen and is_match_running:
							var nxt_l: int = _get_next_alive_in_roster(_host_game_state.get("roster", []), current_turn_index, turn_direction)
							_host_emit_turn_start(nxt_l)

		"player_bot_takeover":
			toast_requested.emit("%s ayrıldı — Bot devraldı!" % actor_name, "amber", 2.0)
			_emit_snapshot()

		"match_end":
			is_match_running = false
			_afk_active = false
			_attached_bot = null
			_player_can_use_cards = false
			_set_active_bot_flag(-1)
			afk_timer_updated.emit(false, 0, false)
			player_controls_changed.emit(false, false, false)
			player_cards_updated.emit([], false)
			if bar_scene:
				bar_scene.set_tension_light(false)
				_move_revolver_to(bar_scene.get_table_gun_transform(), 0.45)
			if table_camera:
				table_camera.focus_table_overview()
			if sound_manager:
				sound_manager.stop_heartbeat()
			tension_vignette_changed.emit(false)
			_emit_snapshot()

			var win_id: String = str(ev.get("winner_id", ""))
			var win_name: String = str(ev.get("winner_name", "Bilinmiyor"))
			var player_won: bool = (win_id == OnlineManager.player_id)
			var my_dry: int = int(players[local_player_index]["dry_fires"]) if (local_player_index >= 0 and local_player_index < players.size()) else 0
			match_ended.emit(win_name, player_won, {
				"rounds": round_number,
				"turns": turn_number,
				"player_dry_fires": my_dry,
				"is_online": true,
				"is_host": OnlineManager.is_host,
				"winner_id": win_id,
			})

	_online_anim_busy = false
	_drain_online_game_queue()


func _reset_afk_if_human() -> void:
	if current_turn_index >= 0 and current_turn_index < players.size() and not bool(players[current_turn_index]["is_bot"]) and _online_phase == "waiting_input":
		_afk_active = true
		_afk_remaining = AFK_TIMEOUT_SEC + (0.5 if OnlineManager.is_host else 0.0)
		_afk_last_int_sec = -1
		_afk_triggered = false
