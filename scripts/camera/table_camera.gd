extends Camera3D
class_name TableCamera

@export var table_eye_position: Vector3 = Vector3(0.0, 1.46, 1.18)
@export var table_look_target: Vector3 = Vector3(0.0, 1.14, -0.32)
@export var look_sensitivity: float = 0.22
@export var smoothing_speed: float = 8.5

const FREE_LOOK_YAW_LIMIT: float = 85.0
const FREE_LOOK_PITCH_MIN: float = -22.0
const FREE_LOOK_PITCH_MAX: float = 16.0

var _base_pos: Vector3
var _base_look_target: Vector3
var _target_fov: float = 56.0
var _allow_drag_look: bool = true

var _drag_yaw_deg: float = 0.0
var _drag_pitch_deg: float = 0.0
var _current_drag_yaw: float = 0.0
var _current_drag_pitch: float = 0.0

var _is_dragging: bool = false
var _active_touch_index: int = -1
var _time: float = 0.0
var _orbit_mode: bool = false
var _orbit_angle: float = 0.0

var _tension_amount: float = 0.0
var _tension_target: float = 0.0
var _shake_timer: float = 0.0
var _shake_duration: float = 0.01
var _shake_intensity: float = 0.0

# 1st-person dramatic death fall state
var _death_fall_active: bool = false
var _death_pos_offset: Vector3 = Vector3.ZERO
var _death_pitch_deg: float = 0.0
var _death_roll_deg: float = 0.0
var _death_tween: Tween


func _ready() -> void:
	fov = 56.0
	near = 0.04
	far = 35.0
	_base_pos = table_eye_position
	_base_look_target = table_look_target
	global_transform = Transform3D(Basis(), _base_pos).looking_at(_base_look_target, Vector3.UP)
	focus_menu_orbit()


func focus_menu_orbit() -> void:
	reset_death_fall()
	_orbit_mode = true
	_allow_drag_look = false
	_target_fov = 54.0
	_drag_yaw_deg = 0.0
	_drag_pitch_deg = 0.0
	_tension_target = 0.0


func focus_character_preview() -> void:
	reset_death_fall()
	# Frames the right-side seated preview character on Seat_1 cleanly next to the left menu panel
	_orbit_mode = false
	_base_pos = Vector3(-0.95, 1.46, 0.82)
	_base_look_target = Vector3(0.58, 1.14, 0.06)
	_target_fov = 48.0
	_allow_drag_look = false
	_drag_yaw_deg = 0.0
	_drag_pitch_deg = 0.0
	_tension_target = 0.0


func focus_target_select() -> void:
	# Free-Look (±85°) enabled so player can swipe left/right to inspect ALL 6 seats & tap directly!
	_orbit_mode = false
	_base_pos = Vector3(0.0, 1.48, 1.16)
	_base_look_target = Vector3(0.0, 1.14, -0.35)
	_target_fov = 60.0
	_allow_drag_look = true
	_tension_target = 0.0


func focus_table_overview() -> void:
	_orbit_mode = false
	_base_pos = table_eye_position
	_base_look_target = table_look_target
	_target_fov = 60.0
	_allow_drag_look = true
	_tension_target = 0.0


func focus_reload_showcase() -> void:
	_orbit_mode = false
	_base_pos = Vector3(0.0, 1.24, 0.72)
	_base_look_target = Vector3(0.0, 1.04, 0.0)
	_target_fov = 44.0
	_allow_drag_look = false
	_drag_yaw_deg = 0.0
	_drag_pitch_deg = 0.0
	_tension_target = 0.0


func focus_player_turn() -> void:
	_orbit_mode = false
	_base_pos = Vector3(0.0, 1.44, 1.16)
	_base_look_target = Vector3(0.0, 1.22, -0.22)
	_target_fov = 58.0
	_allow_drag_look = true
	_drag_yaw_deg = 0.0
	_drag_pitch_deg = 0.0
	_tension_target = 0.0


func focus_bot(bot_head_world_pos: Vector3) -> void:
	_orbit_mode = false
	# Stay cleanly inside local seat clearance toward table center so camera NEVER clips into
	# adjacent seated players' hats or heads (even in a full 6-player match!)
	_base_pos = Vector3(0.0, 1.46, 0.98)
	_base_look_target = bot_head_world_pos + Vector3(0.0, -0.04, 0.0)
	_target_fov = 48.0
	_allow_drag_look = true
	_drag_yaw_deg = 0.0
	_drag_pitch_deg = 0.0
	_tension_target = 0.0


func focus_aim_target(target_head_world_pos: Vector3) -> void:
	# Smoothly turns camera directly onto the aimed opponent while keeping Free-Look available
	_orbit_mode = false
	_base_pos = Vector3(0.0, 1.46, 1.04)
	_base_look_target = target_head_world_pos + Vector3(0.0, -0.03, 0.0)
	_target_fov = 50.0
	_allow_drag_look = true
	_drag_yaw_deg = 0.0
	_drag_pitch_deg = 0.0


func focus_spectator_pov(eye_world_pos: Vector3, look_world_target: Vector3, snap_instant: bool = false) -> void:
	reset_death_fall()
	_orbit_mode = false
	_base_pos = eye_world_pos
	_base_look_target = look_world_target
	_target_fov = 58.0
	_allow_drag_look = true
	_tension_target = 0.0
	_drag_yaw_deg = 0.0
	_drag_pitch_deg = 0.0
	if snap_instant:
		_current_drag_yaw = 0.0
		_current_drag_pitch = 0.0
		fov = _target_fov
		if eye_world_pos.distance_squared_to(look_world_target) > 0.01:
			global_transform = Transform3D(Basis(), eye_world_pos).looking_at(look_world_target, Vector3.UP)


func set_spectator_look_target(look_world_target: Vector3) -> void:
	_base_look_target = look_world_target


func play_fps_death_fall() -> void:
	if _death_tween and _death_tween.is_valid():
		_death_tween.kill()
	_death_fall_active = true
	_allow_drag_look = false
	_is_dragging = false
	_active_touch_index = -1
	_tension_target = 0.0
	_death_pos_offset = Vector3.ZERO
	_death_pitch_deg = 0.0
	_death_roll_deg = 0.0

	trigger_shake(0.45, 0.11)
	var fall_side: float = 1.0 if randf() < 0.5 else -1.0
	var target_roll: float = fall_side * randf_range(68.0, 78.0)

	_death_tween = create_tween()
	# Initial violent jolt backward, then heavy slump onto the table surface (~0.9s)
	_death_tween.set_parallel(true)
	_death_tween.tween_property(self, "_death_pos_offset", Vector3(fall_side * 0.18, -0.52, -0.26), 0.90) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_death_tween.tween_property(self, "_death_roll_deg", target_roll, 0.90) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_death_tween.tween_property(self, "_death_pitch_deg", -18.0, 0.90) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_death_tween.chain().tween_callback(func() -> void:
		trigger_shake(0.18, 0.035)
	)


func reset_death_fall() -> void:
	if _death_tween and _death_tween.is_valid():
		_death_tween.kill()
	_death_fall_active = false
	_death_pos_offset = Vector3.ZERO
	_death_pitch_deg = 0.0
	_death_roll_deg = 0.0


func set_tension_zoom(active: bool) -> void:
	_tension_target = 1.0 if active else 0.0


func trigger_shake(duration: float = 0.36, intensity: float = 0.055) -> void:
	_shake_duration = maxf(duration, 0.01)
	_shake_timer = _shake_duration
	_shake_intensity = intensity


func _unhandled_input(event: InputEvent) -> void:
	if not _allow_drag_look or _death_fall_active:
		_is_dragging = false
		_active_touch_index = -1
		return

	if event is InputEventScreenTouch:
		var touch_ev := event as InputEventScreenTouch
		if touch_ev.pressed and _active_touch_index == -1:
			_active_touch_index = touch_ev.index
			_is_dragging = true
		elif not touch_ev.pressed and touch_ev.index == _active_touch_index:
			_active_touch_index = -1
			_is_dragging = false
	elif event is InputEventScreenDrag:
		var drag_ev := event as InputEventScreenDrag
		if drag_ev.index == _active_touch_index:
			_apply_drag(drag_ev.relative)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_is_dragging = mb.pressed
	elif event is InputEventMouseMotion and _is_dragging:
		var mm := event as InputEventMouseMotion
		_apply_drag(mm.relative)


func _apply_drag(relative: Vector2) -> void:
	_drag_yaw_deg = clampf(_drag_yaw_deg - relative.x * look_sensitivity, -FREE_LOOK_YAW_LIMIT, FREE_LOOK_YAW_LIMIT)
	_drag_pitch_deg = clampf(_drag_pitch_deg - relative.y * look_sensitivity, FREE_LOOK_PITCH_MIN, FREE_LOOK_PITCH_MAX)


func _process(delta: float) -> void:
	_time += delta
	if _orbit_mode:
		_orbit_angle += delta * 0.15
		_base_pos = Vector3(sin(_orbit_angle) * 1.88, 1.54, cos(_orbit_angle) * 1.78)
		_base_look_target = Vector3(0.0, 0.94, 0.0)
	var smooth: float = clampf(delta * smoothing_speed, 0.0, 1.0)
	_current_drag_yaw = lerpf(_current_drag_yaw, _drag_yaw_deg, smooth)
	_current_drag_pitch = lerpf(_current_drag_pitch, _drag_pitch_deg, smooth)
	_tension_amount = lerpf(_tension_amount, _tension_target, clampf(delta * 5.0, 0.0, 1.0))

	# Gentle breathing + tension tremor when pulling the trigger
	var breath := Vector3.ZERO
	if not _death_fall_active:
		breath = Vector3(
			sin(_time * 0.72) * 0.004,
			sin(_time * 1.40) * 0.006,
			0.0
		)
	var tremor := Vector3.ZERO
	if _tension_amount > 0.01 and not _death_fall_active:
		tremor = Vector3(
			sin(_time * 43.0) * 0.0045,
			cos(_time * 51.0) * 0.0045,
			0.0
		) * _tension_amount

	var shake := Vector3.ZERO
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		var decay: float = _shake_timer / _shake_duration
		shake = Vector3(
			randf_range(-1.0, 1.0),
			randf_range(-1.0, 1.0),
			randf_range(-0.5, 0.5)
		) * (_shake_intensity * decay * decay)

	var desired_pos: Vector3 = _base_pos + breath + tremor + shake + _death_pos_offset
	var look_target: Vector3 = _base_look_target
	if desired_pos.distance_squared_to(look_target) < 0.01:
		look_target = desired_pos + Vector3(0.0, 0.0, -1.0)
	var look_xform := Transform3D(Basis(), desired_pos).looking_at(look_target, Vector3.UP)

	# Apply Free-Look yaw/pitch + FPS death fall roll/pitch
	var offset_basis := Basis.from_euler(Vector3(
		deg_to_rad(_current_drag_pitch + _death_pitch_deg),
		deg_to_rad(_current_drag_yaw),
		deg_to_rad(_death_roll_deg)
	))
	var desired_basis: Basis = look_xform.basis * offset_basis

	var pos_speed: float = 12.0 if _death_fall_active else 8.0
	var rot_speed: float = 12.0 if _death_fall_active else 8.0
	var new_pos: Vector3 = global_position.lerp(desired_pos, clampf(delta * pos_speed, 0.0, 1.0))
	var cur_quat: Quaternion = global_transform.basis.get_rotation_quaternion()
	var tgt_quat: Quaternion = desired_basis.get_rotation_quaternion()
	var new_quat: Quaternion = cur_quat.slerp(tgt_quat, clampf(delta * rot_speed, 0.0, 1.0))

	global_transform = Transform3D(Basis(new_quat), new_pos)

	var desired_fov: float = _target_fov - (_tension_amount * 7.5) + (8.0 if _death_fall_active else 0.0)
	fov = lerpf(fov, desired_fov, clampf(delta * 6.5, 0.0, 1.0))
