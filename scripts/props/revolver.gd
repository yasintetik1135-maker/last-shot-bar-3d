extends Node3D
class_name Revolver3D

signal spin_started
signal spin_finished(active_chamber: int, is_loaded: bool)

const CHAMBER_COUNT: int = 6
const CHAMBER_STEP_RAD: float = TAU / float(CHAMBER_COUNT)
const CHAMBER_RING_RADIUS: float = 0.0155
const CYLINDER_RADIUS: float = 0.0285
const CYLINDER_LENGTH: float = 0.054
const SOCKET_LOCAL_POS: Vector3 = Vector3(0.0, 0.062, -0.082)

const MODEL_REVOLVER_BODY: PackedScene = preload("res://assets/models/revolver_body.glb")
const MODEL_REVOLVER_CYLINDER: PackedScene = preload("res://assets/models/revolver_cylinder.glb")
const MODEL_REVOLVER_CRANE: PackedScene = preload("res://assets/models/revolver_crane.glb")
const MODEL_REVOLVER_HAMMER: PackedScene = preload("res://assets/models/revolver_hammer.glb")
const MODEL_REVOLVER_TRIGGER: PackedScene = preload("res://assets/models/revolver_trigger.glb")
const MODEL_REVOLVER_CARTRIDGE: PackedScene = preload("res://assets/models/revolver_cartridge.glb")

const TEX_GUNMETAL_DIFF: Texture2D = preload("res://assets/textures/revolver/gunmetal_diff.jpg")
const TEX_GUNMETAL_NOR: Texture2D = preload("res://assets/textures/revolver/gunmetal_nor.jpg")
const TEX_GUNMETAL_ROUGH: Texture2D = preload("res://assets/textures/revolver/gunmetal_rough.jpg")
const TEX_WALNUT_DIFF: Texture2D = preload("res://assets/textures/revolver/walnut_diff.jpg")
const TEX_WALNUT_NOR: Texture2D = preload("res://assets/textures/revolver/walnut_nor.jpg")
const TEX_WALNUT_ROUGH: Texture2D = preload("res://assets/textures/revolver/walnut_rough.jpg")

const MODEL_FPS_HAND_RIGHT: PackedScene = preload("res://assets/models/char_hand_right.glb")
const MODEL_FPS_FOREARM: PackedScene = preload("res://assets/models/char_forearm.glb")
const TEX_GLOVE_DIFF: Texture2D = preload("res://assets/textures/characters/glove_leather_diff.jpg")
const TEX_GLOVE_NOR: Texture2D = preload("res://assets/textures/characters/glove_leather_nor.jpg")
const TEX_GLOVE_ROUGH: Texture2D = preload("res://assets/textures/characters/glove_leather_rough.jpg")
const TEX_SUIT_DIFF: Texture2D = preload("res://assets/textures/characters/suit_wool_diff.jpg")
const TEX_SUIT_NOR: Texture2D = preload("res://assets/textures/characters/suit_wool_nor.jpg")
const TEX_SUIT_ROUGH: Texture2D = preload("res://assets/textures/characters/suit_wool_rough.jpg")
const TEX_SHIRT_DIFF: Texture2D = preload("res://assets/textures/characters/shirt_linen_diff.jpg")
const TEX_SHIRT_NOR: Texture2D = preload("res://assets/textures/characters/shirt_linen_nor.jpg")
const TEX_SHIRT_ROUGH: Texture2D = preload("res://assets/textures/characters/shirt_linen_rough.jpg")

@export var loaded_chambers: Array[int] = [0]
@export var heroic_scale: float = 1.32

var current_chamber: int = 0
var is_spinning: bool = false

var _frame: Node3D
var _crane_pivot: Node3D
var _cylinder_pivot: Node3D
var _hammer_pivot: Node3D
var _trigger_pivot: Node3D
var _muzzle_point: Node3D
var _muzzle_flash_light: OmniLight3D
var _muzzle_flash_root: Node3D
var _muzzle_flash_mat: StandardMaterial3D
var _muzzle_smoke: GPUParticles3D
var _muzzle_sparks: GPUParticles3D
var _heavy_glow_light: OmniLight3D
var _heavy_glow_ring: MeshInstance3D
var _heavy_glow_mat: StandardMaterial3D
var _heavy_glow_active: bool = false
var _fps_hand_root: Node3D
var _bullet_nodes: Array[Node3D] = []

var _mat_gunmetal: StandardMaterial3D
var _mat_gunmetal_dark: StandardMaterial3D
var _mat_steel_bright: StandardMaterial3D
var _mat_dark_bore: StandardMaterial3D
var _mat_wood_grip: StandardMaterial3D
var _mat_grip_checkered: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_primer: StandardMaterial3D
var _mat_copper_tip: StandardMaterial3D
var _mat_map: Dictionary = {}

var _spin_tween: Tween
var _crane_tween: Tween
var _flash_tween: Tween
var _bullet_tweens: Array[Tween] = []


func _ready() -> void:
	scale = Vector3.ONE * heroic_scale
	_create_materials()
	_build_revolver_hierarchy()
	_build_fps_hand()
	_refresh_loaded_visuals()


func _create_materials() -> void:
	# Balanced satin blued gunmetal steel (avoids pitch-black + harsh white stripe reflections on Mobile Vulkan)
	_mat_gunmetal = StandardMaterial3D.new()
	_mat_gunmetal.albedo_color = Color(0.58, 0.62, 0.68)
	_mat_gunmetal.albedo_texture = TEX_GUNMETAL_DIFF
	_mat_gunmetal.metallic = 0.64
	_mat_gunmetal.roughness = 0.48
	_mat_gunmetal.roughness_texture = TEX_GUNMETAL_ROUGH
	_mat_gunmetal.normal_enabled = true
	_mat_gunmetal.normal_texture = TEX_GUNMETAL_NOR
	_mat_gunmetal.normal_scale = 0.24
	_mat_gunmetal.uv1_scale = Vector3(3.0, 3.0, 1.0)

	# Deeper blued steel for top rib, underlug, trigger guard & grip tang
	_mat_gunmetal_dark = StandardMaterial3D.new()
	_mat_gunmetal_dark.albedo_color = Color(0.42, 0.46, 0.52)
	_mat_gunmetal_dark.albedo_texture = TEX_GUNMETAL_DIFF
	_mat_gunmetal_dark.metallic = 0.66
	_mat_gunmetal_dark.roughness = 0.46
	_mat_gunmetal_dark.roughness_texture = TEX_GUNMETAL_ROUGH
	_mat_gunmetal_dark.normal_enabled = true
	_mat_gunmetal_dark.normal_texture = TEX_GUNMETAL_NOR
	_mat_gunmetal_dark.normal_scale = 0.26
	_mat_gunmetal_dark.uv1_scale = Vector3(3.5, 3.5, 1.0)

	# Brushed satin steel accents (hammer, trigger, crane, ejector rod, extractor star)
	_mat_steel_bright = StandardMaterial3D.new()
	_mat_steel_bright.albedo_color = Color(0.72, 0.76, 0.80)
	_mat_steel_bright.metallic = 0.68
	_mat_steel_bright.roughness = 0.38
	_mat_steel_bright.normal_enabled = true
	_mat_steel_bright.normal_texture = TEX_GUNMETAL_NOR
	_mat_steel_bright.normal_scale = 0.16
	_mat_steel_bright.uv1_scale = Vector3(4.0, 4.0, 1.0)

	_mat_dark_bore = StandardMaterial3D.new()
	_mat_dark_bore.albedo_color = Color(0.03, 0.025, 0.025)
	_mat_dark_bore.metallic = 0.15
	_mat_dark_bore.roughness = 0.90

	# Varnished walnut wood grain PBR maps for ergonomic curved grip
	_mat_wood_grip = StandardMaterial3D.new()
	_mat_wood_grip.albedo_color = Color(0.90, 0.64, 0.42)
	_mat_wood_grip.albedo_texture = TEX_WALNUT_DIFF
	_mat_wood_grip.metallic = 0.02
	_mat_wood_grip.roughness = 0.44
	_mat_wood_grip.roughness_texture = TEX_WALNUT_ROUGH
	_mat_wood_grip.clearcoat_enabled = true
	_mat_wood_grip.clearcoat = 0.26
	_mat_wood_grip.clearcoat_roughness = 0.30
	_mat_wood_grip.normal_enabled = true
	_mat_wood_grip.normal_texture = TEX_WALNUT_NOR
	_mat_wood_grip.normal_scale = 0.36
	_mat_wood_grip.uv1_scale = Vector3(2.2, 2.2, 1.0)

	# Darker tactile checkered-grain grip side panels
	_mat_grip_checkered = StandardMaterial3D.new()
	_mat_grip_checkered.albedo_color = Color(0.54, 0.36, 0.24)
	_mat_grip_checkered.albedo_texture = TEX_WALNUT_DIFF
	_mat_grip_checkered.metallic = 0.03
	_mat_grip_checkered.roughness = 0.62
	_mat_grip_checkered.roughness_texture = TEX_WALNUT_ROUGH
	_mat_grip_checkered.normal_enabled = true
	_mat_grip_checkered.normal_texture = TEX_WALNUT_NOR
	_mat_grip_checkered.normal_scale = 0.68
	_mat_grip_checkered.uv1_scale = Vector3(5.0, 5.0, 1.0)

	# Bright gleaming brass for cartridge rim, casing & grip rivets
	_mat_brass = StandardMaterial3D.new()
	_mat_brass.albedo_color = Color(0.96, 0.78, 0.30)
	_mat_brass.metallic = 0.92
	_mat_brass.roughness = 0.20

	_mat_primer = StandardMaterial3D.new()
	_mat_primer.albedo_color = Color(0.84, 0.56, 0.34)
	_mat_primer.metallic = 0.88
	_mat_primer.roughness = 0.28

	_mat_copper_tip = StandardMaterial3D.new()
	_mat_copper_tip.albedo_color = Color(0.80, 0.48, 0.24)
	_mat_copper_tip.metallic = 0.84
	_mat_copper_tip.roughness = 0.30

	_mat_map = {
		"MatGunmetal": _mat_gunmetal,
		"MatGunmetalDark": _mat_gunmetal_dark,
		"MatSteelBright": _mat_steel_bright,
		"MatDarkBore": _mat_dark_bore,
		"MatWalnut": _mat_wood_grip,
		"MatWalnutCheckered": _mat_grip_checkered,
		"MatBrass": _mat_brass,
		"MatPrimer": _mat_primer,
		"MatCopperTip": _mat_copper_tip,
	}


func _apply_revolver_materials(node: Node, cast_shadow: bool = true) -> void:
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
					if _mat_map.has(mname):
						mi.set_surface_override_material(s, _mat_map[mname] as Material)
	for child in node.get_children():
		_apply_revolver_materials(child, cast_shadow)


func _attach_glb(parent: Node3D, node_name: String, scene: PackedScene, cast_shadow: bool = true) -> Node3D:
	var inst := scene.instantiate() as Node3D
	inst.name = node_name
	inst.scale = Vector3.ONE
	_apply_revolver_materials(inst, cast_shadow)
	parent.add_child(inst)
	return inst


func _build_revolver_hierarchy() -> void:
	_frame = Node3D.new()
	_frame.name = "Frame"
	add_child(_frame)
	_attach_glb(_frame, "RevolverBodyGLB", MODEL_REVOLVER_BODY, true)

	_crane_pivot = Node3D.new()
	_crane_pivot.name = "CranePivot"
	_crane_pivot.position = Vector3(-0.016, -0.016, -0.010)
	add_child(_crane_pivot)
	_attach_glb(_crane_pivot, "RevolverCraneGLB", MODEL_REVOLVER_CRANE, true)

	_cylinder_pivot = Node3D.new()
	_cylinder_pivot.name = "CylinderPivot"
	_cylinder_pivot.position = Vector3(0.016, 0.028, 0.0)
	_crane_pivot.add_child(_cylinder_pivot)
	_attach_glb(_cylinder_pivot, "RevolverCylinderGLB", MODEL_REVOLVER_CYLINDER, true)

	_bullet_nodes.clear()
	for i in range(CHAMBER_COUNT):
		var angle: float = float(i) * CHAMBER_STEP_RAD
		var cx: float = sin(angle) * CHAMBER_RING_RADIUS
		var cy: float = cos(angle) * CHAMBER_RING_RADIUS

		var chamber_root := Node3D.new()
		chamber_root.name = "Chamber_%d" % i
		chamber_root.position = Vector3(cx, cy, 0.0)
		_cylinder_pivot.add_child(chamber_root)

		var bullet := _attach_glb(chamber_root, "BrassCartridge_%d" % i, MODEL_REVOLVER_CARTRIDGE, false)
		_bullet_nodes.append(bullet)

	_hammer_pivot = Node3D.new()
	_hammer_pivot.name = "HammerPivot"
	_hammer_pivot.position = Vector3(0.0, 0.016, 0.040)
	add_child(_hammer_pivot)
	_attach_glb(_hammer_pivot, "RevolverHammerGLB", MODEL_REVOLVER_HAMMER, true)

	_trigger_pivot = Node3D.new()
	_trigger_pivot.name = "TriggerPivot"
	_trigger_pivot.position = Vector3(0.0, -0.020, 0.012)
	add_child(_trigger_pivot)
	_attach_glb(_trigger_pivot, "RevolverTriggerGLB", MODEL_REVOLVER_TRIGGER, true)

	_build_muzzle_fx()


func _create_muzzle_flash_texture() -> ImageTexture:
	var size: int = 64
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var half: float = float(size) * 0.5
	for py in range(size):
		for px in range(size):
			var u: float = (float(px) + 0.5 - half) / half
			var v: float = (float(py) + 0.5 - half) / half
			var dist: float = sqrt(u * u + v * v)
			if dist >= 0.98:
				img.set_pixel(px, py, Color(0.0, 0.0, 0.0, 0.0))
				continue
			var ang: float = atan2(v, u)
			# Multi-lobed soft starburst profile with gentle edge feathering (zero hard quad edges)
			var rays: float = 0.72 + 0.28 * pow(absf(cos(ang * 3.0)), 1.6)
			rays *= 0.85 + 0.15 * sin(ang * 5.0 + 0.7)
			var norm_r: float = clampf(dist / maxf(rays, 0.25), 0.0, 1.0)
			var core: float = pow(1.0 - norm_r, 2.8)
			var rim_fade: float = pow(clampf(1.0 - dist, 0.0, 1.0), 1.7)
			var alpha: float = clampf(core * 1.15 * rim_fade, 0.0, 1.0)
			# Warm white-gold core -> vivid amber-orange outer tips
			var t_col: float = clampf(norm_r * 1.35, 0.0, 1.0)
			var col := Color(1.0, 0.92, 0.58, alpha).lerp(Color(1.0, 0.44, 0.08, alpha), t_col)
			img.set_pixel(px, py, col)
	return ImageTexture.create_from_image(img)


func _build_muzzle_fx() -> void:
	_muzzle_point = Node3D.new()
	_muzzle_point.name = "MuzzlePoint"
	_muzzle_point.position = Vector3(0.0, 0.0275, -0.198)
	add_child(_muzzle_point)

	# Cinematic warm golden muzzle light (no blinding white blowout)
	_muzzle_flash_light = OmniLight3D.new()
	_muzzle_flash_light.name = "MuzzleFlashLight"
	_muzzle_flash_light.light_color = Color(1.0, 0.62, 0.22)
	_muzzle_flash_light.light_energy = 0.0
	_muzzle_flash_light.omni_range = 2.6
	_muzzle_flash_light.shadow_enabled = false
	_muzzle_point.add_child(_muzzle_flash_light)

	# Semi-transparent soft-feathered additive starburst flame (3 crossed axial fins + 1 front starburst)
	_muzzle_flash_root = Node3D.new()
	_muzzle_flash_root.name = "MuzzleFlashRoot"
	_muzzle_flash_root.visible = false
	_muzzle_point.add_child(_muzzle_flash_root)

	_muzzle_flash_mat = StandardMaterial3D.new()
	_muzzle_flash_mat.albedo_texture = _create_muzzle_flash_texture()
	_muzzle_flash_mat.albedo_color = Color(1.0, 0.88, 0.58, 0.92)
	_muzzle_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_muzzle_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_muzzle_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_muzzle_flash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_muzzle_flash_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var fin_mesh := QuadMesh.new()
	fin_mesh.size = Vector2(0.13, 0.072)
	for fin_idx in range(3):
		var fin_holder := Node3D.new()
		fin_holder.name = "FlashFinHolder_%d" % fin_idx
		fin_holder.rotation_degrees = Vector3(0.0, 0.0, float(fin_idx) * 60.0)
		_muzzle_flash_root.add_child(fin_holder)

		var fin_mi := MeshInstance3D.new()
		fin_mi.name = "FlashFin_%d" % fin_idx
		fin_mi.mesh = fin_mesh
		fin_mi.material_override = _muzzle_flash_mat
		fin_mi.position = Vector3(0.0, 0.0, -0.052)
		fin_mi.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		fin_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fin_holder.add_child(fin_mi)

	var front_mesh := QuadMesh.new()
	front_mesh.size = Vector2(0.088, 0.088)
	var front_mi := MeshInstance3D.new()
	front_mi.name = "FlashFrontStar"
	front_mi.mesh = front_mesh
	front_mi.material_override = _muzzle_flash_mat
	front_mi.position = Vector3(0.0, 0.0, -0.010)
	front_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_flash_root.add_child(front_mi)

	# Prominent rising gray gunpowder smoke plume
	_muzzle_smoke = GPUParticles3D.new()
	_muzzle_smoke.name = "MuzzleSmoke"
	_muzzle_smoke.amount = 28
	_muzzle_smoke.lifetime = 2.0
	_muzzle_smoke.one_shot = true
	_muzzle_smoke.explosiveness = 0.80
	_muzzle_smoke.emitting = false
	_muzzle_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var proc := ParticleProcessMaterial.new()
	proc.direction = Vector3(0.0, 0.35, -1.0)
	proc.spread = 38.0
	proc.gravity = Vector3(0.0, 0.32, 0.0)
	proc.initial_velocity_min = 0.24
	proc.initial_velocity_max = 0.75
	proc.damping_min = 0.8
	proc.damping_max = 1.4
	proc.scale_min = 0.8
	proc.scale_max = 2.6
	proc.color = Color(0.76, 0.74, 0.70, 0.68)
	_muzzle_smoke.process_material = proc

	var grad_tex := GradientTexture2D.new()
	grad_tex.width = 32
	grad_tex.height = 32
	grad_tex.fill = GradientTexture2D.FILL_RADIAL
	grad_tex.fill_from = Vector2(0.5, 0.5)
	grad_tex.fill_to = Vector2(0.5, 0.0)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([
		Color(0.86, 0.84, 0.80, 0.72),
		Color(0.68, 0.66, 0.62, 0.36),
		Color(0.52, 0.50, 0.48, 0.0),
	])
	grad_tex.gradient = grad

	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.albedo_texture = grad_tex
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smoke_mat.vertex_color_use_as_albedo = true

	var quad := QuadMesh.new()
	quad.size = Vector2(0.13, 0.13)
	quad.material = smoke_mat
	_muzzle_smoke.draw_pass_1 = quad
	_muzzle_point.add_child(_muzzle_smoke)

	# Crisp warm orange-gold muzzle spark burst
	_muzzle_sparks = GPUParticles3D.new()
	_muzzle_sparks.name = "MuzzleSparks"
	_muzzle_sparks.amount = 24
	_muzzle_sparks.lifetime = 0.24
	_muzzle_sparks.one_shot = true
	_muzzle_sparks.explosiveness = 0.96
	_muzzle_sparks.emitting = false
	_muzzle_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var spark_proc := ParticleProcessMaterial.new()
	spark_proc.direction = Vector3(0.0, 0.05, -1.0)
	spark_proc.spread = 36.0
	spark_proc.gravity = Vector3(0.0, -3.8, 0.0)
	spark_proc.initial_velocity_min = 1.9
	spark_proc.initial_velocity_max = 4.6
	spark_proc.scale_min = 0.55
	spark_proc.scale_max = 1.25
	spark_proc.color = Color(1.0, 0.72, 0.24, 1.0)
	_muzzle_sparks.process_material = spark_proc

	var spark_mat := StandardMaterial3D.new()
	spark_mat.albedo_color = Color(1.0, 0.80, 0.34, 0.96)
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_mat.emission_enabled = true
	spark_mat.emission = Color(1.0, 0.58, 0.14)
	spark_mat.emission_energy_multiplier = 3.2
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES

	var spark_quad := QuadMesh.new()
	spark_quad.size = Vector2(0.011, 0.011)
	spark_quad.material = spark_mat
	_muzzle_sparks.draw_pass_1 = spark_quad
	_muzzle_point.add_child(_muzzle_sparks)

	# Heavy Round (AĞIR MERMİ 2x) red-hot muzzle ring & light
	_heavy_glow_mat = StandardMaterial3D.new()
	_heavy_glow_mat.albedo_color = Color(1.0, 0.28, 0.12, 0.92)
	_heavy_glow_mat.emission_enabled = true
	_heavy_glow_mat.emission = Color(1.0, 0.22, 0.06)
	_heavy_glow_mat.emission_energy_multiplier = 3.6
	_heavy_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_heavy_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_heavy_glow_ring = MeshInstance3D.new()
	_heavy_glow_ring.name = "HeavyRoundMuzzleRing"
	var h_torus := TorusMesh.new()
	h_torus.inner_radius = 0.0085
	h_torus.outer_radius = 0.0155
	h_torus.rings = 16
	h_torus.ring_segments = 8
	_heavy_glow_ring.mesh = h_torus
	_heavy_glow_ring.material_override = _heavy_glow_mat
	_heavy_glow_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_heavy_glow_ring.position = Vector3(0.0, 0.0, 0.006)
	_heavy_glow_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_heavy_glow_ring.visible = false
	_muzzle_point.add_child(_heavy_glow_ring)

	_heavy_glow_light = OmniLight3D.new()
	_heavy_glow_light.name = "HeavyRoundMuzzleLight"
	_heavy_glow_light.light_color = Color(1.0, 0.26, 0.08)
	_heavy_glow_light.light_energy = 0.0
	_heavy_glow_light.omni_range = 0.55
	_heavy_glow_light.shadow_enabled = false
	_muzzle_point.add_child(_heavy_glow_light)


func _make_fps_pbr_mat(diff: Texture2D, nor: Texture2D, rough: Texture2D, tint: Color, roughness: float, normal_scale: float, metallic: float, uv_scale: Vector3) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = diff
	mat.roughness = roughness
	mat.roughness_texture = rough
	mat.metallic = metallic
	mat.normal_enabled = true
	mat.normal_texture = nor
	mat.normal_scale = normal_scale
	mat.uv1_scale = uv_scale
	return mat


func _apply_fps_hand_materials(node: Node, mat_map: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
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
		_apply_fps_hand_materials(child, mat_map)


func _build_fps_hand() -> void:
	# Leather-gloved right hand + linen shirt cuff + suit jacket sleeve cuff locked tightly to walnut grip
	_fps_hand_root = Node3D.new()
	_fps_hand_root.name = "FPSGlovedHand"
	_fps_hand_root.visible = false
	add_child(_fps_hand_root)

	var mat_glove := _make_fps_pbr_mat(TEX_GLOVE_DIFF, TEX_GLOVE_NOR, TEX_GLOVE_ROUGH, Color(0.42, 0.34, 0.30), 0.44, 0.55, 0.06, Vector3(2.4, 2.4, 1.0))
	var mat_coat := _make_fps_pbr_mat(TEX_SUIT_DIFF, TEX_SUIT_NOR, TEX_SUIT_ROUGH, Color(0.28, 0.20, 0.16) * 1.35, 0.84, 0.52, 0.02, Vector3(2.2, 2.2, 1.0))
	var mat_shirt := _make_fps_pbr_mat(TEX_SHIRT_DIFF, TEX_SHIRT_NOR, TEX_SHIRT_ROUGH, Color(0.92, 0.88, 0.82), 0.78, 0.40, 0.0, Vector3(3.0, 3.0, 1.0))
	var mat_brass := StandardMaterial3D.new()
	mat_brass.albedo_color = Color(0.86, 0.68, 0.28)
	mat_brass.roughness = 0.26
	mat_brass.metallic = 0.88

	var hand_mats: Dictionary = {
		"MatGlove": mat_glove,
		"MatCoat": mat_coat,
		"MatCoatTrim": mat_coat,
		"MatShirt": mat_shirt,
		"MatBrass": mat_brass,
	}

	# Hand grips the walnut handle around (0.0, -0.048, +0.068)
	var hand_inst := MODEL_FPS_HAND_RIGHT.instantiate() as Node3D
	hand_inst.name = "FPSHandMesh"
	hand_inst.position = Vector3(0.012, -0.052, 0.072)
	hand_inst.rotation_degrees = Vector3(80.0, 0.0, 0.0)
	hand_inst.scale = Vector3(1.12, 1.12, 1.12)
	_apply_fps_hand_materials(hand_inst, hand_mats)
	_fps_hand_root.add_child(hand_inst)

	# Forearm + linen shirt cuff + suit sleeve angled naturally back toward lower-right player shoulder
	var forearm_inst := MODEL_FPS_FOREARM.instantiate() as Node3D
	forearm_inst.name = "FPSForearmMesh"
	forearm_inst.position = Vector3(0.018, -0.088, 0.305)
	forearm_inst.rotation_degrees = Vector3(98.0, -6.0, 0.0)
	forearm_inst.scale = Vector3(1.06, 1.06, 1.06)
	_apply_fps_hand_materials(forearm_inst, hand_mats)
	_fps_hand_root.add_child(forearm_inst)


func set_fps_hand_visible(show_hand: bool) -> void:
	if _fps_hand_root:
		_fps_hand_root.visible = show_hand


func set_heavy_round_glow(active: bool) -> void:
	_heavy_glow_active = active
	if _heavy_glow_ring:
		_heavy_glow_ring.visible = active
	if _heavy_glow_light:
		_heavy_glow_light.light_energy = 1.65 if active else 0.0


func _refresh_loaded_visuals() -> void:
	for i in range(_bullet_nodes.size()):
		_bullet_nodes[i].visible = loaded_chambers.has(i)


func reload_bullets(count: int = 1) -> void:
	var clamped: int = clampi(count, 1, CHAMBER_COUNT - 1)
	var pool: Array[int] = [0, 1, 2, 3, 4, 5]
	pool.shuffle()
	loaded_chambers.clear()
	for i in range(clamped):
		loaded_chambers.append(pool[i])
	current_chamber = 0
	if _cylinder_pivot:
		_cylinder_pivot.rotation.z = 0.0
	_refresh_loaded_visuals()


func add_extra_bullet() -> bool:
	return add_extra_bullet_and_get_chamber() >= 0


func add_extra_bullet_and_get_chamber() -> int:
	var empty_slots: Array[int] = []
	for i in range(CHAMBER_COUNT):
		if not loaded_chambers.has(i):
			empty_slots.append(i)
	if empty_slots.size() <= 1:
		return -1
	empty_slots.shuffle()
	var added_idx: int = empty_slots[0]
	loaded_chambers.append(added_idx)
	_refresh_loaded_visuals()
	return added_idx


func open_cylinder(duration: float = 0.22) -> void:
	if not _crane_pivot:
		return
	if _crane_tween and _crane_tween.is_valid():
		_crane_tween.kill()
	_crane_tween = create_tween()
	_crane_tween.tween_property(_crane_pivot, "rotation_degrees:z", 92.0, duration) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close_cylinder(duration: float = 0.16) -> void:
	if not _crane_pivot:
		return
	if _crane_tween and _crane_tween.is_valid():
		_crane_tween.kill()
	_crane_tween = create_tween()
	_crane_tween.tween_property(_crane_pivot, "rotation_degrees:z", 0.0, duration) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)


func reset_cylinder_closed() -> void:
	if _crane_tween and _crane_tween.is_valid():
		_crane_tween.kill()
	for tw in _bullet_tweens:
		if tw and tw.is_valid():
			tw.kill()
	_bullet_tweens.clear()
	if _crane_pivot:
		_crane_pivot.rotation_degrees.z = 0.0
	for b in _bullet_nodes:
		if b:
			b.position.z = 0.0
	_refresh_loaded_visuals()


func hide_all_bullets_for_reload() -> void:
	for tw in _bullet_tweens:
		if tw and tw.is_valid():
			tw.kill()
	_bullet_tweens.clear()
	for b in _bullet_nodes:
		if b:
			b.visible = false
			b.position.z = 0.0


func hide_specific_bullets_for_reload(chambers: Array[int]) -> void:
	for ch_i in chambers:
		if ch_i >= 0 and ch_i < _bullet_nodes.size() and _bullet_nodes[ch_i]:
			_bullet_nodes[ch_i].visible = false
			_bullet_nodes[ch_i].position.z = 0.0


func insert_bullet_visual(chamber_idx: int, duration: float = 0.14) -> void:
	if chamber_idx < 0 or chamber_idx >= _bullet_nodes.size():
		return
	var b: Node3D = _bullet_nodes[chamber_idx]
	if not b:
		return
	b.visible = true
	b.position.z = 0.062
	var tw := create_tween()
	tw.tween_property(b, "position:z", 0.0, duration) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_bullet_tweens.append(tw)


func spawn_ejecting_spent_shell(chamber_idx: int, table_top_y: float = 0.82) -> void:
	if not is_inside_tree():
		return
	var container: Node = get_parent()
	if container == null or not is_instance_valid(container):
		return
	var ch_i: int = posmod(chamber_idx, CHAMBER_COUNT)
	var start_xf: Transform3D = global_transform
	if _cylinder_pivot:
		var ch_node := _cylinder_pivot.get_node_or_null("Chamber_%d" % ch_i) as Node3D
		if ch_node:
			start_xf = ch_node.global_transform
	var shell := Node3D.new()
	shell.name = "SpentShell_%d" % Time.get_ticks_msec()
	container.add_child(shell)
	var rear_dir: Vector3 = start_xf.basis.z.normalized()
	var start_pos: Vector3 = start_xf.origin + rear_dir * (CYLINDER_LENGTH * 0.55)
	shell.global_position = start_pos
	shell.global_basis = start_xf.basis.orthonormalized().scaled(Vector3.ONE * heroic_scale)

	_attach_glb(shell, "SpentCartridgeGLB", MODEL_REVOLVER_CARTRIDGE, false)

	var side_dir: Vector3 = Vector3(rear_dir.x, 0.0, rear_dir.z)
	if side_dir.length_squared() < 0.001:
		side_dir = Vector3(1.0, 0.0, 0.2)
	side_dir = side_dir.normalized()
	var peak_pos: Vector3 = start_pos + side_dir * 0.08 + Vector3(0.0, 0.02, 0.0)
	var land_pos: Vector3 = start_pos + side_dir * 0.16
	land_pos.y = table_top_y + 0.014
	var bounce_pos: Vector3 = land_pos + side_dir * 0.03 + Vector3(0.0, 0.025, 0.0)
	var rest_pos: Vector3 = land_pos + side_dir * 0.055
	rest_pos.y = table_top_y + 0.014

	var rot_tw := shell.create_tween()
	rot_tw.tween_property(shell, "rotation_degrees", shell.rotation_degrees + Vector3(240.0, 140.0, 310.0), 0.36)

	var tw := shell.create_tween()
	tw.tween_property(shell, "global_position", peak_pos, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(shell, "global_position", land_pos, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(shell, "global_position", bounce_pos, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(shell, "global_position", rest_pos, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.50)
	tw.tween_callback(func() -> void:
		if is_instance_valid(shell):
			shell.queue_free()
	)


func quick_spin_to_chamber(target_chamber: int, duration: float = 0.42, extra_turns: int = 2) -> void:
	if not _cylinder_pivot:
		return
	if _spin_tween and _spin_tween.is_valid():
		_spin_tween.kill()
	_optimistic_spinning = false
	is_spinning = true
	spin_started.emit()

	var clamped: int = posmod(target_chamber, CHAMBER_COUNT)
	var delta_steps: int = (clamped - current_chamber + CHAMBER_COUNT) % CHAMBER_COUNT
	if delta_steps == 0:
		delta_steps = CHAMBER_COUNT
	var total_angle: float = float(extra_turns) * TAU + float(delta_steps) * CHAMBER_STEP_RAD
	var start_z: float = _cylinder_pivot.rotation.z
	var end_z: float = start_z - total_angle

	_spin_tween = create_tween()
	_spin_tween.tween_property(_cylinder_pivot, "rotation:z", end_z, duration) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_spin_tween.chain().tween_callback(func() -> void:
		current_chamber = clamped
		_cylinder_pivot.rotation.z = fposmod(_cylinder_pivot.rotation.z, TAU)
		is_spinning = false
		spin_finished.emit(current_chamber, loaded_chambers.has(current_chamber))
	)


func get_loaded_count() -> int:
	return loaded_chambers.size()


func is_current_chamber_loaded() -> bool:
	return loaded_chambers.has(current_chamber)


func advance_one_chamber() -> void:
	current_chamber = (current_chamber + 1) % CHAMBER_COUNT
	if _cylinder_pivot:
		var tw := create_tween()
		tw.tween_property(_cylinder_pivot, "rotation:z", _cylinder_pivot.rotation.z - CHAMBER_STEP_RAD, 0.16) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func cock_hammer() -> void:
	if _hammer_pivot:
		var tw := create_tween()
		tw.tween_property(_hammer_pivot, "rotation_degrees:x", -36.0, 0.18) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func play_dry_fire() -> void:
	var tw := create_tween()
	tw.set_parallel(true)
	if _trigger_pivot:
		tw.tween_property(_trigger_pivot, "rotation_degrees:x", 22.0, 0.08)
		tw.tween_property(_trigger_pivot, "rotation_degrees:x", 0.0, 0.14).set_delay(0.12)
	if _hammer_pivot:
		tw.tween_property(_hammer_pivot, "rotation_degrees:x", 0.0, 0.06) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func play_live_shot() -> void:
	play_dry_fire()
	if _muzzle_flash_light and _muzzle_flash_root and _muzzle_flash_mat:
		if _flash_tween and _flash_tween.is_valid():
			_flash_tween.kill()
		_muzzle_flash_root.visible = true
		_muzzle_flash_root.rotation.z = randf() * TAU
		_muzzle_flash_root.scale = Vector3.ONE * 0.45
		_muzzle_flash_mat.albedo_color = Color(1.0, 0.88, 0.58, 0.92)
		_muzzle_flash_light.light_energy = 5.5
		_flash_tween = create_tween()
		# Phase 1: fast radial flash pop (0.025s)
		_flash_tween.set_parallel(true)
		_flash_tween.tween_property(_muzzle_flash_root, "scale", Vector3.ONE * 1.15, 0.025) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_flash_tween.tween_property(_muzzle_flash_light, "light_energy", 2.8, 0.025) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		# Phase 2: rapid shrink & soft fadeout
		_flash_tween.chain().set_parallel(true)
		_flash_tween.tween_property(_muzzle_flash_root, "scale", Vector3.ONE * 0.60, 0.055) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_flash_tween.tween_property(_muzzle_flash_mat, "albedo_color:a", 0.0, 0.055) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_flash_tween.tween_property(_muzzle_flash_light, "light_energy", 0.0, 0.065) \
			.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		# Phase 3: hide root
		_flash_tween.chain().tween_callback(func() -> void:
			if _muzzle_flash_root:
				_muzzle_flash_root.visible = false
		)
	if _muzzle_smoke:
		_muzzle_smoke.restart()
		_muzzle_smoke.emitting = true
	if _muzzle_sparks:
		_muzzle_sparks.restart()
		_muzzle_sparks.emitting = true


var _optimistic_spinning: bool = false


func _process(delta: float) -> void:
	if _optimistic_spinning and _cylinder_pivot:
		_cylinder_pivot.rotation.z -= delta * 18.0
	if _heavy_glow_active and _heavy_glow_light and _heavy_glow_mat:
		var pulse: float = 0.85 + 0.35 * sin(Time.get_ticks_msec() * 0.012)
		_heavy_glow_light.light_energy = 1.65 * pulse
		_heavy_glow_mat.emission_energy_multiplier = 3.2 * pulse


func invert_current_chamber() -> bool:
	if loaded_chambers.has(current_chamber):
		loaded_chambers.erase(current_chamber)
	else:
		loaded_chambers.append(current_chamber)
	_refresh_loaded_visuals()
	return loaded_chambers.has(current_chamber)


func consume_current_chamber() -> bool:
	var was_loaded: bool = loaded_chambers.has(current_chamber)
	if was_loaded:
		loaded_chambers.erase(current_chamber)
		_refresh_loaded_visuals()
	return was_loaded


func eject_current_chamber() -> Dictionary:
	var was_loaded: bool = loaded_chambers.has(current_chamber)
	if was_loaded:
		loaded_chambers.erase(current_chamber)
		_refresh_loaded_visuals()
	advance_one_chamber()
	return {
		"was_loaded": was_loaded,
		"remaining_bullets": loaded_chambers.size(),
	}


func begin_optimistic_spin() -> void:
	if is_spinning or _optimistic_spinning:
		return
	if _spin_tween and _spin_tween.is_valid():
		_spin_tween.kill()
	is_spinning = true
	_optimistic_spinning = true
	spin_started.emit()
	if _hammer_pivot:
		var htw := create_tween()
		htw.tween_property(_hammer_pivot, "rotation_degrees:x", -28.0, 0.14) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func cancel_optimistic_spin() -> void:
	if not _optimistic_spinning:
		return
	_optimistic_spinning = false
	is_spinning = false
	if _cylinder_pivot:
		_cylinder_pivot.rotation.z = -float(current_chamber) * CHAMBER_STEP_RAD
	if _hammer_pivot:
		_hammer_pivot.rotation_degrees.x = 0.0


func finish_optimistic_spin(target_chamber: int) -> void:
	var clamped_target: int = posmod(target_chamber, CHAMBER_COUNT)
	if not _optimistic_spinning:
		spin_cylinder(2, clamped_target)
		return
	_optimistic_spinning = false
	if _spin_tween and _spin_tween.is_valid():
		_spin_tween.kill()

	var cur_z: float = fposmod(_cylinder_pivot.rotation.z, TAU)
	_cylinder_pivot.rotation.z = cur_z
	var desired_mod: float = fposmod(-float(clamped_target) * CHAMBER_STEP_RAD, TAU)
	var delta_ccw: float = fposmod(cur_z - desired_mod, TAU)
	if delta_ccw < 0.25:
		delta_ccw += TAU
	var end_z: float = cur_z - (TAU + delta_ccw)

	_spin_tween = create_tween()
	_spin_tween.set_parallel(true)
	_spin_tween.tween_property(_cylinder_pivot, "rotation:z", end_z, 0.58) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_spin_tween.tween_property(_hammer_pivot, "rotation_degrees:x", 0.0, 0.16) \
		.set_delay(0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_spin_tween.chain().tween_callback(func() -> void:
		current_chamber = clamped_target
		_cylinder_pivot.rotation.z = fposmod(_cylinder_pivot.rotation.z, TAU)
		is_spinning = false
		spin_finished.emit(current_chamber, loaded_chambers.has(current_chamber))
	)


func sync_chamber_state(chambers: Array[int], active_chamber: int) -> void:
	loaded_chambers.clear()
	for c in chambers:
		var idx: int = int(c)
		if idx >= 0 and idx < CHAMBER_COUNT and not loaded_chambers.has(idx):
			loaded_chambers.append(idx)
	current_chamber = posmod(active_chamber, CHAMBER_COUNT)
	if _cylinder_pivot and not is_spinning:
		_cylinder_pivot.rotation.z = -float(current_chamber) * CHAMBER_STEP_RAD
	_refresh_loaded_visuals()


func spin_cylinder(extra_full_turns: int = 3, forced_target_chamber: int = -1) -> void:
	if is_spinning:
		if _optimistic_spinning and forced_target_chamber >= 0:
			finish_optimistic_spin(forced_target_chamber)
		return
	is_spinning = true
	spin_started.emit()

	var target_chamber: int = forced_target_chamber if (forced_target_chamber >= 0 and forced_target_chamber < CHAMBER_COUNT) else (randi() % CHAMBER_COUNT)
	var delta_steps: int = (target_chamber - current_chamber + CHAMBER_COUNT) % CHAMBER_COUNT
	if delta_steps == 0:
		delta_steps = CHAMBER_COUNT
	var total_angle: float = float(extra_full_turns) * TAU + float(delta_steps) * CHAMBER_STEP_RAD

	if _spin_tween and _spin_tween.is_valid():
		_spin_tween.kill()

	var start_z: float = _cylinder_pivot.rotation.z
	var end_z: float = start_z - total_angle

	_spin_tween = create_tween()
	_spin_tween.set_parallel(true)

	_spin_tween.tween_property(_cylinder_pivot, "rotation:z", end_z, 1.15) \
		.set_trans(Tween.TRANS_QUART) \
		.set_ease(Tween.EASE_OUT)

	_spin_tween.tween_property(_hammer_pivot, "rotation_degrees:x", -30.0, 0.18) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_spin_tween.tween_property(_hammer_pivot, "rotation_degrees:x", 0.0, 0.16) \
		.set_delay(0.95).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_spin_tween.chain().tween_callback(func() -> void:
		current_chamber = target_chamber
		_cylinder_pivot.rotation.z = fposmod(_cylinder_pivot.rotation.z, TAU)
		is_spinning = false
		spin_finished.emit(current_chamber, loaded_chambers.has(current_chamber))
	)
