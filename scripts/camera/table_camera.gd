extends Camera3D
class_name TableCamera

signal first_drag_completed

@export var table_eye_position: Vector3 = Vector3(0.0, 1.40, 1.24)
@export var table_look_target: Vector3 = Vector3(0.0, 0.94, -0.10)
@export var closeup_target: Vector3 = Vector3(0.02, 0.91, 0.02)
@export var closeup_distance: float = 0.34
@export var look_sensitivity: float = 0.16
@export var smoothing_speed: float = 8.5

var is_closeup: bool = false

var _target_yaw_deg: float = 0.0
var _target_pitch_deg: float = -19.0
var _current_yaw_deg: float = 0.0
var _current_pitch_deg: float = -19.0

var _closeup_yaw_deg: float = 24.0
var _closeup_pitch_deg: float = 20.0
var _current_closeup_yaw_deg: float = 24.0
var _current_closeup_pitch_deg: float = 20.0

var _is_dragging: bool = false
var _active_touch_index: int = -1
var _has_dragged_once: bool = false
var _breath_time: float = 0.0
var _blend_to_closeup: float = 0.0


func _ready() -> void:
	fov = 56.0
	near = 0.03
	far = 35.0
	_reset_table_angles()
	_apply_camera_transform(1.0)


func _reset_table_angles() -> void:
	var dir: Vector3 = (table_look_target - table_eye_position).normalized()
	_target_yaw_deg = rad_to_deg(atan2(-dir.x, -dir.z))
	_target_pitch_deg = rad_to_deg(asin(clampf(dir.y, -0.95, 0.95)))
	_current_yaw_deg = _target_yaw_deg
	_current_pitch_deg = _target_pitch_deg


func set_closeup_mode(enabled: bool) -> void:
	is_closeup = enabled
	if enabled:
		# Start close-up angled behind the revolver cylinder so the 6 chambers and brass rim are immediately clear
		_closeup_yaw_deg = 22.0
		_closeup_pitch_deg = 22.0


func toggle_closeup_mode() -> bool:
	set_closeup_mode(not is_closeup)
	return is_closeup


func _unhandled_input(event: InputEvent) -> void:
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
	if not _has_dragged_once and relative.length_squared() > 4.0:
		_has_dragged_once = true
		first_drag_completed.emit()

	if is_closeup:
		_closeup_yaw_deg = clampf(_closeup_yaw_deg - relative.x * look_sensitivity * 1.4, -75.0, 125.0)
		_closeup_pitch_deg = clampf(_closeup_pitch_deg + relative.y * look_sensitivity * 1.1, 6.0, 56.0)
	else:
		_target_yaw_deg = clampf(_target_yaw_deg - relative.x * look_sensitivity, -52.0, 52.0)
		_target_pitch_deg = clampf(_target_pitch_deg - relative.y * look_sensitivity, -36.0, 16.0)


func _process(delta: float) -> void:
	_breath_time += delta
	var smooth: float = clampf(delta * smoothing_speed, 0.0, 1.0)
	_current_yaw_deg = lerpf(_current_yaw_deg, _target_yaw_deg, smooth)
	_current_pitch_deg = lerpf(_current_pitch_deg, _target_pitch_deg, smooth)
	_current_closeup_yaw_deg = lerpf(_current_closeup_yaw_deg, _closeup_yaw_deg, smooth)
	_current_closeup_pitch_deg = lerpf(_current_closeup_pitch_deg, _closeup_pitch_deg, smooth)

	var target_blend: float = 1.0 if is_closeup else 0.0
	_blend_to_closeup = lerpf(_blend_to_closeup, target_blend, clampf(delta * 5.2, 0.0, 1.0))

	_apply_camera_transform(delta)


func _apply_camera_transform(_delta: float) -> void:
	# Seated table pose with gentle breathing sway
	var breath_offset := Vector3(
		sin(_breath_time * 0.7) * 0.005,
		sin(_breath_time * 1.35) * 0.007,
		0.0
	)
	var table_pos: Vector3 = table_eye_position + breath_offset
	var table_basis := Basis.from_euler(Vector3(deg_to_rad(_current_pitch_deg), deg_to_rad(_current_yaw_deg), 0.0))

	# Revolver close-up orbit pose (rear-angled so 6 chambers + brass cartridge rim shine clearly)
	var yaw_rad: float = deg_to_rad(_current_closeup_yaw_deg)
	var pitch_rad: float = deg_to_rad(_current_closeup_pitch_deg)
	var orbit_offset := Vector3(
		sin(yaw_rad) * cos(pitch_rad),
		sin(pitch_rad),
		cos(yaw_rad) * cos(pitch_rad)
	) * closeup_distance
	var closeup_pos: Vector3 = closeup_target + orbit_offset
	var closeup_xform := Transform3D(Basis(), closeup_pos).looking_at(closeup_target, Vector3.UP)

	var blended_pos: Vector3 = table_pos.lerp(closeup_pos, _blend_to_closeup)
	var blended_quat: Quaternion = table_basis.get_rotation_quaternion().slerp(
		closeup_xform.basis.get_rotation_quaternion(),
		_blend_to_closeup
	)

	global_transform = Transform3D(Basis(blended_quat), blended_pos)
	fov = lerpf(56.0, 44.0, _blend_to_closeup)
