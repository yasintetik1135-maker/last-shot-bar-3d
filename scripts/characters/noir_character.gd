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
var _head_pivot: Node3D
var _left_hand_pivot: Node3D
var _right_shoulder_pivot: Node3D
var _right_elbow_pivot: Node3D
var _gun_socket: Node3D
var _speech_label: Label3D
var _name_label: Label3D
var _target_marker_root: Node3D
var _target_marker_label: Label3D
var _target_halo_mat: StandardMaterial3D
var _handcuff_label: Label3D
var _handcuff_mesh_root: Node3D

var _time: float = 0.0
var _base_torso_y: float = 0.76
var _elim_tween: Tween
var _arm_tween: Tween
var _emote_tween: Tween


func _ready() -> void:
	_time = phase_offset
	_build_character()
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

	# Pulsing bright green [HEDEF SEÇ] marker when selecting target
	if _target_highlighted and _target_marker_root:
		var pulse: float = 1.0 + sin(_time * 6.5) * 0.08
		_target_marker_root.scale = Vector3.ONE * pulse
		_target_marker_root.position.y = 1.64 + sin(_time * 4.5) * 0.022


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

	# Left resting arm (static upper arm + table resting forearm/hand)
	var upper_arm := CapsuleMesh.new()
	upper_arm.radius = 0.055
	upper_arm.height = 0.34
	upper_arm.radial_segments = 12
	_add_mesh(_torso_pivot, "UpperArmLeft", upper_arm, Vector3(-0.23, 0.24, -0.11), Vector3(38.0, 0.0, 8.0), mat_coat)

	var hands_root := Node3D.new()
	hands_root.name = "LeftHandRoot"
	add_child(hands_root)
	_left_hand_pivot = _build_table_forearm_hand("LeftHandPivot", Vector3(-0.22, 0.84, -0.40), Vector3(0.0, -14.0, 0.0), mat_glove, mat_coat, mat_shirt)
	hands_root.add_child(_left_hand_pivot)

	# Articulated RIGHT ARM (Shoulder -> Elbow -> Hand -> GunSocket) so bot truly holds & aims the revolver!
	_right_shoulder_pivot = Node3D.new()
	_right_shoulder_pivot.name = "RightShoulderPivot"
	_right_shoulder_pivot.position = Vector3(0.24, 0.38, -0.02)
	_torso_pivot.add_child(_right_shoulder_pivot)

	var right_upper := CapsuleMesh.new()
	right_upper.radius = 0.054
	right_upper.height = 0.31
	right_upper.radial_segments = 12
	_add_mesh(_right_shoulder_pivot, "RightUpperArm", right_upper, Vector3(0.0, -0.13, 0.0), Vector3.ZERO, mat_coat)

	_right_elbow_pivot = Node3D.new()
	_right_elbow_pivot.name = "RightElbowPivot"
	_right_elbow_pivot.position = Vector3(0.0, -0.26, 0.0)
	_right_shoulder_pivot.add_child(_right_elbow_pivot)

	var right_forearm := CapsuleMesh.new()
	right_forearm.radius = 0.044
	right_forearm.height = 0.27
	right_forearm.radial_segments = 12
	_add_mesh(_right_elbow_pivot, "RightForearm", right_forearm, Vector3(0.0, -0.12, 0.0), Vector3.ZERO, mat_coat)

	var right_cuff := CylinderMesh.new()
	right_cuff.top_radius = 0.036
	right_cuff.bottom_radius = 0.038
	right_cuff.height = 0.026
	right_cuff.radial_segments = 12
	_add_mesh(_right_elbow_pivot, "RightShirtCuff", right_cuff, Vector3(0.0, -0.24, 0.0), Vector3.ZERO, mat_shirt)

	var right_hand := SphereMesh.new()
	right_hand.radius = 0.042
	right_hand.height = 0.088
	_add_mesh(_right_elbow_pivot, "RightGlovedHand", right_hand, Vector3(0.0, -0.285, 0.0), Vector3.ZERO, mat_glove)

	# Gun socket anchored right inside the bot's gloved right hand!
	_gun_socket = Node3D.new()
	_gun_socket.name = "GunSocket"
	_gun_socket.position = Vector3(0.0, -0.32, -0.02)
	_gun_socket.rotation_degrees = Vector3(-76.0, 0.0, 0.0)
	_right_elbow_pivot.add_child(_gun_socket)

	# Neck & Head
	var neck_mesh := CylinderMesh.new()
	neck_mesh.top_radius = 0.056
	neck_mesh.bottom_radius = 0.066
	neck_mesh.height = 0.11
	neck_mesh.radial_segments = 12
	_add_mesh(_torso_pivot, "Neck", neck_mesh, Vector3(0.0, 0.49, -0.01), Vector3.ZERO, mat_skin)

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

	# Compact 3D Billboard Speech Bubble above character head (small & readable with dark pill backdrop)
	var speech_root := Node3D.new()
	speech_root.name = "SpeechBubbleRoot"
	speech_root.position = Vector3(0.0, 1.78, -0.02)
	speech_root.visible = false
	add_child(speech_root)

	var bg_quad := MeshInstance3D.new()
	bg_quad.name = "BubbleBackdrop"
	var qmesh := QuadMesh.new()
	qmesh.size = Vector2(0.42, 0.11)
	bg_quad.mesh = qmesh
	var bg_mat := StandardMaterial3D.new()
	bg_mat.albedo_color = Color(0.06, 0.05, 0.045, 0.82)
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
	_speech_label.font_size = 28
	_speech_label.pixel_size = 0.0019
	_speech_label.modulate = Color(1.0, 0.94, 0.80, 1.0)
	_speech_label.outline_modulate = Color(0.05, 0.04, 0.03, 0.95)
	_speech_label.outline_size = 8
	_speech_label.shaded = false
	_speech_label.no_depth_test = true
	_speech_label.render_priority = 2
	speech_root.add_child(_speech_label)

	_name_label = Label3D.new()
	_name_label.name = "NameTag3D"
	_name_label.position = Vector3(0.0, 1.54, -0.02)
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 20
	_name_label.pixel_size = 0.00135
	_name_label.modulate = Color(1.0, 0.92, 0.74, 1.0)
	_name_label.outline_modulate = Color(0.05, 0.04, 0.03, 0.96)
	_name_label.outline_size = 7
	_name_label.shaded = false
	_name_label.no_depth_test = false
	_name_label.render_priority = 1
	_name_label.text = character_name
	_name_label.visible = show_name_tag
	add_child(_name_label)

	# Handcuffed status tag above name
	_handcuff_label = Label3D.new()
	_handcuff_label.name = "HandcuffTag3D"
	_handcuff_label.position = Vector3(0.0, 1.62, -0.02)
	_handcuff_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_handcuff_label.font_size = 19
	_handcuff_label.pixel_size = 0.00135
	_handcuff_label.modulate = Color(0.72, 0.90, 1.0, 1.0)
	_handcuff_label.outline_modulate = Color(0.05, 0.09, 0.14, 0.96)
	_handcuff_label.outline_size = 7
	_handcuff_label.shaded = false
	_handcuff_label.no_depth_test = false
	_handcuff_label.render_priority = 2
	_handcuff_label.text = "[KELEPÇELİ]"
	_handcuff_label.visible = false
	add_child(_handcuff_label)

	# 3D Metal Handcuffs resting visibly on the character's hands on the bar table!
	_handcuff_mesh_root = Node3D.new()
	_handcuff_mesh_root.name = "Handcuffs3D"
	_handcuff_mesh_root.position = Vector3(0.0, 0.858, -0.37)
	_handcuff_mesh_root.visible = false
	add_child(_handcuff_mesh_root)

	var mat_steel := _make_mat(Color(0.76, 0.80, 0.84), 0.22, 0.92)
	var cuff_torus := TorusMesh.new()
	cuff_torus.inner_radius = 0.036
	cuff_torus.outer_radius = 0.048
	cuff_torus.rings = 18
	cuff_torus.ring_segments = 8
	_add_mesh(_handcuff_mesh_root, "CuffRingLeft", cuff_torus, Vector3(-0.14, 0.0, 0.0), Vector3(12.0, 0.0, 0.0), mat_steel)
	_add_mesh(_handcuff_mesh_root, "CuffRingRight", cuff_torus, Vector3(0.14, 0.0, 0.0), Vector3(12.0, 0.0, 0.0), mat_steel)
	var link_mesh := TorusMesh.new()
	link_mesh.inner_radius = 0.012
	link_mesh.outer_radius = 0.018
	link_mesh.rings = 12
	link_mesh.ring_segments = 6
	for li in range(5):
		var lx: float = lerpf(-0.088, 0.088, float(li) / 4.0)
		var lrot := Vector3(90.0, 0.0, 0.0) if (li % 2 == 0) else Vector3(0.0, 0.0, 0.0)
		_add_mesh(_handcuff_mesh_root, "ChainLink_%d" % li, link_mesh, Vector3(lx, -0.008, -0.012), lrot, mat_steel)

	# Bright green pulsing [HEDEF SEÇ] indicator for target shooting
	_target_marker_root = Node3D.new()
	_target_marker_root.name = "TargetSelectMarker"
	_target_marker_root.position = Vector3(0.0, 1.64, -0.02)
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
	ring_mi.position = Vector3(0.0, -0.18, 0.0)
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_target_marker_root.add_child(ring_mi)

	_target_marker_label = Label3D.new()
	_target_marker_label.name = "TargetLabel3D"
	_target_marker_label.position = Vector3(0.0, 0.02, 0.0)
	_target_marker_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_target_marker_label.font_size = 24
	_target_marker_label.pixel_size = 0.00155
	_target_marker_label.modulate = Color(0.38, 1.0, 0.56, 1.0)
	_target_marker_label.outline_modulate = Color(0.02, 0.12, 0.05, 0.98)
	_target_marker_label.outline_size = 8
	_target_marker_label.shaded = false
	_target_marker_label.no_depth_test = false
	_target_marker_label.render_priority = 3
	_target_marker_label.text = "[HEDEF SEÇ]\n%s" % character_name
	_target_marker_root.add_child(_target_marker_label)


func _build_table_forearm_hand(node_name: String, pos: Vector3, rot_deg: Vector3, mat_glove: Material, mat_coat: Material, mat_shirt: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pos
	pivot.rotation_degrees = rot_deg

	var sleeve := CapsuleMesh.new()
	sleeve.radius = 0.044
	sleeve.height = 0.24
	sleeve.radial_segments = 12
	_add_mesh(pivot, "ForearmSleeve", sleeve, Vector3(0.0, 0.025, 0.13), Vector3(76.0, 0.0, 0.0), mat_coat)

	var shirt_cuff := CylinderMesh.new()
	shirt_cuff.top_radius = 0.036
	shirt_cuff.bottom_radius = 0.038
	shirt_cuff.height = 0.026
	shirt_cuff.radial_segments = 12
	_add_mesh(pivot, "ShirtCuff", shirt_cuff, Vector3(0.0, 0.004, 0.032), Vector3(90.0, 0.0, 0.0), mat_shirt)

	var palm := CapsuleMesh.new()
	palm.radius = 0.026
	palm.height = 0.088
	palm.radial_segments = 10
	var palm_mi := _add_mesh(pivot, "Palm", palm, Vector3(0.0, -0.002, -0.024), Vector3(90.0, 0.0, 0.0), mat_glove)
	palm_mi.scale = Vector3(1.35, 1.0, 0.55)

	var fingers := CapsuleMesh.new()
	fingers.radius = 0.021
	fingers.height = 0.072
	fingers.radial_segments = 10
	var fin_mi := _add_mesh(pivot, "Fingers", fingers, Vector3(0.0, -0.008, -0.080), Vector3(84.0, 0.0, 0.0), mat_glove)
	fin_mi.scale = Vector3(1.25, 1.0, 0.45)

	return pivot


func set_arm_pose(pose: ArmPose, duration: float = 0.36) -> void:
	current_arm_pose = pose
	if not _right_shoulder_pivot or not _right_elbow_pivot or not _gun_socket:
		return

	var shoulder_rot := Vector3.ZERO
	var elbow_rot := Vector3.ZERO
	var socket_pos := Vector3(0.0, -0.31, -0.02)
	var socket_rot := Vector3(-76.0, 0.0, 0.0)

	match pose:
		ArmPose.REST:
			# Forearm angles forward so gloved hand rests cleanly on the round table edge
			shoulder_rot = Vector3(34.0, -6.0, 10.0)
			elbow_rot = Vector3(44.0, 10.0, -6.0)
			socket_pos = Vector3(0.0, -0.31, -0.02)
			socket_rot = Vector3(-76.0, 0.0, 0.0)
		ArmPose.HOLD_GUN:
			# Upper arm lifts forward; forearm bends INWARD in front of chest so cylinder spin is clear
			shoulder_rot = Vector3(46.0, 0.0, 12.0)
			elbow_rot = Vector3(52.0, 0.0, -28.0)
			socket_pos = Vector3(-0.02, -0.31, -0.02)
			socket_rot = Vector3(-86.0, 26.0, 10.0)
		ArmPose.AIM_TEMPLE:
			# Mathematically verified kinematics:
			# Elbow stays compact at (+0.44, 1.10, -0.18) (ZERO neighbor clipping);
			# Forearm bends UP and INWARD so gloved hand sits at (+0.34, 1.32, -0.03);
			# _align_socket_to_own_temple() aims revolver's -Z muzzle straight into bot's own right temple!
			shoulder_rot = Vector3(75.0, 0.0, 50.0)
			elbow_rot = Vector3(-40.0, 0.0, 160.0)
			socket_pos = Vector3(0.0, -0.29, -0.01)
			socket_rot = Vector3(0.0, 90.0, 0.0)
		ArmPose.AIM_TARGET:
			# Arm extends forward cleanly over the round table to aim at another seated player
			shoulder_rot = Vector3(72.0, -8.0, 6.0)
			elbow_rot = Vector3(14.0, 0.0, -6.0)
			socket_pos = Vector3(0.0, -0.31, -0.02)
			socket_rot = Vector3(-84.0, 0.0, 0.0)

	if _arm_tween and _arm_tween.is_valid():
		_arm_tween.kill()

	if duration <= 0.0:
		_right_shoulder_pivot.rotation_degrees = shoulder_rot
		_right_elbow_pivot.rotation_degrees = elbow_rot
		_gun_socket.position = socket_pos
		if pose == ArmPose.AIM_TEMPLE:
			_align_socket_to_own_temple()
		elif pose == ArmPose.AIM_TARGET:
			_align_socket_to_world_target()
		else:
			_gun_socket.rotation_degrees = socket_rot
		return

	_arm_tween = create_tween()
	_arm_tween.set_parallel(true)
	_arm_tween.tween_property(_right_shoulder_pivot, "rotation_degrees", shoulder_rot, duration) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_arm_tween.tween_property(_right_elbow_pivot, "rotation_degrees", elbow_rot, duration) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_arm_tween.tween_property(_gun_socket, "position", socket_pos, duration) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if pose != ArmPose.AIM_TEMPLE and pose != ArmPose.AIM_TARGET:
		_arm_tween.tween_property(_gun_socket, "rotation_degrees", socket_rot, duration) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func set_aim_target_world(target_world_pos: Vector3) -> void:
	_aim_target_world = target_world_pos


func _align_socket_to_own_temple() -> void:
	if not _gun_socket or not _head_pivot:
		return
	var head_center_world: Vector3 = _head_pivot.to_global(Vector3(0.0, 0.11, -0.01))
	var sock_pos: Vector3 = _gun_socket.global_position
	if sock_pos.distance_squared_to(head_center_world) > 0.001:
		_gun_socket.look_at(head_center_world, Vector3.UP)


func _align_socket_to_world_target() -> void:
	if not _gun_socket:
		return
	var sock_pos: Vector3 = _gun_socket.global_position
	if sock_pos.distance_squared_to(_aim_target_world) > 0.005:
		_gun_socket.look_at(_aim_target_world, Vector3.UP)


func show_emote(text: String, duration: float = 2.0) -> void:
	var speech_root := get_node_or_null("SpeechBubbleRoot") as Node3D
	if not speech_root or not _speech_label or is_eliminated:
		return
	_speech_label.text = text
	speech_root.visible = true
	speech_root.position.y = 1.73
	speech_root.scale = Vector3.ONE * 0.82

	if _emote_tween and _emote_tween.is_valid():
		_emote_tween.kill()
	_emote_tween = create_tween()
	_emote_tween.set_parallel(true)
	_emote_tween.tween_property(speech_root, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_emote_tween.tween_property(speech_root, "position:y", 1.80, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_emote_tween.chain().tween_interval(maxf(0.5, duration - 0.35))
	_emote_tween.tween_property(speech_root, "scale", Vector3.ONE * 0.01, 0.16)
	_emote_tween.tween_callback(func() -> void:
		speech_root.visible = false
	)


func get_head_focus_position() -> Vector3:
	return to_global(Vector3(0.0, 1.32, -0.08))


func get_gun_socket_transform() -> Transform3D:
	if current_arm_pose == ArmPose.AIM_TEMPLE:
		_align_socket_to_own_temple()
	elif current_arm_pose == ArmPose.AIM_TARGET:
		_align_socket_to_world_target()
	return _gun_socket.global_transform


func set_display_name(new_name: String, show_tag: bool = true) -> void:
	character_name = new_name
	show_name_tag = show_tag
	if _name_label:
		_name_label.text = character_name
		_name_label.visible = show_name_tag and not is_eliminated and not _target_highlighted
	if _target_marker_label:
		_target_marker_label.text = "[HEDEF SEÇ]\n%s" % character_name


func set_target_highlight(active: bool, is_locked: bool = false) -> void:
	_target_highlighted = active and not is_eliminated
	_target_locked = is_locked and _target_highlighted
	if _target_marker_root:
		_target_marker_root.visible = _target_highlighted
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
		_name_label.visible = show_name_tag and not is_eliminated and not _target_highlighted


func set_handcuffed_visual(active: bool) -> void:
	_is_handcuffed = active and not is_eliminated
	if _handcuff_label:
		_handcuff_label.visible = _is_handcuffed
	if _handcuff_mesh_root:
		_handcuff_mesh_root.visible = _is_handcuffed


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
	var speech_root := get_node_or_null("SpeechBubbleRoot") as Node3D
	if speech_root:
		speech_root.visible = false
	if _arm_tween and _arm_tween.is_valid():
		_arm_tween.kill()
	if _elim_tween and _elim_tween.is_valid():
		_elim_tween.kill()

	_elim_tween = create_tween()
	_elim_tween.set_parallel(true)
	if _torso_pivot:
		_elim_tween.tween_property(_torso_pivot, "rotation_degrees", Vector3(-34.0, 14.0, 18.0), 0.52) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_elim_tween.tween_property(_torso_pivot, "position:y", _base_torso_y - 0.06, 0.42) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _head_pivot:
		_elim_tween.tween_property(_head_pivot, "rotation_degrees", Vector3(-28.0, 22.0, 24.0), 0.42) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _right_shoulder_pivot and _right_elbow_pivot:
		_elim_tween.tween_property(_right_shoulder_pivot, "rotation_degrees", Vector3(-12.0, -8.0, 16.0), 0.35)
		_elim_tween.tween_property(_right_elbow_pivot, "rotation_degrees", Vector3(14.0, 0.0, 0.0), 0.35)


func reset_pose() -> void:
	is_eliminated = false
	is_active_turn = false
	_target_highlighted = false
	_target_locked = false
	_is_handcuffed = false
	if _elim_tween and _elim_tween.is_valid():
		_elim_tween.kill()
	if _arm_tween and _arm_tween.is_valid():
		_arm_tween.kill()
	var speech_root := get_node_or_null("SpeechBubbleRoot") as Node3D
	if speech_root:
		speech_root.visible = false
	if _target_marker_root:
		_target_marker_root.visible = false
	if _handcuff_label:
		_handcuff_label.visible = false
	if _handcuff_mesh_root:
		_handcuff_mesh_root.visible = false
	if _name_label:
		_name_label.visible = show_name_tag
	if _torso_pivot:
		_torso_pivot.position.y = _base_torso_y
		_torso_pivot.rotation_degrees = Vector3.ZERO
	if _head_pivot:
		_head_pivot.rotation_degrees = Vector3(-6.0, 0.0, 0.0)
	set_arm_pose(ArmPose.REST, 0.0)
