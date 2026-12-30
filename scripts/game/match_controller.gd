extends Node
class_name MatchController

enum RuleMode {
	SPIN_EVERY_TURN = 0,
	NO_RESPIN_ESCALATING = 1,
}

signal match_state_updated(snapshot: Dictionary)
signal player_controls_changed(can_spin: bool, can_pull: bool, show_spin: bool)
signal toast_requested(text: String, accent: String, duration: float)
signal spectator_mode_changed(is_spectating: bool)
signal match_ended(winner_name: String, player_won: bool, summary: Dictionary)

var bar_scene: BarScene
var table_camera: TableCamera

var rule_mode: RuleMode = RuleMode.SPIN_EVERY_TURN
var players: Array[Dictionary] = []
var current_turn_index: int = 0
var round_number: int = 1
var turn_number: int = 0
var remaining_chambers_in_round: int = 6
var is_match_running: bool = false

var _match_gen: int = 0
var _waiting_for_player_spin: bool = false
var _waiting_for_player_pull: bool = false
var _gun_tween: Tween
var _tremor_active: bool = false
var _tremor_base_transform: Transform3D


func setup(bar: BarScene, cam: TableCamera) -> void:
	bar_scene = bar
	table_camera = cam
	_init_roster()


func _process(_delta: float) -> void:
	# Subtle hand tremor on the 3D revolver when the player pulls the trigger
	if _tremor_active and bar_scene and bar_scene.revolver:
		var t: float = Time.get_ticks_msec() * 0.001
		var jitter := Vector3(
			sin(t * 58.0) * 0.004,
			cos(t * 67.0) * 0.004,
			sin(t * 49.0) * 0.002
		)
		bar_scene.revolver.global_position = _tremor_base_transform.origin + jitter


func _init_roster() -> void:
	players.clear()
	players.append({
		"id": 0,
		"name": "Sen",
		"is_bot": false,
		"alive": true,
		"dry_fires": 0,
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
				"character": ch,
			})


func start_match(selected_mode: RuleMode) -> void:
	_match_gen += 1
	var gen: int = _match_gen
	rule_mode = selected_mode
	is_match_running = true
	round_number = 1
	turn_number = 0
	current_turn_index = 0
	remaining_chambers_in_round = Revolver3D.CHAMBER_COUNT
	_waiting_for_player_spin = false
	_waiting_for_player_pull = false
	_tremor_active = false

	_init_roster()
	for p in players:
		if p["character"]:
			(p["character"] as NoirCharacter).reset_pose()

	spectator_mode_changed.emit(false)
	player_controls_changed.emit(false, false, rule_mode == RuleMode.SPIN_EVERY_TURN)
	_emit_snapshot()

	if bar_scene and bar_scene.revolver:
		bar_scene.revolver.reload_single_bullet()
		_move_revolver_to(bar_scene.get_table_gun_transform(), 0.35)
	if table_camera:
		table_camera.focus_table_overview()

	var mode_label: String = "KLASİK: HER TURDA ÇEVİR" if rule_mode == RuleMode.SPIN_EVERY_TURN else "ARTAN GERİLİM: 1/6 → 1/1"
	toast_requested.emit(mode_label, "amber", 1.5)
	await get_tree().create_timer(1.0).timeout
	if gen != _match_gen:
		return

	if rule_mode == RuleMode.NO_RESPIN_ESCALATING and bar_scene and bar_scene.revolver:
		bar_scene.revolver.spin_cylinder(2)
		await bar_scene.revolver.spin_finished
		if gen != _match_gen:
			return

	_begin_turn(gen)


func _alive_count() -> int:
	var c: int = 0
	for p in players:
		if p["alive"]:
			c += 1
	return c


func _get_next_alive_index(from_index: int) -> int:
	for step in range(1, players.size() + 1):
		var idx: int = (from_index + step) % players.size()
		if players[idx]["alive"]:
			return idx
	return -1


func _set_active_bot_flag(active_id: int) -> void:
	for p in players:
		if p["character"]:
			(p["character"] as NoirCharacter).is_active_turn = (p["id"] == active_id and p["alive"])


func _emit_snapshot() -> void:
	var active_name: String = players[current_turn_index]["name"] if current_turn_index < players.size() else "-"
	var odds_denom: int = Revolver3D.CHAMBER_COUNT if rule_mode == RuleMode.SPIN_EVERY_TURN else maxi(1, remaining_chambers_in_round)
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
		"alive_count": _alive_count(),
		"total_players": players.size(),
		"round_number": round_number,
		"turn_number": turn_number,
		"odds_text": "1 / %d" % odds_denom,
		"rule_mode": rule_mode,
		"roster": roster_copy,
	})


func _move_revolver_to(target_xform: Transform3D, duration: float = 0.45) -> void:
	if not bar_scene or not bar_scene.revolver:
		return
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
	player_controls_changed.emit(false, false, rule_mode == RuleMode.SPIN_EVERY_TURN)
	if table_camera:
		table_camera.focus_player_turn()
	if bar_scene:
		_move_revolver_to(bar_scene.get_player_gun_hold_transform(), 0.50)

	toast_requested.emit("SIRA SENDE", "amber", 1.1)
	await get_tree().create_timer(0.55).timeout
	if gen != _match_gen:
		return

	if rule_mode == RuleMode.SPIN_EVERY_TURN:
		_waiting_for_player_spin = true
		_waiting_for_player_pull = false
		player_controls_changed.emit(true, false, true)
	else:
		_waiting_for_player_spin = false
		_waiting_for_player_pull = true
		player_controls_changed.emit(false, true, false)


func request_player_spin() -> void:
	if not _waiting_for_player_spin or not is_match_running:
		return
	var gen: int = _match_gen
	_waiting_for_player_spin = false
	player_controls_changed.emit(false, false, true)

	if bar_scene and bar_scene.revolver:
		bar_scene.revolver.spin_cylinder(3)
		await bar_scene.revolver.spin_finished
		if gen != _match_gen:
			return

	_waiting_for_player_pull = true
	player_controls_changed.emit(false, true, true)


func request_player_pull() -> void:
	if not _waiting_for_player_pull or not is_match_running:
		return
	var gen: int = _match_gen
	_waiting_for_player_pull = false
	player_controls_changed.emit(false, false, rule_mode == RuleMode.SPIN_EVERY_TURN)

	if bar_scene and bar_scene.revolver:
		_move_revolver_to(bar_scene.get_player_gun_aim_transform(), 0.32)
		bar_scene.revolver.cock_hammer()
	if table_camera:
		table_camera.set_tension_zoom(true)

	await get_tree().create_timer(0.32).timeout
	if gen != _match_gen:
		return

	# Subtle hand tremor during the 0.7s tension pause before hammer drops
	if bar_scene and bar_scene.revolver:
		_tremor_base_transform = bar_scene.revolver.global_transform
		_tremor_active = true

	await get_tree().create_timer(0.68).timeout
	_tremor_active = false
	if table_camera:
		table_camera.set_tension_zoom(false)
	if gen != _match_gen:
		return

	await _resolve_trigger_pull(players[current_turn_index], gen)


func _run_bot_turn(bot_data: Dictionary, gen: int) -> void:
	player_controls_changed.emit(false, false, false)
	var ch: NoirCharacter = bot_data["character"]
	if table_camera and ch:
		table_camera.focus_bot(ch.get_head_focus_position())

	if ch:
		_move_revolver_to(ch.get_gun_hold_transform(), 0.48)
	await get_tree().create_timer(0.60).timeout
	if gen != _match_gen:
		return

	if rule_mode == RuleMode.SPIN_EVERY_TURN and bar_scene and bar_scene.revolver:
		bar_scene.revolver.spin_cylinder(3)
		await bar_scene.revolver.spin_finished
		if gen != _match_gen:
			return
		await get_tree().create_timer(0.22).timeout
		if gen != _match_gen:
			return

	# Aim at temple & cock hammer
	if ch:
		_move_revolver_to(ch.get_gun_aim_transform(), 0.36)
	if bar_scene and bar_scene.revolver:
		bar_scene.revolver.cock_hammer()

	# Gerilim duraksaması (0.65 - 0.80 sn)
	await get_tree().create_timer(0.72).timeout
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
		actor["dry_fires"] = int(actor["dry_fires"]) + 1
		if rule_mode == RuleMode.NO_RESPIN_ESCALATING:
			remaining_chambers_in_round = maxi(1, remaining_chambers_in_round - 1)
			rev.advance_one_chamber()
		_emit_snapshot()

		if not actor["is_bot"]:
			toast_requested.emit("BOŞ! KURTULDUN", "green", 1.35)
		else:
			toast_requested.emit("BOŞ! %s KURTULDU" % str(actor["name"]).to_upper(), "green", 1.25)

		await get_tree().create_timer(0.75).timeout
		if gen != _match_gen:
			return

		_move_revolver_to(bar_scene.get_table_gun_transform(), 0.38)
		await get_tree().create_timer(0.45).timeout
		if gen != _match_gen:
			return

		current_turn_index = _get_next_alive_index(current_turn_index)
		_begin_turn(gen)
	else:
		# LIVE BULLET FIRED!
		rev.play_live_shot()
		if table_camera:
			table_camera.trigger_shake(0.42, 0.065 if not actor["is_bot"] else 0.045)

		actor["alive"] = false
		if actor["character"]:
			(actor["character"] as NoirCharacter).play_eliminate_animation()
		else:
			# Local player eliminated -> enter Spectator Mode so bots finish cleanly
			spectator_mode_changed.emit(true)

		_emit_snapshot()
		if not actor["is_bot"]:
			toast_requested.emit("ELENDİN! — İZLEYİCİ MODU", "red", 1.9)
		else:
			toast_requested.emit("%s ELENDİ!" % str(actor["name"]).to_upper(), "red", 1.7)

		await get_tree().create_timer(1.35).timeout
		if gen != _match_gen:
			return

		_move_revolver_to(bar_scene.get_table_gun_transform(), 0.45)
		if table_camera:
			table_camera.focus_table_overview()

		await get_tree().create_timer(0.75).timeout
		if gen != _match_gen:
			return

		if _alive_count() <= 1:
			_finish_match()
			return

		# Reload 1 new bullet for the remaining survivors
		round_number += 1
		remaining_chambers_in_round = Revolver3D.CHAMBER_COUNT
		rev.reload_single_bullet()
		toast_requested.emit("TUR %d • YENİ MERMİ DOLDURULDU" % round_number, "amber", 1.4)
		_emit_snapshot()

		await get_tree().create_timer(1.0).timeout
		if gen != _match_gen:
			return

		if rule_mode == RuleMode.NO_RESPIN_ESCALATING:
			rev.spin_cylinder(2)
			await rev.spin_finished
			if gen != _match_gen:
				return

		current_turn_index = _get_next_alive_index(current_turn_index)
		_begin_turn(gen)


func _finish_match() -> void:
	is_match_running = false
	_set_active_bot_flag(-1)
	player_controls_changed.emit(false, false, false)
	if table_camera:
		table_camera.focus_table_overview()
	if bar_scene:
		_move_revolver_to(bar_scene.get_table_gun_transform(), 0.45)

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
		"player_dry_fires": players[0]["dry_fires"] if players.size() > 0 else 0,
	})
