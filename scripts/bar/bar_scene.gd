extends Node3D
class_name BarScene

const REVOLVER_SCENE: PackedScene = preload("res://scenes/props/revolver.tscn")
const CHARACTER_SCENE: PackedScene = preload("res://scenes/characters/noir_character.tscn")

const MODEL_BAR_TABLE: PackedScene = preload("res://assets/models/bar_table.glb")
const MODEL_BAR_STOOL: PackedScene = preload("res://assets/models/bar_stool.glb")
const MODEL_BOTTLE_BORDEAUX: PackedScene = preload("res://assets/models/bottle_bordeaux.glb")
const MODEL_BOTTLE_BURGUNDY: PackedScene = preload("res://assets/models/bottle_burgundy.glb")
const MODEL_BOTTLE_ALSACE: PackedScene = preload("res://assets/models/bottle_alsace.glb")
const MODEL_PENDANT_LAMP: PackedScene = preload("res://assets/models/pendant_lamp.glb")
const MODEL_WHISKEY_GLASS: PackedScene = preload("res://assets/models/whiskey_glass.glb")
const MODEL_ASHTRAY_CIGAR: PackedScene = preload("res://assets/models/ashtray_cigar.glb")
const MODEL_VINTAGE_LIGHTER: PackedScene = preload("res://assets/models/vintage_lighter.glb")
const MODEL_CIGARETTE_PACK: PackedScene = preload("res://assets/models/cigarette_pack.glb")

const TEX_BRICK_DIFF: Texture2D = preload("res://assets/textures/bar/brick_wall_diff.jpg")
const TEX_BRICK_NOR: Texture2D = preload("res://assets/textures/bar/brick_wall_nor.jpg")
const TEX_BRICK_ROUGH: Texture2D = preload("res://assets/textures/bar/brick_wall_rough.jpg")
const TEX_PANEL_DIFF: Texture2D = preload("res://assets/textures/bar/wood_panel_diff.jpg")
const TEX_PANEL_NOR: Texture2D = preload("res://assets/textures/bar/wood_panel_nor.jpg")
const TEX_PANEL_ROUGH: Texture2D = preload("res://assets/textures/bar/wood_panel_rough.jpg")
const TEX_PARQUET_DIFF: Texture2D = preload("res://assets/textures/bar/parquet_floor_diff.jpg")
const TEX_PARQUET_NOR: Texture2D = preload("res://assets/textures/bar/parquet_floor_nor.jpg")
const TEX_PARQUET_ROUGH: Texture2D = preload("res://assets/textures/bar/parquet_floor_rough.jpg")
const TEX_WOOD_DIFF: Texture2D = preload("res://assets/textures/bar/dark_wood_diff.jpg")
const TEX_WOOD_NOR: Texture2D = preload("res://assets/textures/bar/dark_wood_nor.jpg")
const TEX_WOOD_ROUGH: Texture2D = preload("res://assets/textures/bar/dark_wood_rough.jpg")
const TEX_LEATHER_DIFF: Texture2D = preload("res://assets/textures/bar/leather_diff.jpg")
const TEX_LEATHER_NOR: Texture2D = preload("res://assets/textures/bar/leather_nor.jpg")
const TEX_LEATHER_ROUGH: Texture2D = preload("res://assets/textures/bar/leather_rough.jpg")
const TEX_FELT_DIFF: Texture2D = preload("res://assets/textures/bar/felt_velvet_diff.jpg")
const TEX_FELT_NOR: Texture2D = preload("res://assets/textures/bar/felt_velvet_nor.jpg")
const TEX_FELT_ROUGH: Texture2D = preload("res://assets/textures/bar/felt_velvet_rough.jpg")

const TABLE_RADIUS: float = 0.88
const TABLE_TOP_Y: float = 0.82
const SEAT_RING_RADIUS: float = 1.22
const SEAT_COUNT: int = 6

var revolver: Revolver3D
var bot_characters: Array[NoirCharacter] = []

var _seat_nodes: Array[Node3D] = []
var _seat_characters: Dictionary = {}
var _is_offline_layout: bool = true
var _preview_char: NoirCharacter
var _preview_key: String = ""

var _table_root: Node3D
var _revolver_socket_tween: Tween
var _lamp_pivot: Node3D
var _spot_light: SpotLight3D
var _world_env: WorldEnvironment
var _neon_light: OmniLight3D
var _neon_label: Label3D
var _table_gun_rest: Node3D
var _player_gun_hold: Node3D
var _player_gun_aim: Node3D
var _player_speech_label: Label3D
var _local_hp_rack_root: Node3D
var _local_hp_chip_mats: Array[StandardMaterial3D] = []
var _tension_light_tween: Tween
var _player_emote_tween: Tween
var _time: float = 0.0

var _mat_dark_wood: StandardMaterial3D
var _mat_wall_wood: StandardMaterial3D
var _mat_brick_wall: StandardMaterial3D
var _mat_floor_wood: StandardMaterial3D
var _mat_felt: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_dark_metal: StandardMaterial3D
var _mat_leather: StandardMaterial3D
var _mat_glass: StandardMaterial3D
var _mat_whiskey: StandardMaterial3D
var _mat_neon_red: StandardMaterial3D
var _mat_shelf_glow: StandardMaterial3D


func _ready() -> void:
	_create_materials()
	_setup_environment()
	_build_room_architecture()
	_build_back_bar_and_shelves()
	_build_neon_sign()
	_build_center_table_and_props()
	_build_six_stools_and_three_bots()
	_build_swaying_ceiling_lamp()
	_build_dust_particles()


func _process(delta: float) -> void:
	_time += delta
	if _lamp_pivot:
		_lamp_pivot.rotation.z = deg_to_rad(sin(_time * 0.95) * 2.0)
		_lamp_pivot.rotation.x = deg_to_rad(cos(_time * 0.72) * 1.0)

	if _neon_light:
		var flicker: float = 1.0
		var wave: float = sin(_time * 19.0) * sin(_time * 7.3)
		if wave > 0.88:
			flicker = 0.78
		_neon_light.light_energy = 1.45 * flicker
		if _neon_label:
			_neon_label.modulate = Color(1.0, 0.34, 0.22, 1.0) * (0.88 + 0.12 * flicker)


func _make_wood_tex(base_a: Color, base_b: Color, freq: float) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.frequency = freq
	noise.fractal_octaves = 3
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([base_a, base_b, base_a.darkened(0.15)])
	var tex := NoiseTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.seamless = true
	tex.noise = noise
	tex.color_ramp = grad
	return tex


func _make_pbr_mat(diff: Texture2D, nor: Texture2D, rough: Texture2D, tint: Color, uv_scale: Vector3, rough_val: float, normal_scale: float, metallic_val: float = 0.02) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = diff
	mat.roughness = rough_val
	mat.roughness_texture = rough
	mat.metallic = metallic_val
	mat.normal_enabled = true
	mat.normal_texture = nor
	mat.normal_scale = normal_scale
	mat.uv1_scale = uv_scale
	return mat


func _set_branch_shadow_casting(node: Node, cast_shadow: bool) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_set_branch_shadow_casting(child, cast_shadow)


func _compute_branch_aabb_rec(node: Node, acc_xf: Transform3D, result: Dictionary) -> void:
	var cur_xf: Transform3D = acc_xf
	if node is Node3D:
		cur_xf = acc_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var local_box: AABB = mi.get_aabb()
			for ix in range(2):
				for iy in range(2):
					for iz in range(2):
						var corner := local_box.position + Vector3(local_box.size.x * ix, local_box.size.y * iy, local_box.size.z * iz)
						var p: Vector3 = cur_xf * corner
						if not result["has_any"]:
							result["box"] = AABB(p, Vector3.ZERO)
							result["has_any"] = true
						else:
							result["box"] = (result["box"] as AABB).expand(p)
	for child in node.get_children():
		_compute_branch_aabb_rec(child, cur_xf, result)


func _compute_branch_aabb(node: Node3D) -> AABB:
	var result: Dictionary = {"has_any": false, "box": AABB()}
	_compute_branch_aabb_rec(node, Transform3D.IDENTITY, result)
	return result["box"] as AABB


func _create_materials() -> void:
	_mat_dark_wood = _make_pbr_mat(TEX_WOOD_DIFF, TEX_WOOD_NOR, TEX_WOOD_ROUGH, Color(0.64, 0.50, 0.40), Vector3(2.0, 2.0, 1.0), 0.46, 0.45, 0.04)
	_mat_wall_wood = _make_pbr_mat(TEX_PANEL_DIFF, TEX_PANEL_NOR, TEX_PANEL_ROUGH, Color(0.76, 0.62, 0.50), Vector3(4.2, 1.4, 1.0), 0.72, 0.65, 0.02)
	_mat_brick_wall = _make_pbr_mat(TEX_BRICK_DIFF, TEX_BRICK_NOR, TEX_BRICK_ROUGH, Color(0.84, 0.74, 0.66), Vector3(3.4, 1.5, 1.0), 0.88, 0.85, 0.0)
	_mat_floor_wood = _make_pbr_mat(TEX_PARQUET_DIFF, TEX_PARQUET_NOR, TEX_PARQUET_ROUGH, Color(0.56, 0.42, 0.30), Vector3(4.5, 4.5, 1.0), 0.48, 0.55, 0.03)

	_mat_felt = _make_pbr_mat(TEX_FELT_DIFF, TEX_FELT_NOR, TEX_FELT_ROUGH, Color(0.48, 0.12, 0.12), Vector3(3.0, 3.0, 1.0), 0.88, 0.50, 0.0)

	_mat_brass = StandardMaterial3D.new()
	_mat_brass.albedo_color = Color(0.78, 0.60, 0.28)
	_mat_brass.metallic = 0.88
	_mat_brass.roughness = 0.28

	_mat_dark_metal = StandardMaterial3D.new()
	_mat_dark_metal.albedo_color = Color(0.12, 0.12, 0.14)
	_mat_dark_metal.metallic = 0.82
	_mat_dark_metal.roughness = 0.36

	_mat_leather = _make_pbr_mat(TEX_LEATHER_DIFF, TEX_LEATHER_NOR, TEX_LEATHER_ROUGH, Color(0.58, 0.38, 0.30), Vector3(1.5, 1.5, 1.0), 0.52, 0.55, 0.05)

	# Crystal-clear low-opacity whiskey glass (no milky white glow!)
	_mat_glass = StandardMaterial3D.new()
	_mat_glass.albedo_color = Color(0.50, 0.58, 0.64, 0.14)
	_mat_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_glass.roughness = 0.04
	_mat_glass.metallic = 0.06
	_mat_glass.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX

	# Rich amber bourbon liquid
	_mat_whiskey = StandardMaterial3D.new()
	_mat_whiskey.albedo_color = Color(0.62, 0.24, 0.03, 0.86)
	_mat_whiskey.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_whiskey.roughness = 0.10
	_mat_whiskey.metallic = 0.04

	_mat_neon_red = StandardMaterial3D.new()
	_mat_neon_red.albedo_color = Color(1.0, 0.28, 0.16)
	_mat_neon_red.emission_enabled = true
	_mat_neon_red.emission = Color(1.0, 0.25, 0.12)
	_mat_neon_red.emission_energy_multiplier = 3.0
	_mat_neon_red.roughness = 0.2

	_mat_shelf_glow = StandardMaterial3D.new()
	_mat_shelf_glow.albedo_color = Color(1.0, 0.78, 0.44)
	_mat_shelf_glow.emission_enabled = true
	_mat_shelf_glow.emission = Color(1.0, 0.72, 0.34)
	_mat_shelf_glow.emission_energy_multiplier = 2.1
	_mat_shelf_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _setup_environment() -> void:
	# Subtle warm dark sky for metallic PBR reflections on gunmetal & brass (still dark bar interior)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.18, 0.13, 0.10)
	sky_mat.sky_horizon_color = Color(0.32, 0.22, 0.15)
	sky_mat.ground_bottom_color = Color(0.05, 0.04, 0.035)
	sky_mat.ground_horizon_color = Color(0.18, 0.13, 0.09)
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.016, 0.014)
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.18, 0.15)
	env.ambient_light_energy = 0.44
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08

	env.glow_enabled = true
	env.glow_intensity = 0.38
	env.glow_strength = 0.78
	env.glow_bloom = 0.12
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# VolumetricFog explicitly disabled for locked 60 FPS on Mobile Vulkan
	env.volumetric_fog_enabled = false
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.048, 0.036, 0.028)
	env.fog_density = 0.032
	env.fog_depth_begin = 3.2
	env.fog_depth_end = 11.8

	_world_env = WorldEnvironment.new()
	_world_env.name = "WorldEnvironment"
	_world_env.environment = env
	add_child(_world_env)


func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, rot_deg: Vector3, mat: Material, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, node_name: String, top_r: float, bottom_r: float, height: float, segs: int, pos: Vector3, rot_deg: Vector3, mat: Material, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bottom_r
	mesh.height = height
	mesh.radial_segments = segs
	mesh.rings = 1
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_room_architecture() -> void:
	var room := Node3D.new()
	room.name = "BarRoom"
	add_child(room)

	_add_box(room, "Floor", Vector3(9.2, 0.12, 9.2), Vector3(0.0, -0.06, 0.0), Vector3.ZERO, _mat_floor_wood, false)
	_add_box(room, "Ceiling", Vector3(9.2, 0.14, 9.2), Vector3(0.0, 3.42, 0.0), Vector3.ZERO, _mat_wall_wood, false)

	for i in range(-2, 3):
		_add_box(room, "CeilingBeam_%d" % (i + 2), Vector3(9.0, 0.16, 0.18), Vector3(0.0, 3.30, float(i) * 1.8), Vector3.ZERO, _mat_dark_wood, false)

	# Upper walls use textured dark noir brick PBR maps
	_add_box(room, "WallBack", Vector3(9.2, 3.5, 0.18), Vector3(0.0, 1.72, -4.5), Vector3.ZERO, _mat_brick_wall, false)
	_add_box(room, "WallFront", Vector3(9.2, 3.5, 0.18), Vector3(0.0, 1.72, 4.5), Vector3.ZERO, _mat_brick_wall, false)
	_add_box(room, "WallLeft", Vector3(0.18, 3.5, 9.2), Vector3(-4.5, 1.72, 0.0), Vector3.ZERO, _mat_brick_wall, false)
	_add_box(room, "WallRight", Vector3(0.18, 3.5, 9.2), Vector3(4.5, 1.72, 0.0), Vector3.ZERO, _mat_brick_wall, false)

	# Dark vertical mahogany wood wainscot paneling + dado rail + baseboard on all 4 walls
	_add_box(room, "WainscotBack", Vector3(8.9, 1.12, 0.02), Vector3(0.0, 0.56, -4.395), Vector3.ZERO, _mat_wall_wood, false)
	_add_box(room, "WainscotFront", Vector3(8.9, 1.12, 0.02), Vector3(0.0, 0.56, 4.395), Vector3.ZERO, _mat_wall_wood, false)
	_add_box(room, "WainscotLeft", Vector3(0.02, 1.12, 8.9), Vector3(-4.395, 0.56, 0.0), Vector3.ZERO, _mat_wall_wood, false)
	_add_box(room, "WainscotRight", Vector3(0.02, 1.12, 8.9), Vector3(4.395, 0.56, 0.0), Vector3.ZERO, _mat_wall_wood, false)

	_add_box(room, "DadoRailBack", Vector3(8.9, 0.08, 0.05), Vector3(0.0, 1.15, -4.38), Vector3.ZERO, _mat_dark_wood, false)
	_add_box(room, "DadoRailFront", Vector3(8.9, 0.08, 0.05), Vector3(0.0, 1.15, 4.38), Vector3.ZERO, _mat_dark_wood, false)
	_add_box(room, "BaseboardBack", Vector3(8.9, 0.12, 0.05), Vector3(0.0, 0.06, -4.38), Vector3.ZERO, _mat_dark_wood, false)
	_add_box(room, "BaseboardFront", Vector3(8.9, 0.12, 0.05), Vector3(0.0, 0.06, 4.38), Vector3.ZERO, _mat_dark_wood, false)

	for side in [-1.0, 1.0]:
		var x_pos: float = side * 4.375
		_add_box(room, "DadoRail_%s" % ("R" if side > 0.0 else "L"), Vector3(0.06, 0.09, 8.8), Vector3(x_pos, 1.15, 0.0), Vector3.ZERO, _mat_dark_wood, false)
		_add_box(room, "Baseboard_%s" % ("R" if side > 0.0 else "L"), Vector3(0.06, 0.12, 8.8), Vector3(x_pos, 0.06, 0.0), Vector3.ZERO, _mat_dark_wood, false)
		for p in range(-3, 4):
			_add_box(room, "WallPilaster_%s_%d" % [("R" if side > 0.0 else "L"), p + 3], Vector3(0.08, 3.4, 0.16), Vector3(x_pos, 1.70, float(p) * 1.3), Vector3.ZERO, _mat_dark_wood, false)


func _build_back_bar_and_shelves() -> void:
	var bar_root := Node3D.new()
	bar_root.name = "BackBar"
	add_child(bar_root)

	_add_box(bar_root, "CounterBody", Vector3(5.6, 1.06, 0.72), Vector3(0.0, 0.53, -3.25), Vector3.ZERO, _mat_dark_wood, false)
	_add_box(bar_root, "CounterTop", Vector3(5.85, 0.07, 0.86), Vector3(0.0, 1.09, -3.25), Vector3.ZERO, _mat_dark_wood, false)
	_add_box(bar_root, "CounterLeatherRail", Vector3(5.85, 0.042, 0.10), Vector3(0.0, 1.125, -2.83), Vector3.ZERO, _mat_leather, false)
	_add_cyl(bar_root, "BrassFootRail", 0.022, 0.022, 5.5, 10, Vector3(0.0, 0.18, -2.80), Vector3(0.0, 0.0, 90.0), _mat_brass, false)

	for i in range(-2, 3):
		_add_box(bar_root, "CounterPanel_%d" % (i + 2), Vector3(0.92, 0.74, 0.04), Vector3(float(i) * 1.08, 0.54, -2.88), Vector3.ZERO, _mat_wall_wood, false)

	# Recessed wood-paneled back-bar shelving unit behind neon sign & bottles
	_add_box(bar_root, "BackShelfPanel", Vector3(4.96, 1.56, 0.02), Vector3(0.0, 1.84, -4.395), Vector3.ZERO, _mat_wall_wood, false)
	_add_box(bar_root, "BackShelfCrown", Vector3(5.12, 0.10, 0.42), Vector3(0.0, 2.66, -4.22), Vector3.ZERO, _mat_dark_wood, false)
	for dx in [-2.42, -0.86, 0.86, 2.42]:
		_add_box(bar_root, "ShelfDivider_%d" % int(round(dx * 10.0)), Vector3(0.09, 1.54, 0.36), Vector3(dx, 1.86, -4.22), Vector3.ZERO, _mat_dark_wood, false)

	# Soft non-shadow warm accent lights to catch glossy bottle glass & brick wall relief
	var shelf_glow := OmniLight3D.new()
	shelf_glow.name = "BackBarShelfGlow"
	shelf_glow.light_color = Color(1.0, 0.76, 0.42)
	shelf_glow.light_energy = 1.25
	shelf_glow.omni_range = 5.4
	shelf_glow.omni_attenuation = 1.25
	shelf_glow.shadow_enabled = false
	shelf_glow.position = Vector3(0.0, 1.72, -3.72)
	bar_root.add_child(shelf_glow)

	for side_cfg in [["L", -2.05], ["R", 2.05]]:
		var accent := OmniLight3D.new()
		accent.name = "BackBarAccent%s" % String(side_cfg[0])
		accent.light_color = Color(1.0, 0.72, 0.36)
		accent.light_energy = 1.15
		accent.omni_range = 5.5
		accent.omni_attenuation = 1.35
		accent.shadow_enabled = false
		accent.position = Vector3(float(side_cfg[1]), 2.05, -3.55)
		bar_root.add_child(accent)

	var shelf_heights: Array[float] = [1.32, 1.78, 2.22]
	var bottle_scenes: Array[PackedScene] = [
		MODEL_BOTTLE_BORDEAUX,
		MODEL_BOTTLE_BURGUNDY,
		MODEL_BOTTLE_ALSACE,
	]

	for s_idx in range(shelf_heights.size()):
		var sy: float = shelf_heights[s_idx]
		_add_box(bar_root, "BottleShelf_%d" % s_idx, Vector3(4.92, 0.05, 0.36), Vector3(0.0, sy, -4.22), Vector3.ZERO, _mat_dark_wood, false)
		_add_box(bar_root, "ShelfLightStrip_%d" % s_idx, Vector3(4.60, 0.012, 0.018), Vector3(0.0, sy - 0.032, -4.32), Vector3.ZERO, _mat_shelf_glow, false)
		for b in range(-7, 8):
			if s_idx == 2 and abs(b) <= 3:
				continue
			if (b + s_idx * 3) % 4 == 0:
				continue
			# Keep clear of vertical dividers at x = ±0.86, ±2.42
			var bx: float = float(b) * 0.29 + sin(float(b * 7 + s_idx)) * 0.02
			if absf(absf(bx) - 0.86) < 0.095 or absf(absf(bx) - 2.42) < 0.095:
				continue
			var b_scene: PackedScene = bottle_scenes[(abs(b) + s_idx) % bottle_scenes.size()]
			var bottle := b_scene.instantiate() as Node3D
			bottle.name = "Bottle_%d_%d" % [s_idx, b + 7]
			var s_factor: float = 0.94 + float((abs(b) + s_idx) % 3) * 0.05
			bottle.scale = Vector3.ONE * s_factor
			bottle.position = Vector3(bx, sy + 0.025, -4.18 + cos(float(b * 3 + s_idx)) * 0.025)
			bottle.rotation_degrees = Vector3(0.0, float((b * 47 + s_idx * 23) % 90) - 45.0, 0.0)
			_set_branch_shadow_casting(bottle, false)
			bar_root.add_child(bottle)

	# Vintage cigarette pack resting on the back bar counter
	var cig_pack := MODEL_CIGARETTE_PACK.instantiate() as Node3D
	cig_pack.name = "CounterCigarettePack"
	cig_pack.position = Vector3(1.45, 1.125, -3.10)
	cig_pack.rotation_degrees = Vector3(0.0, -28.0, 0.0)
	_set_branch_shadow_casting(cig_pack, false)
	bar_root.add_child(cig_pack)


func _build_neon_sign() -> void:
	var neon_root := Node3D.new()
	neon_root.name = "NeonSign"
	neon_root.position = Vector3(0.0, 2.52, -4.34)
	add_child(neon_root)

	_add_box(neon_root, "SignPlaque", Vector3(2.35, 0.62, 0.04), Vector3(0.0, 0.0, -0.02), Vector3.ZERO, _mat_dark_metal, false)
	_add_box(neon_root, "NeonTopBar", Vector3(2.22, 0.022, 0.022), Vector3(0.0, 0.26, 0.01), Vector3.ZERO, _mat_neon_red, false)
	_add_box(neon_root, "NeonBottomBar", Vector3(2.22, 0.022, 0.022), Vector3(0.0, -0.26, 0.01), Vector3.ZERO, _mat_neon_red, false)

	_neon_label = Label3D.new()
	_neon_label.name = "NeonText"
	_neon_label.text = "LAST SHOT BAR"
	_neon_label.font_size = 76
	_neon_label.pixel_size = 0.0042
	_neon_label.modulate = Color(1.0, 0.34, 0.22, 1.0)
	_neon_label.outline_modulate = Color(0.55, 0.06, 0.02, 1.0)
	_neon_label.outline_size = 10
	_neon_label.shaded = false
	_neon_label.position = Vector3(0.0, 0.0, 0.025)
	neon_root.add_child(_neon_label)

	_neon_light = OmniLight3D.new()
	_neon_light.name = "NeonGlowLight"
	_neon_light.light_color = Color(1.0, 0.28, 0.16)
	_neon_light.light_energy = 1.45
	_neon_light.omni_range = 5.6
	_neon_light.omni_attenuation = 1.45
	_neon_light.shadow_enabled = false
	_neon_light.position = Vector3(0.0, -0.15, 0.55)
	neon_root.add_child(_neon_light)


func _polish_table_wood(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var sc: int = mi.mesh.get_surface_count()
			for s in range(sc):
				var base_mat: Material = mi.get_active_material(s)
				if base_mat is StandardMaterial3D:
					var mat := (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					mat.roughness = minf(mat.roughness, 0.38)
					mat.clearcoat_enabled = true
					mat.clearcoat = 0.38
					mat.clearcoat_roughness = 0.26
					mi.set_surface_override_material(s, mat)
	for child in node.get_children():
		_polish_table_wood(child)


func _build_center_table_and_props() -> void:
	var table_root := Node3D.new()
	table_root.name = "RoundGameTable"
	add_child(table_root)
	_table_root = table_root

	# Verified CC0 round mahogany pub table fitted precisely to TABLE_RADIUS=0.88 & TABLE_TOP_Y=0.82
	var table_model := MODEL_BAR_TABLE.instantiate() as Node3D
	table_model.name = "BarTableGLB"
	var tb_box: AABB = _compute_branch_aabb(table_model)
	if tb_box.size.x > 0.01 and tb_box.size.y > 0.01 and tb_box.size.z > 0.01:
		var sx: float = (TABLE_RADIUS * 2.0) / tb_box.size.x
		var sy: float = TABLE_TOP_Y / tb_box.size.y
		var sz: float = (TABLE_RADIUS * 2.0) / tb_box.size.z
		table_model.scale = Vector3(sx, sy, sz)
		var center: Vector3 = tb_box.position + tb_box.size * 0.5
		table_model.position = Vector3(-center.x * sx, -tb_box.position.y * sy, -center.z * sz)
	_polish_table_wood(table_model)
	_set_branch_shadow_casting(table_model, true)
	table_root.add_child(table_model)

	# Compact velvet felt centerpiece & brass inlay exposing a wide polished mahogany rim (~43 cm)
	_add_cyl(table_root, "BrassInlayRing", 0.448, 0.448, 0.003, 40, Vector3(0.0, TABLE_TOP_Y + 0.0015, 0.0), Vector3.ZERO, _mat_brass, false)
	_add_cyl(table_root, "CenterFeltMat", 0.430, 0.430, 0.005, 40, Vector3(0.0, TABLE_TOP_Y + 0.0025, 0.0), Vector3.ZERO, _mat_felt, false)

	var leather_border := MeshInstance3D.new()
	leather_border.name = "StitchedLeatherBorder"
	var border_torus := TorusMesh.new()
	border_torus.inner_radius = 0.410
	border_torus.outer_radius = 0.422
	border_torus.rings = 40
	border_torus.ring_segments = 8
	leather_border.mesh = border_torus
	leather_border.material_override = _mat_leather
	leather_border.position = Vector3(0.0, TABLE_TOP_Y + 0.0052, 0.0)
	leather_border.scale = Vector3(1.0, 0.28, 1.0)
	leather_border.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	table_root.add_child(leather_border)

	# Flat PBR leather & brass center mat (zero clipping with the revolver!)
	_add_cyl(table_root, "RevolverCenterMat", 0.21, 0.22, 0.004, 28, Vector3(0.0, TABLE_TOP_Y + 0.0065, 0.0), Vector3.ZERO, _mat_leather, false)
	_add_cyl(table_root, "RevolverCenterRim", 0.224, 0.224, 0.0025, 28, Vector3(0.0, TABLE_TOP_Y + 0.0055, 0.0), Vector3.ZERO, _mat_brass, false)

	# Anchor: Revolver resting cleanly on its side on the center felt mat (ZERO clipping)
	_table_gun_rest = Node3D.new()
	_table_gun_rest.name = "TableGunRestAnchor"
	_table_gun_rest.position = Vector3(0.0, TABLE_TOP_Y + 0.048, 0.0)
	_table_gun_rest.rotation_degrees = Vector3(0.0, -32.0, 86.0)
	table_root.add_child(_table_gun_rest)

	# Anchor: Player 1st-person holding revolver + gloved right hand cleanly in lower-right foreground
	_player_gun_hold = Node3D.new()
	_player_gun_hold.name = "PlayerGunHoldAnchor"
	_player_gun_hold.position = Vector3(0.20, 1.19, 0.72)
	_player_gun_hold.rotation_degrees = Vector3(10.0, 20.0, -4.0)
	table_root.add_child(_player_gun_hold)

	# Anchor: Player aiming gracefully from lower-right edge toward temple (never blocks center view!)
	_player_gun_aim = Node3D.new()
	_player_gun_aim.name = "PlayerGunAimAnchor"
	_player_gun_aim.position = Vector3(0.29, 1.25, 0.82)
	_player_gun_aim.rotation_degrees = Vector3(16.0, 48.0, -14.0)
	table_root.add_child(_player_gun_aim)

	# Local player's 3D HP LED Chip Rack resting on near mahogany rim in front of Seat 0
	_local_hp_rack_root = Node3D.new()
	_local_hp_rack_root.name = "LocalPlayerHpChipRack"
	_local_hp_rack_root.position = Vector3(0.0, TABLE_TOP_Y + 0.012, 0.62)
	table_root.add_child(_local_hp_rack_root)

	var l_rack_mat := StandardMaterial3D.new()
	l_rack_mat.albedo_color = Color(0.08, 0.07, 0.065)
	l_rack_mat.roughness = 0.55
	l_rack_mat.metallic = 0.35
	_add_box(_local_hp_rack_root, "LocalHpRackBase", Vector3(0.165, 0.014, 0.044), Vector3.ZERO, Vector3.ZERO, l_rack_mat, false)

	_local_hp_chip_mats.clear()
	for ci in range(3):
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.18, 0.96, 0.42)
		cmat.emission_enabled = true
		cmat.emission = Color(0.14, 0.92, 0.36)
		cmat.emission_energy_multiplier = 2.4
		cmat.roughness = 0.25
		var cx: float = float(ci - 1) * 0.046
		var cmi := _add_cyl(_local_hp_rack_root, "LocalHpChip_%d" % ci, 0.016, 0.017, 0.012, 16, Vector3(cx, 0.012, 0.0), Vector3.ZERO, cmat, false)
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_local_hp_chip_mats.append(cmat)

	# Star of the game: 3D 6-chamber Revolver
	revolver = REVOLVER_SCENE.instantiate() as Revolver3D
	revolver.name = "CenterRevolver"
	table_root.add_child(revolver)
	revolver.global_transform = _table_gun_rest.global_transform

	# Warm rim-glint light over center table to highlight blued gunmetal & brass
	var rev_glint := OmniLight3D.new()
	rev_glint.name = "RevolverGlintLight"
	rev_glint.light_color = Color(1.0, 0.84, 0.62)
	rev_glint.light_energy = 0.68
	rev_glint.omni_range = 1.6
	rev_glint.shadow_enabled = false
	rev_glint.position = Vector3(0.16, TABLE_TOP_Y + 0.44, 0.42)
	table_root.add_child(rev_glint)

	# Soft non-shadow player fill light
	var player_gun_fill := OmniLight3D.new()
	player_gun_fill.name = "PlayerGunFillLight"
	player_gun_fill.light_color = Color(1.0, 0.84, 0.66)
	player_gun_fill.light_energy = 0.46
	player_gun_fill.omni_range = 1.6
	player_gun_fill.shadow_enabled = false
	player_gun_fill.position = Vector3(-0.22, 1.48, 1.24)
	table_root.add_child(player_gun_fill)

	# Soft warm bounce fill beneath table to reveal herringbone parquet floor & bar stools
	var floor_bounce := OmniLight3D.new()
	floor_bounce.name = "FloorBounceFill"
	floor_bounce.light_color = Color(1.0, 0.76, 0.46)
	floor_bounce.light_energy = 0.42
	floor_bounce.omni_range = 4.8
	floor_bounce.omni_attenuation = 1.3
	floor_bounce.shadow_enabled = false
	floor_bounce.position = Vector3(0.0, 0.68, 0.25)
	table_root.add_child(floor_bounce)

	# Table Props (3D GLB) seated cleanly on exposed polished mahogany rim between seats
	_build_ashtray(table_root, Vector3(-0.30, TABLE_TOP_Y + 0.001, 0.51))
	_build_whiskey_glass(table_root, "WhiskeyGlass_1", Vector3(0.58, TABLE_TOP_Y + 0.001, 0.0))
	_build_whiskey_glass(table_root, "WhiskeyGlass_2", Vector3(-0.29, TABLE_TOP_Y + 0.001, -0.50))

	# Vintage brass flip lighter resting flat beside the ashtray on the mahogany rim
	var lighter := MODEL_VINTAGE_LIGHTER.instantiate() as Node3D
	lighter.name = "VintageLighter"
	lighter.position = Vector3(-0.18, TABLE_TOP_Y + 0.008, 0.54)
	lighter.rotation_degrees = Vector3(-90.0, 28.0, 0.0)
	_set_branch_shadow_casting(lighter, false)
	table_root.add_child(lighter)


func _build_ashtray(parent: Node3D, pos: Vector3) -> void:
	var ash_root := Node3D.new()
	ash_root.name = "Ashtray"
	ash_root.position = pos
	parent.add_child(ash_root)

	var ash_model := MODEL_ASHTRAY_CIGAR.instantiate() as Node3D
	ash_model.name = "AshtrayCigarGLB"
	_set_branch_shadow_casting(ash_model, false)
	ash_root.add_child(ash_model)

	# Subtle rising cigar smoke anchored directly at the glowing Havana cigar ember tip
	var smoke := GPUParticles3D.new()
	smoke.name = "AshtraySmoke"
	smoke.position = Vector3(-0.0019, 0.025, -0.0503)
	smoke.amount = 16
	smoke.lifetime = 3.2
	smoke.preprocess = 1.6
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var proc := ParticleProcessMaterial.new()
	proc.direction = Vector3(0.08, 1.0, -0.04)
	proc.spread = 16.0
	proc.gravity = Vector3(0.015, 0.085, -0.008)
	proc.initial_velocity_min = 0.045
	proc.initial_velocity_max = 0.085
	proc.damping_min = 0.08
	proc.damping_max = 0.16
	proc.scale_min = 0.55
	proc.scale_max = 1.85
	proc.color = Color(0.76, 0.74, 0.70, 0.30)
	smoke.process_material = proc

	var grad_tex := GradientTexture2D.new()
	grad_tex.width = 32
	grad_tex.height = 32
	grad_tex.fill = GradientTexture2D.FILL_RADIAL
	grad_tex.fill_from = Vector2(0.5, 0.5)
	grad_tex.fill_to = Vector2(0.5, 0.0)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([
		Color(0.84, 0.82, 0.78, 0.58),
		Color(0.70, 0.68, 0.66, 0.24),
		Color(0.58, 0.56, 0.54, 0.0),
	])
	grad_tex.gradient = grad

	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.albedo_texture = grad_tex
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smoke_mat.vertex_color_use_as_albedo = true

	var quad := QuadMesh.new()
	quad.size = Vector2(0.048, 0.048)
	quad.material = smoke_mat
	smoke.draw_pass_1 = quad
	ash_root.add_child(smoke)


func _build_whiskey_glass(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var glass_root := Node3D.new()
	glass_root.name = node_name
	glass_root.position = pos
	parent.add_child(glass_root)

	var glass_model := MODEL_WHISKEY_GLASS.instantiate() as Node3D
	glass_model.name = "WhiskeyGlassGLB"
	_set_branch_shadow_casting(glass_model, false)
	glass_root.add_child(glass_model)


func _get_offline_bot_configs() -> Dictionary:
	return {
		2: {
			"name": "Vito",
			"style": NoirCharacter.Style.FEDORA_DETECTIVE,
			"glasses": false,
			"coat": Color(0.26, 0.16, 0.11),
			"accent": Color(0.68, 0.14, 0.14),
			"phase": 0.4,
		},
		3: {
			"name": "Elena",
			"style": NoirCharacter.Style.MASQUERADE_MASK,
			"glasses": false,
			"coat": Color(0.30, 0.10, 0.14),
			"accent": Color(0.82, 0.62, 0.22),
			"phase": 2.0,
		},
		4: {
			"name": "Marcus",
			"style": NoirCharacter.Style.FLATCAP_GLASSES,
			"glasses": true,
			"coat": Color(0.16, 0.21, 0.28),
			"accent": Color(0.74, 0.38, 0.12),
			"phase": 3.7,
		},
	}


func _build_six_stools_and_three_bots() -> void:
	var seating_root := Node3D.new()
	seating_root.name = "TableSeating"
	add_child(seating_root)
	bot_characters.clear()
	_seat_nodes.clear()
	_seat_characters.clear()

	# Seat 0 = Local Player (+Z).
	# Seats 2 (right-across), 3 (center-across), 4 (left-across) = 3 named Noir Bots in full view!
	# Seats 1 & 5 = Empty wooden stools (ready for 5-6 players online).
	var bot_configs: Dictionary = _get_offline_bot_configs()

	for i in range(SEAT_COUNT):
		var angle: float = float(i) * (TAU / float(SEAT_COUNT))
		var seat_pos := Vector3(sin(angle) * SEAT_RING_RADIUS, 0.0, cos(angle) * SEAT_RING_RADIUS)

		var seat_node := Node3D.new()
		seat_node.name = "Seat_%d" % i
		seat_node.position = seat_pos
		seat_node.rotation.y = angle
		seating_root.add_child(seat_node)
		_seat_nodes.append(seat_node)

		_build_wooden_stool(seat_node)

		if bot_configs.has(i):
			var cfg: Dictionary = bot_configs[i]
			var char_inst := CHARACTER_SCENE.instantiate() as NoirCharacter
			char_inst.name = "Bot_%s" % cfg["name"]
			char_inst.character_name = cfg["name"]
			char_inst.style = cfg["style"]
			char_inst.glasses_enabled = bool(cfg.get("glasses", false))
			char_inst.coat_color = cfg["coat"]
			char_inst.accent_color = cfg["accent"]
			char_inst.phase_offset = cfg["phase"]
			char_inst.show_name_tag = false
			seat_node.add_child(char_inst)
			bot_characters.append(char_inst)
			_seat_characters[i] = {
				"player_id": "offline_%d" % i,
				"appearance_key": "offline_%d" % i,
				"node": char_inst,
			}

	_is_offline_layout = true

	# Balanced warm rim/fill lights around the seating ring so Vito, Elena, AND Marcus (left) read crisply
	var rim_positions: Array[Vector3] = [
		Vector3(0.0, 1.95, -2.15),
		Vector3(-2.15, 1.85, -0.95),
		Vector3(2.15, 1.85, -0.95),
	]
	for idx in range(rim_positions.size()):
		var rim_fill := OmniLight3D.new()
		rim_fill.name = "CharacterRimFillLight_%d" % idx
		rim_fill.light_color = Color(0.96, 0.72, 0.50)
		rim_fill.light_energy = 0.78 if idx == 0 else 0.92
		rim_fill.omni_range = 4.4
		rim_fill.omni_attenuation = 1.35
		rim_fill.shadow_enabled = false
		rim_fill.position = rim_positions[idx]
		seating_root.add_child(rim_fill)

func show_character_preview(hat_style: int, glasses_on: bool, coat_tone: int, disp_name: String = "") -> void:
	if _seat_nodes.size() <= 1:
		return
	var h: int = clampi(hat_style, 0, 3)
	var c: int = clampi(coat_tone, 0, NoirCharacter.COAT_TONES.size() - 1)
	var key: String = "%d_%d_%d" % [h, int(glasses_on), c]
	if revolver:
		revolver.visible = true

	if _preview_char != null and is_instance_valid(_preview_char) and _preview_key == key:
		if not disp_name.is_empty():
			_preview_char.set_display_name(disp_name, true)
		return

	if _preview_char != null and is_instance_valid(_preview_char):
		if revolver != null and is_instance_valid(revolver) and _preview_char.is_ancestor_of(revolver):
			detach_revolver_to_table_parent()
		_preview_char.queue_free()
		_preview_char = null

	var palette: Dictionary = NoirCharacter.COAT_TONES[c]
	var inst := CHARACTER_SCENE.instantiate() as NoirCharacter
	inst.name = "LivePreviewCharacter"
	inst.character_name = disp_name if not disp_name.is_empty() else "Sen"
	inst.style = h as NoirCharacter.Style
	inst.glasses_enabled = glasses_on
	inst.coat_color = palette["coat"] as Color
	inst.accent_color = palette["accent"] as Color
	inst.show_name_tag = not disp_name.is_empty()
	# Seated properly on the right-side empty wooden stool (Seat_1), hands resting cleanly on table edge
	inst.scale = Vector3.ONE
	inst.position = Vector3.ZERO
	inst.rotation = Vector3.ZERO
	_seat_nodes[1].add_child(inst)
	inst.set_arm_pose(NoirCharacter.ArmPose.REST, 0.0)
	_preview_char = inst
	_preview_key = key


func hide_character_preview() -> void:
	if _preview_char != null and is_instance_valid(_preview_char):
		if revolver != null and is_instance_valid(revolver) and _preview_char.is_ancestor_of(revolver):
			detach_revolver_to_table_parent()
		_preview_char.queue_free()
		_preview_char = null
	_preview_key = ""
	if revolver:
		revolver.visible = true


static func get_visual_seats_for_count(total_count: int) -> Array[int]:
	match clampi(total_count, 1, 6):
		1:
			return [0]
		2:
			return [0, 3]
		3:
			return [0, 2, 4]
		4:
			return [0, 2, 3, 4]
		5:
			return [0, 1, 2, 3, 4]
		_:
			return [0, 1, 2, 3, 4, 5]


func clear_all_characters() -> void:
	for seat_key in _seat_characters.keys():
		var entry: Dictionary = _seat_characters[seat_key]
		var ch: Variant = entry.get("node", null)
		if ch != null and is_instance_valid(ch):
			if revolver != null and is_instance_valid(revolver) and (ch as Node).is_ancestor_of(revolver):
				detach_revolver_to_table_parent()
			(ch as Node).queue_free()
	_seat_characters.clear()
	bot_characters.clear()


func setup_offline_bots() -> void:
	if _is_offline_layout and bot_characters.size() == 3:
		return
	clear_all_characters()
	var bot_configs: Dictionary = _get_offline_bot_configs()
	for seat_idx in [2, 3, 4]:
		if seat_idx < 0 or seat_idx >= _seat_nodes.size():
			continue
		var cfg: Dictionary = bot_configs[seat_idx]
		var char_inst := CHARACTER_SCENE.instantiate() as NoirCharacter
		char_inst.name = "Bot_%s" % cfg["name"]
		char_inst.character_name = cfg["name"]
		char_inst.style = cfg["style"]
		char_inst.glasses_enabled = bool(cfg.get("glasses", false))
		char_inst.coat_color = cfg["coat"]
		char_inst.accent_color = cfg["accent"]
		char_inst.phase_offset = cfg["phase"]
		char_inst.show_name_tag = false
		_seat_nodes[seat_idx].add_child(char_inst)
		bot_characters.append(char_inst)
		_seat_characters[seat_idx] = {
			"player_id": "offline_%d" % seat_idx,
			"appearance_key": "offline_%d" % seat_idx,
			"node": char_inst,
		}
	_is_offline_layout = true


func sync_remote_characters(specs: Array[Dictionary]) -> Dictionary:
	_is_offline_layout = false
	var desired_by_seat: Dictionary = {}
	for spec in specs:
		var vs: int = int(spec.get("visual_seat", -1))
		if vs <= 0 or vs >= _seat_nodes.size():
			continue
		desired_by_seat[vs] = spec

	# Remove characters whose seat disappeared or whose identity/appearance changed
	var existing_seats: Array = _seat_characters.keys().duplicate()
	for seat_key in existing_seats:
		var seat_idx: int = int(seat_key)
		var entry: Dictionary = _seat_characters[seat_key]
		if not desired_by_seat.has(seat_idx):
			var old_ch: Variant = entry.get("node", null)
			if old_ch != null and is_instance_valid(old_ch):
				if revolver != null and is_instance_valid(revolver) and (old_ch as Node).is_ancestor_of(revolver):
					detach_revolver_to_table_parent()
				(old_ch as Node).queue_free()
			_seat_characters.erase(seat_key)
		else:
			var spec: Dictionary = desired_by_seat[seat_idx]
			var pid: String = str(spec.get("player_id", ""))
			var app_id: int = clampi(int(spec.get("appearance", 0)), 0, NoirCharacter.COAT_TONES.size() - 1)
			var h: int = clampi(int(spec.get("hat", app_id % 4)), 0, 3)
			var g: bool = bool(spec.get("glasses", h == 2))
			var c: int = clampi(int(spec.get("coat", app_id)), 0, NoirCharacter.COAT_TONES.size() - 1)
			var app_key: String = "%d_%d_%d" % [h, int(g), c]
			if str(entry.get("player_id", "")) != pid or str(entry.get("appearance_key", "")) != app_key:
				var old_ch2: Variant = entry.get("node", null)
				if old_ch2 != null and is_instance_valid(old_ch2):
					if revolver != null and is_instance_valid(revolver) and (old_ch2 as Node).is_ancestor_of(revolver):
						detach_revolver_to_table_parent()
					(old_ch2 as Node).queue_free()
				_seat_characters.erase(seat_key)

	var char_map: Dictionary = {}
	bot_characters.clear()

	for seat_key in desired_by_seat.keys():
		var seat_idx: int = int(seat_key)
		var spec: Dictionary = desired_by_seat[seat_key]
		var pid: String = str(spec.get("player_id", ""))
		var disp_name: String = str(spec.get("name", "Oyuncu"))
		var app_id: int = clampi(int(spec.get("appearance", 0)), 0, NoirCharacter.COAT_TONES.size() - 1)
		var h: int = clampi(int(spec.get("hat", app_id % 4)), 0, 3)
		var g: bool = bool(spec.get("glasses", h == 2))
		var c: int = clampi(int(spec.get("coat", app_id)), 0, NoirCharacter.COAT_TONES.size() - 1)
		var app_key: String = "%d_%d_%d" % [h, int(g), c]

		var char_inst: NoirCharacter = null
		if _seat_characters.has(seat_idx):
			char_inst = _seat_characters[seat_idx]["node"] as NoirCharacter
			if char_inst != null and is_instance_valid(char_inst):
				char_inst.set_display_name(disp_name, true)
		else:
			var palette: Dictionary = NoirCharacter.COAT_TONES[c]
			char_inst = CHARACTER_SCENE.instantiate() as NoirCharacter
			char_inst.name = "Remote_%d_%s" % [seat_idx, pid]
			char_inst.character_name = disp_name
			char_inst.style = h as NoirCharacter.Style
			char_inst.glasses_enabled = g
			char_inst.coat_color = palette["coat"] as Color
			char_inst.accent_color = palette["accent"] as Color
			char_inst.appearance_id = c
			char_inst.phase_offset = float(seat_idx) * 1.1
			char_inst.show_name_tag = true
			_seat_nodes[seat_idx].add_child(char_inst)
			_seat_characters[seat_idx] = {
				"player_id": pid,
				"appearance_key": app_key,
				"node": char_inst,
			}

		if char_inst != null and is_instance_valid(char_inst):
			bot_characters.append(char_inst)
			if not pid.is_empty():
				char_map[pid] = char_inst

	return char_map


func _build_wooden_stool(parent: Node3D) -> void:
	var stool := Node3D.new()
	stool.name = "WoodenStool"
	parent.add_child(stool)

	# Verified CC0 bar stool (native backrest +X -> rotate -90 deg Y so it sits at +Z behind character)
	# Scaled so wooden seat top (native y=0.640m) sits cleanly at y=0.605m (matching original SeatCushion top)
	var stool_model := MODEL_BAR_STOOL.instantiate() as Node3D
	stool_model.name = "BarStoolGLB"
	stool_model.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	stool_model.scale = Vector3(0.95, 0.605 / 0.640, 0.95)
	_set_branch_shadow_casting(stool_model, false)
	stool.add_child(stool_model)

	# Fitted PBR brown leather seat pad resting cleanly on the wooden seat top
	_add_cyl(stool, "SeatLeatherPad", 0.175, 0.178, 0.014, 20, Vector3(0.0, 0.604, 0.0), Vector3.ZERO, _mat_leather, false)


func _build_swaying_ceiling_lamp() -> void:
	_lamp_pivot = Node3D.new()
	_lamp_pivot.name = "CeilingLampPivot"
	_lamp_pivot.position = Vector3(0.0, 3.35, 0.0)
	add_child(_lamp_pivot)

	# Verified CC0 vintage metal pendant lamp (native y=[-1.340, 0.0153]), top-anchored flush at ceiling
	var lamp_model := MODEL_PENDANT_LAMP.instantiate() as Node3D
	lamp_model.name = "PendantLampGLB"
	lamp_model.scale = Vector3.ONE * 0.89
	lamp_model.position = Vector3(0.0, -0.014, 0.0)
	_set_branch_shadow_casting(lamp_model, false)
	_lamp_pivot.add_child(lamp_model)

	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(1.0, 0.88, 0.68)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.78, 0.45)
	bulb_mat.emission_energy_multiplier = 4.2
	var bulb := MeshInstance3D.new()
	bulb.name = "TungstenBulb"
	var sphere := SphereMesh.new()
	sphere.radius = 0.042
	sphere.height = 0.084
	bulb.mesh = sphere
	bulb.material_override = bulb_mat
	bulb.position = Vector3(0.0, -1.07, 0.0)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp_pivot.add_child(bulb)

	_spot_light = SpotLight3D.new()
	_spot_light.name = "TableSpotLight"
	_spot_light.position = Vector3(0.0, -1.18, 0.0)
	_spot_light.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_spot_light.light_color = Color(1.0, 0.80, 0.52)
	_spot_light.light_energy = 7.0
	_spot_light.spot_range = 6.4
	_spot_light.spot_attenuation = 1.2
	_spot_light.spot_angle = 48.0
	_spot_light.spot_angle_attenuation = 1.32
	_spot_light.shadow_enabled = true
	_spot_light.shadow_bias = 0.045
	_spot_light.shadow_blur = 1.5
	_lamp_pivot.add_child(_spot_light)


func _build_dust_particles() -> void:
	var particles := GPUParticles3D.new()
	particles.name = "FloatingDustMotes"
	particles.position = Vector3(0.0, 1.65, 0.0)
	particles.amount = 44
	particles.lifetime = 8.5
	particles.preprocess = 4.0
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(1.4, 0.85, 1.4)
	proc.direction = Vector3(0.2, 0.35, 0.1)
	proc.spread = 180.0
	proc.gravity = Vector3(0.0, 0.012, 0.0)
	proc.initial_velocity_min = 0.015
	proc.initial_velocity_max = 0.055
	proc.scale_min = 0.55
	proc.scale_max = 1.25
	proc.color = Color(1.0, 0.84, 0.62, 0.36)
	particles.process_material = proc

	var grad_tex := GradientTexture2D.new()
	grad_tex.width = 32
	grad_tex.height = 32
	grad_tex.fill = GradientTexture2D.FILL_RADIAL
	grad_tex.fill_from = Vector2(0.5, 0.5)
	grad_tex.fill_to = Vector2(0.5, 0.0)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.90, 0.72, 0.75),
		Color(1.0, 0.84, 0.60, 0.25),
		Color(1.0, 0.84, 0.60, 0.0),
	])
	grad_tex.gradient = grad

	var dust_mat := StandardMaterial3D.new()
	dust_mat.albedo_texture = grad_tex
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dust_mat.vertex_color_use_as_albedo = true

	var quad := QuadMesh.new()
	quad.size = Vector2(0.022, 0.022)
	quad.material = dust_mat
	particles.draw_pass_1 = quad

	add_child(particles)


func set_tension_light(active: bool) -> void:
	if _tension_light_tween and _tension_light_tween.is_valid():
		_tension_light_tween.kill()
	_tension_light_tween = create_tween()
	_tension_light_tween.set_parallel(true)
	if _spot_light:
		_tension_light_tween.tween_property(_spot_light, "spot_angle", 32.0 if active else 48.0, 0.45)
		_tension_light_tween.tween_property(_spot_light, "light_energy", 5.2 if active else 7.0, 0.45)
	if _world_env and _world_env.environment:
		_tension_light_tween.tween_property(_world_env.environment, "ambient_light_energy", 0.16 if active else 0.44, 0.45)


func show_player_emote(text: String, duration: float = 2.0) -> void:
	if not _player_speech_label:
		return
	_player_speech_label.text = "\"%s\"" % text
	_player_speech_label.visible = true
	_player_speech_label.modulate = Color(1.0, 0.90, 0.64, 0.0)
	_player_speech_label.position.y = 1.12
	if _player_emote_tween and _player_emote_tween.is_valid():
		_player_emote_tween.kill()
	_player_emote_tween = create_tween()
	_player_emote_tween.set_parallel(true)
	_player_emote_tween.tween_property(_player_speech_label, "modulate:a", 1.0, 0.16)
	_player_emote_tween.tween_property(_player_speech_label, "position:y", 1.19, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_player_emote_tween.chain().tween_interval(maxf(0.4, duration - 0.42))
	_player_emote_tween.tween_property(_player_speech_label, "modulate:a", 0.0, 0.24)
	_player_emote_tween.tween_callback(func() -> void:
		_player_speech_label.visible = false
	)


func get_table_gun_transform() -> Transform3D:
	return _table_gun_rest.global_transform


func get_player_gun_hold_transform() -> Transform3D:
	return _player_gun_hold.global_transform


func get_player_gun_aim_transform() -> Transform3D:
	return _player_gun_aim.global_transform


func get_player_aim_at_target_transform(target_world_pos: Vector3) -> Transform3D:
	# Anchor revolver cleanly in front of local player's right shoulder along the aim direction
	# so the -Z muzzle visibly aims straight at ANY seat around the table (left, center, or right)!
	var eye_origin := Vector3(0.0, 1.42, 1.04)
	var to_target: Vector3 = target_world_pos - eye_origin
	var dir_flat := Vector3(to_target.x, 0.0, to_target.z)
	if dir_flat.length_squared() < 0.001:
		dir_flat = Vector3(0.0, 0.0, -1.0)
	else:
		dir_flat = dir_flat.normalized()
	var right_vec: Vector3 = dir_flat.cross(Vector3.UP).normalized()
	var gun_origin: Vector3 = eye_origin + dir_flat * 0.42 + right_vec * 0.11 + Vector3(0.0, -0.17, 0.0)
	var xf := Transform3D(Basis(), gun_origin)
	if gun_origin.distance_squared_to(target_world_pos) > 0.01:
		xf = xf.looking_at(target_world_pos, Vector3.UP)
	return xf


func set_local_hp_display(cur_hp: int, max_hp: int, visible_rack: bool = true) -> void:
	if not _local_hp_rack_root:
		return
	_local_hp_rack_root.visible = visible_rack
	var m: int = clampi(max_hp, 1, 3)
	var c: int = clampi(cur_hp, 0, m)
	for i in range(_local_hp_chip_mats.size()):
		var chip_node := _local_hp_rack_root.get_node_or_null("LocalHpChip_%d" % i) as MeshInstance3D
		if chip_node:
			chip_node.visible = (i < m)
		var mat: StandardMaterial3D = _local_hp_chip_mats[i]
		if i < c:
			var is_low: bool = (c == 1)
			var col := Color(1.0, 0.28, 0.20) if is_low else Color(0.20, 0.96, 0.46)
			mat.albedo_color = col
			mat.emission_enabled = true
			mat.emission = col
			mat.emission_energy_multiplier = 2.6 if is_low else 2.2
		else:
			mat.albedo_color = Color(0.14, 0.12, 0.12)
			mat.emission_enabled = false


func attach_revolver_to_socket(character: NoirCharacter, duration: float = 0.22) -> void:
	if not revolver or not is_instance_valid(revolver) or not character or not is_instance_valid(character):
		return
	var sock: Node3D = character.get_weapon_socket()
	if not sock:
		return
	if _revolver_socket_tween and _revolver_socket_tween.is_valid():
		_revolver_socket_tween.kill()
	revolver.set_fps_hand_visible(false)
	var target_local := Transform3D(Basis().scaled(Vector3.ONE * revolver.heroic_scale), Revolver3D.SOCKET_LOCAL_POS)
	var already_attached: bool = (revolver.get_parent() == sock)
	if not already_attached:
		revolver.reparent(sock, true)
	# If already attached or instant, lock straight to exact socket local transform (zero drift!)
	if already_attached or duration <= 0.05:
		revolver.transform = target_local
		return
	# Smooth pickup strictly into socket's locked grip transform, then guarantee exact final lock
	var start_pos: Vector3 = revolver.position
	var start_rot: Quaternion = revolver.basis.orthonormalized().get_rotation_quaternion()
	var end_pos: Vector3 = Revolver3D.SOCKET_LOCAL_POS
	var end_rot: Quaternion = Quaternion.IDENTITY
	var s_vec: Vector3 = Vector3.ONE * revolver.heroic_scale
	_revolver_socket_tween = create_tween()
	_revolver_socket_tween.tween_method(func(weight: float) -> void:
		if is_instance_valid(revolver):
			var p: Vector3 = start_pos.lerp(end_pos, weight)
			var q: Quaternion = start_rot.slerp(end_rot, weight)
			revolver.transform = Transform3D(Basis(q).scaled(s_vec), p)
	, 0.0, 1.0, minf(duration, 0.22)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_revolver_socket_tween.chain().tween_callback(func() -> void:
		if is_instance_valid(revolver) and revolver.get_parent() == sock:
			revolver.transform = target_local
	)


func detach_revolver_to_table_parent() -> void:
	if _revolver_socket_tween and _revolver_socket_tween.is_valid():
		_revolver_socket_tween.kill()
	if revolver != null and is_instance_valid(revolver) and _table_root != null and is_instance_valid(_table_root):
		if revolver.get_parent() != _table_root:
			revolver.reparent(_table_root, true)


func get_reload_showcase_transform(viewer_world_pos: Vector3) -> Transform3D:
	var origin := Vector3(0.0, TABLE_TOP_Y + 0.22, 0.0)
	var yaw: float = atan2(viewer_world_pos.x, viewer_world_pos.z) + deg_to_rad(132.0)
	var basis := Basis.from_euler(Vector3(deg_to_rad(-12.0), yaw, deg_to_rad(8.0)))
	return Transform3D(basis, origin)

