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

const MODEL_CHAR_PELVIS: PackedScene = preload("res://assets/models/char_pelvis.glb")
const MODEL_CHAR_TORSO: PackedScene = preload("res://assets/models/char_torso.glb")
const MODEL_CHAR_HEAD: PackedScene = preload("res://assets/models/char_head.glb")
const MODEL_HAT_FEDORA: PackedScene = preload("res://assets/models/hat_fedora.glb")
const MODEL_HAT_FLATCAP: PackedScene = preload("res://assets/models/hat_flatcap.glb")
const MODEL_HAT_BOWLER: PackedScene = preload("res://assets/models/hat_bowler.glb")
const MODEL_MASK_NOIR: PackedScene = preload("res://assets/models/mask_noir.glb")
const MODEL_GLASSES_NOIR: PackedScene = preload("res://assets/models/glasses_noir.glb")
const MODEL_CHAR_UPPER_ARM: PackedScene = preload("res://assets/models/char_upper_arm.glb")
const MODEL_CHAR_FOREARM: PackedScene = preload("res://assets/models/char_forearm.glb")
const MODEL_CHAR_HAND_LEFT: PackedScene = preload("res://assets/models/char_hand_left.glb")
const MODEL_CHAR_HAND_RIGHT: PackedScene = preload("res://assets/models/char_hand_right.glb")

const TEX_SUIT_WOOL_DIFF: Texture2D = preload("res://assets/textures/characters/suit_wool_diff.jpg")
const TEX_SUIT_WOOL_NOR: Texture2D = preload("res://assets/textures/characters/suit_wool_nor.jpg")
const TEX_SUIT_WOOL_ROUGH: Texture2D = preload("res://assets/textures/characters/suit_wool_rough.jpg")
const TEX_GLOVE_LEATHER_DIFF: Texture2D = preload("res://assets/textures/characters/glove_leather_diff.jpg")
const TEX_GLOVE_LEATHER_NOR: Texture2D = preload("res://assets/textures/characters/glove_leather_nor.jpg")
const TEX_GLOVE_LEATHER_ROUGH: Texture2D = preload("res://assets/textures/characters/glove_leather_rough.jpg")
const TEX_SHIRT_LINEN_DIFF: Texture2D = preload("res://assets/textures/characters/shirt_linen_diff.jpg")
const TEX_SHIRT_LINEN_NOR: Texture2D = preload("res://assets/textures/characters/shirt_linen_nor.jpg")
const TEX_SHIRT_LINEN_ROUGH: Texture2D = preload("res://assets/textures/characters/shirt_linen_rough.jpg")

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
var _flinch_tween: Tween

# Smooth Head Tracking state
var _has_look_target: bool = false
var _look_target_world: Vector3 = Vector3.ZERO
var _head_yaw_deg: float = 0.0
var _head_pitch_deg: float = -6.0

# 3D HP Chips / LEDs placed on the table right in front of this character
var _hp_rack_root: Node3D
var _hp_chip_mats: Array[StandardMaterial3D] = []
var _hp_max: int = 3
var _hp_cur: int = 3

# Damage flash & cigarette smoke FX
var _cig_smoke: GPUParticles3D
var _hit_flash_light: OmniLight3D


func _ready() -> void:
	_time = phase_offset
	_build_character()
	_set_left_arm_rest()
	set_arm_pose(ArmPose.REST, 0.0)


func _process(delta: float) -> void:
	if is_eliminated:
		return
	_time += delta

	# Calm, eerie breathing on TorsoPivot (subtle vertical lift + gentle shoulder roll)
	if _torso_pivot and (_flinch_tween == null or not _flinch_tween.is_valid()):
		var breath: float = sin(_time * 1.45)
		_torso_pivot.position.y = _base_torso_y + breath * 0.0085
		_torso_pivot.rotation.x = deg_to_rad(2.4 + breath * 1.15)
		_torso_pivot.rotation.z = deg_to_rad(sin(_time * 0.72) * 0.75)

	# Smooth Head Tracking toward active shooter / aimed target (no frozen statues!)
	if _head_pivot:
		var target_yaw: float = 0.0
		var target_pitch: float = -6.0
		if _has_look_target and current_arm_pose != ArmPose.AIM_TEMPLE:
			var local_look: Vector3 = _torso_pivot.to_local(_look_target_world) - _head_pivot.position
			if local_look.length_squared() > 0.02:
				# Character faces -Z locally
				var raw_yaw: float = rad_to_deg(atan2(-local_look.x, -local_look.z))
				var flat_d: float = maxf(0.05, sqrt(local_look.x * local_look.x + local_look.z * local_look.z))
				var raw_pitch: float = rad_to_deg(atan2(local_look.y, flat_d))
				target_yaw = clampf(raw_yaw, -48.0, 48.0)
				target_pitch = clampf(raw_pitch - 2.0, -18.0, 12.0)
		else:
			var amp: float = 2.5 if (current_arm_pose == ArmPose.AIM_TEMPLE or current_arm_pose == ArmPose.AIM_TARGET) else (4.5 if is_active_turn else 9.5)
			target_yaw = sin(_time * 0.58) * amp + sin(_time * 0.25) * (amp * 0.45)
			target_pitch = -5.5 + cos(_time * 0.76) * 2.2
		var head_blend: float = clampf(delta * 5.2, 0.0, 1.0)
		_head_yaw_deg = lerpf(_head_yaw_deg, target_yaw, head_blend)
		_head_pitch_deg = lerpf(_head_pitch_deg, target_pitch, head_blend)
		_head_pivot.rotation_degrees = Vector3(_head_pitch_deg, _head_yaw_deg, sin(_time * 0.44) * 1.4)

	# Smoothly keep WeaponSocket oriented toward temple or target every frame
	if _weapon_socket:
		var blend: float = clampf(delta * 18.0, 0.0, 1.0)
		if current_arm_pose == ArmPose.AIM_TEMPLE and _head_pivot:
			var temple_world: Vector3 = _head_pivot.to_global(Vector3(0.095, 0.105, -0.02))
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

	# Pulsing bright green [HEDEF SEÇ] marker cleanly ABOVE hat top (max hat top ~1.59m)
	if _target_highlighted and not _first_person_hidden and _target_marker_root:
		var pulse: float = 1.0 + sin(_time * 6.5) * 0.06
		_target_marker_root.scale = Vector3.ONE * pulse
		_target_marker_root.position.y = 1.76 + sin(_time * 4.5) * 0.014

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


func _clamp_color(c: Color) -> Color:
	return Color(clampf(c.r, 0.0, 1.0), clampf(c.g, 0.0, 1.0), clampf(c.b, 0.0, 1.0), c.a)


func _make_pbr_mat(diff: Texture2D, nor: Texture2D, rough: Texture2D, tint: Color, roughness: float = 0.80, normal_scale: float = 0.45, metallic: float = 0.02, uv_scale: Vector3 = Vector3.ONE) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _clamp_color(tint)
	mat.albedo_texture = diff
	mat.roughness = roughness
	mat.roughness_texture = rough
	mat.metallic = metallic
	mat.normal_enabled = true
	mat.normal_texture = nor
	mat.normal_scale = normal_scale
	mat.uv1_scale = uv_scale
	return mat


func _apply_named_materials(node: Node, mat_map: Dictionary, cast_shadow: bool = true) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh != null:
			var sc: int = mi.mesh.get_surface_count()
			for s in range(sc):
				var surf_mat: Material = mi.mesh.surface_get_material(s)
				if surf_mat == null:
					surf_mat = mi.get_active_material(s)
				if surf_mat != null:
					var mname: String = surf_mat.resource_name
					if mname.contains("."):
						mname = mname.split(".")[0]
					if mat_map.has(mname):
						mi.set_surface_override_material(s, mat_map[mname] as Material)
	for child in node.get_children():
		_apply_named_materials(child, mat_map, cast_shadow)


func _attach_glb(parent: Node3D, node_name: String, scene: PackedScene, mat_map: Dictionary, cast_shadow: bool = true) -> Node3D:
	var inst := scene.instantiate() as Node3D
	inst.name = node_name
	inst.scale = Vector3.ONE
	_apply_named_materials(inst, mat_map, cast_shadow)
	parent.add_child(inst)
	return inst


func _build_character() -> void:
	# Brightened tint compensates for dark herringbone wool albedo texture multiplication
	var mat_coat := _make_pbr_mat(TEX_SUIT_WOOL_DIFF, TEX_SUIT_WOOL_NOR, TEX_SUIT_WOOL_ROUGH, coat_color * 1.45, 0.84, 0.52, 0.02, Vector3(2.2, 2.2, 1.0))
	var mat_coat_trim := _make_pbr_mat(TEX_SUIT_WOOL_DIFF, TEX_SUIT_WOOL_NOR, TEX_SUIT_WOOL_ROUGH, coat_color.lightened(0.14) * 1.45, 0.76, 0.45, 0.04, Vector3(2.2, 2.2, 1.0))
	var mat_shirt := _make_pbr_mat(TEX_SHIRT_LINEN_DIFF, TEX_SHIRT_LINEN_NOR, TEX_SHIRT_LINEN_ROUGH, Color(0.92, 0.88, 0.82), 0.80, 0.40, 0.0, Vector3(3.0, 3.0, 1.0))
	var mat_glove := _make_pbr_mat(TEX_GLOVE_LEATHER_DIFF, TEX_GLOVE_LEATHER_NOR, TEX_GLOVE_LEATHER_ROUGH, Color(0.46, 0.38, 0.34), 0.42, 0.50, 0.08, Vector3(2.4, 2.4, 1.0))
	var mat_hat := _make_pbr_mat(TEX_SUIT_WOOL_DIFF, TEX_SUIT_WOOL_NOR, TEX_SUIT_WOOL_ROUGH, coat_color.darkened(0.32) * 1.35, 0.86, 0.48, 0.02, Vector3(2.2, 2.2, 1.0))
	var mat_accent := _make_mat(accent_color, 0.50, 0.08)
	var mat_skin := _make_mat(Color(0.68, 0.56, 0.48), 0.64, 0.02)
	var mat_skin_shadow := _make_mat(Color(0.46, 0.36, 0.31), 0.78, 0.0)
	var mat_eye := _make_mat(Color(0.04, 0.035, 0.035), 0.14, 0.15)
	var mat_brass := _make_mat(Color(0.86, 0.68, 0.28), 0.25, 0.90)
	var mat_mask := _make_mat(Color(0.82, 0.77, 0.71), 0.36, 0.04)
	mat_mask.clearcoat_enabled = true
	mat_mask.clearcoat = 0.22
	mat_mask.clearcoat_roughness = 0.32
	var mat_smoked_glass := _make_mat(Color(0.05, 0.05, 0.06, 0.88), 0.08, 0.35)
	mat_smoked_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var mat_map: Dictionary = {
		"MatCoat": mat_coat,
		"MatCoatTrim": mat_coat_trim,
		"MatShirt": mat_shirt,
		"MatAccent": mat_accent,
		"MatSkin": mat_skin,
		"MatSkinShadow": mat_skin_shadow,
		"MatEye": mat_eye,
		"MatHat": mat_hat,
		"MatGlove": mat_glove,
		"MatBrass": mat_brass,
		"MatMask": mat_mask,
		"MatGlass": mat_smoked_glass,
	}

	# Seated pelvis, thighs, leather belt & brass buckle resting on bar stool
	_attach_glb(self, "SeatedPelvisGLB", MODEL_CHAR_PELVIS, mat_map, true)

	# Torso pivot
	_torso_pivot = Node3D.new()
	_torso_pivot.name = "TorsoPivot"
	_torso_pivot.position = Vector3(0.0, _base_torso_y, 0.0)
	add_child(_torso_pivot)

	# Tailored double-breasted suit jacket with Boolean V-opening, lapel ribbon, shirt, Windsor tie & buttons
	_attach_glb(_torso_pivot, "TorsoJacketGLB", MODEL_CHAR_TORSO, mat_map, true)

	# Nested articulated LEFT & RIGHT ARMS (Torso -> ShoulderPivot -> UpperArm -> ElbowPivot -> Forearm -> WristPivot -> HandRoot -> WeaponSocket)
	var left_arm: Dictionary = _build_articulated_arm(-1.0, mat_map)
	_left_shoulder_pivot = left_arm["shoulder"] as Node3D
	_left_elbow_pivot = left_arm["elbow"] as Node3D
	_left_wrist_pivot = left_arm["wrist"] as Node3D
	_left_hand_root = left_arm["hand"] as Node3D

	var right_arm: Dictionary = _build_articulated_arm(1.0, mat_map)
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

	# Sculpted neck is built inside char_head.glb under _head_pivot so 1st-person spectator hides head + neck + hat together
	_neck_mesh = null

	_head_pivot = Node3D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = Vector3(0.0, 0.54, -0.015)
	_torso_pivot.add_child(_head_pivot)

	_attach_glb(_head_pivot, "HeadSculptGLB", MODEL_CHAR_HEAD, mat_map, true)

	match style:
		Style.FEDORA_DETECTIVE:
			_attach_glb(_head_pivot, "HatFedoraGLB", MODEL_HAT_FEDORA, mat_map, true)
		Style.MASQUERADE_MASK:
			var mask_inst: Node3D = _attach_glb(_head_pivot, "MaskNoirGLB", MODEL_MASK_NOIR, mat_map, true)
			mask_inst.position = Vector3(0.0, -0.006, 0.016)
			mask_inst.scale = Vector3(0.95, 0.96, 0.90)
		Style.FLATCAP_GLASSES:
			_attach_glb(_head_pivot, "HatFlatcapGLB", MODEL_HAT_FLATCAP, mat_map, true)
		Style.BOWLER_MONOCLE:
			_attach_glb(_head_pivot, "HatBowlerGLB", MODEL_HAT_BOWLER, mat_map, true)

	# Optional smoked brass-rimmed Noir glasses (can be combined with ANY hat style!)
	if glasses_enabled:
		_attach_glb(_head_pivot, "GlassesNoirGLB", MODEL_GLASSES_NOIR, mat_map, false)

	# Cigarette smoke burst for SİGARA (+1 Can) card
	_cig_smoke = GPUParticles3D.new()
	_cig_smoke.name = "CigaretteSmokeFX"
	_cig_smoke.position = Vector3(0.0, 0.02, -0.14)
	_cig_smoke.amount = 18
	_cig_smoke.lifetime = 1.6
	_cig_smoke.one_shot = true
	_cig_smoke.explosiveness = 0.25
	_cig_smoke.emitting = false
	_cig_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cig_proc := ParticleProcessMaterial.new()
	cig_proc.direction = Vector3(0.0, 1.0, -0.5)
	cig_proc.spread = 28.0
	cig_proc.gravity = Vector3(0.0, 0.22, 0.0)
	cig_proc.initial_velocity_min = 0.14
	cig_proc.initial_velocity_max = 0.34
	cig_proc.scale_min = 0.7
	cig_proc.scale_max = 1.8
	cig_proc.color = Color(0.84, 0.86, 0.90, 0.62)
	_cig_smoke.process_material = cig_proc
	var cig_grad_tex := GradientTexture2D.new()
	cig_grad_tex.width = 24
	cig_grad_tex.height = 24
	cig_grad_tex.fill = GradientTexture2D.FILL_RADIAL
	cig_grad_tex.fill_from = Vector2(0.5, 0.5)
	cig_grad_tex.fill_to = Vector2(0.5, 0.0)
	var cig_grad := Gradient.new()
	cig_grad.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	cig_grad.colors = PackedColorArray([Color(0.92, 0.92, 0.95, 0.72), Color(0.75, 0.75, 0.78, 0.28), Color(0.6, 0.6, 0.62, 0.0)])
	cig_grad_tex.gradient = cig_grad
	var cig_mat := StandardMaterial3D.new()
	cig_mat.albedo_texture = cig_grad_tex
	cig_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cig_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cig_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	cig_mat.vertex_color_use_as_albedo = true
	var cig_quad := QuadMesh.new()
	cig_quad.size = Vector2(0.08, 0.08)
	cig_quad.material = cig_mat
	_cig_smoke.draw_pass_1 = cig_quad
	_head_pivot.add_child(_cig_smoke)

	# Brief red spark light for non-lethal damage hit feedback
	_hit_flash_light = OmniLight3D.new()
	_hit_flash_light.name = "DamageHitFlashLight"
	_hit_flash_light.light_color = Color(1.0, 0.18, 0.10)
	_hit_flash_light.light_energy = 0.0
	_hit_flash_light.omni_range = 1.2
	_hit_flash_light.shadow_enabled = false
	_hit_flash_light.position = Vector3(0.0, 0.08, -0.18)
	_head_pivot.add_child(_hit_flash_light)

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

	# Bright green pulsing [HEDEF SEÇ] indicator cleanly ABOVE hat brim (never clips forehead/mask or neon sign)
	_target_marker_root = Node3D.new()
	_target_marker_root.name = "TargetSelectMarker"
	_target_marker_root.position = Vector3(0.0, 1.76, -0.02)
	_target_marker_root.visible = false
	add_child(_target_marker_root)

	var ring_mi := MeshInstance3D.new()
	ring_mi.name = "TargetHalo"
	var halo_torus := TorusMesh.new()
	halo_torus.inner_radius = 0.118
	halo_torus.outer_radius = 0.136
	halo_torus.rings = 24
	halo_torus.ring_segments = 8
	ring_mi.mesh = halo_torus
	_target_halo_mat = StandardMaterial3D.new()
	_target_halo_mat.albedo_color = Color(0.24, 1.0, 0.46)
	_target_halo_mat.emission_enabled = true
	_target_halo_mat.emission = Color(0.18, 0.96, 0.42)
	_target_halo_mat.emission_energy_multiplier = 3.0
	_target_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mi.material_override = _target_halo_mat
	ring_mi.position = Vector3(0.0, -0.04, 0.0)
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_target_marker_root.add_child(ring_mi)

	_target_marker_label = Label3D.new()
	_target_marker_label.name = "TargetLabel3D"
	_target_marker_label.position = Vector3(0.0, 0.06, 0.0)
	_target_marker_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_target_marker_label.font_size = 19
	_target_marker_label.pixel_size = 0.00112
	_target_marker_label.modulate = Color(0.38, 1.0, 0.56, 1.0)
	_target_marker_label.outline_modulate = Color(0.02, 0.12, 0.05, 0.98)
	_target_marker_label.outline_size = 7
	_target_marker_label.shaded = false
	_target_marker_label.no_depth_test = false
	_target_marker_label.render_priority = 3
	_target_marker_label.text = "[HEDEF SEÇ]\n%s" % character_name
	_target_marker_root.add_child(_target_marker_label)

	# 3D HP LED Chip Rack resting cleanly on the polished mahogany table rim in front of this character
	_hp_rack_root = Node3D.new()
	_hp_rack_root.name = "TableHpChipRack"
	_hp_rack_root.position = Vector3(0.0, 0.832, -0.56)
	add_child(_hp_rack_root)

	var rack_base_mat := _make_mat(Color(0.08, 0.07, 0.065), 0.55, 0.35)
	var rack_box := BoxMesh.new()
	rack_box.size = Vector3(0.155, 0.014, 0.042)
	var rack_mi := _add_mesh(_hp_rack_root, "HpRackBase", rack_box, Vector3.ZERO, Vector3.ZERO, rack_base_mat)
	rack_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_hp_chip_mats.clear()
	var chip_mesh := CylinderMesh.new()
	chip_mesh.top_radius = 0.0155
	chip_mesh.bottom_radius = 0.0165
	chip_mesh.height = 0.012
	chip_mesh.radial_segments = 16
	for ci in range(3):
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.18, 0.96, 0.42)
		cmat.emission_enabled = true
		cmat.emission = Color(0.14, 0.92, 0.36)
		cmat.emission_energy_multiplier = 2.4
		cmat.roughness = 0.25
		var cx: float = float(ci - 1) * 0.044
		var cmi := _add_mesh(_hp_rack_root, "HpChip_%d" % ci, chip_mesh, Vector3(cx, 0.012, 0.0), Vector3.ZERO, cmat)
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hp_chip_mats.append(cmat)


func _build_articulated_arm(side: float, mat_map: Dictionary) -> Dictionary:
	var prefix: String = "Right" if side > 0.0 else "Left"

	var shoulder_pivot := Node3D.new()
	shoulder_pivot.name = "%sShoulderPivot" % prefix
	shoulder_pivot.position = Vector3(side * 0.22, 0.39, -0.015)
	_torso_pivot.add_child(shoulder_pivot)

	# X-symmetric sculpted sleeve keeps strictly positive scale (zero inverted normals on Mobile Vulkan)
	_attach_glb(shoulder_pivot, "%sUpperArmGLB" % prefix, MODEL_CHAR_UPPER_ARM, mat_map, true)

	var elbow_pivot := Node3D.new()
	elbow_pivot.name = "%sElbowPivot" % prefix
	elbow_pivot.position = Vector3(0.0, -0.26, 0.0)
	shoulder_pivot.add_child(elbow_pivot)

	# Includes integrated linen shirt cuff + 3 brass sleeve buttons
	_attach_glb(elbow_pivot, "%sForearmGLB" % prefix, MODEL_CHAR_FOREARM, mat_map, true)

	var wrist_pivot := Node3D.new()
	wrist_pivot.name = "%sWristPivot" % prefix
	wrist_pivot.position = Vector3(0.0, -0.24, 0.0)
	elbow_pivot.add_child(wrist_pivot)

	var hand_root := Node3D.new()
	hand_root.name = "%sHandRoot" % prefix
	hand_root.position = Vector3(0.0, -0.048, 0.0)
	hand_root.scale = Vector3.ONE
	wrist_pivot.add_child(hand_root)

	var hand_scene: PackedScene = MODEL_CHAR_HAND_RIGHT if side > 0.0 else MODEL_CHAR_HAND_LEFT
	_attach_glb(hand_root, "%sHandGLB" % prefix, hand_scene, mat_map, true)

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
			# Solved kinematics: elbow=(+0.46, 1.15, +0.07), hand=(+0.33, 1.38, -0.03) — muzzle stops cleanly beside right temple!
			shoulder_rot = Vector3(10.0, -20.0, 90.0)
			elbow_rot = Vector3(-30.0, 0.0, 130.0)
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


func set_look_target_world(target_world_pos: Vector3) -> void:
	_has_look_target = true
	_look_target_world = target_world_pos


func clear_look_target() -> void:
	_has_look_target = false


func set_hp_display(cur_hp: int, max_hp: int) -> void:
	_hp_max = clampi(max_hp, 1, 3)
	_hp_cur = clampi(cur_hp, 0, _hp_max)
	if not _hp_rack_root:
		return
	_hp_rack_root.visible = not is_eliminated
	for i in range(_hp_chip_mats.size()):
		var chip_node := _hp_rack_root.get_node_or_null("HpChip_%d" % i) as MeshInstance3D
		if chip_node:
			chip_node.visible = (i < _hp_max)
		var mat: StandardMaterial3D = _hp_chip_mats[i]
		if i < _hp_cur:
			var is_low: bool = (_hp_cur == 1)
			var col := Color(1.0, 0.28, 0.20) if is_low else Color(0.20, 0.96, 0.46)
			mat.albedo_color = col
			mat.emission_enabled = true
			mat.emission = col
			mat.emission_energy_multiplier = 2.6 if is_low else 2.2
		else:
			mat.albedo_color = Color(0.14, 0.12, 0.12)
			mat.emission_enabled = false


func play_damage_flinch(damage: int = 1) -> void:
	if is_eliminated or not _torso_pivot:
		return
	if _flinch_tween and _flinch_tween.is_valid():
		_flinch_tween.kill()
	if _hit_flash_light:
		_hit_flash_light.light_energy = 4.2 if damage >= 2 else 2.8
		var ltw := create_tween()
		ltw.tween_property(_hit_flash_light, "light_energy", 0.0, 0.34).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	var kick: float = -24.0 if damage >= 2 else -16.0
	_flinch_tween = create_tween()
	_flinch_tween.tween_property(_torso_pivot, "rotation_degrees:x", kick, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_flinch_tween.tween_property(_torso_pivot, "rotation_degrees:x", 2.4, 0.36).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func play_cigarette_smoke() -> void:
	if _cig_smoke and not is_eliminated:
		_cig_smoke.restart()
		_cig_smoke.emitting = true


func _align_socket_to_own_temple() -> void:
	if not _weapon_socket or not _head_pivot:
		return
	var head_center_world: Vector3 = _head_pivot.to_global(Vector3(0.095, 0.105, -0.02))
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
	set_hp_display(0, _hp_max)
	clear_look_target()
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
