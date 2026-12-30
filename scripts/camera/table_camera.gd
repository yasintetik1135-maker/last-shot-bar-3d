extends Camera3D
class_name TableCamera

@export var table_eye_position: Vector3 = Vector3(0.0, 1.42, 1.24)
@export var table_look_target: Vector3 = Vector3(0.0, 0.98, -0.25)
@export var look_sensitivity: float = 0.14
@export var smoothing_speed: float = 6.5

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


func _ready() -> void:
	fov = 56.0
	near = 0.03
	far = 35.0
	_base_pos = table_eye_position
	_base_look_target = table_look_target
	global_transform = Transform3D(Basis(), _base_pos).looking_at(_base_look_target, Vector3.UP)
	focus_menu_orbit()


func focus_menu_orbit() -> void:
	_orbit_mode = true
	_allow_drag_look = false
	_target_fov = 54.0
	_drag_yaw_deg = 0.0
	_drag_pitch_deg = 0.0
	_tension_target = 0.0


func focus_character_preview() -> void:
	# Frames the right side of the viewport cleanly on the rotating 3D preview figure
	_orbit_mode = false
	_base_pos = Vector3(-0.34, 1.44, 1.56)
	_base_look_target = Vector3(-0.08, 1.18, 0.06)
	_target_fov = 48.0
	_allow_drag_look = false
	_drag_yaw_deg = 0.0
	_drag_pitch_deg = 0.0
	_tension_target = 0.0


func focus_target_select() -> void:
	# Pulls slightly back so all seated opponents around the round table are easy to tap
	_orbit_mode = false
	_base_pos = Vector3(0.0, 1.56, 1.46)
	_base_look_target = Vector3(0.0, 1.06, -0.35)
	_target_fov = 58.0
	_allow_drag_look = false
	_drag_yaw_deg = 0.0
	_drag_pitch_deg = 0.0
	_tension_target = 0.0


func focus_table_overview() -> void:
	_orbit_mode = false
	_base_pos = table_eye_position
	_base_look_target = table_look_target
	_target_fov = 56.0
	_allow_drag_look = true
	_tension_target = 0.0


func focus_player_turn() -> void:
	_orbit_mode = false
	_base_pos = Vector3(0.0, 1.40, 1.22)
	_base_look_target = Vector3(0.04, 1.15, 0.20)
	_target_fov = 52.0
	_allow_drag_look = true
	_drag_yaw_deg = 0.0
	_drag_pitch_deg = 0.0
	_tension_target = 0.0


func focus_bot(bot_head_world_pos: Vector3) -> void:
	_orbit_mode = false
	# Seated across the table, smoothly turn and lean slightly toward the active bot
	var toward_bot: Vector3 = (bot_head_world_pos - table_eye_position).normalized()
	_base_pos = table_eye_position + toward_bot * 0.22 + Vector3(0.0, -0.02, 0.0)
	_base_look_target = bot_head_world_pos + Vector3(0.0, -0.06, 0.0)
	_target_fov = 44.0
	_allow_drag_look = false
	_drag_yaw_deg = 0.0
	_drag_pitch_deg = 0.0
	_tension_target = 0.0


func set_tension_zoom(active: bool) -> void:
	_tension_target = 1.0 if active else 0.0


func trigger_shake(duration: float = 0.36, intensity: float = 0.055) -> void:
	_shake_duration = maxf(duration, 0.01)
	_shake_timer = _shake_duration
	_shake_intensity = intensity


func _unhandled_input(event: InputEvent) -> void:
	if not _allow_drag_look:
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
	_drag_yaw_deg = clampf(_drag_yaw_deg - relative.x * look_sensitivity, -38.0, 38.0)
	_drag_pitch_deg = clampf(_drag_pitch_deg - relative.y * look_sensitivity, -18.0, 14.0)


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
	var breath := Vector3(
		sin(_time * 0.72) * 0.004,
		sin(_time * 1.40) * 0.006,
		0.0
	)
	var tremor := Vector3.ZERO
	if _tension_amount > 0.01:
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

	var desired_pos: Vector3 = _base_pos + breath + tremor + shake
	var look_xform := Transform3D(Basis(), desired_pos).looking_at(_base_look_target, Vector3.UP)

	# Apply gentle user drag look offset in local yaw/pitch
	var offset_basis := Basis.from_euler(Vector3(
		deg_to_rad(_current_drag_pitch),
		deg_to_rad(_current_drag_yaw),
		0.0
	))
	var desired_basis: Basis = look_xform.basis * offset_basis

	var new_pos: Vector3 = global_position.lerp(desired_pos, clampf(delta * 7.5, 0.0, 1.0))
	var cur_quat: Quaternion = global_transform.basis.get_rotation_quaternion()
	var tgt_quat: Quaternion = desired_basis.get_rotation_quaternion()
	var new_quat: Quaternion = cur_quat.slerp(tgt_quat, clampf(delta * 7.0, 0.0, 1.0))

	global_transform = Transform3D(Basis(new_quat), new_pos)

	var desired_fov: float = _target_fov - (_tension_amount * 7.5)
	fov = lerpf(fov, desired_fov, clampf(delta * 6.5, 0.0, 1.0))
