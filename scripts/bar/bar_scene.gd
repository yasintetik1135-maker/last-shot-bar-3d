extends Node3D
class_name BarScene

const REVOLVER_SCENE: PackedScene = preload("res://scenes/props/revolver.tscn")
const CHARACTER_SCENE: PackedScene = preload("res://scenes/characters/noir_character.tscn")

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
var _tension_light_tween: Tween
var _player_emote_tween: Tween
var _time: float = 0.0

var _mat_dark_wood: StandardMaterial3D
var _mat_wall_wood: StandardMaterial3D
var _mat_floor_wood: StandardMaterial3D
var _mat_felt: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_dark_metal: StandardMaterial3D
var _mat_leather: StandardMaterial3D
var _mat_glass: StandardMaterial3D
var _mat_whiskey: StandardMaterial3D
var _mat_neon_red: StandardMaterial3D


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


func _create_materials() -> void:
	_mat_dark_wood = StandardMaterial3D.new()
	_mat_dark_wood.albedo_texture = _make_wood_tex(Color(0.14, 0.08, 0.048), Color(0.22, 0.125, 0.072), 0.05)
	_mat_dark_wood.roughness = 0.52
	_mat_dark_wood.metallic = 0.04

	_mat_wall_wood = StandardMaterial3D.new()
	_mat_wall_wood.albedo_texture = _make_wood_tex(Color(0.085, 0.052, 0.036), Color(0.12, 0.075, 0.052), 0.04)
	_mat_wall_wood.roughness = 0.78
	_mat_wall_wood.metallic = 0.02

	_mat_floor_wood = StandardMaterial3D.new()
	_mat_floor_wood.albedo_texture = _make_wood_tex(Color(0.07, 0.045, 0.032), Color(0.105, 0.068, 0.048), 0.07)
	_mat_floor_wood.roughness = 0.68
	_mat_floor_wood.metallic = 0.03
	_mat_floor_wood.uv1_scale = Vector3(5.0, 5.0, 5.0)

	_mat_felt = StandardMaterial3D.new()
	_mat_felt.albedo_color = Color(0.17, 0.055, 0.055)
	_mat_felt.roughness = 0.94
	_mat_felt.metallic = 0.0

	_mat_brass = StandardMaterial3D.new()
	_mat_brass.albedo_color = Color(0.78, 0.60, 0.28)
	_mat_brass.metallic = 0.88
	_mat_brass.roughness = 0.28

	_mat_dark_metal = StandardMaterial3D.new()
	_mat_dark_metal.albedo_color = Color(0.12, 0.12, 0.14)
	_mat_dark_metal.metallic = 0.82
	_mat_dark_metal.roughness = 0.36

	_mat_leather = StandardMaterial3D.new()
	_mat_leather.albedo_color = Color(0.18, 0.075, 0.055)
	_mat_leather.roughness = 0.54
	_mat_leather.metallic = 0.05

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


func _setup_environment() -> void:
	# Subtle warm dark sky for metallic PBR reflections on gunmetal & brass (still dark bar interior)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.12, 0.09, 0.07)
	sky_mat.sky_horizon_color = Color(0.22, 0.15, 0.10)
	sky_mat.ground_bottom_color = Color(0.05, 0.04, 0.035)
	sky_mat.ground_horizon_color = Color(0.14, 0.10, 0.07)
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.016, 0.014)
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.18, 0.15)
	env.ambient_light_energy = 0.34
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

	_add_box(room, "WallBack", Vector3(9.2, 3.5, 0.18), Vector3(0.0, 1.72, -4.5), Vector3.ZERO, _mat_wall_wood, false)
	_add_box(room, "WallFront", Vector3(9.2, 3.5, 0.18), Vector3(0.0, 1.72, 4.5), Vector3.ZERO, _mat_wall_wood, false)
	_add_box(room, "WallLeft", Vector3(0.18, 3.5, 9.2), Vector3(-4.5, 1.72, 0.0), Vector3.ZERO, _mat_wall_wood, false)
	_add_box(room, "WallRight", Vector3(0.18, 3.5, 9.2), Vector3(4.5, 1.72, 0.0), Vector3.ZERO, _mat_wall_wood, false)

	for side in [-1.0, 1.0]:
		var x_pos: float = side * 4.38
		_add_box(room, "DadoRail_%s" % ("R" if side > 0.0 else "L"), Vector3(0.06, 0.09, 8.8), Vector3(x_pos, 1.15, 0.0), Vector3.ZERO, _mat_dark_wood, false)
		for p in range(-3, 4):
			_add_box(room, "WallPilaster_%s_%d" % [("R" if side > 0.0 else "L"), p + 3], Vector3(0.08, 3.4, 0.16), Vector3(x_pos, 1.70, float(p) * 1.3), Vector3.ZERO, _mat_dark_wood, false)


func _build_back_bar_and_shelves() -> void:
	var bar_root := Node3D.new()
	bar_root.name = "BackBar"
	add_child(bar_root)

	_add_box(bar_root, "CounterBody", Vector3(5.6, 1.06, 0.72), Vector3(0.0, 0.53, -3.25), Vector3.ZERO, _mat_dark_wood, false)
	_add_box(bar_root, "CounterTop", Vector3(5.85, 0.07, 0.86), Vector3(0.0, 1.09, -3.25), Vector3.ZERO, _mat_dark_wood, false)
	_add_cyl(bar_root, "BrassFootRail", 0.022, 0.022, 5.5, 10, Vector3(0.0, 0.18, -2.80), Vector3(0.0, 0.0, 90.0), _mat_brass, false)

	for i in range(-2, 3):
		_add_box(bar_root, "CounterPanel_%d" % (i + 2), Vector3(0.92, 0.74, 0.04), Vector3(float(i) * 1.08, 0.54, -2.88), Vector3.ZERO, _mat_wall_wood, false)

	var shelf_heights: Array[float] = [1.32, 1.78, 2.22]
	var bottle_colors: Array[Color] = [
		Color(0.55, 0.24, 0.05),
		Color(0.10, 0.36, 0.16),
		Color(0.48, 0.08, 0.10),
		Color(0.75, 0.48, 0.12),
		Color(0.14, 0.12, 0.10),
	]
	var bottle_mats: Array[StandardMaterial3D] = []
	for col in bottle_colors:
		var bm := StandardMaterial3D.new()
		bm.albedo_color = col
		bm.roughness = 0.14
		bm.metallic = 0.12
		bottle_mats.append(bm)

	for s_idx in range(shelf_heights.size()):
		var sy: float = shelf_heights[s_idx]
		_add_box(bar_root, "BottleShelf_%d" % s_idx, Vector3(4.8, 0.05, 0.34), Vector3(0.0, sy, -4.24), Vector3.ZERO, _mat_dark_wood, false)
		for b in range(-7, 8):
			if s_idx == 2 and abs(b) <= 3:
				continue
			if (b + s_idx * 3) % 4 == 0:
				continue
			var bx: float = float(b) * 0.29 + sin(float(b * 7 + s_idx)) * 0.03
			var bh: float = 0.24 + float((abs(b) + s_idx) % 3) * 0.045
			var mat_b: StandardMaterial3D = bottle_mats[(abs(b) + s_idx) % bottle_mats.size()]
			_add_cyl(bar_root, "Bottle_%d_%d" % [s_idx, b + 7], 0.036, 0.040, bh, 10, Vector3(bx, sy + 0.025 + bh * 0.5, -4.22), Vector3.ZERO, mat_b, false)
			_add_cyl(bar_root, "BottleNeck_%d_%d" % [s_idx, b + 7], 0.013, 0.016, 0.075, 8, Vector3(bx, sy + 0.025 + bh + 0.035, -4.22), Vector3.ZERO, mat_b, false)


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


func _build_center_table_and_props() -> void:
	var table_root := Node3D.new()
	table_root.name = "RoundGameTable"
	add_child(table_root)
	_table_root = table_root

	_add_cyl(table_root, "TableTopWood", TABLE_RADIUS, TABLE_RADIUS * 0.98, 0.065, 40, Vector3(0.0, TABLE_TOP_Y - 0.0325, 0.0), Vector3.ZERO, _mat_dark_wood, true)
	_add_cyl(table_root, "BrassInlayRing", 0.74, 0.74, 0.004, 40, Vector3(0.0, TABLE_TOP_Y + 0.001, 0.0), Vector3.ZERO, _mat_brass, false)
	_add_cyl(table_root, "CenterFeltMat", 0.715, 0.715, 0.006, 40, Vector3(0.0, TABLE_TOP_Y + 0.002, 0.0), Vector3.ZERO, _mat_felt, false)

	_add_cyl(table_root, "PedestalUpper", 0.14, 0.11, 0.34, 18, Vector3(0.0, 0.58, 0.0), Vector3.ZERO, _mat_dark_wood, true)
	_add_cyl(table_root, "PedestalLower", 0.13, 0.22, 0.42, 18, Vector3(0.0, 0.22, 0.0), Vector3.ZERO, _mat_dark_wood, true)
	for i in range(4):
		var ang: float = float(i) * PI * 0.5
		_add_box(table_root, "TableFoot_%d" % i, Vector3(0.11, 0.09, 0.54), Vector3(sin(ang) * 0.26, 0.045, cos(ang) * 0.26), Vector3(0.0, rad_to_deg(ang), 0.0), _mat_dark_wood, true)

	# Flat leather & brass center mat (zero clipping with the revolver!)
	_add_cyl(table_root, "RevolverCenterMat", 0.21, 0.22, 0.005, 28, Vector3(0.0, TABLE_TOP_Y + 0.007, 0.0), Vector3.ZERO, _mat_leather, false)
	_add_cyl(table_root, "RevolverCenterRim", 0.224, 0.224, 0.003, 28, Vector3(0.0, TABLE_TOP_Y + 0.006, 0.0), Vector3.ZERO, _mat_brass, false)

	# Anchor: Revolver resting cleanly on its side on the center felt mat (ZERO clipping)
	_table_gun_rest = Node3D.new()
	_table_gun_rest.name = "TableGunRestAnchor"
	_table_gun_rest.position = Vector3(0.0, TABLE_TOP_Y + 0.048, 0.0)
	_table_gun_rest.rotation_degrees = Vector3(0.0, -32.0, 86.0)
	table_root.add_child(_table_gun_rest)

	# Anchor: Player 1st-person holding revolver cleanly in lower-right foreground
	_player_gun_hold = Node3D.new()
	_player_gun_hold.name = "PlayerGunHoldAnchor"
	_player_gun_hold.position = Vector3(0.17, 1.21, 0.76)
	_player_gun_hold.rotation_degrees = Vector3(12.0, 22.0, -6.0)
	table_root.add_child(_player_gun_hold)

	# Anchor: Player aiming gracefully from lower-right edge toward temple (never blocks center view!)
	_player_gun_aim = Node3D.new()
	_player_gun_aim.name = "PlayerGunAimAnchor"
	_player_gun_aim.position = Vector3(0.28, 1.26, 0.88)
	_player_gun_aim.rotation_degrees = Vector3(20.0, 46.0, -16.0)
	table_root.add_child(_player_gun_aim)

	# Star of the game: 3D 6-chamber Revolver
	revolver = REVOLVER_SCENE.instantiate() as Revolver3D
	revolver.name = "CenterRevolver"
	table_root.add_child(revolver)
	revolver.global_transform = _table_gun_rest.global_transform

	# Subtle warm rim-glint light over center table
	var rev_glint := OmniLight3D.new()
	rev_glint.name = "RevolverGlintLight"
	rev_glint.light_color = Color(1.0, 0.84, 0.62)
	rev_glint.light_energy = 0.45
	rev_glint.omni_range = 1.6
	rev_glint.shadow_enabled = false
	rev_glint.position = Vector3(0.16, TABLE_TOP_Y + 0.44, 0.42)
	table_root.add_child(rev_glint)

	# Soft low-energy player fill light (0.32 prevents any white blowout on barrel/sight)
	var player_gun_fill := OmniLight3D.new()
	player_gun_fill.name = "PlayerGunFillLight"
	player_gun_fill.light_color = Color(1.0, 0.84, 0.66)
	player_gun_fill.light_energy = 0.32
	player_gun_fill.omni_range = 1.6
	player_gun_fill.shadow_enabled = false
	player_gun_fill.position = Vector3(-0.22, 1.48, 1.24)
	table_root.add_child(player_gun_fill)

	# Table Props
	_build_ashtray(table_root, Vector3(-0.38, TABLE_TOP_Y + 0.005, 0.22))
	_build_whiskey_glass(table_root, "WhiskeyGlass_1", Vector3(0.42, TABLE_TOP_Y + 0.005, -0.14))
	_build_whiskey_glass(table_root, "WhiskeyGlass_2", Vector3(-0.34, TABLE_TOP_Y + 0.005, -0.34))


func _build_ashtray(parent: Node3D, pos: Vector3) -> void:
	var ash_root := Node3D.new()
	ash_root.name = "Ashtray"
	ash_root.position = pos
	parent.add_child(ash_root)

	var mat_ceramic := StandardMaterial3D.new()
	mat_ceramic.albedo_color = Color(0.16, 0.14, 0.13)
	mat_ceramic.roughness = 0.25
	mat_ceramic.metallic = 0.18

	var mat_ash := StandardMaterial3D.new()
	mat_ash.albedo_color = Color(0.28, 0.27, 0.26)
	mat_ash.roughness = 0.95

	var mat_paper := StandardMaterial3D.new()
	mat_paper.albedo_color = Color(0.86, 0.84, 0.80)
	mat_paper.roughness = 0.85

	var mat_filter := StandardMaterial3D.new()
	mat_filter.albedo_color = Color(0.76, 0.48, 0.22)
	mat_filter.roughness = 0.80

	var mat_ember := StandardMaterial3D.new()
	mat_ember.albedo_color = Color(1.0, 0.35, 0.06)
	mat_ember.emission_enabled = true
	mat_ember.emission = Color(1.0, 0.28, 0.04)
	mat_ember.emission_energy_multiplier = 3.2

	_add_cyl(ash_root, "AshtrayOuter", 0.078, 0.068, 0.028, 8, Vector3(0.0, 0.014, 0.0), Vector3.ZERO, mat_ceramic, true)
	_add_cyl(ash_root, "AshtrayBed", 0.060, 0.056, 0.012, 8, Vector3(0.0, 0.023, 0.0), Vector3.ZERO, mat_ash, false)

	var cig := Node3D.new()
	cig.name = "Cigarette"
	cig.position = Vector3(0.01, 0.032, 0.02)
	cig.rotation_degrees = Vector3(8.0, 32.0, 0.0)
	ash_root.add_child(cig)
	_add_cyl(cig, "CigFilter", 0.0045, 0.0045, 0.022, 8, Vector3(0.0, 0.0, 0.030), Vector3(90.0, 0.0, 0.0), mat_filter, false)
	_add_cyl(cig, "CigPaper", 0.0044, 0.0044, 0.044, 8, Vector3(0.0, 0.0, -0.002), Vector3(90.0, 0.0, 0.0), mat_paper, false)
	_add_cyl(cig, "CigEmber", 0.0042, 0.0044, 0.006, 8, Vector3(0.0, 0.0, -0.027), Vector3(90.0, 0.0, 0.0), mat_ember, false)


func _build_whiskey_glass(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var glass_root := Node3D.new()
	glass_root.name = node_name
	glass_root.position = pos
	parent.add_child(glass_root)

	# Dark cork coaster
	_add_cyl(glass_root, "Coaster", 0.052, 0.052, 0.004, 16, Vector3(0.0, 0.002, 0.0), Vector3.ZERO, _mat_dark_wood, false)

	# Heavy crystal glass bottom disc
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.45, 0.50, 0.54, 0.28)
	base_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	base_mat.roughness = 0.06
	_add_cyl(glass_root, "GlassHeavyBase", 0.036, 0.035, 0.015, 16, Vector3(0.0, 0.011, 0.0), Vector3.ZERO, base_mat, false)

	# Rich amber whiskey liquid (clearly visible through clear glass wall)
	_add_cyl(glass_root, "WhiskeyLiquid", 0.034, 0.032, 0.038, 16, Vector3(0.0, 0.036, 0.0), Vector3.ZERO, _mat_whiskey, false)

	# Subtle translucent ice cube floating in whiskey
	var ice_mat := StandardMaterial3D.new()
	ice_mat.albedo_color = Color(0.76, 0.82, 0.88, 0.28)
	ice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice_mat.roughness = 0.08
	_add_box(glass_root, "IceCube", Vector3(0.020, 0.018, 0.020), Vector3(0.006, 0.044, -0.004), Vector3(14.0, 28.0, -10.0), ice_mat, false)

	# Outer crystal rocks-glass wall (no shadow, low opacity so it never turns white)
	_add_cyl(glass_root, "GlassWall", 0.039, 0.036, 0.086, 18, Vector3(0.0, 0.047, 0.0), Vector3.ZERO, _mat_glass, false)

	# Thin polished top rim ring
	var rim := MeshInstance3D.new()
	rim.name = "GlassRim"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.0365
	torus.outer_radius = 0.0395
	torus.rings = 18
	torus.ring_segments = 6
	rim.mesh = torus
	rim.material_override = base_mat
	rim.position = Vector3(0.0, 0.090, 0.0)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass_root.add_child(rim)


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

	_add_cyl(stool, "SeatWood", 0.22, 0.21, 0.04, 18, Vector3(0.0, 0.55, 0.0), Vector3.ZERO, _mat_dark_wood, true)
	_add_cyl(stool, "SeatCushion", 0.20, 0.21, 0.045, 18, Vector3(0.0, 0.585, 0.0), Vector3.ZERO, _mat_leather, true)

	var leg_offsets: Array[Vector3] = [
		Vector3(-0.14, 0.27, -0.14),
		Vector3(0.14, 0.27, -0.14),
		Vector3(-0.14, 0.27, 0.14),
		Vector3(0.14, 0.27, 0.14),
	]
	for idx in range(leg_offsets.size()):
		var lo: Vector3 = leg_offsets[idx]
		var tilt_x: float = 6.0 if lo.z > 0.0 else -6.0
		var tilt_z: float = -6.0 if lo.x > 0.0 else 6.0
		_add_cyl(stool, "Leg_%d" % idx, 0.022, 0.017, 0.56, 8, lo, Vector3(tilt_x, 0.0, tilt_z), _mat_dark_wood, true)

	var ring := MeshInstance3D.new()
	ring.name = "FootrestRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.175
	torus.outer_radius = 0.195
	torus.rings = 16
	torus.ring_segments = 8
	ring.mesh = torus
	ring.material_override = _mat_brass
	ring.position = Vector3(0.0, 0.20, 0.0)
	stool.add_child(ring)

	_add_box(stool, "BackPostLeft", Vector3(0.032, 0.34, 0.032), Vector3(-0.14, 0.72, 0.18), Vector3(8.0, 0.0, 0.0), _mat_dark_wood, true)
	_add_box(stool, "BackPostRight", Vector3(0.032, 0.34, 0.032), Vector3(0.14, 0.72, 0.18), Vector3(8.0, 0.0, 0.0), _mat_dark_wood, true)
	_add_box(stool, "BackRail", Vector3(0.34, 0.11, 0.032), Vector3(0.0, 0.87, 0.20), Vector3(8.0, 0.0, 0.0), _mat_dark_wood, true)


func _build_swaying_ceiling_lamp() -> void:
	_lamp_pivot = Node3D.new()
	_lamp_pivot.name = "CeilingLampPivot"
	_lamp_pivot.position = Vector3(0.0, 3.35, 0.0)
	add_child(_lamp_pivot)

	_add_cyl(_lamp_pivot, "LampCord", 0.008, 0.008, 1.05, 8, Vector3(0.0, -0.525, 0.0), Vector3.ZERO, _mat_dark_metal, false)
	_add_cyl(_lamp_pivot, "LampShade", 0.075, 0.27, 0.20, 20, Vector3(0.0, -1.10, 0.0), Vector3.ZERO, _mat_dark_metal, false)
	_add_cyl(_lamp_pivot, "LampBrassSocket", 0.042, 0.048, 0.08, 12, Vector3(0.0, -0.99, 0.0), Vector3.ZERO, _mat_brass, false)

	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(1.0, 0.88, 0.68)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.78, 0.45)
	bulb_mat.emission_energy_multiplier = 4.2
	var bulb := MeshInstance3D.new()
	bulb.name = "TungstenBulb"
	var sphere := SphereMesh.new()
	sphere.radius = 0.048
	sphere.height = 0.096
	bulb.mesh = sphere
	bulb.material_override = bulb_mat
	bulb.position = Vector3(0.0, -1.16, 0.0)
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
		_tension_light_tween.tween_property(_world_env.environment, "ambient_light_energy", 0.14 if active else 0.34, 0.45)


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


func attach_revolver_to_socket(character: NoirCharacter, duration: float = 0.28) -> void:
	if not revolver or not is_instance_valid(revolver) or not character or not is_instance_valid(character):
		return
	var sock: Node3D = character.get_weapon_socket()
	if not sock:
		return
	if _revolver_socket_tween and _revolver_socket_tween.is_valid():
		_revolver_socket_tween.kill()
	if revolver.get_parent() != sock:
		revolver.reparent(sock, true)
	var target_local := Transform3D(Basis().scaled(Vector3.ONE * revolver.heroic_scale), Revolver3D.SOCKET_LOCAL_POS)
	if duration <= 0.01:
		revolver.transform = target_local
		return
	var start_local: Transform3D = revolver.transform
	_revolver_socket_tween = create_tween()
	_revolver_socket_tween.tween_method(func(weight: float) -> void:
		if is_instance_valid(revolver):
			revolver.transform = start_local.interpolate_with(target_local, weight)
	, 0.0, 1.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func detach_revolver_to_table_parent() -> void:
	if _revolver_socket_tween and _revolver_socket_tween.is_valid():
		_revolver_socket_tween.kill()
	if revolver != null and is_instance_valid(revolver) and _table_root != null and is_instance_valid(_table_root):
		if revolver.get_parent() != _table_root:
			revolver.reparent(_table_root, true)


func get_reload_showcase_transform(viewer_world_pos: Vector3) -> Transform3D:
	var origin := Vector3(0.0, TABLE_TOP_Y + 0.25, 0.0)
	var yaw: float = atan2(viewer_world_pos.x, viewer_world_pos.z) + deg_to_rad(138.0)
	var basis := Basis.from_euler(Vector3(deg_to_rad(-10.0), yaw, deg_to_rad(6.0)))
	return Transform3D(basis, origin)

