extends Node
class_name MatchController

enum RuleMode {
	BUCKSHOT = 0,             # BUCKSHOT MODU (Varsayılan): Kendine boş = Ekstra Tur, tek mermi = anında elenme
	SPIN_EVERY_TURN = 1,      # Klasik Her Turda Çevir
	NO_RESPIN_ESCALATING = 2, # Çevirmeden Devam (Artan Gerilim)
}

enum CardType {
	HANDCUFFS = 0, # KELEPÇE: Sıradakini 1 tur zincirler (pas geçer)
	WHISKEY = 1,   # VİSKİ: Kendi sıranı pas geç
	MAGNIFIER = 2, # BÜYÜTEÇ: Mevcut yuvaya gizlice göz at
	BEER = 3,      # BİRA: Mevcut yuvadaki mermiyi yere boşalt
	INVERTER = 4,  # DEĞİŞTİRİCİ: Sıradaki yuvayı gizlice tersine çevir (BOŞ <-> DOLU)
	THIEF = 5,     # HIRSIZ: Seçtiğin rakibin elinden rastgele 1 kart çal
	SHUFFLE = 6,   # KARIŞTIR: Silindiri anında rastgele çevir (Büyüteç sıfırlanır)
	WHISPER = 7,   # FISILTI: Kalan ileriki bir yuvanın bilgisini gizlice öğren
}

const INITIAL_CARDS_COUNT: int = 2
const MAX_CARDS_COUNT: int = 4
const CARD_TYPE_COUNT: int = 8

signal match_state_updated(snapshot: Dictionary)
signal player_controls_changed(can_spin: bool, can_pull: bool, show_spin: bool)
signal target_selection_changed(active: bool, targets: Array)
signal player_cards_updated(cards: Array, can_use_cards: bool)
signal toast_requested(text: String, accent: String, duration: float)
signal clear_toast_requested
signal shell_sequence_requested(live_count: int, blank_count: int, duration: float)
signal spectator_mode_changed(is_spectating: bool)
signal spectator_target_changed(target_name: String, auto_follow: bool)
signal eyelids_open_requested(duration: float)
signal spectator_blink_requested(on_mid_dark: Callable)
signal tension_vignette_changed(active: bool)
signal player_hit_flash_requested
signal local_player_eliminated(killer_name: String, is_self_shot: bool)
signal match_ended(winner_name: String, player_won: bool, summary: Dictionary)
signal afk_timer_updated(active: bool, seconds_left: int, is_my_turn: bool)
signal remote_spectator_emote(player_name: String, text: String)

var bar_scene: BarScene
var table_camera: TableCamera
var sound_manager: SoundManager

var rule_mode: RuleMode = RuleMode.BUCKSHOT
var initial_bullets: int = 2
var escalating_table: bool = false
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
var _offline_peeked_this_turn: bool = false
var _selecting_target: bool = false
var _stealing_card_slot: int = -1
var _preview_target_id: String = ""
var _gun_tween: Tween
var _tremor_active: bool = false
var _tremor_base_transform: Transform3D
var _attached_bot: NoirCharacter = null
var _local_holding_gun: bool = false
var _duel_announced: bool = false

# 1st-Person Spectator POV state
var _is_local_spectating: bool = false
var _spectate_target_index: int = -1
var _spectator_auto_follow: bool = true

# Optimistic Local Execution state (zero perceived lag on local button presses)
var _optimistic_spin_active: bool = false
var _optimistic_aim_active: bool = false
var _optimistic_aim_target_id: String = ""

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
			_exit_target_select_visuals()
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
					var aid_str: String = str(actor_dict.get("id", ""))
					_host_handle_action(aid_str, "pull", -1, aid_str, true)

	if _is_local_spectating:
		_update_spectator_head_visibility()

	if not bar_scene or not bar_scene.revolver:
		return
	var rev: Revolver3D = bar_scene.revolver

	# Revolver moves as a true scene-tree child of WeaponSocket while held by a bot/remote player
	if _attached_bot != null and is_instance_valid(_attached_bot):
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
		"handcuffed": false,
		"dry_fires": 0,
		"cards": [],
		"appearance": OnlineManager.coat_tone,
		"hat": OnlineManager.hat_style,
		"glasses": OnlineManager.glasses_enabled,
		"coat": OnlineManager.coat_tone,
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
				"handcuffed": false,
				"dry_fires": 0,
				"cards": [],
				"appearance": ch.appearance_id,
				"hat": int(ch.style),
				"glasses": ch.glasses_enabled,
				"coat": ch.appearance_id,
				"character": ch,
			})


func _pick_random_card_type() -> int:
	return randi() % CARD_TYPE_COUNT


func _pick_buckshot_bullet_count(alive_n: int) -> int:
	# Pure 1-shot tension: balanced 1 or 2 live bullets in 6 chambers
	if alive_n <= 2:
		return 1 if randf() < 0.42 else 2
	return 1 if randf() < 0.48 else 2


func _check_final_duel_atmosphere() -> void:
	if is_match_running and _alive_count() == 2 and not _duel_announced:
		_duel_announced = true
		if bar_scene:
			bar_scene.set_duel_atmosphere(true)
		toast_requested.emit("FİNAL DÜELLOSU!", "red", 1.9)


func _reset_all_idle_bot_arms(except_idx: int = -1, duration: float = 0.26) -> void:
	for i in range(players.size()):
		if i == except_idx:
			continue
		var p: Dictionary = players[i]
		if not bool(p.get("alive", false)):
			continue
		var ch: Variant = p.get("character", null)
		if ch != null and is_instance_valid(ch):
			(ch as NoirCharacter).ensure_arm_rest(duration)


func _ensure_bot_holds_revolver(ch: NoirCharacter, duration: float = 0.24) -> bool:
	if not bar_scene or not bar_scene.revolver or ch == null or not is_instance_valid(ch):
		return false
	if bar_scene.is_revolver_in_socket(ch):
		_attached_bot = ch
		_local_holding_gun = false
		bar_scene.revolver.visible = true
		bar_scene.revolver.set_fps_hand_visible(false)
		ch.set_arm_pose(NoirCharacter.ArmPose.HOLD_GUN, 0.20)
		return true
	ch.set_arm_pose(NoirCharacter.ArmPose.HOLD_GUN, 0.32)
	_attach_revolver_to_character(ch, duration)
	return false


func _update_all_head_tracking(focus_world_pos: Vector3, exclude_idx: int = -1) -> void:
	for i in range(players.size()):
		var p: Dictionary = players[i]
		if not bool(p.get("alive", false)):
			continue
		var ch: Variant = p.get("character", null)
		if ch == null or not is_instance_valid(ch):
			continue
		var nc := ch as NoirCharacter
		if i == exclude_idx:
			nc.clear_look_target()
		else:
			nc.set_look_target_world(focus_world_pos)


func stop_and_return_to_menu() -> void:
	_match_gen += 1
	is_match_running = false
	is_online_mode = false
	local_player_index = 0
	_waiting_for_player_spin = false
	_waiting_for_player_pull = false
	_player_can_use_cards = false
	_offline_peeked_this_turn = false
	_exit_spectator_pov()
	_exit_target_select_visuals()
	_tremor_active = false
	_attached_bot = null
	_local_holding_gun = false
	_duel_announced = false
	_clear_optimistic_state()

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
		bar_scene.set_duel_atmosphere(false)
		bar_scene.set_tension_light(false)
		bar_scene.detach_revolver_to_table_parent()
		bar_scene.setup_offline_bots()
		if bar_scene.revolver:
			bar_scene.revolver.cancel_optimistic_spin()
			bar_scene.revolver.reset_cylinder_closed()
			_move_revolver_to(bar_scene.get_table_gun_transform(), 0.35)
	if table_camera:
		table_camera.set_tension_zoom(false)
		table_camera.focus_menu_orbit()

	tension_vignette_changed.emit(false)
	clear_toast_requested.emit()
	afk_timer_updated.emit(false, 0, false)
	spectator_mode_changed.emit(false)
	player_controls_changed.emit(false, false, false)
	player_cards_updated.emit([], false)


func _clear_optimistic_state() -> void:
	_optimistic_spin_active = false
	_optimistic_aim_active = false
	_optimistic_aim_target_id = ""


func _exit_target_select_visuals() -> void:
	var had_preview: bool = _selecting_target or not _preview_target_id.is_empty()
	_selecting_target = false
	_stealing_card_slot = -1
	_preview_target_id = ""
	for p in players:
		var ch: Variant = p.get("character", null)
		if ch != null and is_instance_valid(ch):
			(ch as NoirCharacter).set_target_highlight(false, false, false)
	if had_preview and is_online_mode and OnlineManager.is_in_room:
		OnlineManager.send_aim_preview(-1, "")
	target_selection_changed.emit(false, [])


func _get_living_opponents_for(actor_index: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var actor_id: String = ""
	var actor_seat: int = actor_index
	if actor_index >= 0 and actor_index < players.size():
		actor_id = str(players[actor_index].get("id", ""))
		actor_seat = int(players[actor_index].get("seat_index", actor_index))
	for i in range(players.size()):
		if i == actor_index:
			continue
		var p: Dictionary = players[i]
		var pid: String = str(p.get("id", ""))
		var pseat: int = int(p.get("seat_index", i))
		if pseat == actor_seat or (not actor_id.is_empty() and pid == actor_id):
			continue
		if bool(p.get("alive", false)):
			out.append({
				"id": pid,
				"seat_index": pseat,
				"index": i,
				"name": str(p["name"]),
				"locked": (pid == _preview_target_id and not _preview_target_id.is_empty()),
				"steal_mode": false,
			})
	return out


func _get_stealable_opponents_for(actor_index: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var actor_id: String = ""
	var actor_seat: int = actor_index
	if actor_index >= 0 and actor_index < players.size():
		actor_id = str(players[actor_index].get("id", ""))
		actor_seat = int(players[actor_index].get("seat_index", actor_index))
	for i in range(players.size()):
		if i == actor_index:
			continue
		var p: Dictionary = players[i]
		var pid: String = str(p.get("id", ""))
		var pseat: int = int(p.get("seat_index", i))
		if pseat == actor_seat or (not actor_id.is_empty() and pid == actor_id):
			continue
		if not bool(p.get("alive", false)):
			continue
		var c_raw: Variant = p.get("cards", [])
		var c_cnt: int = (c_raw as Array).size() if c_raw is Array else 0
		if c_cnt <= 0:
			continue
		out.append({
			"id": pid,
			"seat_index": pseat,
			"index": i,
			"name": str(p["name"]),
			"card_count": c_cnt,
			"locked": false,
			"steal_mode": true,
		})
	return out


func _find_player_index_by_id(pid: String) -> int:
	if pid.is_empty():
		return -1
	for i in range(players.size()):
		if str(players[i].get("id", "")) == pid:
			return i
	return -1


func _get_target_head_world_pos(target_index: int) -> Vector3:
	if target_index == local_player_index:
		# Aim straight toward local player's camera eye position (+Z)
		return Vector3(0.0, 1.38, 1.15)
	if target_index >= 0 and target_index < players.size():
		var ch: Variant = players[target_index].get("character", null)
		if ch != null and is_instance_valid(ch):
			return (ch as NoirCharacter).get_head_focus_position()
	return Vector3(0.0, 1.25, -1.0)


func _sync_handcuff_visuals() -> void:
	for p in players:
		var ch: Variant = p.get("character", null)
		if ch != null and is_instance_valid(ch):
			(ch as NoirCharacter).set_handcuffed_visual(bool(p.get("handcuffed", false)))


func try_select_3d_target_at_screen_pos(screen_pos: Vector2) -> bool:
	if not _selecting_target or not is_match_running or not table_camera:
		return false
	var best_pid: String = ""
	var best_dist: float = 135.0
	for i in range(players.size()):
		if i == local_player_index:
			continue
		var p: Dictionary = players[i]
		if not bool(p.get("alive", false)):
			continue
		if _stealing_card_slot >= 0:
			var c_raw: Variant = p.get("cards", [])
			if not (c_raw is Array) or (c_raw as Array).is_empty():
				continue
		var ch: Variant = p.get("character", null)
		if ch == null or not is_instance_valid(ch):
			continue
		var head_pos: Vector3 = (ch as NoirCharacter).get_head_focus_position()
		if table_camera.is_position_behind(head_pos):
			continue
		var proj_head: Vector2 = table_camera.unproject_position(head_pos)
		var proj_chest: Vector2 = table_camera.unproject_position(head_pos + Vector3(0.0, -0.22, 0.0))
		var d: float = minf(screen_pos.distance_to(proj_head), screen_pos.distance_to(proj_chest))
		if d < best_dist:
			best_dist = d
			best_pid = str(p["id"])
	if not best_pid.is_empty():
		request_player_select_target(best_pid)
		return true
	return false


# ==============================================================================
# OFFLINE SINGLE-PLAYER MODE (PRESERVED + TARGET SHOOTING & 4 SECRET CARDS)
# ==============================================================================

func start_match(config: Dictionary) -> void:
	_match_gen += 1
	var gen: int = _match_gen

	is_online_mode = false
	local_player_index = 0
	_online_anim_busy = false
	_online_game_queue.clear()
	_clear_optimistic_state()
	_exit_spectator_pov()
	_exit_target_select_visuals()
	_offline_peeked_this_turn = false
	_afk_active = false
	_local_holding_gun = false
	_duel_announced = false
	afk_timer_updated.emit(false, 0, false)

	rule_mode = int(config.get("rule_mode", RuleMode.BUCKSHOT)) as RuleMode
	if rule_mode == RuleMode.BUCKSHOT:
		initial_bullets = _pick_buckshot_bullet_count(4)
		escalating_table = false
	else:
		initial_bullets = clampi(int(config.get("initial_bullets", 1)), 1, 3)
		escalating_table = bool(config.get("escalating_table", true))
	bar_cards_enabled = bool(config.get("bar_cards_enabled", true))

	if bar_scene:
		bar_scene.hide_character_preview()
		bar_scene.set_duel_atmosphere(false)
		bar_scene.detach_revolver_to_table_parent()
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

	# Every player starts with 2 random secret cards!
	if bar_cards_enabled:
		_deal_cards_to_alive(INITIAL_CARDS_COUNT)

	spectator_mode_changed.emit(false)
	player_controls_changed.emit(false, false, rule_mode == RuleMode.SPIN_EVERY_TURN)
	_emit_player_cards()
	_emit_snapshot()

	if table_camera:
		table_camera.focus_table_overview()

	var mode_label: String = "BUCKSHOT MODU • TEK MERMİ!"
	if rule_mode == RuleMode.SPIN_EVERY_TURN:
		mode_label = "HER TURDA ÇEVİR • %d MERMİ" % initial_bullets
	elif rule_mode == RuleMode.NO_RESPIN_ESCALATING:
		mode_label = "ARTAN GERİLİM • %d MERMİ" % initial_bullets
	toast_requested.emit(mode_label, "amber", 1.35)

	if bar_scene and bar_scene.revolver:
		bar_scene.revolver.reset_cylinder_closed()
		bar_scene.revolver.reload_bullets(initial_bullets)
		var loaded_init: Array[int] = bar_scene.revolver.loaded_chambers.duplicate()
		var init_ch: int = (randi() % Revolver3D.CHAMBER_COUNT) if rule_mode != RuleMode.SPIN_EVERY_TURN else 0
		_move_revolver_to(bar_scene.get_table_gun_transform(), 0.25)
		if rule_mode == RuleMode.BUCKSHOT:
			shell_sequence_requested.emit(loaded_init.size(), Revolver3D.CHAMBER_COUNT - loaded_init.size(), 2.0)
			await get_tree().create_timer(0.85).timeout
			if gen != _match_gen:
				return
		await _play_cinematic_reload(loaded_init, loaded_init, init_ch, false, false, gen)
		if gen != _match_gen:
			return
	else:
		await get_tree().create_timer(0.85).timeout
		if gen != _match_gen:
			return

	_check_final_duel_atmosphere()
	_begin_turn(gen, false)


func _deal_cards_to_alive(count_each: int) -> void:
	for p in players:
		if not bool(p.get("alive", false)):
			continue
		var cards: Array = p["cards"]
		for _i in range(count_each):
			if cards.size() < MAX_CARDS_COUNT:
				cards.append(_pick_random_card_type())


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
	var odds_txt: String = "%d / %d" % [loaded_n, odds_denom]
	if rule_mode == RuleMode.BUCKSHOT:
		odds_txt = "KALAN: %d / 6 • %d DOLU?" % [maxi(0, remaining_chambers_in_round), loaded_n]
	var roster_copy: Array[Dictionary] = []
	for i in range(players.size()):
		var p: Dictionary = players[i]
		roster_copy.append({
			"id": i,
			"player_id": str(p.get("id", "")),
			"name": str(p["name"]),
			"is_local": (i == local_player_index),
			"alive": bool(p["alive"]),
			"handcuffed": bool(p.get("handcuffed", false)),
			"dry_fires": int(p["dry_fires"]),
			"is_active": (i == current_turn_index and is_match_running),
		})
	var local_alive: bool = false
	if local_player_index >= 0 and local_player_index < players.size():
		local_alive = bool(players[local_player_index]["alive"])
	_sync_handcuff_visuals()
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
		"odds_text": odds_txt,
		"rule_mode": rule_mode,
		"remaining_chambers": remaining_chambers_in_round,
		"loaded_count": loaded_n,
		"roster": roster_copy,
		"is_online": is_online_mode,
	})


func _attach_revolver_to_character(ch: NoirCharacter, duration: float = 0.28) -> void:
	if not bar_scene or not bar_scene.revolver or not ch or not is_instance_valid(ch):
		return
	if _gun_tween and _gun_tween.is_valid():
		_gun_tween.kill()
	_attached_bot = ch
	_local_holding_gun = false
	bar_scene.revolver.visible = true
	bar_scene.attach_revolver_to_socket(ch, duration)


func _move_revolver_to(target_xform: Transform3D, duration: float = 0.36, show_fps_hand: bool = false) -> void:
	if not bar_scene or not bar_scene.revolver:
		return
	_attached_bot = null
	_local_holding_gun = show_fps_hand
	if _gun_tween and _gun_tween.is_valid():
		_gun_tween.kill()
	bar_scene.detach_revolver_to_table_parent()
	var rev: Revolver3D = bar_scene.revolver
	rev.visible = true
	rev.set_fps_hand_visible(show_fps_hand)
	var start_xf: Transform3D = rev.global_transform
	var end_xf := Transform3D(target_xform.basis.orthonormalized().scaled(Vector3.ONE * rev.heroic_scale), target_xform.origin)

	if duration <= 0.01:
		rev.global_transform = end_xf
		return

	_gun_tween = create_tween()
	_gun_tween.tween_method(func(weight: float) -> void:
		if is_instance_valid(rev):
			rev.global_transform = start_xf.interpolate_with(end_xf, weight)
	, 0.0, 1.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _drop_revolver_to_table() -> void:
	if not bar_scene or not bar_scene.revolver:
		return
	_attached_bot = null
	_local_holding_gun = false
	if _gun_tween and _gun_tween.is_valid():
		_gun_tween.kill()
	bar_scene.detach_revolver_to_table_parent()
	var rev: Revolver3D = bar_scene.revolver
	rev.visible = true
	rev.set_fps_hand_visible(false)
	var target_xform: Transform3D = bar_scene.get_table_gun_transform()
	var start_xf: Transform3D = rev.global_transform
	var end_xf := Transform3D(target_xform.basis.orthonormalized().scaled(Vector3.ONE * rev.heroic_scale), target_xform.origin)

	_gun_tween = create_tween()
	_gun_tween.tween_method(func(weight: float) -> void:
		if is_instance_valid(rev):
			rev.global_transform = start_xf.interpolate_with(end_xf, weight)
	, 0.0, 1.0, 0.30).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _play_cinematic_reload(chambers_to_insert: Array[int], final_loaded: Array[int], final_chamber: int, eject_spent: bool, add_only: bool, gen: int) -> void:
	if not bar_scene or not bar_scene.revolver:
		return
	_reset_all_idle_bot_arms(-1, 0.22)
	var rev: Revolver3D = bar_scene.revolver
	rev.set_fps_hand_visible(false)
	# Zoom camera gently toward center of table so swinging cylinder & shell inserts are unmistakably clear
	if table_camera and not _is_local_spectating:
		table_camera.focus_reload_showcase()
	var viewer_pos: Vector3 = Vector3(0.0, 1.24, 0.72)
	var showcase_xf: Transform3D = bar_scene.get_reload_showcase_transform(viewer_pos)

	# 1. Lift revolver above table center angled toward viewer
	_move_revolver_to(showcase_xf, 0.24, false)
	await get_tree().create_timer(0.28).timeout
	if gen != _match_gen:
		rev.reset_cylinder_closed()
		return

	# 2. Swing cylinder out + optionally eject spent brass casing onto table
	rev.open_cylinder(0.24)
	if sound_manager:
		sound_manager.play_cylinder_open()
	if eject_spent:
		await get_tree().create_timer(0.08).timeout
		if gen != _match_gen:
			rev.reset_cylinder_closed()
			return
		rev.spawn_ejecting_spent_shell(rev.current_chamber, BarScene.TABLE_TOP_Y)
		get_tree().create_timer(0.20).timeout.connect(func() -> void:
			if sound_manager and gen == _match_gen:
				sound_manager.play_shell_drop()
		)
		await get_tree().create_timer(0.18).timeout
	else:
		await get_tree().create_timer(0.28).timeout
	if gen != _match_gen:
		rev.reset_cylinder_closed()
		return

	# 3. Hide only new bullets (add_only) or all bullets (full reload), then insert one by one
	if add_only:
		rev.hide_specific_bullets_for_reload(chambers_to_insert)
	else:
		rev.hide_all_bullets_for_reload()

	for idx in range(chambers_to_insert.size()):
		if gen != _match_gen:
			rev.reset_cylinder_closed()
			return
		var ch_i: int = int(chambers_to_insert[idx])
		rev.insert_bullet_visual(ch_i, 0.16)
		if sound_manager:
			sound_manager.play_bullet_insert(1.0 + float(idx) * 0.06)
		await get_tree().create_timer(0.22).timeout

	if gen != _match_gen:
		rev.reset_cylinder_closed()
		return

	# 4. Sync final chamber list & snap cylinder shut with heavy "KLAK"
	await get_tree().create_timer(0.08).timeout
	if gen != _match_gen:
		rev.reset_cylinder_closed()
		return
	rev.sync_chamber_state(final_loaded, rev.current_chamber)
	rev.close_cylinder(0.16)
	get_tree().create_timer(0.12).timeout.connect(func() -> void:
		if sound_manager and gen == _match_gen:
			sound_manager.play_cylinder_close()
	)
	await get_tree().create_timer(0.24).timeout
	if gen != _match_gen:
		rev.reset_cylinder_closed()
		return

	# 5. Fast spin & lower back onto center felt mat + smoothly pull camera back to table overview
	rev.quick_spin_to_chamber(final_chamber, 0.44, 2)
	if sound_manager:
		sound_manager.play_cylinder_spin(0.44)
	await get_tree().create_timer(0.16).timeout
	if gen != _match_gen:
		rev.reset_cylinder_closed()
		return
	if table_camera and not _is_local_spectating:
		table_camera.focus_table_overview()
	_move_revolver_to(bar_scene.get_table_gun_transform(), 0.30, false)
	await get_tree().create_timer(0.32).timeout


func _get_spectatable_indices() -> Array[int]:
	var out: Array[int] = []
	for i in range(players.size()):
		if i == local_player_index:
			continue
		var p: Dictionary = players[i]
		if not bool(p.get("alive", false)):
			continue
		var ch: Variant = p.get("character", null)
		if ch != null and is_instance_valid(ch):
			out.append(i)
	return out


func _pick_initial_spectate_index(preferred_idx: int = -1) -> int:
	var list: Array[int] = _get_spectatable_indices()
	if list.is_empty():
		return -1
	if preferred_idx >= 0 and list.has(preferred_idx):
		return preferred_idx
	if list.has(current_turn_index):
		return current_turn_index
	return list[0]


func _focus_spectator_on_index(idx: int, snap_instant: bool) -> void:
	if idx < 0 or idx >= players.size():
		return
	var p: Dictionary = players[idx]
	if not bool(p.get("alive", false)):
		return
	var ch: NoirCharacter = p.get("character", null) as NoirCharacter
	if ch == null or not is_instance_valid(ch):
		return
	_spectate_target_index = idx
	_update_spectator_head_visibility()
	if table_camera:
		table_camera.focus_spectator_pov(ch.get_first_person_eye_position(), ch.get_first_person_look_target(), snap_instant)
	spectator_target_changed.emit(str(p.get("name", "Oyuncu")), _spectator_auto_follow)


func _exit_spectator_pov() -> void:
	_is_local_spectating = false
	_spectate_target_index = -1
	for p in players:
		var ch: Variant = p.get("character", null)
		if ch != null and is_instance_valid(ch):
			(ch as NoirCharacter).set_first_person_head_hidden(false)


func _update_spectator_head_visibility() -> void:
	if not table_camera:
		return
	var cam_pos: Vector3 = table_camera.global_position
	for i in range(players.size()):
		var ch: Variant = players[i].get("character", null)
		if ch == null or not is_instance_valid(ch):
			continue
		var nc := ch as NoirCharacter
		var should_hide: bool = (i == _spectate_target_index) or (cam_pos.distance_to(nc.get_first_person_eye_position()) < 0.32)
		nc.set_first_person_head_hidden(should_hide)


func _update_camera_for_active_turn(active_idx: int, actor_ch: NoirCharacter) -> void:
	if not table_camera:
		return
	if _is_local_spectating:
		var spec_list: Array[int] = _get_spectatable_indices()
		if _spectator_auto_follow and spec_list.has(active_idx):
			_focus_spectator_on_index(active_idx, false)
		elif not spec_list.has(_spectate_target_index) and not spec_list.is_empty():
			_focus_spectator_on_index(spec_list[0], false)
		return
	if actor_ch and is_instance_valid(actor_ch):
		table_camera.focus_bot(actor_ch.get_head_focus_position())


func request_spectator_prev() -> void:
	if not _is_local_spectating:
		return
	var list: Array[int] = _get_spectatable_indices()
	if list.is_empty():
		return
	var cur_pos: int = list.find(_spectate_target_index)
	var nxt_pos: int = (cur_pos - 1 + list.size()) % list.size() if cur_pos >= 0 else 0
	_focus_spectator_on_index(list[nxt_pos], false)


func request_spectator_next() -> void:
	if not _is_local_spectating:
		return
	var list: Array[int] = _get_spectatable_indices()
	if list.is_empty():
		return
	var cur_pos: int = list.find(_spectate_target_index)
	var nxt_pos: int = (cur_pos + 1) % list.size() if cur_pos >= 0 else 0
	_focus_spectator_on_index(list[nxt_pos], false)


func request_spectator_toggle_auto_follow() -> void:
	_spectator_auto_follow = not _spectator_auto_follow
	var tgt_name: String = "---"
	if _spectate_target_index >= 0 and _spectate_target_index < players.size():
		tgt_name = str(players[_spectate_target_index].get("name", "Oyuncu"))
	spectator_target_changed.emit(tgt_name, _spectator_auto_follow)
	if _is_local_spectating and _spectator_auto_follow:
		var spec_list: Array[int] = _get_spectatable_indices()
		if spec_list.has(current_turn_index):
			_focus_spectator_on_index(current_turn_index, false)


func _begin_turn(gen: int, is_extra_turn: bool = false) -> void:
	if gen != _match_gen or not is_match_running:
		return
	if _alive_count() <= 1:
		_finish_match()
		return

	if not players[current_turn_index]["alive"]:
		is_extra_turn = false
		current_turn_index = _get_next_alive_index(current_turn_index)
		if current_turn_index == -1:
			_finish_match()
			return

	# Always force every idle bot's arm back to REST (prevents Marcus/bot stuck-arm bug)
	_reset_all_idle_bot_arms(current_turn_index if is_extra_turn else -1, 0.26)

	# Check Handcuffs (KELEPÇE) skip turn!
	if bool(players[current_turn_index].get("handcuffed", false)):
		players[current_turn_index]["handcuffed"] = false
		_reset_all_idle_bot_arms(-1, 0.26)
		if bar_scene and _local_holding_gun:
			_move_revolver_to(bar_scene.get_table_gun_transform(), 0.28, false)
		_emit_snapshot()
		var skipped_name: String = str(players[current_turn_index]["name"])
		toast_requested.emit("%s KELEPÇELİ — TURU PAS GEÇTİ!" % skipped_name.to_upper(), "amber", 1.15)
		await get_tree().create_timer(0.85).timeout
		if gen != _match_gen or not is_match_running:
			return
		current_turn_index = _get_next_alive_index(current_turn_index)
		_begin_turn(gen, false)
		return

	_offline_peeked_this_turn = false
	turn_number += 1
	_set_active_bot_flag(current_turn_index)
	var actor_focus: Vector3 = _get_target_head_world_pos(current_turn_index)
	_update_all_head_tracking(actor_focus, current_turn_index)
	_emit_snapshot()

	var actor: Dictionary = players[current_turn_index]
	if actor["is_bot"]:
		_run_bot_turn(actor, gen, is_extra_turn)
	else:
		_run_player_turn(gen, is_extra_turn)


func _run_player_turn(gen: int, is_extra_turn: bool = false) -> void:
	_exit_target_select_visuals()
	_player_can_use_cards = false
	_emit_player_cards()
	player_controls_changed.emit(false, false, rule_mode == RuleMode.SPIN_EVERY_TURN)

	if table_camera and not _is_local_spectating:
		table_camera.focus_player_turn()

	if is_extra_turn and _local_holding_gun:
		# Extra turn: gun & FPS gloved hand are ALREADY in ready hold position!
		toast_requested.emit("EKSTRA TUR SENİN!", "green", 0.95)
	else:
		if bar_scene:
			_move_revolver_to(bar_scene.get_player_gun_hold_transform(), 0.40, true)
		toast_requested.emit("SIRA SENDE", "amber", 0.95)
		await get_tree().create_timer(0.40).timeout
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
	if _selecting_target:
		_exit_target_select_visuals()
	if not _player_can_use_cards or not is_match_running:
		return
	if local_player_index < 0 or local_player_index >= players.size() or current_turn_index != local_player_index:
		return
	var cards: Array = players[local_player_index]["cards"]
	if card_slot_index < 0 or card_slot_index >= cards.size():
		return

	var card_type: int = int(cards[card_slot_index])

	# HIRSIZ (Kart Çal) needs target selection first — works for both Offline & Online!
	if card_type == CardType.THIEF:
		var stealable: Array[Dictionary] = _get_stealable_opponents_for(local_player_index)
		if stealable.is_empty():
			toast_requested.emit("Rakiplerde çalınacak kart yok!", "amber", 1.25)
			return
		_stealing_card_slot = card_slot_index
		_preview_target_id = ""
		_selecting_target = true
		if table_camera:
			table_camera.focus_target_select()
		for op in stealable:
			var idx: int = int(op["index"])
			var ch: Variant = players[idx].get("character", null)
			if ch != null and is_instance_valid(ch):
				(ch as NoirCharacter).set_target_highlight(true, false, true)
		target_selection_changed.emit(true, stealable)
		toast_requested.emit("KART ÇALACAĞIN RAKİBİ SEÇ", "amber", 1.8)
		return

	if is_online_mode:
		_send_online_player_action("card", card_slot_index, "")
		return

	var gen: int = _match_gen

	# Guard KELEPÇE if next player is already handcuffed
	if card_type == CardType.HANDCUFFS:
		var next_idx: int = _get_next_alive_index(current_turn_index)
		if next_idx < 0 or next_idx == current_turn_index:
			return
		if bool(players[next_idx].get("handcuffed", false)):
			toast_requested.emit("%s zaten kelepçeli!" % str(players[next_idx]["name"]), "amber", 1.1)
			return
	# Guard FISILTI if no future chambers remain
	if card_type == CardType.WHISPER:
		var rem_w: int = Revolver3D.CHAMBER_COUNT if rule_mode == RuleMode.SPIN_EVERY_TURN else remaining_chambers_in_round
		if rem_w <= 1:
			toast_requested.emit("Fısıltı için ileride başka yuva kalmadı!", "amber", 1.25)
			return

	cards.remove_at(card_slot_index)
	if sound_manager:
		sound_manager.play_card_use()

	match card_type:
		CardType.HANDCUFFS:
			var target_idx: int = _get_next_alive_index(current_turn_index)
			players[target_idx]["handcuffed"] = true
			_emit_player_cards()
			_emit_snapshot()
			toast_requested.emit("KELEPÇE! %s 1 TUR KİLİTLENDİ" % str(players[target_idx]["name"]).to_upper(), "amber", 1.45)

		CardType.WHISKEY:
			_waiting_for_player_spin = false
			_waiting_for_player_pull = false
			_player_can_use_cards = false
			player_controls_changed.emit(false, false, false)
			_emit_player_cards()
			toast_requested.emit("VİSKİ! SIRANI PAS GEÇTİN", "amber", 1.25)
			if bar_scene:
				_move_revolver_to(bar_scene.get_table_gun_transform(), 0.34, false)
			await get_tree().create_timer(0.72).timeout
			if gen != _match_gen:
				return
			current_turn_index = _get_next_alive_index(current_turn_index)
			_begin_turn(gen, false)

		CardType.MAGNIFIER:
			_offline_peeked_this_turn = true
			var is_loaded: bool = bar_scene.revolver.is_current_chamber_loaded() if (bar_scene and bar_scene.revolver) else false
			if is_loaded:
				toast_requested.emit("BÜYÜTEÇ (GİZLİ): YUVA DOLU! (Başkasına sıkabilirsin)", "red", 2.0)
			else:
				toast_requested.emit("BÜYÜTEÇ (GİZLİ): YUVA BOŞ! (Kendine sık = Ekstra Tur!)" if rule_mode == RuleMode.BUCKSHOT else "BÜYÜTEÇ (GİZLİ): YUVA BOŞ! (Çevirmeden sıkabilirsin)", "green", 2.0)
			_waiting_for_player_pull = true
			_emit_player_cards()
			player_controls_changed.emit(_waiting_for_player_spin, true, rule_mode == RuleMode.SPIN_EVERY_TURN)

		CardType.BEER:
			if bar_scene and bar_scene.revolver:
				var ej: Dictionary = bar_scene.revolver.eject_current_chamber()
				if sound_manager:
					sound_manager.play_reload()
				if rule_mode == RuleMode.BUCKSHOT or rule_mode == RuleMode.NO_RESPIN_ESCALATING:
					remaining_chambers_in_round = maxi(0, remaining_chambers_in_round - 1)
				if bool(ej.get("was_loaded", false)):
					toast_requested.emit("Sen BİRA ile DOLU mermi attı!", "green", 1.55)
				else:
					toast_requested.emit("Sen BİRA ile BOŞ mermi attı!", "amber", 1.35)
				if int(ej.get("remaining_bullets", 1)) <= 0 or (rule_mode == RuleMode.BUCKSHOT and remaining_chambers_in_round <= 0):
					round_number += 1
					var next_cnt: int = _pick_buckshot_bullet_count(_alive_count()) if rule_mode == RuleMode.BUCKSHOT else initial_bullets
					bar_scene.revolver.reload_bullets(next_cnt)
					remaining_chambers_in_round = Revolver3D.CHAMBER_COUNT
					var fresh_b: Array[int] = bar_scene.revolver.loaded_chambers.duplicate()
					if bar_cards_enabled:
						_deal_cards_to_alive(1)
					toast_requested.emit("SİLİNDİR BOŞALDI • TUR %d BAŞLIYOR!" % round_number, "amber", 1.6)
					if rule_mode == RuleMode.BUCKSHOT:
						shell_sequence_requested.emit(fresh_b.size(), Revolver3D.CHAMBER_COUNT - fresh_b.size(), 2.0)
					_emit_player_cards()
					_emit_snapshot()
					await _play_cinematic_reload(fresh_b, fresh_b, (randi() % Revolver3D.CHAMBER_COUNT) if rule_mode != RuleMode.SPIN_EVERY_TURN else 0, false, false, gen)
					if gen != _match_gen:
						return
					if table_camera and not _is_local_spectating:
						table_camera.focus_player_turn()
					if bar_scene:
						_move_revolver_to(bar_scene.get_player_gun_hold_transform(), 0.30, true)
					return
				_emit_player_cards()
				_emit_snapshot()

		CardType.INVERTER:
			if bar_scene and bar_scene.revolver:
				bar_scene.revolver.invert_current_chamber()
				_emit_player_cards()
				toast_requested.emit("Sen DEĞİŞTİRİCİ kullandı!", "amber", 1.45)

		CardType.SHUFFLE:
			_offline_peeked_this_turn = false
			var prev_spin: bool = _waiting_for_player_spin
			var prev_pull: bool = _waiting_for_player_pull
			_waiting_for_player_spin = false
			_waiting_for_player_pull = false
			_player_can_use_cards = false
			_emit_player_cards()
			player_controls_changed.emit(false, false, rule_mode == RuleMode.SPIN_EVERY_TURN)
			toast_requested.emit("KARIŞTIR! SİLİNDİR YENİDEN ÇEVRİLDİ!", "amber", 1.55)
			if bar_scene and bar_scene.revolver:
				var rem_s: int = Revolver3D.CHAMBER_COUNT if rule_mode == RuleMode.SPIN_EVERY_TURN else maxi(1, remaining_chambers_in_round)
				var tgt_ch: int = bar_scene.revolver.shuffle_remaining_chambers(rem_s)
				if sound_manager:
					sound_manager.play_cylinder_spin(0.92)
				bar_scene.revolver.spin_cylinder(2, tgt_ch)
				await bar_scene.revolver.spin_finished
				if gen != _match_gen:
					return
			_waiting_for_player_spin = prev_spin
			_waiting_for_player_pull = prev_pull
			_player_can_use_cards = bar_cards_enabled
			_emit_player_cards()
			_emit_snapshot()
			player_controls_changed.emit(_waiting_for_player_spin, _waiting_for_player_pull, rule_mode == RuleMode.SPIN_EVERY_TURN)

		CardType.WHISPER:
			var rem_wh: int = Revolver3D.CHAMBER_COUNT if rule_mode == RuleMode.SPIN_EVERY_TURN else remaining_chambers_in_round
			var offset: int = randi_range(1, maxi(1, rem_wh - 1))
			var is_future_loaded: bool = bar_scene.revolver.is_chamber_loaded_at_offset(offset) if (bar_scene and bar_scene.revolver) else false
			_emit_player_cards()
			toast_requested.emit(
				"FISILTI (GİZLİ): %d. sonraki yuva %s!" % [offset, "DOLU!" if is_future_loaded else "BOŞ!"],
				"red" if is_future_loaded else "green",
				2.35
			)


func request_player_spin() -> void:
	if _selecting_target:
		_exit_target_select_visuals()
	if is_online_mode:
		_send_online_player_action("spin", -1, "")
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
			sound_manager.play_cylinder_spin(1.10)
		bar_scene.revolver.spin_cylinder(3)
		await bar_scene.revolver.spin_finished
		if gen != _match_gen:
			return

	_waiting_for_player_pull = true
	_player_can_use_cards = bar_cards_enabled
	_emit_player_cards()
	player_controls_changed.emit(false, true, true)


func request_player_pull() -> void:
	request_player_shoot_self()


func request_player_shoot_self() -> void:
	if _selecting_target:
		_exit_target_select_visuals()
	if is_online_mode:
		_send_online_player_action("pull", -1, OnlineManager.player_id)
		return
	if not _waiting_for_player_pull or not is_match_running:
		return
	_execute_offline_player_shot(0)


func request_player_open_target_select() -> void:
	if not _waiting_for_player_pull or not is_match_running:
		return
	_stealing_card_slot = -1
	_preview_target_id = ""
	var opponents: Array[Dictionary] = _get_living_opponents_for(local_player_index)
	if opponents.is_empty():
		return
	_selecting_target = true
	if table_camera:
		table_camera.focus_target_select()
	for op in opponents:
		var idx: int = int(op["index"])
		var ch: Variant = players[idx].get("character", null)
		if ch != null and is_instance_valid(ch):
			(ch as NoirCharacter).set_target_highlight(true, false, false)
	target_selection_changed.emit(true, opponents)
	toast_requested.emit("HEDEF SEÇ (EKRANI KAYDIRIP ETRAFA BAKABİLİRSİN)", "green", 1.8)


func request_player_cancel_target_select() -> void:
	if not _selecting_target:
		return
	_exit_target_select_visuals()
	clear_toast_requested.emit()
	if bar_scene:
		_move_revolver_to(bar_scene.get_player_gun_hold_transform(), 0.28, true)
	if table_camera:
		table_camera.focus_player_turn()
	_emit_player_cards()
	player_controls_changed.emit(_waiting_for_player_spin, _waiting_for_player_pull, rule_mode == RuleMode.SPIN_EVERY_TURN)


func request_player_select_target(target_id: String) -> void:
	if not is_match_running:
		return
	# Handle HIRSIZ (Kart Çal) immediate steal on opponent click!
	if _stealing_card_slot >= 0:
		if not _player_can_use_cards:
			_exit_target_select_visuals()
			return
		var victim_idx: int = _find_player_index_by_id(target_id)
		if victim_idx < 0 or victim_idx == local_player_index or not bool(players[victim_idx].get("alive", false)):
			return
		var v_cards: Array = players[victim_idx].get("cards", [])
		if v_cards.is_empty():
			toast_requested.emit("%s'de çalınacak kart yok!" % str(players[victim_idx]["name"]), "amber", 1.1)
			return
		var slot_idx: int = _stealing_card_slot
		_exit_target_select_visuals()
		if table_camera:
			table_camera.focus_player_turn()
		if is_online_mode:
			_send_online_player_action("card", slot_idx, target_id)
			return
		var my_cards: Array = players[0]["cards"]
		if slot_idx < 0 or slot_idx >= my_cards.size() or int(my_cards[slot_idx]) != CardType.THIEF:
			return
		my_cards.remove_at(slot_idx)
		var steal_i: int = randi() % v_cards.size()
		var stolen_type: int = int(v_cards[steal_i])
		v_cards.remove_at(steal_i)
		my_cards.append(stolen_type)
		if sound_manager:
			sound_manager.play_card_use()
		_emit_player_cards()
		_emit_snapshot()
		toast_requested.emit("Sen, %s'den kart çaldı!" % str(players[victim_idx]["name"]), "amber", 1.55)
		return

	if not _waiting_for_player_pull:
		return
	var target_idx: int = _find_player_index_by_id(target_id)
	if target_idx < 0 or target_idx == local_player_index or not bool(players[target_idx].get("alive", false)):
		return
	# Selection ONLY — firing requires pressing the single right-side red "TETİĞİ ÇEK" button!
	_preview_target_id = target_id
	var target_head: Vector3 = _get_target_head_world_pos(target_idx)
	_update_all_head_tracking(target_head, target_idx)
	if table_camera:
		table_camera.focus_aim_target(target_head)
	if bar_scene:
		_move_revolver_to(bar_scene.get_player_aim_at_target_transform(target_head), 0.26, true)
	var opponents: Array[Dictionary] = _get_living_opponents_for(local_player_index)
	for op in opponents:
		var idx: int = int(op["index"])
		var ch: Variant = players[idx].get("character", null)
		if ch != null and is_instance_valid(ch):
			(ch as NoirCharacter).set_target_highlight(true, str(op["id"]) == _preview_target_id, false)
	target_selection_changed.emit(true, opponents)
	if is_online_mode and OnlineManager.is_in_room:
		OnlineManager.send_aim_preview(target_idx, target_id)
	toast_requested.emit("NİŞAN ALINDI: %s" % str(players[target_idx]["name"]).to_upper(), "red", 1.3)


func request_player_preview_or_shoot_target(target_id: String) -> void:
	request_player_select_target(target_id)


func request_player_shoot_target(target_id: String) -> void:
	if not _waiting_for_player_pull or not is_match_running:
		return
	var target_idx: int = _find_player_index_by_id(target_id)
	var local_id: String = str(players[local_player_index].get("id", "")) if (local_player_index >= 0 and local_player_index < players.size()) else ""
	if target_idx < 0 or target_idx == local_player_index or target_id == local_id or not bool(players[target_idx].get("alive", false)):
		return
	_exit_target_select_visuals()
	if is_online_mode:
		_send_online_player_action("pull", -1, target_id)
		return
	_execute_offline_player_shot(target_idx)


func handle_remote_aim_preview(actor_id: String, target_seat: int, target_id: String) -> void:
	if not is_online_mode or not is_match_running or _online_anim_busy:
		return
	if actor_id.is_empty() or actor_id == OnlineManager.player_id:
		return
	var actor_idx: int = _find_player_index_by_id(actor_id)
	if actor_idx < 0 or actor_idx != current_turn_index:
		return
	var actor_ch: NoirCharacter = players[actor_idx].get("character", null) as NoirCharacter
	if actor_ch == null or not is_instance_valid(actor_ch) or actor_ch.is_eliminated:
		return
	if target_seat < 0 or target_id.is_empty():
		actor_ch.set_arm_pose(NoirCharacter.ArmPose.HOLD_GUN, 0.28)
		return
	var tgt_idx: int = _find_player_index_by_id(target_id)
	if tgt_idx < 0 and target_seat >= 0 and target_seat < players.size():
		tgt_idx = target_seat
	if tgt_idx < 0 or tgt_idx == actor_idx or not bool(players[tgt_idx].get("alive", false)):
		return
	var aim_pos: Vector3 = _get_target_head_world_pos(tgt_idx)
	_update_all_head_tracking(aim_pos, tgt_idx)
	_ensure_bot_holds_revolver(actor_ch, 0.22)
	actor_ch.set_aim_target_world(aim_pos)
	actor_ch.set_arm_pose(NoirCharacter.ArmPose.AIM_TARGET, 0.28)
	if tgt_idx == local_player_index:
		toast_requested.emit("%s SANA NİŞAN ALDI!" % str(players[actor_idx]["name"]).to_upper(), "red", 1.3)
	else:
		toast_requested.emit("%s -> %s HEDEF ALDI!" % [str(players[actor_idx]["name"]).to_upper(), str(players[tgt_idx]["name"]).to_upper()], "amber", 1.1)


func _execute_offline_player_shot(target_idx: int) -> void:
	var gen: int = _match_gen
	_waiting_for_player_pull = false
	_waiting_for_player_spin = false
	_player_can_use_cards = false
	_emit_player_cards()
	player_controls_changed.emit(false, false, rule_mode == RuleMode.SPIN_EVERY_TURN)

	var is_self: bool = (target_idx == 0)
	var target_head: Vector3 = _get_target_head_world_pos(target_idx)
	_update_all_head_tracking(target_head, target_idx)

	if bar_scene and bar_scene.revolver:
		if is_self:
			_move_revolver_to(bar_scene.get_player_gun_aim_transform(), 0.28, true)
		else:
			_move_revolver_to(bar_scene.get_player_aim_at_target_transform(target_head), 0.30, true)
		bar_scene.revolver.cock_hammer()
		bar_scene.set_tension_light(true)
	if sound_manager:
		sound_manager.play_hammer_cock()
		sound_manager.start_heartbeat()
	if table_camera and not _is_local_spectating:
		if is_self:
			table_camera.set_tension_zoom(true)
		else:
			table_camera.focus_bot(target_head)
			table_camera.set_tension_zoom(true)
	tension_vignette_changed.emit(true)
	if not is_self:
		toast_requested.emit("HEDEF: %s!" % str(players[target_idx]["name"]).to_upper(), "red", 0.95)

	await get_tree().create_timer(0.30).timeout
	if gen != _match_gen:
		return

	if bar_scene and bar_scene.revolver:
		_tremor_base_transform = bar_scene.revolver.global_transform
		_tremor_active = true

	await get_tree().create_timer(0.62).timeout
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

	await _resolve_trigger_pull(players[current_turn_index], players[target_idx], gen)


func trigger_player_emote(text: String) -> void:
	if bar_scene:
		bar_scene.show_player_emote(text, 2.2)


func _run_bot_turn(bot_data: Dictionary, gen: int, is_extra_turn: bool = false) -> void:
	_player_can_use_cards = false
	_emit_player_cards()
	player_controls_changed.emit(false, false, false)

	var ch: NoirCharacter = bot_data["character"]
	_update_camera_for_active_turn(current_turn_index, ch)

	# Smart Bar Card usage by bot (supports all 8 1-shot Buckshot cards!)
	var skip_spin_after_peek: bool = false
	var bot_known_loaded: int = -1 # -1 unknown, 0 empty, 1 loaded
	if bar_cards_enabled:
		var b_cards: Array = bot_data["cards"]
		if not b_cards.is_empty():
			if b_cards.has(CardType.WHISKEY) and not is_extra_turn and randf() < 0.16:
				b_cards.erase(CardType.WHISKEY)
				if sound_manager:
					sound_manager.play_card_use()
				if ch:
					ch.ensure_arm_rest(0.28)
					ch.show_emote("Pas geçiyorum.", 1.5)
				if bar_scene:
					_move_revolver_to(bar_scene.get_table_gun_transform(), 0.28, false)
				toast_requested.emit("%s VİSKİ ile pas geçti!" % str(bot_data["name"]), "amber", 1.25)
				await get_tree().create_timer(0.85).timeout
				if gen != _match_gen:
					return
				current_turn_index = _get_next_alive_index(current_turn_index)
				_begin_turn(gen, false)
				return
			elif b_cards.has(CardType.THIEF) and randf() < 0.34:
				var stealable: Array[Dictionary] = _get_stealable_opponents_for(current_turn_index)
				if not stealable.is_empty():
					var vic_info: Dictionary = stealable.pick_random()
					var vic_idx: int = int(vic_info["index"])
					var vic_cards: Array = players[vic_idx]["cards"]
					if not vic_cards.is_empty():
						b_cards.erase(CardType.THIEF)
						var s_i: int = randi() % vic_cards.size()
						var stolen_c: int = int(vic_cards[s_i])
						vic_cards.remove_at(s_i)
						b_cards.append(stolen_c)
						if sound_manager:
							sound_manager.play_card_use()
						if vic_idx == local_player_index:
							_emit_player_cards()
						_emit_snapshot()
						toast_requested.emit("%s, %s'den kart çaldı!" % [str(bot_data["name"]), str(players[vic_idx]["name"])], "amber", 1.45)
						if ch:
							ch.show_emote("Bu bana lazım.", 1.4)
						await get_tree().create_timer(0.65).timeout
						if gen != _match_gen:
							return
			elif b_cards.has(CardType.HANDCUFFS) and randf() < 0.24:
				var nxt_i: int = _get_next_alive_index(current_turn_index)
				if nxt_i >= 0 and nxt_i != current_turn_index and not bool(players[nxt_i].get("handcuffed", false)):
					b_cards.erase(CardType.HANDCUFFS)
					players[nxt_i]["handcuffed"] = true
					if sound_manager:
						sound_manager.play_card_use()
					_emit_snapshot()
					toast_requested.emit("KELEPÇE! %s -> %s 1 TUR KİLİTLENDİ" % [str(bot_data["name"]), str(players[nxt_i]["name"])], "amber", 1.25)
					await get_tree().create_timer(0.60).timeout
					if gen != _match_gen:
						return
			elif b_cards.has(CardType.BEER) and randf() < 0.24 and bar_scene and bar_scene.revolver:
				b_cards.erase(CardType.BEER)
				var ej: Dictionary = bar_scene.revolver.eject_current_chamber()
				if sound_manager:
					sound_manager.play_card_use()
					sound_manager.play_reload()
				if rule_mode == RuleMode.BUCKSHOT or rule_mode == RuleMode.NO_RESPIN_ESCALATING:
					remaining_chambers_in_round = maxi(0, remaining_chambers_in_round - 1)
				if bool(ej.get("was_loaded", false)):
					toast_requested.emit("%s BİRA ile DOLU mermi attı!" % str(bot_data["name"]), "amber", 1.35)
				else:
					toast_requested.emit("%s BİRA ile BOŞ mermi attı!" % str(bot_data["name"]), "amber", 1.2)
				if int(ej.get("remaining_bullets", 1)) <= 0 or (rule_mode == RuleMode.BUCKSHOT and remaining_chambers_in_round <= 0):
					round_number += 1
					var nxt_b: int = _pick_buckshot_bullet_count(_alive_count()) if rule_mode == RuleMode.BUCKSHOT else initial_bullets
					bar_scene.revolver.reload_bullets(nxt_b)
					remaining_chambers_in_round = Revolver3D.CHAMBER_COUNT
					var fresh_bb: Array[int] = bar_scene.revolver.loaded_chambers.duplicate()
					if bar_cards_enabled:
						_deal_cards_to_alive(1)
						_emit_player_cards()
					if rule_mode == RuleMode.BUCKSHOT:
						shell_sequence_requested.emit(fresh_bb.size(), Revolver3D.CHAMBER_COUNT - fresh_bb.size(), 2.0)
					_emit_snapshot()
					await _play_cinematic_reload(fresh_bb, fresh_bb, (randi() % Revolver3D.CHAMBER_COUNT) if rule_mode != RuleMode.SPIN_EVERY_TURN else 0, false, false, gen)
					if gen != _match_gen:
						return
					_update_camera_for_active_turn(current_turn_index, ch)
				else:
					_emit_snapshot()
					await get_tree().create_timer(0.60).timeout
					if gen != _match_gen:
						return
			elif b_cards.has(CardType.MAGNIFIER) and randf() < 0.45:
				b_cards.erase(CardType.MAGNIFIER)
				_offline_peeked_this_turn = true
				if sound_manager:
					sound_manager.play_card_use()
				toast_requested.emit("%s BÜYÜTEÇ ile yuvaya baktı..." % str(bot_data["name"]), "amber", 1.15)
				if bar_scene and bar_scene.revolver:
					var is_l: bool = bar_scene.revolver.is_current_chamber_loaded()
					bot_known_loaded = 1 if is_l else 0
					skip_spin_after_peek = true
					if ch:
						ch.show_emote("İlginç..." if is_l else "Sorun yok...", 1.4)
				await get_tree().create_timer(0.60).timeout
				if gen != _match_gen:
					return
			elif b_cards.has(CardType.INVERTER) and randf() < 0.24 and bar_scene and bar_scene.revolver:
				b_cards.erase(CardType.INVERTER)
				bar_scene.revolver.invert_current_chamber()
				if sound_manager:
					sound_manager.play_card_use()
				if bot_known_loaded >= 0:
					bot_known_loaded = 1 - bot_known_loaded
				toast_requested.emit("%s DEĞİŞTİRİCİ kullandı!" % str(bot_data["name"]), "amber", 1.2)
				await get_tree().create_timer(0.55).timeout
				if gen != _match_gen:
					return
			elif b_cards.has(CardType.SHUFFLE) and bot_known_loaded == -1 and randf() < 0.22 and bar_scene and bar_scene.revolver:
				b_cards.erase(CardType.SHUFFLE)
				if sound_manager:
					sound_manager.play_card_use()
				var rem_bs: int = Revolver3D.CHAMBER_COUNT if rule_mode == RuleMode.SPIN_EVERY_TURN else maxi(1, remaining_chambers_in_round)
				var tgt_bs: int = bar_scene.revolver.shuffle_remaining_chambers(rem_bs)
				toast_requested.emit("%s KARIŞTIR oynadı — SİLİNDİR ÇEVRİLDİ!" % str(bot_data["name"]), "amber", 1.35)
				if sound_manager:
					sound_manager.play_cylinder_spin(0.88)
				bar_scene.revolver.spin_cylinder(2, tgt_bs)
				await bar_scene.revolver.spin_finished
				if gen != _match_gen:
					return
				await get_tree().create_timer(0.22).timeout
				if gen != _match_gen:
					return
			elif b_cards.has(CardType.WHISPER) and randf() < 0.28:
				var rem_bw: int = Revolver3D.CHAMBER_COUNT if rule_mode == RuleMode.SPIN_EVERY_TURN else remaining_chambers_in_round
				if rem_bw > 1:
					b_cards.erase(CardType.WHISPER)
					if sound_manager:
						sound_manager.play_card_use()
					toast_requested.emit("%s gizli bir FISILTI dinledi..." % str(bot_data["name"]), "amber", 1.15)
					if ch:
						ch.show_emote("Hmm, anlaşıldı...", 1.4)
					await get_tree().create_timer(0.55).timeout
					if gen != _match_gen:
						return

	# Extra turn keeps revolver locked inside WeaponSocket without dropping/re-grabbing!
	if ch:
		var already_held: bool = _ensure_bot_holds_revolver(ch, 0.22)
		await get_tree().create_timer(0.18 if already_held else 0.36).timeout
		if gen != _match_gen:
			return

	if rule_mode == RuleMode.SPIN_EVERY_TURN and not skip_spin_after_peek and bar_scene and bar_scene.revolver:
		if sound_manager:
			sound_manager.play_cylinder_spin(1.10)
		bar_scene.revolver.spin_cylinder(3)
		await bar_scene.revolver.spin_finished
		if gen != _match_gen:
			return
		await get_tree().create_timer(0.18).timeout
		if gen != _match_gen:
			return

	# Choose target: Self OR Another Living Player!
	var target_idx: int = current_turn_index
	var opponents: Array[Dictionary] = _get_living_opponents_for(current_turn_index)
	if not opponents.is_empty():
		if bot_known_loaded == 1:
			target_idx = int((opponents.pick_random() as Dictionary)["index"])
		elif bot_known_loaded == 0:
			target_idx = current_turn_index
		else:
			var loaded_c: int = bar_scene.revolver.get_loaded_count() if (bar_scene and bar_scene.revolver) else 1
			var denom_c: int = Revolver3D.CHAMBER_COUNT if rule_mode == RuleMode.SPIN_EVERY_TURN else maxi(1, remaining_chambers_in_round)
			var shoot_other_chance: float = 0.56 if (float(loaded_c) / float(denom_c) >= 0.33) else 0.38
			if randf() < shoot_other_chance:
				target_idx = int((opponents.pick_random() as Dictionary)["index"])

	var is_shooting_self: bool = (target_idx == current_turn_index)
	if ch:
		if is_shooting_self:
			_update_all_head_tracking(ch.get_head_focus_position(), current_turn_index)
			ch.set_arm_pose(NoirCharacter.ArmPose.AIM_TEMPLE, 0.34)
		else:
			var tgt_pos: Vector3 = _get_target_head_world_pos(target_idx)
			_update_all_head_tracking(tgt_pos, target_idx)
			ch.set_aim_target_world(tgt_pos)
			ch.set_arm_pose(NoirCharacter.ArmPose.AIM_TARGET, 0.36)
			if target_idx == local_player_index:
				toast_requested.emit("%s SANA NİŞAN ALDI!" % str(bot_data["name"]).to_upper(), "red", 1.0)
			else:
				toast_requested.emit("%s -> %s HEDEF ALDI!" % [str(bot_data["name"]).to_upper(), str(players[target_idx]["name"]).to_upper()], "amber", 1.0)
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
		return

	await _resolve_trigger_pull(bot_data, players[target_idx], gen)


func _resolve_trigger_pull(actor: Dictionary, target: Dictionary, gen: int) -> void:
	if gen != _match_gen or not bar_scene or not bar_scene.revolver:
		return

	var rev: Revolver3D = bar_scene.revolver
	var is_live: bool = rev.is_current_chamber_loaded()
	var is_self: bool = (str(actor["id"]) == str(target["id"]))
	var target_is_local: bool = (int(target["seat_index"]) == local_player_index)
	var actor_is_local: bool = (int(actor["seat_index"]) == local_player_index)

	if not is_live:
		rev.play_dry_fire()
		if sound_manager:
			sound_manager.play_dry_fire()
		actor["dry_fires"] = int(actor["dry_fires"]) + 1
		dry_fires_since_escalation += 1

		if rule_mode == RuleMode.BUCKSHOT or rule_mode == RuleMode.NO_RESPIN_ESCALATING:
			remaining_chambers_in_round = maxi(0, remaining_chambers_in_round - 1)
			rev.advance_one_chamber()

		var extra_turn: bool = (rule_mode == RuleMode.BUCKSHOT and is_self)
		var courage_awarded: bool = false
		# Buckshot reward is EXTRA TURN directly (no free +1 card)
		if rule_mode != RuleMode.BUCKSHOT and is_self and bar_cards_enabled and not _offline_peeked_this_turn:
			var a_cards: Array = actor["cards"]
			if a_cards.size() < MAX_CARDS_COUNT:
				a_cards.append(_pick_random_card_type())
				courage_awarded = true

		_emit_snapshot()
		if courage_awarded and actor_is_local:
			_emit_player_cards()

		if is_self:
			if actor_is_local:
				if extra_turn:
					toast_requested.emit("BOŞ! KLİK — EKSTRA TUR SENİN!", "green", 1.25)
				elif courage_awarded:
					toast_requested.emit("BOŞ! KURTULDUN • CESARET ÖDÜLÜ: +1 KART", "green", 1.25)
				else:
					toast_requested.emit("BOŞ! KURTULDUN", "green", 0.90)
			else:
				if extra_turn:
					toast_requested.emit("BOŞ! %s EKSTRA TUR KAZANDI!" % str(actor["name"]).to_upper(), "green", 1.1)
				elif courage_awarded:
					toast_requested.emit("BOŞ! %s KURTULDU (+1 KART)" % str(actor["name"]).to_upper(), "green", 1.0)
				else:
					toast_requested.emit("BOŞ! %s KURTULDU" % str(actor["name"]).to_upper(), "green", 0.85)
				if int(actor["dry_fires"]) >= 2 and randf() < 0.45 and actor["character"]:
					(actor["character"] as NoirCharacter).show_emote(BOT_SURVIVE_REACTIONS.pick_random(), 1.9)
		else:
			if target_is_local:
				toast_requested.emit("BOŞ! UCUZ YIRTTIN!", "green", 1.0)
			else:
				toast_requested.emit("BOŞ! %s KURTULDU" % str(target["name"]).to_upper(), "green", 0.95)
				if target["character"]:
					(target["character"] as NoirCharacter).show_emote(BOT_SURVIVE_REACTIONS.pick_random(), 1.8)

		var will_reload_round: bool = (rule_mode == RuleMode.BUCKSHOT and (rev.get_loaded_count() <= 0 or remaining_chambers_in_round <= 0))
		var will_escalate: bool = (escalating_table and dry_fires_since_escalation >= 6)
		var keep_gun_in_hand: bool = extra_turn and not will_reload_round and not will_escalate

		if keep_gun_in_hand:
			# EXTRA TURN: gun stays in hand — never returns to table!
			if actor_is_local:
				await get_tree().create_timer(0.28).timeout
				if gen != _match_gen:
					return
				_move_revolver_to(bar_scene.get_player_gun_hold_transform(), 0.35, true)
				if table_camera and not _is_local_spectating:
					table_camera.focus_player_turn()
				await get_tree().create_timer(0.38).timeout
				if gen != _match_gen:
					return
			else:
				await get_tree().create_timer(0.36).timeout
				if gen != _match_gen:
					return
				if actor["character"] and is_instance_valid(actor["character"]):
					var bot_ch := actor["character"] as NoirCharacter
					_attached_bot = bot_ch
					bot_ch.set_arm_pose(NoirCharacter.ArmPose.HOLD_GUN, 0.32)
				await get_tree().create_timer(0.34).timeout
				if gen != _match_gen:
					return
			clear_toast_requested.emit()
			_begin_turn(gen, true)
			return

		await get_tree().create_timer(0.58).timeout
		if gen != _match_gen:
			return

		_reset_all_idle_bot_arms(-1, 0.30)
		_move_revolver_to(bar_scene.get_table_gun_transform(), 0.30, false)

		await get_tree().create_timer(0.32).timeout
		if gen != _match_gen:
			return

		clear_toast_requested.emit()

		# Buckshot: if cylinder ran out of live bullets or slots, start a fresh round!
		if will_reload_round:
			round_number += 1
			var new_cnt: int = _pick_buckshot_bullet_count(_alive_count())
			remaining_chambers_in_round = Revolver3D.CHAMBER_COUNT
			rev.reload_bullets(new_cnt)
			var fresh_b: Array[int] = rev.loaded_chambers.duplicate()
			if bar_cards_enabled:
				_deal_cards_to_alive(1)
				_emit_player_cards()
			toast_requested.emit("TUR %d • YENİ MERMİ & +1 KART" % round_number, "amber", 1.55)
			shell_sequence_requested.emit(fresh_b.size(), Revolver3D.CHAMBER_COUNT - fresh_b.size(), 2.0)
			_emit_snapshot()
			await _play_cinematic_reload(fresh_b, fresh_b, randi() % Revolver3D.CHAMBER_COUNT, false, false, gen)
			if gen != _match_gen:
				return
			if not extra_turn:
				current_turn_index = _get_next_alive_index(current_turn_index)
			_begin_turn(gen, false)
			return

		# Escalating Table rule: every 6 dry fires, add +1 live bullet with cinematic 3D reload!
		if will_escalate:
			dry_fires_since_escalation = 0
			var added_ch: int = rev.add_extra_bullet_and_get_chamber()
			if added_ch >= 0:
				var loaded_now: Array[int] = rev.loaded_chambers.duplicate()
				toast_requested.emit("MASA KIZIŞTI! +1 MERMİ EKLENDİ", "red", 1.65)
				_emit_snapshot()
				await _play_cinematic_reload([added_ch], loaded_now, rev.current_chamber, false, true, gen)
				if gen != _match_gen:
					return

		if not extra_turn:
			current_turn_index = _get_next_alive_index(current_turn_index)
		_begin_turn(gen, false)
	else:
		# LIVE BULLET FIRED — PURE ONE-SHOT INSTANT ELIMINATION!
		rev.play_live_shot()
		if rule_mode == RuleMode.BUCKSHOT:
			rev.consume_current_chamber()
			remaining_chambers_in_round = maxi(0, remaining_chambers_in_round - 1)
			rev.advance_one_chamber()

		if sound_manager:
			sound_manager.play_gunshot()
			if target_is_local:
				sound_manager.play_death_shock()
		if table_camera:
			if target_is_local:
				table_camera.play_fps_death_fall()
			else:
				table_camera.trigger_shake(0.36, 0.055)

		if actor["character"] and is_instance_valid(actor["character"]) and not is_self:
			(actor["character"] as NoirCharacter).ensure_arm_rest(0.28)
		_drop_revolver_to_table()

		target["alive"] = false
		target["handcuffed"] = false
		target["cards"] = []

		var target_idx_off: int = int(target.get("seat_index", -1))
		var actor_idx_off: int = int(actor.get("seat_index", -1))
		var spectated_died: bool = (_is_local_spectating and target_idx_off == _spectate_target_index)

		if target["character"]:
			(target["character"] as NoirCharacter).play_eliminate_animation()
			if is_self:
				toast_requested.emit("%s ELENDİ!" % str(target["name"]).to_upper(), "red", 1.6)
			else:
				toast_requested.emit("%s VURDU -> %s ELENDİ!" % [str(actor["name"]).to_upper(), str(target["name"]).to_upper()], "red", 1.65)
			_trigger_random_bot_reaction(BOT_ELIM_REACTIONS)
		else:
			_waiting_for_player_spin = false
			_waiting_for_player_pull = false
			_player_can_use_cards = false
			_exit_target_select_visuals()
			player_controls_changed.emit(false, false, false)
			player_cards_updated.emit([], false)
			player_hit_flash_requested.emit()
			local_player_eliminated.emit(str(actor["name"]), is_self)

		# Advance turn index immediately if the active actor died so HUD never stays stuck on a dead player!
		if not players[current_turn_index]["alive"] and _alive_count() > 1:
			current_turn_index = _get_next_alive_index(current_turn_index)
		_emit_snapshot()

		if target_is_local:
			await get_tree().create_timer(1.15).timeout
			if gen != _match_gen:
				return
			if _alive_count() > 1:
				_is_local_spectating = true
				var next_spec: int = _pick_initial_spectate_index(actor_idx_off)
				if next_spec >= 0:
					_focus_spectator_on_index(next_spec, true)
				spectator_mode_changed.emit(true)
				await get_tree().create_timer(0.20).timeout
				if gen != _match_gen:
					return
				eyelids_open_requested.emit(0.50)
				await get_tree().create_timer(0.45).timeout
			else:
				if table_camera:
					table_camera.reset_death_fall()
					table_camera.focus_table_overview()
				eyelids_open_requested.emit(0.35)
				await get_tree().create_timer(0.40).timeout
			if gen != _match_gen:
				return
		elif spectated_died:
			await get_tree().create_timer(0.85).timeout
			if gen != _match_gen:
				return
			if _alive_count() > 1:
				var next_spec2: int = _pick_initial_spectate_index(actor_idx_off)
				if next_spec2 >= 0:
					spectator_blink_requested.emit(func() -> void:
						_focus_spectator_on_index(next_spec2, true)
					)
					await get_tree().create_timer(0.70).timeout
					if gen != _match_gen:
						return
		else:
			await get_tree().create_timer(1.15).timeout
			if gen != _match_gen:
				return
			if table_camera and not _is_local_spectating:
				table_camera.focus_table_overview()
			await get_tree().create_timer(0.45).timeout
			if gen != _match_gen:
				return

		if _alive_count() <= 1:
			_finish_match()
			return

		_check_final_duel_atmosphere()

		# After any elimination, start a fresh round with balanced bullets + deal +1 card!
		round_number += 1
		dry_fires_since_escalation = 0
		remaining_chambers_in_round = Revolver3D.CHAMBER_COUNT
		var r_bullets: int = _pick_buckshot_bullet_count(_alive_count()) if rule_mode == RuleMode.BUCKSHOT else initial_bullets
		rev.reload_bullets(r_bullets)
		var fresh_loaded: Array[int] = rev.loaded_chambers.duplicate()
		var next_ch: int = (randi() % Revolver3D.CHAMBER_COUNT) if rule_mode != RuleMode.SPIN_EVERY_TURN else 0
		if bar_cards_enabled:
			_deal_cards_to_alive(1)
			_emit_player_cards()

		toast_requested.emit("TUR %d • YENİ MERMİ & +1 KART" % round_number, "amber", 1.65)
		if rule_mode == RuleMode.BUCKSHOT:
			shell_sequence_requested.emit(fresh_loaded.size(), Revolver3D.CHAMBER_COUNT - fresh_loaded.size(), 2.0)
		_emit_snapshot()
		await _play_cinematic_reload(fresh_loaded, fresh_loaded, next_ch, true, false, gen)
		if gen != _match_gen:
			return

		# Only advance if actor is still alive (already advanced if actor died)
		if players[current_turn_index]["alive"] and int(players[current_turn_index]["seat_index"]) == actor_idx_off:
			current_turn_index = _get_next_alive_index(current_turn_index)
		_begin_turn(gen, false)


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
	_local_holding_gun = false
	_duel_announced = false
	_reset_all_idle_bot_arms(-1, 0.30)
	_exit_spectator_pov()
	_player_can_use_cards = false
	_exit_target_select_visuals()
	_set_active_bot_flag(-1)
	_emit_player_cards()
	player_controls_changed.emit(false, false, false)
	if bar_scene:
		bar_scene.set_duel_atmosphere(false)
		bar_scene.set_tension_light(false)
		bar_scene.detach_revolver_to_table_parent()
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
# ONLINE MULTIPLAYER MODE (PREDICTIVE SYNC + OPTIMISTIC LOCAL EXECUTION)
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
	_exit_spectator_pov()
	_exit_target_select_visuals()
	_clear_optimistic_state()
	_tremor_active = false
	_attached_bot = null
	_local_holding_gun = false
	_duel_announced = false
	_afk_active = false
	_emotes_seeded = false
	_seen_emote_seq.clear()
	_host_bot_thinking = false

	if sound_manager:
		sound_manager.stop_heartbeat()
	if bar_scene:
		bar_scene.hide_character_preview()
		bar_scene.set_duel_atmosphere(false)
		bar_scene.set_tension_light(false)
		bar_scene.detach_revolver_to_table_parent()
		if bar_scene.revolver:
			bar_scene.revolver.cancel_optimistic_spin()
			bar_scene.revolver.reset_cylinder_closed()
			_move_revolver_to(bar_scene.get_table_gun_transform(), 0.35)
	if table_camera:
		table_camera.set_tension_zoom(false)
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
		var ready_tag: String = " ✓" if bool(p.get("ready", false)) else ""
		specs.append({
			"player_id": str(p["id"]),
			"visual_seat": vs,
			"name": "%s%s" % [str(p["name"]), ready_tag],
			"appearance": int(p.get("appearance", 0)),
			"hat": int(p.get("hat", int(p.get("appearance", 0)) % 4)),
			"glasses": bool(p.get("glasses", false)),
			"coat": int(p.get("coat", int(p.get("appearance", 0)))),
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
					str(inp.get("target_id", "")),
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
	_exit_spectator_pov()
	_exit_target_select_visuals()
	_clear_optimistic_state()
	_tremor_active = false
	_attached_bot = null
	_local_holding_gun = false
	_duel_announced = false
	_afk_active = false
	_afk_remaining = AFK_TIMEOUT_SEC
	_afk_last_int_sec = -1
	_afk_triggered = false
	_host_bot_thinking = false
	is_match_running = running

	if sound_manager:
		sound_manager.stop_heartbeat()
	if bar_scene:
		bar_scene.hide_character_preview()
		bar_scene.set_duel_atmosphere(false)
		bar_scene.set_tension_light(false)
		bar_scene.detach_revolver_to_table_parent()
		if bar_scene.revolver:
			bar_scene.revolver.cancel_optimistic_spin()
			bar_scene.revolver.reset_cylinder_closed()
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
		"event_queue": null,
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


func _deal_random_hand(cards_on: bool, count: int) -> Array[int]:
	var out: Array[int] = []
	if not cards_on:
		return out
	for _i in range(mini(count, MAX_CARDS_COUNT)):
		out.append(_pick_random_card_type())
	return out


func host_start_online_match(room_data: Dictionary, settings_override: Dictionary = {}) -> bool:
	if not OnlineManager.is_in_room or not OnlineManager.is_host:
		return false

	var settings_raw: Variant = room_data.get("settings", {})
	var settings: Dictionary = (settings_raw as Dictionary).duplicate(true) if settings_raw is Dictionary else {}
	for k in settings_override.keys():
		settings[k] = settings_override[k]

	var r_mode: int = int(settings.get("rule_mode", RuleMode.BUCKSHOT))
	var esc_table: bool = false if r_mode == RuleMode.BUCKSHOT else bool(settings.get("escalating_table", true))
	var cards_on: bool = bool(settings.get("bar_cards_enabled", true))
	var fill_bots: bool = bool(settings.get("fill_bots", true))
	var max_seats: int = clampi(int(settings.get("max_seats", 4)), 2, 6)
	settings["max_seats"] = max_seats

	var active_humans: Array[Dictionary] = OnlineManager.get_active_players_sorted(room_data)
	var roster: Array[Dictionary] = []
	var used_coats: Array[int] = []

	for p in active_humans:
		if roster.size() >= max_seats:
			break
		var c_tone: int = clampi(int(p.get("coat", int(p.get("appearance", 0)))), 0, 5)
		var h_style: int = clampi(int(p.get("hat", c_tone % 4)), 0, 3)
		var g_on: bool = bool(p.get("glasses", h_style == 2))
		used_coats.append(c_tone)
		roster.append({
			"id": str(p["id"]),
			"seat_index": roster.size(),
			"name": str(p["name"]),
			"appearance": c_tone,
			"hat": h_style,
			"glasses": g_on,
			"coat": c_tone,
			"is_bot": false,
			"alive": true,
			"handcuffed": false,
			"dry_fires": 0,
			"cards": _deal_random_hand(cards_on, INITIAL_CARDS_COUNT),
		})

	if fill_bots:
		var bot_idx: int = 0
		while roster.size() < max_seats:
			var b_name: String = ONLINE_BOT_NAMES[bot_idx % ONLINE_BOT_NAMES.size()]
			var b_coat: int = bot_idx % NoirCharacter.COAT_TONES.size()
			for try_c in range(NoirCharacter.COAT_TONES.size()):
				var cand_c: int = (bot_idx + try_c) % NoirCharacter.COAT_TONES.size()
				if not used_coats.has(cand_c):
					b_coat = cand_c
					break
			used_coats.append(b_coat)
			var b_hat: int = bot_idx % 4
			roster.append({
				"id": "bot_%d" % bot_idx,
				"seat_index": roster.size(),
				"name": b_name,
				"appearance": b_coat,
				"hat": b_hat,
				"glasses": (b_hat == 2),
				"coat": b_coat,
				"is_bot": true,
				"alive": true,
				"handcuffed": false,
				"dry_fires": 0,
				"cards": _deal_random_hand(cards_on, INITIAL_CARDS_COUNT),
			})
			bot_idx += 1

	if roster.size() < 2:
		toast_requested.emit("Başlamak için en az 2 oyuncu gerekli (veya Botla Doldur'u aç).", "amber", 2.0)
		return false

	var init_bullets: int = _pick_buckshot_bullet_count(roster.size()) if r_mode == RuleMode.BUCKSHOT else clampi(int(settings.get("initial_bullets", 1)), 1, 3)
	var loaded: Array[int] = _pick_random_loaded_chambers(init_bullets)
	var init_chamber: int = (randi() % Revolver3D.CHAMBER_COUNT) if r_mode != RuleMode.SPIN_EVERY_TURN else 0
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
		"max_seats": max_seats,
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
	_online_room_data["settings"] = settings.duplicate(true)
	_online_room_data["game"] = _host_game_state.duplicate(true)
	_begin_new_online_match_local(new_match_id, true)

	OnlineManager.push_room_patch({
		"status": "playing",
		"match_id": new_match_id,
		"settings": settings.duplicate(true),
		"game": _host_game_state.duplicate(true),
		"input": null,
		"aim_preview": null,
		"event_seq": 1,
		"event_queue": {
			"e_1": {"seq": 1, "action": "match_start", "actor_id": OnlineManager.player_id, "target_id": ""}
		},
	})
	_enqueue_online_game_state(_host_game_state.duplicate(true))
	return true


func _host_push_state(status_override: String = "playing") -> void:
	var ev_raw: Variant = _host_game_state.get("last_event", {})
	var ev: Dictionary = ev_raw if ev_raw is Dictionary else {}
	var aid: int = int(_host_game_state.get("action_id", 0))
	OnlineManager.push_lightweight_event(
		str(ev.get("type", "state")),
		str(ev.get("actor_id", "")),
		str(ev.get("target_id", "")),
		aid
	)
	var patch: Dictionary = {
		"status": status_override,
		"game": _host_game_state.duplicate(true),
	}
	OnlineManager.push_room_patch(patch)
	_enqueue_online_game_state(_host_game_state.duplicate(true))


func _host_emit_turn_start(next_idx: int, is_extra_turn: bool = false) -> void:
	if not OnlineManager.is_host or not is_online_mode or not is_match_running:
		return
	var roster: Array = _host_game_state.get("roster", [])
	if next_idx < 0 or next_idx >= roster.size():
		return
	if not bool((roster[next_idx] as Dictionary).get("alive", false)):
		is_extra_turn = false
		next_idx = _get_next_alive_in_roster(roster, next_idx, int(_host_game_state.get("turn_direction", 1)))
		if next_idx < 0:
			return

	var actor: Dictionary = roster[next_idx] as Dictionary

	# If next player is handcuffed (KELEPÇE), emit handcuff_skip and advance!
	if bool(actor.get("handcuffed", false)):
		actor["handcuffed"] = false
		roster[next_idx] = actor
		_host_game_state["roster"] = roster
		var aid_skip: int = int(_host_game_state.get("action_id", 0)) + 1
		_host_game_state["action_id"] = aid_skip
		_host_game_state["phase"] = "animating"
		_host_game_state["current_turn_index"] = next_idx
		_host_game_state["last_event"] = {
			"action_id": aid_skip,
			"type": "handcuff_skip",
			"actor_index": next_idx,
			"actor_id": str(actor.get("id", "")),
			"actor_name": str(actor.get("name", "Oyuncu")),
		}
		_host_push_state("playing")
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

	_host_game_state["last_event"] = {
		"action_id": aid,
		"type": "turn_start",
		"actor_index": next_idx,
		"actor_id": str(actor.get("id", "")),
		"actor_name": str(actor.get("name", "Oyuncu")),
		"extra_turn": is_extra_turn,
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


func _start_optimistic_local_feedback(action_type: String, target_id: String) -> void:
	# Optimistic Local Execution: instant animations & sound on local press without waiting for network RTT!
	if action_type == "spin":
		_optimistic_spin_active = true
		if bar_scene and bar_scene.revolver:
			bar_scene.revolver.begin_optimistic_spin()
		if sound_manager:
			sound_manager.play_cylinder_spin(1.0)
	elif action_type == "pull":
		_optimistic_aim_active = true
		_optimistic_aim_target_id = target_id
		var is_self: bool = (target_id.is_empty() or target_id == OnlineManager.player_id)
		var tgt_idx: int = local_player_index if is_self else _find_player_index_by_id(target_id)
		if bar_scene and bar_scene.revolver:
			if is_self:
				_move_revolver_to(bar_scene.get_player_gun_aim_transform(), 0.26, true)
			else:
				_move_revolver_to(bar_scene.get_player_aim_at_target_transform(_get_target_head_world_pos(tgt_idx)), 0.28, true)
			bar_scene.revolver.cock_hammer()
			bar_scene.set_tension_light(true)
		if sound_manager:
			sound_manager.play_hammer_cock()
			sound_manager.start_heartbeat()
		if table_camera:
			if not is_self and tgt_idx >= 0:
				table_camera.focus_bot(_get_target_head_world_pos(tgt_idx))
			table_camera.set_tension_zoom(true)
		tension_vignette_changed.emit(true)
	elif action_type == "card":
		if sound_manager:
			sound_manager.play_card_use()


func _rollback_optimistic_feedback() -> void:
	if _optimistic_spin_active and bar_scene and bar_scene.revolver:
		bar_scene.revolver.cancel_optimistic_spin()
	if _optimistic_aim_active:
		if bar_scene:
			bar_scene.set_tension_light(false)
			_move_revolver_to(bar_scene.get_player_gun_hold_transform(), 0.24, true)
		if table_camera:
			table_camera.set_tension_zoom(false)
			table_camera.focus_player_turn()
		if sound_manager:
			sound_manager.stop_heartbeat()
		tension_vignette_changed.emit(false)
	_clear_optimistic_state()


func _send_online_player_action(action_type: String, card_slot: int, target_id: String = "") -> void:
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

	# Local pre-checks for KELEPÇE & FISILTI so we don't optimistically send invalid actions
	if action_type == "card" and local_player_index >= 0 and local_player_index < players.size():
		var local_cards: Array = players[local_player_index].get("cards", [])
		if card_slot >= 0 and card_slot < local_cards.size():
			var pre_ctype: int = int(local_cards[card_slot])
			if pre_ctype == CardType.HANDCUFFS:
				var next_i: int = _get_next_alive_index(current_turn_index)
				if next_i >= 0 and bool(players[next_i].get("handcuffed", false)):
					toast_requested.emit("%s zaten kelepçeli!" % str(players[next_i]["name"]), "amber", 1.1)
					return
			elif pre_ctype == CardType.WHISPER:
				var rem_pre: int = Revolver3D.CHAMBER_COUNT if rule_mode == RuleMode.SPIN_EVERY_TURN else remaining_chambers_in_round
				if rem_pre <= 1:
					toast_requested.emit("Fısıltı için ileride başka yuva kalmadı!", "amber", 1.25)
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
		_host_handle_action(OnlineManager.player_id, action_type, card_slot, target_id, false)
	else:
		# Guest: kick off instant Optimistic Local Execution while sending over REST!
		_start_optimistic_local_feedback(action_type, target_id)
		OnlineManager.send_player_input(
			_online_match_id,
			sent_token,
			action_type,
			card_slot,
			target_id,
			func(ok: bool) -> void:
				if not ok and is_online_mode and is_match_running and _online_phase == "waiting_input" and _online_turn_token == sent_token:
					_rollback_optimistic_feedback()
					_waiting_for_player_spin = prev_spin
					_waiting_for_player_pull = prev_pull
					_player_can_use_cards = prev_cards
					_emit_player_cards()
					player_controls_changed.emit(prev_spin, prev_pull, rule_mode == RuleMode.SPIN_EVERY_TURN)
					toast_requested.emit("Hamle gönderilemedi, tekrar dene.", "red", 1.3)
		)


func _count_alive_in_roster(roster: Array) -> int:
	var c: int = 0
	for item in roster:
		if bool((item as Dictionary).get("alive", false)):
			c += 1
	return c


func _host_handle_action(actor_id: String, action_type: String, card_slot: int, target_id: String = "", auto_afk: bool = false) -> void:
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
	var dir_val: int = int(_host_game_state.get("turn_direction", 1))

	if action_type == "card":
		if not cards_on:
			return
		var raw_cards: Variant = actor.get("cards", [])
		var c_arr: Array = raw_cards if raw_cards is Array else []
		if card_slot < 0 or card_slot >= c_arr.size():
			return
		var ctype: int = int(c_arr[card_slot])

		if ctype == CardType.HANDCUFFS:
			var next_idx: int = _get_next_alive_in_roster(roster, active_idx, dir_val)
			if next_idx < 0 or next_idx == active_idx:
				return
			var next_p: Dictionary = roster[next_idx] as Dictionary
			if bool(next_p.get("handcuffed", false)):
				return
			c_arr.remove_at(card_slot)
			actor["cards"] = c_arr
			roster[active_idx] = actor
			next_p["handcuffed"] = true
			roster[next_idx] = next_p
			_host_game_state["roster"] = roster
			var aid_h: int = int(_host_game_state.get("action_id", 0)) + 1
			var tok_h: int = int(_host_game_state.get("turn_token", 0)) + 1
			_host_game_state["action_id"] = aid_h
			_host_game_state["turn_token"] = tok_h
			_host_game_state["phase"] = "waiting_input"
			_host_game_state["last_event"] = {
				"action_id": aid_h,
				"type": "card_handcuffs",
				"actor_index": active_idx,
				"actor_id": actor_id,
				"actor_name": actor_name,
				"target_index": next_idx,
				"target_id": str(next_p.get("id", "")),
				"target_name": str(next_p.get("name", "Oyuncu")),
			}
			_host_push_state("playing")
			return
		elif ctype == CardType.THIEF:
			var vic_idx: int = -1
			for ri in range(roster.size()):
				var rp: Dictionary = roster[ri] as Dictionary
				if ri != active_idx and str(rp.get("id", "")) == target_id and bool(rp.get("alive", false)):
					var vc_raw: Variant = rp.get("cards", [])
					if vc_raw is Array and not (vc_raw as Array).is_empty():
						vic_idx = ri
						break
			if vic_idx < 0:
				return
			var victim: Dictionary = roster[vic_idx] as Dictionary
			var v_cards: Array = victim.get("cards", [])
			c_arr.remove_at(card_slot)
			var steal_i: int = randi() % v_cards.size()
			var stolen_c: int = int(v_cards[steal_i])
			v_cards.remove_at(steal_i)
			c_arr.append(stolen_c)
			actor["cards"] = c_arr
			victim["cards"] = v_cards
			roster[active_idx] = actor
			roster[vic_idx] = victim
			_host_game_state["roster"] = roster
			var aid_t: int = int(_host_game_state.get("action_id", 0)) + 1
			var tok_t: int = int(_host_game_state.get("turn_token", 0)) + 1
			_host_game_state["action_id"] = aid_t
			_host_game_state["turn_token"] = tok_t
			_host_game_state["phase"] = "waiting_input"
			_host_game_state["last_event"] = {
				"action_id": aid_t,
				"type": "card_thief",
				"actor_index": active_idx,
				"actor_id": actor_id,
				"actor_name": actor_name,
				"target_index": vic_idx,
				"target_id": str(victim.get("id", "")),
				"target_name": str(victim.get("name", "Oyuncu")),
			}
			_host_push_state("playing")
			return
		elif ctype == CardType.WHISPER:
			var rem_chk: int = Revolver3D.CHAMBER_COUNT if r_mode == RuleMode.SPIN_EVERY_TURN else int(_host_game_state.get("remaining_chambers", 6))
			if rem_chk <= 1:
				return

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
		elif ctype == CardType.BEER:
			var was_loaded: bool = loaded.has(cur_chamber)
			if was_loaded:
				loaded.erase(cur_chamber)
			var next_ch: int = (cur_chamber + 1) % Revolver3D.CHAMBER_COUNT
			if r_mode == RuleMode.BUCKSHOT or r_mode == RuleMode.NO_RESPIN_ESCALATING:
				_host_game_state["remaining_chambers"] = maxi(0, int(_host_game_state.get("remaining_chambers", 6)) - 1)
			var auto_reloaded: bool = false
			if loaded.is_empty() or (r_mode == RuleMode.BUCKSHOT and int(_host_game_state.get("remaining_chambers", 0)) <= 0):
				var nxt_r: int = int(_host_game_state.get("round_number", 1)) + 1
				_host_game_state["round_number"] = nxt_r
				var r_cnt: int = _pick_buckshot_bullet_count(_count_alive_in_roster(roster)) if r_mode == RuleMode.BUCKSHOT else init_bullets
				loaded = _pick_random_loaded_chambers(r_cnt)
				next_ch = (randi() % Revolver3D.CHAMBER_COUNT) if r_mode != RuleMode.SPIN_EVERY_TURN else 0
				_host_game_state["remaining_chambers"] = Revolver3D.CHAMBER_COUNT
				if cards_on:
					for i in range(roster.size()):
						var rd_b: Dictionary = roster[i] as Dictionary
						if bool(rd_b.get("alive", false)):
							var rc_raw_b: Variant = rd_b.get("cards", [])
							var rc_b: Array = rc_raw_b if rc_raw_b is Array else []
							if rc_b.size() < MAX_CARDS_COUNT:
								rc_b.append(_pick_random_card_type())
								rd_b["cards"] = rc_b
								roster[i] = rd_b
					_host_game_state["roster"] = roster
				auto_reloaded = true
			_host_game_state["loaded_chambers"] = loaded
			_host_game_state["current_chamber"] = next_ch
			_host_game_state["phase"] = "waiting_input"
			_host_game_state["last_event"] = {
				"action_id": aid,
				"type": "card_beer",
				"actor_index": active_idx,
				"actor_id": actor_id,
				"actor_name": actor_name,
				"ejected_loaded": was_loaded,
				"auto_reloaded": auto_reloaded,
			}
		elif ctype == CardType.INVERTER:
			if loaded.has(cur_chamber):
				loaded.erase(cur_chamber)
			else:
				loaded.append(cur_chamber)
			_host_game_state["loaded_chambers"] = loaded
			_host_game_state["phase"] = "waiting_input"
			_host_game_state["last_event"] = {
				"action_id": aid,
				"type": "card_inverter",
				"actor_index": active_idx,
				"actor_id": actor_id,
				"actor_name": actor_name,
			}
		elif ctype == CardType.SHUFFLE:
			var rem_s: int = Revolver3D.CHAMBER_COUNT if r_mode == RuleMode.SPIN_EVERY_TURN else clampi(int(_host_game_state.get("remaining_chambers", 6)), 1, Revolver3D.CHAMBER_COUNT)
			var active_slots: Array[int] = []
			var live_in_rem: int = 0
			for s in range(rem_s):
				var ch_i: int = (cur_chamber + s) % Revolver3D.CHAMBER_COUNT
				active_slots.append(ch_i)
				if loaded.has(ch_i):
					live_in_rem += 1
			live_in_rem = clampi(live_in_rem, 0, active_slots.size())
			var picked: Array[int] = active_slots.duplicate()
			picked.shuffle()
			var new_loaded_s: Array[int] = []
			for i in range(live_in_rem):
				new_loaded_s.append(picked[i])
			var target_ch_s: int = (randi() % Revolver3D.CHAMBER_COUNT) if r_mode == RuleMode.SPIN_EVERY_TURN else cur_chamber
			_host_game_state["loaded_chambers"] = new_loaded_s
			_host_game_state["current_chamber"] = target_ch_s
			_host_game_state["peeked_this_turn"] = false
			_host_game_state["phase"] = "waiting_input"
			_host_game_state["last_event"] = {
				"action_id": aid,
				"type": "card_shuffle",
				"actor_index": active_idx,
				"actor_id": actor_id,
				"actor_name": actor_name,
				"target_chamber": target_ch_s,
			}
		elif ctype == CardType.WHISPER:
			var rem_w: int = Revolver3D.CHAMBER_COUNT if r_mode == RuleMode.SPIN_EVERY_TURN else clampi(int(_host_game_state.get("remaining_chambers", 6)), 2, Revolver3D.CHAMBER_COUNT)
			var offset_w: int = randi_range(1, maxi(1, rem_w - 1))
			var future_ch: int = (cur_chamber + offset_w) % Revolver3D.CHAMBER_COUNT
			var future_loaded: bool = loaded.has(future_ch)
			_host_game_state["phase"] = "waiting_input"
			_host_game_state["last_event"] = {
				"action_id": aid,
				"type": "card_whisper",
				"actor_index": active_idx,
				"actor_id": actor_id,
				"actor_name": actor_name,
				"whisper_offset": offset_w,
				"whisper_loaded": future_loaded,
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

		# Resolve target player (default self if empty or invalid)
		var tgt_idx: int = active_idx
		if not target_id.is_empty() and target_id != actor_id:
			for ri in range(roster.size()):
				var rp: Dictionary = roster[ri] as Dictionary
				if str(rp.get("id", "")) == target_id and bool(rp.get("alive", false)):
					tgt_idx = ri
					break
		var tgt_dict: Dictionary = roster[tgt_idx] as Dictionary
		var resolved_target_id: String = str(tgt_dict.get("id", actor_id))
		var resolved_target_name: String = str(tgt_dict.get("name", actor_name))

		var loaded_before: Array[int] = loaded.duplicate()
		var fired_chamber: int = cur_chamber
		var is_live: bool = loaded.has(fired_chamber)
		var aid_p: int = int(_host_game_state.get("action_id", 0)) + 1
		_host_game_state["action_id"] = aid_p
		_host_game_state["phase"] = "animating"
		_afk_active = false

		if not is_live:
			actor["dry_fires"] = int(actor.get("dry_fires", 0)) + 1
			var extra_turn: bool = (r_mode == RuleMode.BUCKSHOT and tgt_idx == active_idx)
			var courage_card: bool = false
			if r_mode != RuleMode.BUCKSHOT and tgt_idx == active_idx and not auto_afk and cards_on and not peeked:
				var ac_raw: Variant = actor.get("cards", [])
				var ac: Array = ac_raw if ac_raw is Array else []
				if ac.size() < MAX_CARDS_COUNT:
					ac.append(_pick_random_card_type())
					actor["cards"] = ac
					courage_card = true
			roster[active_idx] = actor
			_host_game_state["roster"] = roster

			var dry_since_esc: int = int(_host_game_state.get("dry_fires_since_escalation", 0)) + 1
			if r_mode == RuleMode.BUCKSHOT or r_mode == RuleMode.NO_RESPIN_ESCALATING:
				_host_game_state["remaining_chambers"] = maxi(0, int(_host_game_state.get("remaining_chambers", 6)) - 1)
				_host_game_state["current_chamber"] = (fired_chamber + 1) % Revolver3D.CHAMBER_COUNT

			var round_reloaded_dry: bool = false
			var next_round_ch_dry: int = int(_host_game_state.get("current_chamber", 0))
			if r_mode == RuleMode.BUCKSHOT and (loaded.is_empty() or int(_host_game_state.get("remaining_chambers", 0)) <= 0):
				var nxt_rd: int = int(_host_game_state.get("round_number", 1)) + 1
				_host_game_state["round_number"] = nxt_rd
				_host_game_state["remaining_chambers"] = Revolver3D.CHAMBER_COUNT
				loaded = _pick_random_loaded_chambers(_pick_buckshot_bullet_count(_count_alive_in_roster(roster)))
				next_round_ch_dry = randi() % Revolver3D.CHAMBER_COUNT
				_host_game_state["loaded_chambers"] = loaded
				_host_game_state["current_chamber"] = next_round_ch_dry
				if cards_on:
					for i in range(roster.size()):
						var rdx: Dictionary = roster[i] as Dictionary
						if bool(rdx.get("alive", false)):
							var rcx_raw: Variant = rdx.get("cards", [])
							var rcx: Array = rcx_raw if rcx_raw is Array else []
							if rcx.size() < MAX_CARDS_COUNT:
								rcx.append(_pick_random_card_type())
								rdx["cards"] = rcx
								roster[i] = rdx
					_host_game_state["roster"] = roster
				round_reloaded_dry = true

			var escalated: bool = false
			var escalated_chamber: int = -1
			if esc_table and dry_since_esc >= 6:
				dry_since_esc = 0
				var empty_slots: Array[int] = []
				for s in range(Revolver3D.CHAMBER_COUNT):
					if not loaded.has(s):
						empty_slots.append(s)
				if empty_slots.size() > 1:
					empty_slots.shuffle()
					escalated_chamber = empty_slots[0]
					loaded.append(escalated_chamber)
					_host_game_state["loaded_chambers"] = loaded
					escalated = true
			_host_game_state["dry_fires_since_escalation"] = dry_since_esc

			var survive_react: String = ""
			if bool(tgt_dict.get("is_bot", false)) and randf() < 0.45:
				survive_react = BOT_SURVIVE_REACTIONS.pick_random()

			_host_game_state["last_event"] = {
				"action_id": aid_p,
				"type": "pull_dry",
				"actor_index": active_idx,
				"actor_id": actor_id,
				"actor_name": actor_name,
				"target_index": tgt_idx,
				"target_id": resolved_target_id,
				"target_name": resolved_target_name,
				"auto_afk": auto_afk,
				"auto_spun": auto_spun,
				"spin_chamber": spin_ch,
				"loaded_before": loaded_before,
				"fired_chamber": fired_chamber,
				"extra_turn": extra_turn,
				"reloaded_for_next_round": round_reloaded_dry,
				"next_round_initial_chamber": next_round_ch_dry,
				"escalated_bullet": escalated,
				"escalated_chamber": escalated_chamber,
				"courage_card": courage_card,
				"survive_reaction": survive_react,
			}
		else:
			# PURE ONE-SHOT INSTANT ELIMINATION!
			if r_mode == RuleMode.BUCKSHOT:
				loaded.erase(fired_chamber)
				_host_game_state["loaded_chambers"] = loaded
				_host_game_state["remaining_chambers"] = maxi(0, int(_host_game_state.get("remaining_chambers", 6)) - 1)
				_host_game_state["current_chamber"] = (fired_chamber + 1) % Revolver3D.CHAMBER_COUNT

			tgt_dict["alive"] = false
			tgt_dict["handcuffed"] = false
			tgt_dict["cards"] = []
			roster[tgt_idx] = tgt_dict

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
			var next_round_chamber: int = int(_host_game_state.get("current_chamber", 0))

			if match_over:
				if alive_indices.size() == 1:
					var wd: Dictionary = roster[alive_indices[0]] as Dictionary
					win_id = str(wd.get("id", ""))
					win_name = str(wd.get("name", "Bilinmiyor"))
				_host_game_state["winner_id"] = win_id
				_host_game_state["winner_name"] = win_name
			else:
				# After any elimination, reload a fresh round with balanced bullets + deal +1 card!
				var nr: int = int(_host_game_state.get("round_number", 1)) + 1
				_host_game_state["round_number"] = nr
				_host_game_state["dry_fires_since_escalation"] = 0
				_host_game_state["remaining_chambers"] = Revolver3D.CHAMBER_COUNT
				var r_cnt_live: int = _pick_buckshot_bullet_count(alive_indices.size()) if r_mode == RuleMode.BUCKSHOT else init_bullets
				var fresh_loaded: Array[int] = _pick_random_loaded_chambers(r_cnt_live)
				_host_game_state["loaded_chambers"] = fresh_loaded
				next_round_chamber = (randi() % Revolver3D.CHAMBER_COUNT) if r_mode != RuleMode.SPIN_EVERY_TURN else 0
				_host_game_state["current_chamber"] = next_round_chamber
				if cards_on:
					for i in range(roster.size()):
						var rd2: Dictionary = roster[i] as Dictionary
						if bool(rd2.get("alive", false)):
							var rc_raw: Variant = rd2.get("cards", [])
							var rc: Array = rc_raw if rc_raw is Array else []
							if rc.size() < MAX_CARDS_COUNT:
								rc.append(_pick_random_card_type())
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
				"target_index": tgt_idx,
				"target_id": resolved_target_id,
				"target_name": resolved_target_name,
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
	await get_tree().create_timer(0.50).timeout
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
	var bot_known_loaded: int = -1
	if bool(_host_game_state.get("bar_cards_enabled", true)):
		var bc_raw: Variant = bot.get("cards", [])
		var bc: Array = bc_raw if bc_raw is Array else []
		if not bc.is_empty():
			var w_idx: int = bc.find(CardType.WHISKEY)
			var th_idx: int = bc.find(CardType.THIEF)
			var h_idx: int = bc.find(CardType.HANDCUFFS)
			var b_idx: int = bc.find(CardType.BEER)
			var m_idx: int = bc.find(CardType.MAGNIFIER)
			var inv_idx: int = bc.find(CardType.INVERTER)
			var sh_idx: int = bc.find(CardType.SHUFFLE)
			var wh_idx: int = bc.find(CardType.WHISPER)
			if w_idx >= 0 and randf() < 0.16:
				_host_handle_action(bot_id, "card", w_idx, "", false)
				_host_bot_thinking = false
				return
			elif th_idx >= 0 and randf() < 0.34:
				var steal_targets: Array[String] = []
				for ri in range(roster.size()):
					if ri == active_idx:
						continue
					var rp: Dictionary = roster[ri] as Dictionary
					var vc_r: Variant = rp.get("cards", [])
					if bool(rp.get("alive", false)) and vc_r is Array and not (vc_r as Array).is_empty():
						steal_targets.append(str(rp.get("id", "")))
				if not steal_targets.is_empty():
					_host_handle_action(bot_id, "card", th_idx, steal_targets.pick_random(), false)
					await _wait_until_online_idle(gen)
					await get_tree().create_timer(0.28).timeout
			elif h_idx >= 0 and randf() < 0.25:
				var nxt_i: int = _get_next_alive_in_roster(roster, active_idx, int(_host_game_state.get("turn_direction", 1)))
				if nxt_i >= 0 and nxt_i != active_idx and not bool((roster[nxt_i] as Dictionary).get("handcuffed", false)):
					_host_handle_action(bot_id, "card", h_idx, "", false)
					await _wait_until_online_idle(gen)
					await get_tree().create_timer(0.28).timeout
			elif b_idx >= 0 and randf() < 0.24:
				_host_handle_action(bot_id, "card", b_idx, "", false)
				await _wait_until_online_idle(gen)
				await get_tree().create_timer(0.28).timeout
			elif m_idx >= 0 and randf() < 0.42:
				_host_handle_action(bot_id, "card", m_idx, "", false)
				await _wait_until_online_idle(gen)
				var loaded: Array[int] = _array_to_int_array(_host_game_state.get("loaded_chambers", []))
				bot_known_loaded = 1 if loaded.has(int(_host_game_state.get("current_chamber", 0))) else 0
				skip_spin = true
				await get_tree().create_timer(0.28).timeout
			elif inv_idx >= 0 and randf() < 0.24:
				_host_handle_action(bot_id, "card", inv_idx, "", false)
				await _wait_until_online_idle(gen)
				if bot_known_loaded >= 0:
					bot_known_loaded = 1 - bot_known_loaded
				await get_tree().create_timer(0.28).timeout
			elif sh_idx >= 0 and bot_known_loaded == -1 and randf() < 0.22:
				_host_handle_action(bot_id, "card", sh_idx, "", false)
				await _wait_until_online_idle(gen)
				await get_tree().create_timer(0.28).timeout
			elif wh_idx >= 0 and randf() < 0.28:
				var rem_bw: int = Revolver3D.CHAMBER_COUNT if int(_host_game_state.get("rule_mode", 0)) == RuleMode.SPIN_EVERY_TURN else int(_host_game_state.get("remaining_chambers", 6))
				if rem_bw > 1:
					_host_handle_action(bot_id, "card", wh_idx, "", false)
					await _wait_until_online_idle(gen)
					await get_tree().create_timer(0.28).timeout

	if gen != _match_gen or not is_match_running or str(_host_game_state.get("phase", "")) != "waiting_input":
		_host_bot_thinking = false
		return
	var cur_idx_check: int = int(_host_game_state.get("current_turn_index", -1))
	if cur_idx_check != active_idx or my_token > int(_host_game_state.get("turn_token", 0)):
		_host_bot_thinking = false
		return

	if int(_host_game_state.get("rule_mode", 0)) == RuleMode.SPIN_EVERY_TURN and not skip_spin:
		_host_handle_action(bot_id, "spin", -1, "", false)
		await _wait_until_online_idle(gen)
		await get_tree().create_timer(0.22).timeout

	if gen != _match_gen or not is_match_running or str(_host_game_state.get("phase", "")) != "waiting_input":
		_host_bot_thinking = false
		return
	if int(_host_game_state.get("current_turn_index", -1)) != active_idx:
		_host_bot_thinking = false
		return

	# Bot picks target: self or another alive opponent
	var chosen_target_id: String = bot_id
	var alive_others: Array[String] = []
	var latest_roster: Array = _host_game_state.get("roster", [])
	for ri in range(latest_roster.size()):
		var rp: Dictionary = latest_roster[ri] as Dictionary
		if ri != active_idx and bool(rp.get("alive", false)):
			alive_others.append(str(rp.get("id", "")))
	if not alive_others.is_empty():
		if bot_known_loaded == 1:
			chosen_target_id = alive_others.pick_random()
		elif bot_known_loaded == 0:
			chosen_target_id = bot_id
		elif randf() < 0.42:
			chosen_target_id = alive_others.pick_random()

	_host_handle_action(bot_id, "pull", -1, chosen_target_id, false)
	_host_bot_thinking = false


func _wait_until_online_idle(gen: int) -> void:
	while (_online_anim_busy or not _online_game_queue.is_empty()) and gen == _match_gen:
		await get_tree().create_timer(0.06).timeout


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
		var app: int = int(rd.get("appearance", 0))
		specs.append({
			"player_id": str(rd.get("id", "")),
			"visual_seat": vs,
			"name": str(rd.get("name", "Oyuncu")),
			"appearance": app,
			"hat": int(rd.get("hat", app % 4)),
			"glasses": bool(rd.get("glasses", (app % 4) == 2)),
			"coat": int(rd.get("coat", app)),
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
		var app: int = int(rd.get("appearance", 0))
		players.append({
			"id": pid,
			"seat_index": i,
			"name": str(rd.get("name", "Oyuncu")),
			"is_bot": bool(rd.get("is_bot", false)),
			"alive": bool(rd.get("alive", true)),
			"handcuffed": bool(rd.get("handcuffed", false)),
			"dry_fires": int(rd.get("dry_fires", 0)),
			"cards": cards_copy,
			"appearance": app,
			"hat": int(rd.get("hat", app % 4)),
			"glasses": bool(rd.get("glasses", (app % 4) == 2)),
			"coat": int(rd.get("coat", app)),
			"character": ch,
		})


func _set_online_local_controls_for_phase() -> void:
	if _online_phase != "waiting_input" or current_turn_index != local_player_index:
		_exit_target_select_visuals()
		_waiting_for_player_spin = false
		_waiting_for_player_pull = false
		_player_can_use_cards = false
		_emit_player_cards()
		player_controls_changed.emit(false, false, false)
		return
	if local_player_index < 0 or local_player_index >= players.size() or not bool(players[local_player_index]["alive"]):
		_exit_target_select_visuals()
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

	rule_mode = int(game_dict.get("rule_mode", RuleMode.BUCKSHOT)) as RuleMode
	initial_bullets = clampi(int(game_dict.get("initial_bullets", 2)), 1, 5)
	escalating_table = bool(game_dict.get("escalating_table", false))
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
	var ev_actor_id: String = str(ev.get("actor_id", ""))
	var actor_idx: int = _find_player_index_by_id(ev_actor_id)
	if actor_idx < 0:
		actor_idx = int(ev.get("actor_index", current_turn_index))
	var actor_name: String = str(players[actor_idx]["name"]) if (actor_idx >= 0 and actor_idx < players.size()) else str(ev.get("actor_name", "Oyuncu"))

	var ev_target_id: String = str(ev.get("target_id", ""))
	var target_idx: int = _find_player_index_by_id(ev_target_id)
	if target_idx < 0:
		target_idx = int(ev.get("target_index", actor_idx))
	var target_name: String = str(players[target_idx]["name"]) if (target_idx >= 0 and target_idx < players.size()) else str(ev.get("target_name", actor_name))

	var is_local_actor: bool = (actor_idx == local_player_index)
	var is_local_target: bool = (target_idx == local_player_index)
	var is_self_shot: bool = (target_idx == actor_idx)

	var actor_ch: NoirCharacter = null
	if actor_idx >= 0 and actor_idx < players.size():
		actor_ch = players[actor_idx].get("character", null) as NoirCharacter
	var target_ch: NoirCharacter = null
	if target_idx >= 0 and target_idx < players.size():
		target_ch = players[target_idx].get("character", null) as NoirCharacter

	match ev_type:
		"match_start":
			is_match_running = true
			_duel_announced = false
			_local_holding_gun = false
			_exit_spectator_pov()
			_clear_optimistic_state()
			for p in players:
				var ch_reset: NoirCharacter = p.get("character", null) as NoirCharacter
				if ch_reset and is_instance_valid(ch_reset):
					ch_reset.reset_pose()
			var loaded_init: Array[int] = _array_to_int_array(game_dict.get("loaded_chambers", []))
			var init_ch: int = int(ev.get("initial_chamber", 0))
			if bar_scene and bar_scene.revolver:
				bar_scene.set_duel_atmosphere(false)
				bar_scene.detach_revolver_to_table_parent()
				bar_scene.revolver.reset_cylinder_closed()
				bar_scene.revolver.sync_chamber_state(loaded_init, 0 if rule_mode == RuleMode.NO_RESPIN_ESCALATING else init_ch)
				_move_revolver_to(bar_scene.get_table_gun_transform(), 0.25)
			if table_camera:
				table_camera.focus_table_overview()
			spectator_mode_changed.emit(false)
			_emit_player_cards()
			_emit_snapshot()
			var m_label: String = "BUCKSHOT MODU • TEK MERMİ!"
			if rule_mode == RuleMode.SPIN_EVERY_TURN:
				m_label = "HER TURDA ÇEVİR • %d MERMİ" % initial_bullets
			elif rule_mode == RuleMode.NO_RESPIN_ESCALATING:
				m_label = "ARTAN GERİLİM • %d MERMİ" % initial_bullets
			toast_requested.emit(m_label, "amber", 1.35)
			if rule_mode == RuleMode.BUCKSHOT:
				shell_sequence_requested.emit(loaded_init.size(), Revolver3D.CHAMBER_COUNT - loaded_init.size(), 2.0)
				await get_tree().create_timer(0.85).timeout
				if gen != _match_gen:
					_online_anim_busy = false
					return
			await _play_cinematic_reload(loaded_init, loaded_init, init_ch, false, false, gen)
			if gen != _match_gen:
				_online_anim_busy = false
				return
			_check_final_duel_atmosphere()
			if OnlineManager.is_host:
				await get_tree().create_timer(0.16).timeout
				if gen == _match_gen and is_match_running:
					_host_emit_turn_start(0, false)

		"handcuff_skip":
			_reset_all_idle_bot_arms(-1, 0.26)
			if bar_scene and _local_holding_gun:
				_move_revolver_to(bar_scene.get_table_gun_transform(), 0.26, false)
			_emit_snapshot()
			toast_requested.emit("%s KELEPÇELİ — TURU PAS GEÇTİ!" % actor_name.to_upper(), "amber", 1.15)
			await get_tree().create_timer(0.82).timeout
			if gen != _match_gen:
				_online_anim_busy = false
				return
			if OnlineManager.is_host:
				var nxt_hc: int = _get_next_alive_in_roster(_host_game_state.get("roster", []), current_turn_index, turn_direction)
				_host_emit_turn_start(nxt_hc, false)

		"turn_start":
			var is_extra: bool = bool(ev.get("extra_turn", false))
			_clear_optimistic_state()
			_reset_all_idle_bot_arms(current_turn_index if is_extra else -1, 0.26)
			_set_active_bot_flag(current_turn_index)
			_update_all_head_tracking(_get_target_head_world_pos(current_turn_index), current_turn_index)
			_emit_snapshot()
			clear_toast_requested.emit()

			var active_is_bot: bool = false
			if current_turn_index >= 0 and current_turn_index < players.size():
				active_is_bot = bool(players[current_turn_index]["is_bot"])

			if is_local_actor:
				_waiting_for_player_spin = false
				_waiting_for_player_pull = false
				_player_can_use_cards = false
				_emit_player_cards()
				player_controls_changed.emit(false, false, rule_mode == RuleMode.SPIN_EVERY_TURN)
				if table_camera and not _is_local_spectating:
					table_camera.focus_player_turn()
				if is_extra and _local_holding_gun:
					# Extra turn: gun & FPS hand stayed raised in ready hold — no pickup delay!
					toast_requested.emit("EKSTRA TUR SENİN!", "green", 0.90)
				else:
					if bar_scene:
						_move_revolver_to(bar_scene.get_player_gun_hold_transform(), 0.36, true)
					toast_requested.emit("SIRA SENDE", "amber", 0.90)
					await get_tree().create_timer(0.36).timeout
					if gen != _match_gen:
						_online_anim_busy = false
						return
				_set_online_local_controls_for_phase()
			else:
				_set_online_local_controls_for_phase()
				if is_extra and actor_ch and is_instance_valid(actor_ch) and bar_scene and bar_scene.is_revolver_in_socket(actor_ch):
					# Extra turn for remote/bot: keep gun locked in WeaponSocket!
					_attached_bot = actor_ch
					actor_ch.set_arm_pose(NoirCharacter.ArmPose.HOLD_GUN, 0.22)
				else:
					_attached_bot = null
					if bar_scene:
						_move_revolver_to(bar_scene.get_table_gun_transform(), 0.24, false)
				_update_camera_for_active_turn(current_turn_index, actor_ch)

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

		"card_handcuffs":
			if sound_manager and (not is_local_actor or OnlineManager.is_host):
				sound_manager.play_card_use()
			_emit_snapshot()
			toast_requested.emit("KELEPÇE! %s 1 TUR KİLİTLENDİ!" % target_name.to_upper(), "amber", 1.35)
			if is_local_actor:
				_set_online_local_controls_for_phase()
			_reset_afk_if_human()

		"card_thief":
			if sound_manager and (not is_local_actor or OnlineManager.is_host):
				sound_manager.play_card_use()
			_emit_player_cards()
			_emit_snapshot()
			toast_requested.emit("%s, %s'den kart çaldı!" % [actor_name, target_name], "amber", 1.50)
			if is_local_actor:
				_set_online_local_controls_for_phase()
			_reset_afk_if_human()

		"card_whiskey":
			_afk_active = false
			afk_timer_updated.emit(false, 0, false)
			_waiting_for_player_spin = false
			_waiting_for_player_pull = false
			_player_can_use_cards = false
			player_controls_changed.emit(false, false, false)
			_emit_player_cards()
			if sound_manager and (not is_local_actor or OnlineManager.is_host):
				sound_manager.play_card_use()
			if is_local_actor:
				toast_requested.emit("VİSKİ! SIRANI PAS GEÇTİN", "amber", 1.15)
			else:
				toast_requested.emit("%s VİSKİ ile pas geçti!" % actor_name, "amber", 1.15)
				if actor_ch and is_instance_valid(actor_ch):
					actor_ch.ensure_arm_rest(0.28)
					actor_ch.show_emote("Pas geçiyorum.", 1.5)
			if bar_scene:
				_move_revolver_to(bar_scene.get_table_gun_transform(), 0.30, false)
			await get_tree().create_timer(0.68).timeout
			if gen != _match_gen:
				_online_anim_busy = false
				return
			if OnlineManager.is_host:
				await get_tree().create_timer(0.14).timeout
				if gen == _match_gen and is_match_running:
					var nxt_w: int = _get_next_alive_in_roster(_host_game_state.get("roster", []), current_turn_index, turn_direction)
					_host_emit_turn_start(nxt_w, false)

		"card_magnifier":
			if sound_manager and (not is_local_actor or OnlineManager.is_host):
				sound_manager.play_card_use()
			if is_local_actor:
				var is_l: bool = bool(ev.get("peek_loaded", false))
				if is_l:
					toast_requested.emit("BÜYÜTEÇ (GİZLİ): YUVA DOLU! (Başkasına sıkabilirsin)", "red", 2.0)
				else:
					toast_requested.emit("BÜYÜTEÇ (GİZLİ): YUVA BOŞ! (Kendine sık = Ekstra Tur!)" if rule_mode == RuleMode.BUCKSHOT else "BÜYÜTEÇ (GİZLİ): YUVA BOŞ! (Çevirmeden sıkabilirsin)", "green", 2.0)
				_set_online_local_controls_for_phase()
			else:
				toast_requested.emit("%s BÜYÜTEÇ ile yuvaya baktı..." % actor_name, "amber", 1.1)
			_reset_afk_if_human()

		"card_beer":
			if sound_manager:
				if not is_local_actor or OnlineManager.is_host:
					sound_manager.play_card_use()
				sound_manager.play_reload()
			var beer_loaded: Array[int] = _array_to_int_array(game_dict.get("loaded_chambers", []))
			if bar_scene and bar_scene.revolver:
				bar_scene.revolver.sync_chamber_state(beer_loaded, int(game_dict.get("current_chamber", 0)))
			_emit_snapshot()
			if bool(ev.get("ejected_loaded", false)):
				toast_requested.emit("%s BİRA ile DOLU mermi attı!" % actor_name, "green", 1.45)
			else:
				toast_requested.emit("%s BİRA ile BOŞ mermi attı!" % actor_name, "amber", 1.3)
			if bool(ev.get("auto_reloaded", false)):
				toast_requested.emit("SİLİNDİR BOŞALDI • TUR %d BAŞLIYOR!" % round_number, "amber", 1.55)
				if rule_mode == RuleMode.BUCKSHOT:
					shell_sequence_requested.emit(beer_loaded.size(), Revolver3D.CHAMBER_COUNT - beer_loaded.size(), 2.0)
				await _play_cinematic_reload(beer_loaded, beer_loaded, int(game_dict.get("current_chamber", 0)), false, false, gen)
				if gen != _match_gen:
					_online_anim_busy = false
					return
				if is_local_actor:
					if table_camera and not _is_local_spectating:
						table_camera.focus_player_turn()
					if bar_scene:
						_move_revolver_to(bar_scene.get_player_gun_hold_transform(), 0.28, true)
				else:
					_update_camera_for_active_turn(actor_idx, actor_ch)
			if is_local_actor:
				_set_online_local_controls_for_phase()
			_reset_afk_if_human()

		"card_inverter":
			if sound_manager and (not is_local_actor or OnlineManager.is_host):
				sound_manager.play_card_use()
			if bar_scene and bar_scene.revolver:
				bar_scene.revolver.sync_chamber_state(_array_to_int_array(game_dict.get("loaded_chambers", [])), int(game_dict.get("current_chamber", 0)))
			toast_requested.emit("%s DEĞİŞTİRİCİ kullandı!" % actor_name, "amber", 1.35)
			if is_local_actor:
				_set_online_local_controls_for_phase()
			_reset_afk_if_human()

		"card_shuffle":
			if sound_manager and (not is_local_actor or OnlineManager.is_host):
				sound_manager.play_card_use()
			toast_requested.emit("%s KARIŞTIR oynadı — SİLİNDİR ÇEVRİLDİ!" % actor_name, "amber", 1.45)
			var sh_loaded: Array[int] = _array_to_int_array(game_dict.get("loaded_chambers", []))
			var sh_tgt: int = int(ev.get("target_chamber", int(game_dict.get("current_chamber", 0))))
			if bar_scene and bar_scene.revolver:
				bar_scene.revolver.sync_chamber_state(sh_loaded, bar_scene.revolver.current_chamber)
				if sound_manager:
					sound_manager.play_cylinder_spin(0.90)
				bar_scene.revolver.spin_cylinder(2, sh_tgt)
				await bar_scene.revolver.spin_finished
				if gen != _match_gen:
					_online_anim_busy = false
					return
			_emit_snapshot()
			if is_local_actor:
				_set_online_local_controls_for_phase()
			_reset_afk_if_human()

		"card_whisper":
			if sound_manager and (not is_local_actor or OnlineManager.is_host):
				sound_manager.play_card_use()
			if is_local_actor:
				var w_off: int = int(ev.get("whisper_offset", 1))
				var w_loaded: bool = bool(ev.get("whisper_loaded", false))
				toast_requested.emit(
					"FISILTI (GİZLİ): %d. sonraki yuva %s!" % [w_off, "DOLU!" if w_loaded else "BOŞ!"],
					"red" if w_loaded else "green",
					2.35
				)
				_set_online_local_controls_for_phase()
			else:
				toast_requested.emit("%s gizli bir FISILTI dinledi..." % actor_name, "amber", 1.2)
				if actor_ch and is_instance_valid(actor_ch):
					actor_ch.show_emote("Hmm, anlaşıldı...", 1.4)
			_reset_afk_if_human()

		"spin":
			_waiting_for_player_spin = false
			_waiting_for_player_pull = false
			_player_can_use_cards = false
			_emit_player_cards()
			player_controls_changed.emit(false, false, true)
			var tgt_ch: int = int(ev.get("target_chamber", 0))
			if is_local_actor and _optimistic_spin_active and bar_scene and bar_scene.revolver:
				# Smoothly finish our already-running optimistic spin right onto the authoritative chamber!
				_optimistic_spin_active = false
				bar_scene.revolver.finish_optimistic_spin(tgt_ch)
				await bar_scene.revolver.spin_finished
				if gen != _match_gen:
					_online_anim_busy = false
					return
			else:
				_optimistic_spin_active = false
				if not is_local_actor and actor_ch and is_instance_valid(actor_ch):
					_update_camera_for_active_turn(actor_idx, actor_ch)
					if not _ensure_bot_holds_revolver(actor_ch, 0.26):
						await get_tree().create_timer(0.30).timeout
						if gen != _match_gen:
							_online_anim_busy = false
							return
				if bar_scene and bar_scene.revolver:
					if sound_manager:
						sound_manager.play_cylinder_spin(1.05)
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
			_exit_target_select_visuals()
			_waiting_for_player_spin = false
			_waiting_for_player_pull = false
			_player_can_use_cards = false
			_emit_player_cards()
			player_controls_changed.emit(false, false, rule_mode == RuleMode.SPIN_EVERY_TURN)

			if bool(ev.get("auto_afk", false)):
				toast_requested.emit("%s süresi doldu — otomatik tetik!" % actor_name, "amber", 1.0)

			if is_local_actor:
				var already_aiming: bool = _optimistic_aim_active
				_optimistic_aim_active = false
				if bool(ev.get("auto_spun", false)) and bar_scene and bar_scene.revolver:
					if sound_manager:
						sound_manager.play_cylinder_spin(0.85)
					bar_scene.revolver.spin_cylinder(2, int(ev.get("spin_chamber", 0)))
					await bar_scene.revolver.spin_finished
					if gen != _match_gen:
						_online_anim_busy = false
						return
				if not already_aiming:
					if bar_scene and bar_scene.revolver:
						if is_self_shot:
							_move_revolver_to(bar_scene.get_player_gun_aim_transform(), 0.26, true)
						else:
							_move_revolver_to(bar_scene.get_player_aim_at_target_transform(_get_target_head_world_pos(target_idx)), 0.28, true)
						bar_scene.revolver.cock_hammer()
						bar_scene.set_tension_light(true)
					if sound_manager:
						sound_manager.play_hammer_cock()
						sound_manager.start_heartbeat()
					if table_camera and not _is_local_spectating:
						if not is_self_shot:
							table_camera.focus_bot(_get_target_head_world_pos(target_idx))
						table_camera.set_tension_zoom(true)
					tension_vignette_changed.emit(true)
					await get_tree().create_timer(0.28).timeout
					if gen != _match_gen:
						_online_anim_busy = false
						return
				if bar_scene and bar_scene.revolver:
					_tremor_base_transform = bar_scene.revolver.global_transform
					_tremor_active = true
				await get_tree().create_timer(0.28 if already_aiming else 0.56).timeout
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
					_update_camera_for_active_turn(actor_idx, actor_ch)
					if not _ensure_bot_holds_revolver(actor_ch, 0.26):
						await get_tree().create_timer(0.30).timeout
						if gen != _match_gen:
							_online_anim_busy = false
							return
					if bool(ev.get("auto_spun", false)) and bar_scene and bar_scene.revolver:
						if sound_manager:
							sound_manager.play_cylinder_spin(0.85)
						bar_scene.revolver.spin_cylinder(2, int(ev.get("spin_chamber", 0)))
						await bar_scene.revolver.spin_finished
						if gen != _match_gen:
							_online_anim_busy = false
							return
					if is_self_shot:
						_update_all_head_tracking(actor_ch.get_head_focus_position(), actor_idx)
						actor_ch.set_arm_pose(NoirCharacter.ArmPose.AIM_TEMPLE, 0.32)
					else:
						var aim_p: Vector3 = _get_target_head_world_pos(target_idx)
						_update_all_head_tracking(aim_p, target_idx)
						actor_ch.set_aim_target_world(aim_p)
						actor_ch.set_arm_pose(NoirCharacter.ArmPose.AIM_TARGET, 0.34)
						if is_local_target:
							toast_requested.emit("%s SANA NİŞAN ALDI!" % actor_name.to_upper(), "red", 1.0)
						else:
							toast_requested.emit("%s -> %s HEDEF ALDI!" % [actor_name.to_upper(), target_name.to_upper()], "amber", 1.0)
				if bar_scene and bar_scene.revolver:
					bar_scene.revolver.cock_hammer()
					bar_scene.set_tension_light(true)
				if sound_manager:
					sound_manager.play_hammer_cock()
					sound_manager.start_heartbeat()
				await get_tree().create_timer(0.62).timeout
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
					if rule_mode == RuleMode.BUCKSHOT or rule_mode == RuleMode.NO_RESPIN_ESCALATING:
						bar_scene.revolver.advance_one_chamber()
				if sound_manager:
					sound_manager.play_dry_fire()
				var is_extra_turn: bool = bool(ev.get("extra_turn", false))
				var got_courage: bool = bool(ev.get("courage_card", false))
				_emit_snapshot()
				if got_courage and is_local_actor:
					_emit_player_cards()
				if is_self_shot:
					if is_local_actor:
						if is_extra_turn:
							toast_requested.emit("BOŞ! KLİK — EKSTRA TUR SENİN!", "green", 1.25)
						elif got_courage:
							toast_requested.emit("BOŞ! KURTULDUN • CESARET ÖDÜLÜ: +1 KART", "green", 1.25)
						else:
							toast_requested.emit("BOŞ! KURTULDUN", "green", 0.85)
					else:
						if is_extra_turn:
							toast_requested.emit("BOŞ! %s EKSTRA TUR KAZANDI!" % actor_name.to_upper(), "green", 1.1)
						elif got_courage:
							toast_requested.emit("BOŞ! %s KURTULDU (+1 KART)" % actor_name.to_upper(), "green", 1.0)
						else:
							toast_requested.emit("BOŞ! %s KURTULDU" % actor_name.to_upper(), "green", 0.85)
				else:
					if is_local_target:
						toast_requested.emit("BOŞ! UCUZ YIRTTIN!", "green", 0.95)
					else:
						toast_requested.emit("BOŞ! %s KURTULDU" % target_name.to_upper(), "green", 0.90)
				var s_react: String = str(ev.get("survive_reaction", ""))
				if not s_react.is_empty() and target_ch and is_instance_valid(target_ch):
					target_ch.show_emote(s_react, 1.8)

				var will_reload_or_esc: bool = bool(ev.get("reloaded_for_next_round", false)) or bool(ev.get("escalated_bullet", false))
				var keep_gun_in_hand: bool = is_extra_turn and not will_reload_or_esc

				if keep_gun_in_hand:
					# EXTRA TURN: keep gun in hand — never drop to table!
					if is_local_actor:
						await get_tree().create_timer(0.28).timeout
						if gen != _match_gen:
							_online_anim_busy = false
							return
						if bar_scene:
							_move_revolver_to(bar_scene.get_player_gun_hold_transform(), 0.35, true)
						if table_camera and not _is_local_spectating:
							table_camera.focus_player_turn()
						await get_tree().create_timer(0.38).timeout
						if gen != _match_gen:
							_online_anim_busy = false
							return
					else:
						await get_tree().create_timer(0.36).timeout
						if gen != _match_gen:
							_online_anim_busy = false
							return
						if actor_ch and is_instance_valid(actor_ch):
							_attached_bot = actor_ch
							actor_ch.set_arm_pose(NoirCharacter.ArmPose.HOLD_GUN, 0.32)
						await get_tree().create_timer(0.34).timeout
						if gen != _match_gen:
							_online_anim_busy = false
							return
					clear_toast_requested.emit()
					if OnlineManager.is_host:
						await get_tree().create_timer(0.08).timeout
						if gen == _match_gen and is_match_running:
							_host_emit_turn_start(current_turn_index, true)
				else:
					await get_tree().create_timer(0.56).timeout
					if gen != _match_gen:
						_online_anim_busy = false
						return
					_reset_all_idle_bot_arms(-1, 0.28)
					if bar_scene:
						_move_revolver_to(bar_scene.get_table_gun_transform(), 0.28, false)
					await get_tree().create_timer(0.30).timeout
					if gen != _match_gen:
						_online_anim_busy = false
						return
					clear_toast_requested.emit()

					if bool(ev.get("reloaded_for_next_round", false)) and bar_scene and bar_scene.revolver:
						var new_loaded_d: Array[int] = _array_to_int_array(game_dict.get("loaded_chambers", []))
						var next_ch_d: int = int(ev.get("next_round_initial_chamber", 0))
						if bar_cards_enabled:
							_emit_player_cards()
						toast_requested.emit("TUR %d • YENİ MERMİ & +1 KART" % round_number, "amber", 1.6)
						if rule_mode == RuleMode.BUCKSHOT:
							shell_sequence_requested.emit(new_loaded_d.size(), Revolver3D.CHAMBER_COUNT - new_loaded_d.size(), 2.0)
						_emit_snapshot()
						await _play_cinematic_reload(new_loaded_d, new_loaded_d, next_ch_d, false, false, gen)
						if gen != _match_gen:
							_online_anim_busy = false
							return
					elif bool(ev.get("escalated_bullet", false)) and bar_scene and bar_scene.revolver:
						var new_loaded: Array[int] = _array_to_int_array(game_dict.get("loaded_chambers", []))
						var added_ch: int = int(ev.get("escalated_chamber", -1))
						if added_ch < 0:
							for slot in new_loaded:
								if not loaded_before.has(slot):
									added_ch = slot
									break
						toast_requested.emit("MASA KIZIŞTI! +1 MERMİ EKLENDİ", "red", 1.65)
						_emit_snapshot()
						var to_insert: Array[int] = []
						if added_ch >= 0:
							to_insert.append(added_ch)
						await _play_cinematic_reload(to_insert, new_loaded, int(game_dict.get("current_chamber", 0)), false, true, gen)
						if gen != _match_gen:
							_online_anim_busy = false
							return

					if OnlineManager.is_host:
						await get_tree().create_timer(0.12).timeout
						if gen == _match_gen and is_match_running:
							var nxt_d: int = current_turn_index if is_extra_turn else _get_next_alive_in_roster(_host_game_state.get("roster", []), current_turn_index, turn_direction)
							_host_emit_turn_start(nxt_d, false)
			else:
				# pull_live — PURE ONE-SHOT INSTANT ELIMINATION!
				if bar_scene and bar_scene.revolver:
					bar_scene.revolver.play_live_shot()
					if rule_mode == RuleMode.BUCKSHOT:
						bar_scene.revolver.consume_current_chamber()
						bar_scene.revolver.advance_one_chamber()
				if sound_manager:
					sound_manager.play_gunshot()
					if is_local_target:
						sound_manager.play_death_shock()
				if table_camera:
					if is_local_target:
						table_camera.play_fps_death_fall()
					else:
						table_camera.trigger_shake(0.36, 0.055)

				if actor_ch and is_instance_valid(actor_ch) and not is_self_shot:
					actor_ch.ensure_arm_rest(0.28)

				_drop_revolver_to_table()

				var spectated_died: bool = (_is_local_spectating and target_idx == _spectate_target_index)

				if is_local_target:
					_waiting_for_player_spin = false
					_waiting_for_player_pull = false
					_player_can_use_cards = false
					_exit_target_select_visuals()
					player_controls_changed.emit(false, false, false)
					player_cards_updated.emit([], false)
					afk_timer_updated.emit(false, 0, false)
					player_hit_flash_requested.emit()
					local_player_eliminated.emit(actor_name, is_self_shot)
				else:
					if target_ch and is_instance_valid(target_ch):
						target_ch.play_eliminate_animation()
					if is_self_shot:
						toast_requested.emit("%s ELENDİ!" % target_name.to_upper(), "red", 1.55)
					else:
						toast_requested.emit("%s VURDU -> %s ELENDİ!" % [actor_name.to_upper(), target_name.to_upper()], "red", 1.65)
					var r_id: String = str(ev.get("bot_reaction_id", ""))
					var r_txt: String = str(ev.get("bot_reaction_text", ""))
					if not r_id.is_empty() and not r_txt.is_empty():
						var react_ch: Variant = _online_char_map.get(r_id, null)
						if react_ch != null and is_instance_valid(react_ch) and not (react_ch as NoirCharacter).is_eliminated:
							(react_ch as NoirCharacter).show_emote(r_txt, 2.2)

				# Advance active turn display immediately if the shooter died so HUD never sticks on dead player
				if current_turn_index >= 0 and current_turn_index < players.size() and not bool(players[current_turn_index]["alive"]) and _alive_count() > 1:
					current_turn_index = _get_next_alive_index(current_turn_index)
				_emit_snapshot()

				if is_local_target:
					# Let 0.9s death fall & eyelid shutter complete to full darkness before switching POV
					await get_tree().create_timer(1.15).timeout
					if gen != _match_gen:
						_online_anim_busy = false
						return
					if not bool(ev.get("match_over", false)) and _alive_count() > 1:
						_is_local_spectating = true
						var next_spec: int = _pick_initial_spectate_index(actor_idx)
						if next_spec >= 0:
							_focus_spectator_on_index(next_spec, true)
						spectator_mode_changed.emit(true)
						await get_tree().create_timer(0.20).timeout
						if gen != _match_gen:
							_online_anim_busy = false
							return
						eyelids_open_requested.emit(0.50)
						await get_tree().create_timer(0.45).timeout
					else:
						if table_camera:
							table_camera.reset_death_fall()
							table_camera.focus_table_overview()
						eyelids_open_requested.emit(0.35)
						await get_tree().create_timer(0.40).timeout
					if gen != _match_gen:
						_online_anim_busy = false
						return
				elif spectated_died:
					await get_tree().create_timer(0.85).timeout
					if gen != _match_gen:
						_online_anim_busy = false
						return
					if not bool(ev.get("match_over", false)) and _alive_count() > 1:
						var next_spec2: int = _pick_initial_spectate_index(actor_idx)
						if next_spec2 >= 0:
							spectator_blink_requested.emit(func() -> void:
								_focus_spectator_on_index(next_spec2, true)
							)
							await get_tree().create_timer(0.70).timeout
							if gen != _match_gen:
								_online_anim_busy = false
								return
				else:
					await get_tree().create_timer(1.15).timeout
					if gen != _match_gen:
						_online_anim_busy = false
						return
					if table_camera and not _is_local_spectating:
						table_camera.focus_table_overview()
					await get_tree().create_timer(0.45).timeout
					if gen != _match_gen:
						_online_anim_busy = false
						return

				if bool(ev.get("match_over", false)):
					if OnlineManager.is_host:
						_host_emit_match_end(str(ev.get("winner_id", "")), str(ev.get("winner_name", "Bilinmiyor")))
				else:
					_check_final_duel_atmosphere()
					if bool(ev.get("reloaded_for_next_round", false)):
						var fresh_loaded: Array[int] = _array_to_int_array(game_dict.get("loaded_chambers", []))
						var next_ch: int = int(ev.get("next_round_initial_chamber", 0))
						if bar_cards_enabled:
							_emit_player_cards()
						toast_requested.emit("TUR %d • YENİ MERMİ & +1 KART" % round_number, "amber", 1.65)
						if rule_mode == RuleMode.BUCKSHOT:
							shell_sequence_requested.emit(fresh_loaded.size(), Revolver3D.CHAMBER_COUNT - fresh_loaded.size(), 2.0)
						_emit_snapshot()
						await _play_cinematic_reload(fresh_loaded, fresh_loaded, next_ch, true, false, gen)
						if gen != _match_gen:
							_online_anim_busy = false
							return
					if OnlineManager.is_host:
						await get_tree().create_timer(0.14).timeout
						if gen == _match_gen and is_match_running:
							var nxt_l: int = _get_next_alive_in_roster(_host_game_state.get("roster", []), actor_idx, turn_direction)
							_host_emit_turn_start(nxt_l, false)

		"player_bot_takeover":
			toast_requested.emit("%s ayrıldı — Bot devraldı!" % actor_name, "amber", 2.0)
			_emit_snapshot()

		"match_end":
			is_match_running = false
			_afk_active = false
			_attached_bot = null
			_local_holding_gun = false
			_duel_announced = false
			_reset_all_idle_bot_arms(-1, 0.30)
			_exit_spectator_pov()
			_player_can_use_cards = false
			_exit_target_select_visuals()
			_clear_optimistic_state()
			_set_active_bot_flag(-1)
			afk_timer_updated.emit(false, 0, false)
			player_controls_changed.emit(false, false, false)
			player_cards_updated.emit([], false)
			if bar_scene:
				bar_scene.set_duel_atmosphere(false)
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
