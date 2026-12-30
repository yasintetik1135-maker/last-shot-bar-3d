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

var bar_scene: BarScene
var table_camera: TableCamera
var sound_manager: SoundManager

var rule_mode: RuleMode = RuleMode.SPIN_EVERY_TURN
var initial_bullets: int = 1
var escalating_table: bool = true
var bar_cards_enabled: bool = true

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


func _process(_delta: float) -> void:
	if not bar_scene or not bar_scene.revolver:
		return
	var rev: Revolver3D = bar_scene.revolver

	# Keep revolver locked tightly inside active bot's articulated gloved hand (ZERO floating!)
	if _attached_bot != null:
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
		"id": 0,
		"name": "Sen",
		"is_bot": false,
		"alive": true,
		"dry_fires": 0,
		"cards": [],
		"character": null,
	})
	if bar_scene:
		for i in range(bar_scene.bot_characters.size()):
			var ch: NoirCharacter = bar_scene.bot_characters[i]
			players.append({
				"id": i + 1,
				"name": ch.character_name,
				"is_bot": true,
				"alive": true,
				"dry_fires": 0,
				"cards": [],
				"character": ch,
			})


func start_match(config: Dictionary) -> void:
	_match_gen += 1
	var gen: int = _match_gen

	rule_mode = int(config.get("rule_mode", RuleMode.SPIN_EVERY_TURN)) as RuleMode
	initial_bullets = clampi(int(config.get("initial_bullets", 1)), 1, 3)
	escalating_table = bool(config.get("escalating_table", true))
	bar_cards_enabled = bool(config.get("bar_cards_enabled", true))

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
	if players.is_empty() or not bar_cards_enabled:
		player_cards_updated.emit([], false)
		return
	var p_cards: Array = players[0]["cards"]
	player_cards_updated.emit(p_cards.duplicate(), _player_can_use_cards and bool(players[0]["alive"]))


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


func _set_active_bot_flag(active_id: int) -> void:
	for p in players:
		if p["character"]:
			(p["character"] as NoirCharacter).is_active_turn = (p["id"] == active_id and p["alive"])


func _emit_snapshot() -> void:
	var active_name: String = players[current_turn_index]["name"] if current_turn_index < players.size() else "-"
	var loaded_n: int = bar_scene.revolver.get_loaded_count() if (bar_scene and bar_scene.revolver) else initial_bullets
	var odds_denom: int = Revolver3D.CHAMBER_COUNT if rule_mode == RuleMode.SPIN_EVERY_TURN else maxi(loaded_n, remaining_chambers_in_round)
	var roster_copy: Array[Dictionary] = []
	for p in players:
		roster_copy.append({
			"id": p["id"],
			"name": p["name"],
			"alive": p["alive"],
			"dry_fires": p["dry_fires"],
			"is_active": (p["id"] == current_turn_index and is_match_running),
		})
	match_state_updated.emit({
		"active_name": active_name,
		"active_id": current_turn_index,
		"player_alive": bool(players[0]["alive"]) if not players.is_empty() else false,
		"alive_count": _alive_count(),
		"total_players": players.size(),
		"round_number": round_number,
		"turn_number": turn_number,
		"direction": turn_direction,
		"odds_text": "%d / %d" % [loaded_n, odds_denom],
		"rule_mode": rule_mode,
		"roster": roster_copy,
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
	# Snappy gravity drop onto the table center when a bot is eliminated (never floats!)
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
			# Local player eliminated: crimson screen flash + single clean Spectator Mode strip (no duplicate toast!)
			player_hit_flash_requested.emit()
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
	})
