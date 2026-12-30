extends Node3D
class_name NoirCharacter

enum Style {
	FEDORA_DETECTIVE = 0,
	MASQUERADE_MASK = 1,
	FLATCAP_GLASSES = 2,
	BOWLER_MONOCLE = 3,
}

enum ArmPose {
	REST = 0,
	HOLD_GUN = 1,
	AIM_TEMPLE = 2,
	AIM_TARGET = 3,
}

const HAT_NAMES: Array[String] = ["Fötr", "Maske", "Kasket", "Melon"]

const COAT_TONES: Array[Dictionary] = [
	{"name": "Kahve", "coat": Color(0.26, 0.16, 0.11), "accent": Color(0.72, 0.14, 0.14)},
	{"name": "Bordo", "coat": Color(0.32, 0.09, 0.14), "accent": Color(0.86, 0.66, 0.24)},
	{"name": "Lacivert", "coat": Color(0.14, 0.20, 0.30), "accent": Color(0.78, 0.42, 0.14)},
	{"name": "Zümrüt", "coat": Color(0.10, 0.24, 0.17), "accent": Color(0.84, 0.72, 0.32)},
	{"name": "Kömür", "coat": Color(0.12, 0.12, 0.14), "accent": Color(0.56, 0.18, 0.46)},
	{"name": "Tütün", "coat": Color(0.38, 0.30, 0.21), "accent": Color(0.20, 0.40, 0.68)},
]

const APPEARANCE_PRESETS: Array[Dictionary] = [
	{"name": "Dedektif", "style": Style.FEDORA_DETECTIVE, "coat": Color(0.26, 0.16, 0.11), "accent": Color(0.72, 0.14, 0.14)},
	{"name": "Maske", "style": Style.MASQUERADE_MASK, "coat": Color(0.32, 0.09, 0.14), "accent": Color(0.86, 0.66, 0.24)},
	{"name": "Kasket", "style": Style.FLATCAP_GLASSES, "coat": Color(0.14, 0.20, 0.30), "accent": Color(0.78, 0.42, 0.14)},
	{"name": "Melon", "style": Style.BOWLER_MONOCLE, "coat": Color(0.10, 0.24, 0.17), "accent": Color(0.84, 0.72, 0.32)},
	{"name": "Gölge", "style": Style.FEDORA_DETECTIVE, "coat": Color(0.12, 0.12, 0.14), "accent": Color(0.56, 0.18, 0.46)},
	{"name": "Baron", "style": Style.BOWLER_MONOCLE, "coat": Color(0.38, 0.30, 0.21), "accent": Color(0.20, 0.40, 0.68)},
]

@export var character_name: String = "Stranger"
@export var style: Style = Style.FEDORA_DETECTIVE
@export var coat_color: Color = Color(0.26, 0.16, 0.11)
@export var accent_color: Color = Color(0.62, 0.14, 0.14)
@export var phase_offset: float = 0.0
@export var show_name_tag: bool = false
@export var glasses_enabled: bool = false

var appearance_id: int = 0
var is_eliminated: bool = false
var is_active_turn: bool = false
var current_arm_pose: ArmPose = ArmPose.REST
var _aim_target_world: Vector3 = Vector3.ZERO
var _target_highlighted: bool = false
var _target_locked: bool = false
var _is_handcuffed: bool = false

var _torso_pivot: Node3D
var _neck_mesh: MeshInstance3D
var _head_pivot: Node3D
var _left_shoulder_pivot: Node3D
var _left_elbow_pivot: Node3D
var _left_wrist_pivot: Node3D
var _left_hand_root: Node3D
var _right_shoulder_pivot: Node3D
var _right_elbow_pivot: Node3D
var _right_wrist_pivot: Node3D
var _right_hand_root: Node3D
var _weapon_socket: Node3D
var _first_person_hidden: bool = false
var _speech_label: Label3D
var _name_label: Label3D
var _target_marker_root: Node3D
var _target_marker_label: Label3D
var _target_halo_mat: StandardMaterial3D
var _handcuff_label: Label3D
var _handcuff_mesh_root: Node3D
var _left_cuff_ring: Node3D
var _right_cuff_ring: Node3D
var _handcuff_chain_links: Array[MeshInstance3D] = []

var _time: float = 0.0
var _base_torso_y: float = 0.76
var _elim_tween: Tween
var _arm_tween: Tween
var _left_arm_tween: Tween
var _emote_tween: Tween


func _ready() -> void:
	_time = phase_offset
	_build_character()
	_set_left_arm_rest()
	set_arm_pose(ArmPose.REST, 0.0)


func _process(delta: float) -> void:
	if is_eliminated:
		return
	_time += delta

	# Calm, eerie breathing on TorsoPivot
	if _torso_pivot:
		var breath: float = sin(_time * 1.45)
		_torso_pivot.position.y = _base_torso_y + breath * 0.007
		_torso_pivot.rotation.x = deg_to_rad(2.5 + breath * 1.0)

	# Subtle watchful head glance (steadier when aiming)
	if _head_pivot:
		var amp: float = 2.0 if (current_arm_pose == ArmPose.AIM_TEMPLE or current_arm_pose == ArmPose.AIM_TARGET) else (4.0 if is_active_turn else 9.0)
		var yaw: float = sin(_time * 0.55) * amp + sin(_time * 0.23) * (amp * 0.45)
		var pitch: float = -6.0 + cos(_time * 0.72) * 2.0
		_head_pivot.rotation_degrees = Vector3(pitch, yaw, sin(_time * 0.4) * 1.4)

	# Smoothly keep WeaponSocket oriented toward temple or target every frame
	if _weapon_socket:
		var blend: float = clampf(delta * 18.0, 0.0, 1.0)
		if current_arm_pose == ArmPose.AIM_TEMPLE and _head_pivot:
			var temple_world: Vector3 = _head_pivot.to_global(Vector3(0.08, 0.11, -0.01))
			var sock_pos: Vector3 = _weapon_socket.global_position
			if sock_pos.distance_squared_to(temple_world) > 0.001:
				var desired_xf := Transform3D(Basis(), sock_pos).looking_at(temple_world, Vector3.UP)
				var cur_q: Quaternion = _weapon_socket.global_transform.basis.get_rotation_quaternion()
				var tgt_q: Quaternion = desired_xf.basis.get_rotation_quaternion()
				_weapon_socket.global_transform = Transform3D(Basis(cur_q.slerp(tgt_q, blend)), sock_pos)
		elif current_arm_pose == ArmPose.AIM_TARGET:
			var sock_pos2: Vector3 = _weapon_socket.global_position
			if sock_pos2.distance_squared_to(_aim_target_world) > 0.005:
				var desired_xf2 := Transform3D(Basis(), sock_pos2).looking_at(_aim_target_world, Vector3.UP)
				var cur_q2: Quaternion = _weapon_socket.global_transform.basis.get_rotation_quaternion()
				var tgt_q2: Quaternion = desired_xf2.basis.get_rotation_quaternion()
				_weapon_socket.global_transform = Transform3D(Basis(cur_q2.slerp(tgt_q2, blend)), sock_pos2)

	# Pulsing bright green [HEDEF SEÇ] marker when selecting target
	if _target_highlighted and not _first_person_hidden and _target_marker_root:
		var pulse: float = 1.0 + sin(_time * 6.5) * 0.08
		_target_marker_root.scale = Vector3.ONE * pulse
		_target_marker_root.position.y = 1.73 + sin(_time * 4.5) * 0.016

	# Keep compact 3-link handcuff chain anchored strictly between the character's two wrists
	if _is_handcuffed:
		_update_handcuff_chain()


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
	var mat_coat := _make_mat(coat_color, 0.76, 0.05)
	var mat_coat_trim := _make_mat(coat_color.lightened(0.16), 0.70, 0.06)
	var mat_shirt := _make_mat(Color(0.82, 0.78, 0.72), 0.74, 0.0)
	var mat_accent := _make_mat(accent_color, 0.54, 0.08)
	var mat_skin := _make_mat(Color(0.64, 0.54, 0.47), 0.66, 0.02)
	var mat_shadow_eye := _make_mat(Color(0.05, 0.04, 0.04), 0.85, 0.0)
	var mat_glove := _make_mat(Color(0.15, 0.12, 0.11), 0.48, 0.10)
	var mat_hat := _make_mat(coat_color.darkened(0.24), 0.82, 0.04)
	var mat_brass := _make_mat(Color(0.84, 0.66, 0.28), 0.26, 0.88)
	var mat_mask := _make_mat(Color(0.88, 0.84, 0.76), 0.36, 0.10)
	var mat_smoked_glass := _make_mat(Color(0.07, 0.07, 0.08), 0.12, 0.35)

	# Seated pelvis/lower coat resting on stool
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

	var torso_mesh := CylinderMesh.new()
	torso_mesh.top_radius = 0.225
	torso_mesh.bottom_radius = 0.175
	torso_mesh.height = 0.46
	torso_mesh.radial_segments = 18
	var torso_mi: MeshInstance3D = _add_mesh(_torso_pivot, "TorsoCoat", torso_mesh, Vector3(0.0, 0.22, 0.0), Vector3.ZERO, mat_coat)
	# Slightly flatten Z depth (front surface ~ -0.172) so shirt, tie & lapels sit cleanly proud with ZERO Z-fighting!
	torso_mi.scale = Vector3(1.0, 1.0, 0.82)

	var shoulder_mesh := CapsuleMesh.new()
	shoulder_mesh.radius = 0.090
	shoulder_mesh.height = 0.50
	shoulder_mesh.radial_segments = 14
	_add_mesh(_torso_pivot, "Shoulders", shoulder_mesh, Vector3(0.0, 0.40, 0.0), Vector3(0.0, 0.0, 90.0), mat_coat_trim)

	var collar_mesh := CylinderMesh.new()
	collar_mesh.top_radius = 0.095
	collar_mesh.bottom_radius = 0.115
	collar_mesh.height = 0.08
	collar_mesh.radial_segments = 14
	_add_mesh(_torso_pivot, "CoatCollar", collar_mesh, Vector3(0.0, 0.45, 0.015), Vector3(-6.0, 0.0, 0.0), mat_coat_trim)

	var shirt_mesh := BoxMesh.new()
	shirt_mesh.size = Vector3(0.104, 0.23, 0.022)
	_add_mesh(_torso_pivot, "ShirtFront", shirt_mesh, Vector3(0.0, 0.305, -0.188), Vector3(6.0, 0.0, 0.0), mat_shirt)

	var tie_mesh := BoxMesh.new()
	tie_mesh.size = Vector3(0.032, 0.21, 0.012)
	_add_mesh(_torso_pivot, "Tie", tie_mesh, Vector3(0.0, 0.295, -0.207), Vector3(6.0, 0.0, 0.0), mat_accent)

	var lapel_mesh := BoxMesh.new()
	lapel_mesh.size = Vector3(0.052, 0.24, 0.020)
	_add_mesh(_torso_pivot, "LapelLeft", lapel_mesh, Vector3(-0.084, 0.315, -0.192), Vector3(6.0, 16.0, -10.0), mat_coat_trim)
	_add_mesh(_torso_pivot, "LapelRight", lapel_mesh, Vector3(0.084, 0.315, -0.192), Vector3(6.0, -16.0, 10.0), mat_coat_trim)

	# Nested articulated LEFT & RIGHT ARMS (Torso -> ShoulderPivot -> UpperArm -> ElbowPivot -> Forearm -> WristPivot -> HandRoot -> WeaponSocket)
	var left_arm: Dictionary = _build_articulated_arm(-1.0, mat_coat, mat_shirt, mat_glove)
	_left_shoulder_pivot = left_arm["shoulder"] as Node3D
	_left_elbow_pivot = left_arm["elbow"] as Node3D
	_left_wrist_pivot = left_arm["wrist"] as Node3D
	_left_hand_root = left_arm["hand"] as Node3D

	var right_arm: Dictionary = _build_articulated_arm(1.0, mat_coat, mat_shirt, mat_glove)
	_right_shoulder_pivot = right_arm["shoulder"] as Node3D
	_right_elbow_pivot = right_arm["elbow"] as Node3D
	_right_wrist_pivot = right_arm["wrist"] as Node3D
	_right_hand_root = right_arm["hand"] as Node3D
	_weapon_socket = right_arm["socket"] as Node3D

	# Compact wrist-mounted steel cuffs (wrap around forearm local -Y; hole axis is +Y)
	var mat_cuff_steel := _make_mat(Color(0.76, 0.80, 0.84), 0.24, 0.90)
	var cuff_torus := TorusMesh.new()
	cuff_torus.inner_radius = 0.036
	cuff_torus.outer_radius = 0.043
	cuff_torus.rings = 16
	cuff_torus.ring_segments = 8
	var lug_mesh := BoxMesh.new()
	lug_mesh.size = Vector3(0.010, 0.012, 0.014)

	_left_cuff_ring = Node3D.new()
	_left_cuff_ring.name = "LeftWristCuff"
	_left_cuff_ring.position = Vector3(0.0, -0.012, 0.0)
	_left_cuff_ring.visible = false
	_left_wrist_pivot.add_child(_left_cuff_ring)
	var lc_mi := _add_mesh(_left_cuff_ring, "LeftCuffTorus", cuff_torus, Vector3.ZERO, Vector3.ZERO, mat_cuff_steel)
	lc_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lc_lug := _add_mesh(_left_cuff_ring, "LeftCuffLug", lug_mesh, Vector3(0.041, 0.0, 0.0), Vector3.ZERO, mat_cuff_steel)
	lc_lug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_right_cuff_ring = Node3D.new()
	_right_cuff_ring.name = "RightWristCuff"
	_right_cuff_ring.position = Vector3(0.0, -0.012, 0.0)
	_right_cuff_ring.visible = false
	_right_wrist_pivot.add_child(_right_cuff_ring)
	var rc_mi := _add_mesh(_right_cuff_ring, "RightCuffTorus", cuff_torus, Vector3.ZERO, Vector3.ZERO, mat_cuff_steel)
	rc_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rc_lug := _add_mesh(_right_cuff_ring, "RightCuffLug", lug_mesh, Vector3(-0.041, 0.0, 0.0), Vector3.ZERO, mat_cuff_steel)
	rc_lug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Neck & Head
	var neck_mesh := CylinderMesh.new()
	neck_mesh.top_radius = 0.056
	neck_mesh.bottom_radius = 0.066
	neck_mesh.height = 0.11
	neck_mesh.radial_segments = 12
	_neck_mesh = _add_mesh(_torso_pivot, "Neck", neck_mesh, Vector3(0.0, 0.49, -0.01), Vector3.ZERO, mat_skin)

	_head_pivot = Node3D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = Vector3(0.0, 0.54, -0.015)
	_torso_pivot.add_child(_head_pivot)

	var head_mesh := CapsuleMesh.new()
	head_mesh.radius = 0.105
	head_mesh.height = 0.25
	head_mesh.radial_segments = 18
	_add_mesh(_head_pivot, "HeadMesh", head_mesh, Vector3(0.0, 0.10, 0.0), Vector3.ZERO, mat_skin)

	var brow_mesh := BoxMesh.new()
	brow_mesh.size = Vector3(0.13, 0.022, 0.036)
	_add_mesh(_head_pivot, "BrowRidge", brow_mesh, Vector3(0.0, 0.136, -0.092), Vector3(8.0, 0.0, 0.0), mat_skin)

	var nose_mesh := BoxMesh.new()
	nose_mesh.size = Vector3(0.022, 0.042, 0.030)
	_add_mesh(_head_pivot, "Nose", nose_mesh, Vector3(0.0, 0.094, -0.102), Vector3(-12.0, 0.0, 0.0), mat_skin)

	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.011
	eye_mesh.height = 0.016
	_add_mesh(_head_pivot, "EyeLeft", eye_mesh, Vector3(-0.036, 0.116, -0.094), Vector3.ZERO, mat_shadow_eye)
	_add_mesh(_head_pivot, "EyeRight", eye_mesh, Vector3(0.036, 0.116, -0.094), Vector3.ZERO, mat_shadow_eye)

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

	# Optional smoked brass-rimmed Noir glasses (can be combined with ANY hat style!)
	if glasses_enabled:
		var lens := CylinderMesh.new()
		lens.top_radius = 0.029
		lens.bottom_radius = 0.029
		lens.height = 0.007
		lens.radial_segments = 16
		_add_mesh(_head_pivot, "LensLeft", lens, Vector3(-0.041, 0.116, -0.110), Vector3(90.0, 0.0, 0.0), mat_smoked_glass)
		_add_mesh(_head_pivot, "LensRight", lens, Vector3(0.041, 0.116, -0.110), Vector3(90.0, 0.0, 0.0), mat_smoked_glass)
		var rim := CylinderMesh.new()
		rim.top_radius = 0.031
		rim.bottom_radius = 0.031
		rim.height = 0.004
		rim.radial_segments = 16
		_add_mesh(_head_pivot, "LensRimLeft", rim, Vector3(-0.041, 0.116, -0.108), Vector3(90.0, 0.0, 0.0), mat_brass)
		_add_mesh(_head_pivot, "LensRimRight", rim, Vector3(0.041, 0.116, -0.108), Vector3(90.0, 0.0, 0.0), mat_brass)
		var bridge := BoxMesh.new()
		bridge.size = Vector3(0.030, 0.005, 0.005)
		_add_mesh(_head_pivot, "GlassesBridge", bridge, Vector3(0.0, 0.118, -0.112), Vector3.ZERO, mat_brass)

	# Compact 3D Billboard Speech Bubble above character head (above hats & clear of top HUD)
	var speech_root := Node3D.new()
	speech_root.name = "SpeechBubbleRoot"
	speech_root.position = Vector3(0.0, 1.82, -0.02)
	speech_root.visible = false
	add_child(speech_root)

	var bg_quad := MeshInstance3D.new()
	bg_quad.name = "BubbleBackdrop"
	var qmesh := QuadMesh.new()
	qmesh.size = Vector2(0.38, 0.095)
	bg_quad.mesh = qmesh
	var bg_mat := StandardMaterial3D.new()
	bg_mat.albedo_color = Color(0.06, 0.05, 0.045, 0.84)
	bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg_mat.no_depth_test = true
	bg_quad.material_override = bg_mat
	bg_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	speech_root.add_child(bg_quad)

	_speech_label = Label3D.new()
	_speech_label.name = "SpeechBubble3D"
	_speech_label.position = Vector3(0.0, 0.0, 0.0)
	_speech_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_speech_label.font_size = 24
	_speech_label.pixel_size = 0.00165
	_speech_label.modulate = Color(1.0, 0.94, 0.80, 1.0)
	_speech_label.outline_modulate = Color(0.05, 0.04, 0.03, 0.95)
	_speech_label.outline_size = 7
	_speech_label.shaded = false
	_speech_label.no_depth_test = true
	_speech_label.render_priority = 2
	speech_root.add_child(_speech_label)

	_name_label = Label3D.new()
	_name_label.name = "NameTag3D"
	_name_label.position = Vector3(0.0, 1.68, -0.02)
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 18
	_name_label.pixel_size = 0.00125
	_name_label.modulate = Color(1.0, 0.92, 0.74, 1.0)
	_name_label.outline_modulate = Color(0.05, 0.04, 0.03, 0.96)
	_name_label.outline_size = 6
	_name_label.shaded = false
	_name_label.no_depth_test = false
	_name_label.render_priority = 1
	_name_label.text = character_name
	_name_label.visible = show_name_tag
	add_child(_name_label)

	# Handcuffed status tag above name & cleanly above tallest hat (1.63m)
	_handcuff_label = Label3D.new()
	_handcuff_label.name = "HandcuffTag3D"
	_handcuff_label.position = Vector3(0.0, 1.745, -0.02)
	_handcuff_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_handcuff_label.font_size = 17
	_handcuff_label.pixel_size = 0.00120
	_handcuff_label.modulate = Color(0.72, 0.90, 1.0, 1.0)
	_handcuff_label.outline_modulate = Color(0.05, 0.09, 0.14, 0.96)
	_handcuff_label.outline_size = 6
	_handcuff_label.shaded = false
	_handcuff_label.no_depth_test = false
	_handcuff_label.render_priority = 2
	_handcuff_label.text = "[KELEPÇELİ]"
	_handcuff_label.visible = false
	add_child(_handcuff_label)

	# Compact 3-link sagging steel chain positioned dynamically between wrist lugs
	_handcuff_mesh_root = Node3D.new()
	_handcuff_mesh_root.name = "Handcuffs3D"
	_handcuff_mesh_root.visible = false
	add_child(_handcuff_mesh_root)

	_handcuff_chain_links.clear()
	var link_mesh := TorusMesh.new()
	link_mesh.inner_radius = 0.0055
	link_mesh.outer_radius = 0.0095
	link_mesh.rings = 10
	link_mesh.ring_segments = 6
	for li in range(3):
		var link_mi := _add_mesh(_handcuff_mesh_root, "ChainLink_%d" % li, link_mesh, Vector3.ZERO, Vector3.ZERO, mat_cuff_steel)
		link_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_handcuff_chain_links.append(link_mi)

	# Bright green pulsing [HEDEF SEÇ] indicator for target shooting
	_target_marker_root = Node3D.new()
	_target_marker_root.name = "TargetSelectMarker"
	_target_marker_root.position = Vector3(0.0, 1.73, -0.02)
	_target_marker_root.visible = false
	add_child(_target_marker_root)

	var ring_mi := MeshInstance3D.new()
	ring_mi.name = "TargetHalo"
	var halo_torus := TorusMesh.new()
	halo_torus.inner_radius = 0.145
	halo_torus.outer_radius = 0.172
	halo_torus.rings = 24
	halo_torus.ring_segments = 8
	ring_mi.mesh = halo_torus
	_target_halo_mat = StandardMaterial3D.new()
	_target_halo_mat.albedo_color = Color(0.24, 1.0, 0.46)
	_target_halo_mat.emission_enabled = true
	_target_halo_mat.emission = Color(0.18, 0.96, 0.42)
	_target_halo_mat.emission_energy_multiplier = 3.2
	_target_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mi.material_override = _target_halo_mat
	ring_mi.position = Vector3(0.0, -0.08, 0.0)
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_target_marker_root.add_child(ring_mi)

	_target_marker_label = Label3D.new()
	_target_marker_label.name = "TargetLabel3D"
	_target_marker_label.position = Vector3(0.0, 0.02, 0.0)
	_target_marker_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_target_marker_label.font_size = 21
	_target_marker_label.pixel_size = 0.00135
	_target_marker_label.modulate = Color(0.38, 1.0, 0.56, 1.0)
	_target_marker_label.outline_modulate = Color(0.02, 0.12, 0.05, 0.98)
	_target_marker_label.outline_size = 7
	_target_marker_label.shaded = false
	_target_marker_label.no_depth_test = false
	_target_marker_label.render_priority = 3
	_target_marker_label.text = "[HEDEF SEÇ]\n%s" % character_name
	_target_marker_root.add_child(_target_marker_label)


func _build_articulated_arm(side: float, mat_coat: Material, mat_shirt: Material, mat_glove: Material) -> Dictionary:
	var prefix: String = "Right" if side > 0.0 else "Left"

	var shoulder_pivot := Node3D.new()
	shoulder_pivot.name = "%sShoulderPivot" % prefix
	shoulder_pivot.position = Vector3(side * 0.22, 0.39, -0.015)
	_torso_pivot.add_child(shoulder_pivot)

	var shoulder_sphere := SphereMesh.new()
	shoulder_sphere.radius = 0.064
	shoulder_sphere.height = 0.128
	shoulder_sphere.radial_segments = 14
	shoulder_sphere.rings = 8
	_add_mesh(shoulder_pivot, "%sShoulderSphere" % prefix, shoulder_sphere, Vector3.ZERO, Vector3.ZERO, mat_coat)

	var upper_arm := CylinderMesh.new()
	upper_arm.top_radius = 0.056
	upper_arm.bottom_radius = 0.049
	upper_arm.height = 0.27
	upper_arm.radial_segments = 12
	_add_mesh(shoulder_pivot, "%sUpperArmMesh" % prefix, upper_arm, Vector3(0.0, -0.13, 0.0), Vector3.ZERO, mat_coat)

	var elbow_pivot := Node3D.new()
	elbow_pivot.name = "%sElbowPivot" % prefix
	elbow_pivot.position = Vector3(0.0, -0.26, 0.0)
	shoulder_pivot.add_child(elbow_pivot)

	var elbow_sphere := SphereMesh.new()
	elbow_sphere.radius = 0.052
	elbow_sphere.height = 0.104
	elbow_sphere.radial_segments = 14
	elbow_sphere.rings = 8
	_add_mesh(elbow_pivot, "%sElbowSphere" % prefix, elbow_sphere, Vector3.ZERO, Vector3.ZERO, mat_coat)

	var forearm := CylinderMesh.new()
	forearm.top_radius = 0.047
	forearm.bottom_radius = 0.039
	forearm.height = 0.243
	forearm.radial_segments = 12
	_add_mesh(elbow_pivot, "%sForearmMesh" % prefix, forearm, Vector3(0.0, -0.1165, 0.0), Vector3.ZERO, mat_coat)

	var wrist_pivot := Node3D.new()
	wrist_pivot.name = "%sWristPivot" % prefix
	wrist_pivot.position = Vector3(0.0, -0.24, 0.0)
	elbow_pivot.add_child(wrist_pivot)

	var shirt_cuff := CylinderMesh.new()
	shirt_cuff.top_radius = 0.0355
	shirt_cuff.bottom_radius = 0.0345
	shirt_cuff.height = 0.028
	shirt_cuff.radial_segments = 12
	_add_mesh(wrist_pivot, "%sShirtCuff" % prefix, shirt_cuff, Vector3(0.0, -0.008, 0.0), Vector3.ZERO, mat_shirt)

	var hand_root := Node3D.new()
	hand_root.name = "%sHandRoot" % prefix
	hand_root.position = Vector3(0.0, -0.048, 0.0)
	hand_root.scale = Vector3.ONE
	wrist_pivot.add_child(hand_root)

	var palm := SphereMesh.new()
	palm.radius = 0.038
	palm.height = 0.080
	palm.radial_segments = 12
	palm.rings = 8
	var palm_mi := _add_mesh(hand_root, "%sPalmMesh" % prefix, palm, Vector3(0.0, 0.004, 0.0), Vector3.ZERO, mat_glove)
	palm_mi.scale = Vector3(1.05, 1.0, 0.78)

	var fingers := CapsuleMesh.new()
	fingers.radius = 0.024
	fingers.height = 0.068
	fingers.radial_segments = 10
	var fin_mi := _add_mesh(hand_root, "%sFingersMesh" % prefix, fingers, Vector3(0.0, -0.024, -0.012), Vector3.ZERO, mat_glove)
	fin_mi.scale = Vector3(1.2, 1.0, 0.65)

	var thumb := CapsuleMesh.new()
	thumb.radius = 0.013
	thumb.height = 0.045
	thumb.radial_segments = 8
	_add_mesh(hand_root, "%sThumbMesh" % prefix, thumb, Vector3(-side * 0.030, -0.002, -0.020), Vector3(24.0, 0.0, side * 26.0), mat_glove)

	var socket: Node3D = null
	if side > 0.0:
		socket = Node3D.new()
		socket.name = "WeaponSocket"
		socket.position = Vector3(0.0, -0.008, -0.010)
		socket.rotation_degrees = Vector3(-76.0, 0.0, 0.0)
		hand_root.add_child(socket)

	return {
		"shoulder": shoulder_pivot,
		"elbow": elbow_pivot,
		"wrist": wrist_pivot,
		"hand": hand_root,
		"socket": socket,
	}


func _set_left_arm_rest() -> void:
	if _left_shoulder_pivot:
		_left_shoulder_pivot.rotation_degrees = Vector3(24.0, 14.0, -6.0)
	if _left_elbow_pivot:
		_left_elbow_pivot.rotation_degrees = Vector3(56.0, -12.0, 18.0)


func set_arm_pose(pose: ArmPose, duration: float = 0.36) -> void:
	current_arm_pose = pose
	if not _right_shoulder_pivot or not _right_elbow_pivot or not _weapon_socket:
		return

	var shoulder_rot := Vector3.ZERO
	var elbow_rot := Vector3.ZERO
	var socket_rot := Vector3(-76.0, 0.0, 0.0)

	match pose:
		ArmPose.REST:
			if _is_handcuffed:
				shoulder_rot = Vector3(20.0, -8.0, -4.0)
				elbow_rot = Vector3(54.0, 4.0, -34.0)
			else:
				# Forearm angles forward so gloved hand rests cleanly on the round table edge
				shoulder_rot = Vector3(24.0, -14.0, 6.0)
				elbow_rot = Vector3(56.0, 12.0, -18.0)
			socket_rot = Vector3(-76.0, 0.0, 0.0)
		ArmPose.HOLD_GUN:
			# Upper arm lifts forward; forearm bends inward over table for clear cylinder spin
			shoulder_rot = Vector3(42.0, -8.0, 10.0)
			elbow_rot = Vector3(64.0, 8.0, -32.0)
			socket_rot = Vector3(-86.0, 26.0, 10.0)
		ArmPose.AIM_TEMPLE:
			# Elbow at (+0.46, 1.08, -0.08), hand at (+0.48, 1.35, +0.03) — muzzle stops outside right temple
			shoulder_rot = Vector3(24.0, 10.0, 72.0)
			elbow_rot = Vector3(-14.0, 0.0, 108.0)
			socket_rot = Vector3(0.0, 90.0, 0.0)
		ArmPose.AIM_TARGET:
			# Dynamic azimuth toward target in character local space
			var local_tgt: Vector3 = to_local(_aim_target_world)
			var yaw_deg: float = clampf(rad_to_deg(atan2(-local_tgt.x, -local_tgt.z)), -55.0, 55.0)
			shoulder_rot = Vector3(74.0, yaw_deg, 6.0)
			elbow_rot = Vector3(14.0, 0.0, -6.0)
			socket_rot = Vector3(-84.0, 0.0, 0.0)

	if _arm_tween and _arm_tween.is_valid():
		_arm_tween.kill()

	if duration <= 0.0:
		_right_shoulder_pivot.rotation_degrees = shoulder_rot
		_right_elbow_pivot.rotation_degrees = elbow_rot
		if pose == ArmPose.AIM_TEMPLE:
			_align_socket_to_own_temple()
		elif pose == ArmPose.AIM_TARGET:
			_align_socket_to_world_target()
		else:
			_weapon_socket.rotation_degrees = socket_rot
		return

	_arm_tween = create_tween()
	_arm_tween.set_parallel(true)
	_arm_tween.tween_property(_right_shoulder_pivot, "rotation_degrees", shoulder_rot, duration) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_arm_tween.tween_property(_right_elbow_pivot, "rotation_degrees", elbow_rot, duration) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if pose != ArmPose.AIM_TEMPLE and pose != ArmPose.AIM_TARGET:
		_arm_tween.tween_property(_weapon_socket, "rotation_degrees", socket_rot, duration) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func set_aim_target_world(target_world_pos: Vector3) -> void:
	_aim_target_world = target_world_pos


func _align_socket_to_own_temple() -> void:
	if not _weapon_socket or not _head_pivot:
		return
	var head_center_world: Vector3 = _head_pivot.to_global(Vector3(0.08, 0.11, -0.01))
	var sock_pos: Vector3 = _weapon_socket.global_position
	if sock_pos.distance_squared_to(head_center_world) > 0.001:
		_weapon_socket.look_at(head_center_world, Vector3.UP)


func _align_socket_to_world_target() -> void:
	if not _weapon_socket:
		return
	var sock_pos: Vector3 = _weapon_socket.global_position
	if sock_pos.distance_squared_to(_aim_target_world) > 0.005:
		_weapon_socket.look_at(_aim_target_world, Vector3.UP)


func set_first_person_head_hidden(hidden: bool) -> void:
	_first_person_hidden = hidden
	if _head_pivot:
		_head_pivot.visible = not hidden
	if _neck_mesh:
		_neck_mesh.visible = not hidden
	if hidden:
		if _name_label:
			_name_label.visible = false
		if _handcuff_label:
			_handcuff_label.visible = false
		if _target_marker_root:
			_target_marker_root.visible = false
		var speech_root := get_node_or_null("SpeechBubbleRoot") as Node3D
		if speech_root:
			speech_root.visible = false
	else:
		if _name_label:
			_name_label.visible = show_name_tag and not is_eliminated and not _target_highlighted
		if _handcuff_label:
			_handcuff_label.visible = _is_handcuffed and not is_eliminated
		if _target_marker_root:
			_target_marker_root.visible = _target_highlighted and not is_eliminated


func get_first_person_eye_position() -> Vector3:
	return to_global(Vector3(0.0, 1.43, -0.06))


func get_first_person_look_target() -> Vector3:
	return to_global(Vector3(0.0, 1.15, -1.47))


func get_weapon_socket() -> Node3D:
	return _weapon_socket


func show_emote(text: String, duration: float = 2.0) -> void:
	var speech_root := get_node_or_null("SpeechBubbleRoot") as Node3D
	if not speech_root or not _speech_label or is_eliminated or _first_person_hidden:
		return
	_speech_label.text = text
	speech_root.visible = true
	speech_root.position.y = 1.80
	speech_root.scale = Vector3.ONE * 0.82

	if _emote_tween and _emote_tween.is_valid():
		_emote_tween.kill()
	_emote_tween = create_tween()
	_emote_tween.set_parallel(true)
	_emote_tween.tween_property(speech_root, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_emote_tween.tween_property(speech_root, "position:y", 1.85, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_emote_tween.chain().tween_interval(maxf(0.5, duration - 0.35))
	_emote_tween.tween_property(speech_root, "scale", Vector3.ONE * 0.01, 0.16)
	_emote_tween.tween_callback(func() -> void:
		speech_root.visible = false
	)


func get_head_focus_position() -> Vector3:
	return to_global(Vector3(0.0, 1.32, -0.08))


func get_gun_socket_transform() -> Transform3D:
	if not _weapon_socket:
		return global_transform
	if current_arm_pose == ArmPose.AIM_TEMPLE:
		_align_socket_to_own_temple()
	elif current_arm_pose == ArmPose.AIM_TARGET:
		_align_socket_to_world_target()
	return _weapon_socket.global_transform


func set_display_name(new_name: String, show_tag: bool = true) -> void:
	character_name = new_name
	show_name_tag = show_tag
	if _name_label:
		_name_label.text = character_name
		_name_label.visible = show_name_tag and not is_eliminated and not _target_highlighted and not _first_person_hidden
	if _target_marker_label:
		_target_marker_label.text = "[HEDEF SEÇ]\n%s" % character_name


func set_target_highlight(active: bool, is_locked: bool = false) -> void:
	_target_highlighted = active and not is_eliminated
	_target_locked = is_locked and _target_highlighted
	if _target_marker_root:
		_target_marker_root.visible = _target_highlighted and not _first_person_hidden
	if _target_marker_label:
		if _target_locked:
			_target_marker_label.text = "[ATEŞE HAZIR]\n%s" % character_name
			_target_marker_label.modulate = Color(1.0, 0.36, 0.28, 1.0)
			_target_marker_label.outline_modulate = Color(0.18, 0.02, 0.02, 0.98)
		else:
			_target_marker_label.text = "[HEDEF SEÇ]\n%s" % character_name
			_target_marker_label.modulate = Color(0.38, 1.0, 0.56, 1.0)
			_target_marker_label.outline_modulate = Color(0.02, 0.12, 0.05, 0.98)
	if _target_halo_mat:
		var col := Color(1.0, 0.28, 0.22) if _target_locked else Color(0.24, 1.0, 0.46)
		_target_halo_mat.albedo_color = col
		_target_halo_mat.emission = col
	if _name_label:
		_name_label.visible = show_name_tag and not is_eliminated and not _target_highlighted and not _first_person_hidden


func _update_handcuff_chain() -> void:
	if not _left_wrist_pivot or not _right_wrist_pivot or not _handcuff_mesh_root:
		return
	if _handcuff_chain_links.size() < 3:
		return
	var p_left: Vector3 = to_local(_left_wrist_pivot.to_global(Vector3(0.042, -0.012, 0.0)))
	var p_right: Vector3 = to_local(_right_wrist_pivot.to_global(Vector3(-0.042, -0.012, 0.0)))
	var span: float = p_left.distance_to(p_right)
	# Strict anti-stretch safety clamp: never render a stretched bar across the table
	if span > 0.24 or span < 0.015:
		_handcuff_mesh_root.visible = false
		return
	_handcuff_mesh_root.visible = true
	var dir: Vector3 = (p_right - p_left).normalized()
	var up_ref: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.92 else Vector3.FORWARD
	var z_axis: Vector3 = dir.cross(up_ref).normalized()
	var y_axis: Vector3 = z_axis.cross(dir).normalized()
	var chain_basis := Basis(dir, y_axis, z_axis)
	var t_vals: Array[float] = [0.22, 0.50, 0.78]
	for i in range(3):
		var t: float = t_vals[i]
		var sag: float = 0.009 * (1.0 - pow(2.0 * t - 1.0, 2.0))
		var link: MeshInstance3D = _handcuff_chain_links[i]
		link.position = p_left.lerp(p_right, t) - Vector3(0.0, sag, 0.0)
		link.basis = chain_basis * (Basis(Vector3.RIGHT, PI * 0.5) if (i % 2 == 0) else Basis())


func _apply_handcuffed_arm_pose(cuffed: bool, duration: float = 0.24) -> void:
	if is_eliminated or current_arm_pose != ArmPose.REST:
		return
	var l_sh := Vector3(20.0, 8.0, 4.0) if cuffed else Vector3(24.0, 14.0, -6.0)
	var l_el := Vector3(54.0, -4.0, 34.0) if cuffed else Vector3(56.0, -12.0, 18.0)
	var r_sh := Vector3(20.0, -8.0, -4.0) if cuffed else Vector3(24.0, -14.0, 6.0)
	var r_el := Vector3(54.0, 4.0, -34.0) if cuffed else Vector3(56.0, 12.0, -18.0)
	if _left_arm_tween and _left_arm_tween.is_valid():
		_left_arm_tween.kill()
	if _arm_tween and _arm_tween.is_valid():
		_arm_tween.kill()
	if duration <= 0.0:
		if _left_shoulder_pivot:
			_left_shoulder_pivot.rotation_degrees = l_sh
		if _left_elbow_pivot:
			_left_elbow_pivot.rotation_degrees = l_el
		if _right_shoulder_pivot:
			_right_shoulder_pivot.rotation_degrees = r_sh
		if _right_elbow_pivot:
			_right_elbow_pivot.rotation_degrees = r_el
		return
	if _left_shoulder_pivot and _left_elbow_pivot:
		_left_arm_tween = create_tween()
		_left_arm_tween.set_parallel(true)
		_left_arm_tween.tween_property(_left_shoulder_pivot, "rotation_degrees", l_sh, duration) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_left_arm_tween.tween_property(_left_elbow_pivot, "rotation_degrees", l_el, duration) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if _right_shoulder_pivot and _right_elbow_pivot:
		_arm_tween = create_tween()
		_arm_tween.set_parallel(true)
		_arm_tween.tween_property(_right_shoulder_pivot, "rotation_degrees", r_sh, duration) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_arm_tween.tween_property(_right_elbow_pivot, "rotation_degrees", r_el, duration) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func set_handcuffed_visual(active: bool) -> void:
	var was_cuffed: bool = _is_handcuffed
	_is_handcuffed = active and not is_eliminated
	if _handcuff_label:
		_handcuff_label.visible = _is_handcuffed and not _first_person_hidden
	if _left_cuff_ring:
		_left_cuff_ring.visible = _is_handcuffed
	if _right_cuff_ring:
		_right_cuff_ring.visible = _is_handcuffed
	if not _is_handcuffed and _handcuff_mesh_root:
		_handcuff_mesh_root.visible = false
	if was_cuffed != _is_handcuffed:
		_apply_handcuffed_arm_pose(_is_handcuffed, 0.24)
	if _is_handcuffed:
		_update_handcuff_chain()


func play_eliminate_animation() -> void:
	is_eliminated = true
	is_active_turn = false
	_target_highlighted = false
	_target_locked = false
	_is_handcuffed = false
	if _name_label:
		_name_label.visible = false
	if _target_marker_root:
		_target_marker_root.visible = false
	if _handcuff_label:
		_handcuff_label.visible = false
	if _handcuff_mesh_root:
		_handcuff_mesh_root.visible = false
	if _left_cuff_ring:
		_left_cuff_ring.visible = false
	if _right_cuff_ring:
		_right_cuff_ring.visible = false
	var speech_root := get_node_or_null("SpeechBubbleRoot") as Node3D
	if speech_root:
		speech_root.visible = false
	if _arm_tween and _arm_tween.is_valid():
		_arm_tween.kill()
	if _left_arm_tween and _left_arm_tween.is_valid():
		_left_arm_tween.kill()
	if _elim_tween and _elim_tween.is_valid():
		_elim_tween.kill()

	_elim_tween = create_tween()
	_elim_tween.set_parallel(true)
	if _torso_pivot:
		_elim_tween.tween_property(_torso_pivot, "rotation_degrees", Vector3(-70.0, 6.0, 4.0), 0.50) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_elim_tween.tween_property(_torso_pivot, "position", Vector3(0.0, 0.75, -0.02), 0.42) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _head_pivot:
		# Cheek rests cleanly on table top (y >= 0.86, fedora brim >= 0.848 vs TABLE_TOP_Y = 0.82)
		_elim_tween.tween_property(_head_pivot, "rotation_degrees", Vector3(22.0, 68.0, 8.0), 0.42) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _right_shoulder_pivot and _right_elbow_pivot:
		_elim_tween.tween_property(_right_shoulder_pivot, "rotation_degrees", Vector3(152.0, -24.0, 34.0), 0.40) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_elim_tween.tween_property(_right_elbow_pivot, "rotation_degrees", Vector3(18.0, 0.0, -56.0), 0.40) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _left_shoulder_pivot and _left_elbow_pivot:
		_elim_tween.tween_property(_left_shoulder_pivot, "rotation_degrees", Vector3(152.0, 24.0, -34.0), 0.40) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_elim_tween.tween_property(_left_elbow_pivot, "rotation_degrees", Vector3(18.0, 0.0, 56.0), 0.40) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func reset_pose() -> void:
	is_eliminated = false
	is_active_turn = false
	_target_highlighted = false
	_target_locked = false
	_is_handcuffed = false
	_first_person_hidden = false
	if _elim_tween and _elim_tween.is_valid():
		_elim_tween.kill()
	if _arm_tween and _arm_tween.is_valid():
		_arm_tween.kill()
	if _left_arm_tween and _left_arm_tween.is_valid():
		_left_arm_tween.kill()
	var speech_root := get_node_or_null("SpeechBubbleRoot") as Node3D
	if speech_root:
		speech_root.visible = false
	if _target_marker_root:
		_target_marker_root.visible = false
	if _handcuff_label:
		_handcuff_label.visible = false
	if _handcuff_mesh_root:
		_handcuff_mesh_root.visible = false
	if _left_cuff_ring:
		_left_cuff_ring.visible = false
	if _right_cuff_ring:
		_right_cuff_ring.visible = false
	if _name_label:
		_name_label.visible = show_name_tag
	if _neck_mesh:
		_neck_mesh.visible = true
	if _torso_pivot:
		_torso_pivot.position = Vector3(0.0, _base_torso_y, 0.0)
		_torso_pivot.rotation_degrees = Vector3.ZERO
	if _head_pivot:
		_head_pivot.visible = true
		_head_pivot.rotation_degrees = Vector3(-6.0, 0.0, 0.0)
	_set_left_arm_rest()
	set_arm_pose(ArmPose.REST, 0.0)
