extends Node3D
class_name NoirCharacter

enum Style {
	FEDORA_DETECTIVE = 0,
	MASQUERADE_MASK = 1,
	FLATCAP_GLASSES = 2,
	BOWLER_MONOCLE = 3,
}

@export var character_name: String = "Stranger"
@export var style: Style = Style.FEDORA_DETECTIVE
@export var coat_color: Color = Color(0.24, 0.16, 0.12)
@export var accent_color: Color = Color(0.62, 0.14, 0.14)
@export var phase_offset: float = 0.0

var is_eliminated: bool = false
var is_active_turn: bool = false

var _torso_pivot: Node3D
var _head_pivot: Node3D
var _left_hand_pivot: Node3D
var _right_hand_pivot: Node3D
var _aim_socket: Node3D
var _hold_socket: Node3D
var _time: float = 0.0
var _base_torso_y: float = 0.76
var _base_right_hand_y: float = 0.84
var _elim_tween: Tween


func _ready() -> void:
	_time = phase_offset
	_build_character()


func _process(delta: float) -> void:
	if is_eliminated:
		return
	_time += delta

	# Calm, eerie breathing on TorsoPivot
	if _torso_pivot:
		var breath: float = sin(_time * 1.45)
		_torso_pivot.position.y = _base_torso_y + breath * 0.008
		_torso_pivot.rotation.x = deg_to_rad(3.0 + breath * 1.1)

	# Subtle watchful head glance (focuses more intently when active)
	if _head_pivot:
		var amp: float = 4.0 if is_active_turn else 9.5
		var yaw: float = sin(_time * 0.55) * amp + sin(_time * 0.23) * (amp * 0.5)
		var pitch: float = -7.0 + cos(_time * 0.72) * 2.2
		_head_pivot.rotation_degrees = Vector3(pitch, yaw, sin(_time * 0.4) * 1.6)

	# Subtle nervous right-hand tap on the table edge
	if _right_hand_pivot:
		var tap_wave: float = maxf(0.0, sin(_time * 4.2) - 0.74) * 3.5
		var gate: float = 1.0 if (is_active_turn or sin(_time * 0.48) > 0.35) else 0.0
		_right_hand_pivot.position.y = _base_right_hand_y + tap_wave * gate * 0.011
		_right_hand_pivot.rotation_degrees.x = -tap_wave * gate * 7.0


func _make_mat(color: Color, roughness: float = 0.75, metallic: float = 0.05) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


func _add_mesh(parent: Node3D, node_name: String, mesh: Mesh, pos: Vector3, rot_deg: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _build_character() -> void:
	var mat_coat := _make_mat(coat_color, 0.78, 0.05)
	var mat_coat_trim := _make_mat(coat_color.lightened(0.14), 0.72, 0.06)
	var mat_shirt := _make_mat(Color(0.80, 0.76, 0.70), 0.74, 0.0)
	var mat_accent := _make_mat(accent_color, 0.56, 0.08)
	var mat_skin := _make_mat(Color(0.62, 0.52, 0.45), 0.66, 0.02)
	var mat_shadow_eye := _make_mat(Color(0.05, 0.04, 0.04), 0.85, 0.0)
	var mat_glove := _make_mat(Color(0.14, 0.11, 0.10), 0.50, 0.10)
	var mat_hat := _make_mat(coat_color.darkened(0.28), 0.84, 0.04)
	var mat_brass := _make_mat(Color(0.84, 0.66, 0.28), 0.26, 0.88)
	var mat_mask := _make_mat(Color(0.88, 0.84, 0.76), 0.36, 0.10)
	var mat_smoked_glass := _make_mat(Color(0.07, 0.07, 0.08), 0.12, 0.35)

	# Seated pelvis/lower coat resting on stool (stool seat top ~0.60m)
	var seat_block := CylinderMesh.new()
	seat_block.top_radius = 0.19
	seat_block.bottom_radius = 0.21
	seat_block.height = 0.22
	seat_block.radial_segments = 16
	_add_mesh(self, "SeatedBase", seat_block, Vector3(0.0, 0.67, 0.02), Vector3.ZERO, mat_coat)

	# Torso pivot
	_torso_pivot = Node3D.new()
	_torso_pivot.name = "TorsoPivot"
	_torso_pivot.position = Vector3(0.0, _base_torso_y, 0.0)
	add_child(_torso_pivot)

	# Main Noir coat torso
	var torso_mesh := CylinderMesh.new()
	torso_mesh.top_radius = 0.225
	torso_mesh.bottom_radius = 0.175
	torso_mesh.height = 0.46
	torso_mesh.radial_segments = 18
	_add_mesh(_torso_pivot, "TorsoCoat", torso_mesh, Vector3(0.0, 0.22, 0.0), Vector3.ZERO, mat_coat)

	# Structured shoulders + collar yoke
	var shoulder_mesh := CapsuleMesh.new()
	shoulder_mesh.radius = 0.092
	shoulder_mesh.height = 0.50
	shoulder_mesh.radial_segments = 14
	_add_mesh(_torso_pivot, "Shoulders", shoulder_mesh, Vector3(0.0, 0.40, 0.0), Vector3(0.0, 0.0, 90.0), mat_coat_trim)

	# Coat collar wrapping neck
	var collar_mesh := CylinderMesh.new()
	collar_mesh.top_radius = 0.095
	collar_mesh.bottom_radius = 0.115
	collar_mesh.height = 0.08
	collar_mesh.radial_segments = 14
	_add_mesh(_torso_pivot, "CoatCollar", collar_mesh, Vector3(0.0, 0.45, 0.015), Vector3(-6.0, 0.0, 0.0), mat_coat_trim)

	# Shirt front & Noir tie
	var shirt_mesh := BoxMesh.new()
	shirt_mesh.size = Vector3(0.11, 0.24, 0.04)
	_add_mesh(_torso_pivot, "ShirtFront", shirt_mesh, Vector3(0.0, 0.31, -0.178), Vector3(8.0, 0.0, 0.0), mat_shirt)

	var tie_mesh := BoxMesh.new()
	tie_mesh.size = Vector3(0.036, 0.22, 0.02)
	_add_mesh(_torso_pivot, "Tie", tie_mesh, Vector3(0.0, 0.29, -0.198), Vector3(8.0, 0.0, 0.0), mat_accent)

	# High Noir lapels
	var lapel_mesh := BoxMesh.new()
	lapel_mesh.size = Vector3(0.056, 0.25, 0.042)
	_add_mesh(_torso_pivot, "LapelLeft", lapel_mesh, Vector3(-0.078, 0.32, -0.176), Vector3(6.0, 14.0, -10.0), mat_coat_trim)
	_add_mesh(_torso_pivot, "LapelRight", lapel_mesh, Vector3(0.078, 0.32, -0.176), Vector3(6.0, -14.0, 10.0), mat_coat_trim)

	# Natural resting upper arms connecting shoulders down toward table forearms
	var upper_arm := CapsuleMesh.new()
	upper_arm.radius = 0.056
	upper_arm.height = 0.34
	upper_arm.radial_segments = 12
	_add_mesh(_torso_pivot, "UpperArmLeft", upper_arm, Vector3(-0.23, 0.24, -0.11), Vector3(38.0, 0.0, 8.0), mat_coat)
	_add_mesh(_torso_pivot, "UpperArmRight", upper_arm, Vector3(0.23, 0.24, -0.11), Vector3(38.0, 0.0, -8.0), mat_coat)

	# Neck
	var neck_mesh := CylinderMesh.new()
	neck_mesh.top_radius = 0.056
	neck_mesh.bottom_radius = 0.066
	neck_mesh.height = 0.11
	neck_mesh.radial_segments = 12
	_add_mesh(_torso_pivot, "Neck", neck_mesh, Vector3(0.0, 0.49, -0.01), Vector3.ZERO, mat_skin)

	# Head pivot
	_head_pivot = Node3D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = Vector3(0.0, 0.54, -0.015)
	_torso_pivot.add_child(_head_pivot)

	# Sculpted Noir head
	var head_mesh := CapsuleMesh.new()
	head_mesh.radius = 0.105
	head_mesh.height = 0.25
	head_mesh.radial_segments = 18
	_add_mesh(_head_pivot, "HeadMesh", head_mesh, Vector3(0.0, 0.10, 0.0), Vector3.ZERO, mat_skin)

	# Brow shadow ridge + Nose ridge
	var brow_mesh := BoxMesh.new()
	brow_mesh.size = Vector3(0.13, 0.022, 0.036)
	_add_mesh(_head_pivot, "BrowRidge", brow_mesh, Vector3(0.0, 0.136, -0.092), Vector3(8.0, 0.0, 0.0), mat_skin)

	var nose_mesh := BoxMesh.new()
	nose_mesh.size = Vector3(0.022, 0.042, 0.030)
	_add_mesh(_head_pivot, "Nose", nose_mesh, Vector3(0.0, 0.094, -0.102), Vector3(-12.0, 0.0, 0.0), mat_skin)

	# Natural dark shadowed eyes (NO neon glow!)
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.011
	eye_mesh.height = 0.016
	_add_mesh(_head_pivot, "EyeLeft", eye_mesh, Vector3(-0.036, 0.116, -0.094), Vector3.ZERO, mat_shadow_eye)
	_add_mesh(_head_pivot, "EyeRight", eye_mesh, Vector3(0.036, 0.116, -0.094), Vector3.ZERO, mat_shadow_eye)

	# Style-specific Noir headgear & accessories
	match style:
		Style.FEDORA_DETECTIVE:
			var brim := CylinderMesh.new()
			brim.top_radius = 0.20
			brim.bottom_radius = 0.21
			brim.height = 0.014
			brim.radial_segments = 24
			_add_mesh(_head_pivot, "FedoraBrim", brim, Vector3(0.0, 0.180, -0.014), Vector3(11.0, 0.0, -3.0), mat_hat)
			var crown := CylinderMesh.new()
			crown.top_radius = 0.096
			crown.bottom_radius = 0.118
			crown.height = 0.115
			crown.radial_segments = 20
			_add_mesh(_head_pivot, "FedoraCrown", crown, Vector3(0.0, 0.236, -0.006), Vector3(11.0, 0.0, -3.0), mat_hat)
			var ribbon := CylinderMesh.new()
			ribbon.top_radius = 0.119
			ribbon.bottom_radius = 0.121
			ribbon.height = 0.022
			ribbon.radial_segments = 20
			_add_mesh(_head_pivot, "FedoraRibbon", ribbon, Vector3(0.0, 0.194, -0.010), Vector3(11.0, 0.0, -3.0), mat_accent)

		Style.MASQUERADE_MASK:
			var mask_bar := BoxMesh.new()
			mask_bar.size = Vector3(0.178, 0.064, 0.044)
			_add_mesh(_head_pivot, "NoirMask", mask_bar, Vector3(0.0, 0.118, -0.088), Vector3.ZERO, mat_mask)
			var mask_trim := BoxMesh.new()
			mask_trim.size = Vector3(0.184, 0.009, 0.048)
			_add_mesh(_head_pivot, "MaskTrim", mask_trim, Vector3(0.0, 0.148, -0.088), Vector3.ZERO, mat_brass)
			var hair := SphereMesh.new()
			hair.radius = 0.114
			hair.height = 0.165
			_add_mesh(_head_pivot, "SlickHair", hair, Vector3(0.0, 0.165, 0.012), Vector3.ZERO, mat_hat)

		Style.FLATCAP_GLASSES:
			var cap_top := CylinderMesh.new()
			cap_top.top_radius = 0.138
			cap_top.bottom_radius = 0.118
			cap_top.height = 0.065
			cap_top.radial_segments = 20
			_add_mesh(_head_pivot, "FlatCapTop", cap_top, Vector3(0.0, 0.212, -0.012), Vector3(12.0, 0.0, 0.0), mat_hat)
			var visor := BoxMesh.new()
			visor.size = Vector3(0.142, 0.012, 0.088)
			_add_mesh(_head_pivot, "FlatCapVisor", visor, Vector3(0.0, 0.178, -0.106), Vector3(16.0, 0.0, 0.0), mat_hat)
			# Dark smoked Noir sunglasses (no glow)
			var lens := CylinderMesh.new()
			lens.top_radius = 0.029
			lens.bottom_radius = 0.029
			lens.height = 0.007
			lens.radial_segments = 16
			_add_mesh(_head_pivot, "LensLeft", lens, Vector3(-0.041, 0.116, -0.106), Vector3(90.0, 0.0, 0.0), mat_smoked_glass)
			_add_mesh(_head_pivot, "LensRight", lens, Vector3(0.041, 0.116, -0.106), Vector3(90.0, 0.0, 0.0), mat_smoked_glass)
			var rim := CylinderMesh.new()
			rim.top_radius = 0.031
			rim.bottom_radius = 0.031
			rim.height = 0.004
			rim.radial_segments = 16
			_add_mesh(_head_pivot, "LensRimLeft", rim, Vector3(-0.041, 0.116, -0.104), Vector3(90.0, 0.0, 0.0), mat_brass)
			_add_mesh(_head_pivot, "LensRimRight", rim, Vector3(0.041, 0.116, -0.104), Vector3(90.0, 0.0, 0.0), mat_brass)
			var bridge := BoxMesh.new()
			bridge.size = Vector3(0.030, 0.005, 0.005)
			_add_mesh(_head_pivot, "GlassesBridge", bridge, Vector3(0.0, 0.118, -0.108), Vector3.ZERO, mat_brass)

		Style.BOWLER_MONOCLE:
			var brim := CylinderMesh.new()
			brim.top_radius = 0.155
			brim.bottom_radius = 0.160
			brim.height = 0.014
			brim.radial_segments = 24
			_add_mesh(_head_pivot, "BowlerBrim", brim, Vector3(0.0, 0.188, 0.0), Vector3(-2.0, 0.0, 0.0), mat_hat)
			var dome := SphereMesh.new()
			dome.radius = 0.118
			dome.height = 0.21
			_add_mesh(_head_pivot, "BowlerDome", dome, Vector3(0.0, 0.225, 0.0), Vector3.ZERO, mat_hat)
			var band := CylinderMesh.new()
			band.top_radius = 0.120
			band.bottom_radius = 0.121
			band.height = 0.020
			band.radial_segments = 20
			_add_mesh(_head_pivot, "BowlerBand", band, Vector3(0.0, 0.198, 0.0), Vector3.ZERO, mat_accent)
			var monocle := CylinderMesh.new()
			monocle.top_radius = 0.027
			monocle.bottom_radius = 0.027
			monocle.height = 0.005
			monocle.radial_segments = 16
			_add_mesh(_head_pivot, "Monocle", monocle, Vector3(0.038, 0.116, -0.108), Vector3(90.0, 0.0, 0.0), mat_brass)

	# Forearms & natural gloved hands resting on the round table edge (y=0.82m)
	var hands_root := Node3D.new()
	hands_root.name = "HandsRoot"
	add_child(hands_root)

	_left_hand_pivot = _build_table_forearm_hand("LeftHandPivot", Vector3(-0.22, _base_right_hand_y, -0.40), Vector3(0.0, -14.0, 0.0), mat_glove, mat_coat, mat_shirt)
	hands_root.add_child(_left_hand_pivot)

	_right_hand_pivot = _build_table_forearm_hand("RightHandPivot", Vector3(0.22, _base_right_hand_y, -0.40), Vector3(0.0, 14.0, 0.0), mat_glove, mat_coat, mat_shirt)
	hands_root.add_child(_right_hand_pivot)

	# Sockets for revolver animation during bot turns
	_hold_socket = Node3D.new()
	_hold_socket.name = "GunHoldSocket"
	_hold_socket.position = Vector3(0.18, 1.12, -0.34)
	_hold_socket.rotation_degrees = Vector3(12.0, 12.0, -10.0)
	add_child(_hold_socket)

	_aim_socket = Node3D.new()
	_aim_socket.name = "GunAimSocket"
	# Positioned near right temple, muzzle aimed inward toward temple
	_aim_socket.position = Vector3(0.25, 1.38, -0.04)
	_aim_socket.rotation_degrees = Vector3(6.0, 88.0, 4.0)
	add_child(_aim_socket)


func _build_table_forearm_hand(node_name: String, pos: Vector3, rot_deg: Vector3, mat_glove: Material, mat_coat: Material, mat_shirt: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pos
	pivot.rotation_degrees = rot_deg

	# Forearm coat sleeve reaching back toward elbow
	var sleeve := CapsuleMesh.new()
	sleeve.radius = 0.044
	sleeve.height = 0.24
	sleeve.radial_segments = 12
	_add_mesh(pivot, "ForearmSleeve", sleeve, Vector3(0.0, 0.025, 0.13), Vector3(76.0, 0.0, 0.0), mat_coat)

	# Crisp white shirt cuff edge
	var shirt_cuff := CylinderMesh.new()
	shirt_cuff.top_radius = 0.036
	shirt_cuff.bottom_radius = 0.038
	shirt_cuff.height = 0.026
	shirt_cuff.radial_segments = 12
	_add_mesh(pivot, "ShirtCuff", shirt_cuff, Vector3(0.0, 0.004, 0.032), Vector3(90.0, 0.0, 0.0), mat_shirt)

	# Rounded wrist + gloved palm
	var palm := CapsuleMesh.new()
	palm.radius = 0.026
	palm.height = 0.088
	palm.radial_segments = 10
	var palm_mi := _add_mesh(pivot, "Palm", palm, Vector3(0.0, -0.002, -0.024), Vector3(90.0, 0.0, 0.0), mat_glove)
	palm_mi.scale = Vector3(1.35, 1.0, 0.55)

	# Tapered resting fingers
	var fingers := CapsuleMesh.new()
	fingers.radius = 0.021
	fingers.height = 0.072
	fingers.radial_segments = 10
	var fin_mi := _add_mesh(pivot, "Fingers", fingers, Vector3(0.0, -0.008, -0.080), Vector3(84.0, 0.0, 0.0), mat_glove)
	fin_mi.scale = Vector3(1.25, 1.0, 0.45)

	return pivot


func get_head_focus_position() -> Vector3:
	return to_global(Vector3(0.0, 1.32, -0.08))


func get_gun_hold_transform() -> Transform3D:
	return _hold_socket.global_transform


func get_gun_aim_transform() -> Transform3D:
	return _aim_socket.global_transform


func play_eliminate_animation() -> void:
	is_eliminated = true
	is_active_turn = false
	if _elim_tween and _elim_tween.is_valid():
		_elim_tween.kill()

	_elim_tween = create_tween()
	_elim_tween.set_parallel(true)
	if _torso_pivot:
		# Dramatic slump backward onto the bar chair
		_elim_tween.tween_property(_torso_pivot, "rotation_degrees", Vector3(-34.0, 14.0, 18.0), 0.55) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_elim_tween.tween_property(_torso_pivot, "position:y", _base_torso_y - 0.06, 0.45) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _head_pivot:
		_elim_tween.tween_property(_head_pivot, "rotation_degrees", Vector3(-28.0, 22.0, 24.0), 0.45) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func reset_pose() -> void:
	is_eliminated = false
	is_active_turn = false
	if _elim_tween and _elim_tween.is_valid():
		_elim_tween.kill()
	if _torso_pivot:
		_torso_pivot.position.y = _base_torso_y
		_torso_pivot.rotation_degrees = Vector3.ZERO
	if _head_pivot:
		_head_pivot.rotation_degrees = Vector3(-7.0, 0.0, 0.0)
	if _right_hand_pivot:
		_right_hand_pivot.position.y = _base_right_hand_y
		_right_hand_pivot.rotation_degrees = Vector3(0.0, 14.0, 0.0)
