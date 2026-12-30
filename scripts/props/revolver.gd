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

const TEX_GUNMETAL_DIFF: Texture2D = preload("res://assets/textures/revolver/gunmetal_diff.jpg")
const TEX_GUNMETAL_NOR: Texture2D = preload("res://assets/textures/revolver/gunmetal_nor.jpg")
const TEX_GUNMETAL_ROUGH: Texture2D = preload("res://assets/textures/revolver/gunmetal_rough.jpg")
const TEX_WALNUT_DIFF: Texture2D = preload("res://assets/textures/revolver/walnut_diff.jpg")
const TEX_WALNUT_NOR: Texture2D = preload("res://assets/textures/revolver/walnut_nor.jpg")
const TEX_WALNUT_ROUGH: Texture2D = preload("res://assets/textures/revolver/walnut_rough.jpg")

@export var loaded_chambers: Array[int] = [0]
@export var heroic_scale: float = 1.32

var current_chamber: int = 0
var is_spinning: bool = false

var _frame: Node3D
var _barrel: Node3D
var _grip: Node3D
var _crane_pivot: Node3D
var _cylinder_pivot: Node3D
var _hammer_pivot: Node3D
var _trigger_pivot: Node3D
var _muzzle_point: Node3D
var _muzzle_flash_light: OmniLight3D
var _muzzle_flash_mesh: MeshInstance3D
var _muzzle_smoke: GPUParticles3D
var _muzzle_sparks: GPUParticles3D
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

var _spin_tween: Tween
var _crane_tween: Tween
var _bullet_tweens: Array[Tween] = []


func _ready() -> void:
	scale = Vector3.ONE * heroic_scale
	_create_materials()
	_build_revolver_hierarchy()
	_refresh_loaded_visuals()


func _create_materials() -> void:
	# Satin blued gunmetal steel driven by CC0 512x512 metal PBR maps
	_mat_gunmetal = StandardMaterial3D.new()
	_mat_gunmetal.albedo_color = Color(0.42, 0.46, 0.52)
	_mat_gunmetal.albedo_texture = TEX_GUNMETAL_DIFF
	_mat_gunmetal.metallic = 0.86
	_mat_gunmetal.roughness = 0.42
	_mat_gunmetal.roughness_texture = TEX_GUNMETAL_ROUGH
	_mat_gunmetal.normal_enabled = true
	_mat_gunmetal.normal_texture = TEX_GUNMETAL_NOR
	_mat_gunmetal.normal_scale = 0.24
	_mat_gunmetal.uv1_scale = Vector3(3.0, 3.0, 1.0)

	# Deeper blued steel for top rib, fluted underlug, trigger guard & grip straps
	_mat_gunmetal_dark = StandardMaterial3D.new()
	_mat_gunmetal_dark.albedo_color = Color(0.24, 0.27, 0.32)
	_mat_gunmetal_dark.albedo_texture = TEX_GUNMETAL_DIFF
	_mat_gunmetal_dark.metallic = 0.88
	_mat_gunmetal_dark.roughness = 0.38
	_mat_gunmetal_dark.roughness_texture = TEX_GUNMETAL_ROUGH
	_mat_gunmetal_dark.normal_enabled = true
	_mat_gunmetal_dark.normal_texture = TEX_GUNMETAL_NOR
	_mat_gunmetal_dark.normal_scale = 0.28
	_mat_gunmetal_dark.uv1_scale = Vector3(3.5, 3.5, 1.0)

	# Satin brushed steel accents (hammer, trigger, ejector rod, rims, extractor star)
	_mat_steel_bright = StandardMaterial3D.new()
	_mat_steel_bright.albedo_color = Color(0.56, 0.59, 0.64)
	_mat_steel_bright.metallic = 0.85
	_mat_steel_bright.roughness = 0.36
	_mat_steel_bright.normal_enabled = true
	_mat_steel_bright.normal_texture = TEX_GUNMETAL_NOR
	_mat_steel_bright.normal_scale = 0.14
	_mat_steel_bright.uv1_scale = Vector3(4.0, 4.0, 1.0)

	_mat_dark_bore = StandardMaterial3D.new()
	_mat_dark_bore.albedo_color = Color(0.02, 0.018, 0.018)
	_mat_dark_bore.metallic = 0.25
	_mat_dark_bore.roughness = 0.90

	# Rich walnut wood grain PBR maps for the single-piece sculpted grip
	_mat_wood_grip = StandardMaterial3D.new()
	_mat_wood_grip.albedo_color = Color(0.76, 0.56, 0.40)
	_mat_wood_grip.albedo_texture = TEX_WALNUT_DIFF
	_mat_wood_grip.metallic = 0.04
	_mat_wood_grip.roughness = 0.46
	_mat_wood_grip.roughness_texture = TEX_WALNUT_ROUGH
	_mat_wood_grip.normal_enabled = true
	_mat_wood_grip.normal_texture = TEX_WALNUT_NOR
	_mat_wood_grip.normal_scale = 0.35
	_mat_wood_grip.uv1_scale = Vector3(2.2, 2.2, 1.0)

	# Darker tactile checkered-grain grip inlay panels for visual contrast
	_mat_grip_checkered = StandardMaterial3D.new()
	_mat_grip_checkered.albedo_color = Color(0.50, 0.34, 0.22)
	_mat_grip_checkered.albedo_texture = TEX_WALNUT_DIFF
	_mat_grip_checkered.metallic = 0.03
	_mat_grip_checkered.roughness = 0.62
	_mat_grip_checkered.roughness_texture = TEX_WALNUT_ROUGH
	_mat_grip_checkered.normal_enabled = true
	_mat_grip_checkered.normal_texture = TEX_WALNUT_NOR
	_mat_grip_checkered.normal_scale = 0.65
	_mat_grip_checkered.uv1_scale = Vector3(5.0, 5.0, 1.0)

	# Bright gleaming brass for loaded cartridge rim & casing
	_mat_brass = StandardMaterial3D.new()
	_mat_brass.albedo_color = Color(0.95, 0.76, 0.28)
	_mat_brass.metallic = 0.92
	_mat_brass.roughness = 0.22

	_mat_primer = StandardMaterial3D.new()
	_mat_primer.albedo_color = Color(0.84, 0.56, 0.34)
	_mat_primer.metallic = 0.88
	_mat_primer.roughness = 0.28

	_mat_copper_tip = StandardMaterial3D.new()
	_mat_copper_tip.albedo_color = Color(0.78, 0.46, 0.24)
	_mat_copper_tip.metallic = 0.84
	_mat_copper_tip.roughness = 0.30


func _build_revolver_hierarchy() -> void:
	_frame = Node3D.new()
	_frame.name = "Frame"
	add_child(_frame)
	_build_frame(_frame)

	_barrel = Node3D.new()
	_barrel.name = "Barrel"
	add_child(_barrel)
	_build_barrel(_barrel)

	_grip = Node3D.new()
	_grip.name = "Grip"
	add_child(_grip)
	_build_sculpted_grip(_grip)

	_crane_pivot = Node3D.new()
	_crane_pivot.name = "CranePivot"
	_crane_pivot.position = Vector3(-0.016, -0.016, -0.010)
	add_child(_crane_pivot)
	_add_box(_crane_pivot, "CraneArm", Vector3(0.018, 0.030, 0.010), Vector3(0.008, 0.014, -0.029), Vector3(0.0, 0.0, -28.0), _mat_steel_bright)

	_cylinder_pivot = Node3D.new()
	_cylinder_pivot.name = "CylinderPivot"
	_cylinder_pivot.position = Vector3(0.016, 0.028, 0.0)
	_crane_pivot.add_child(_cylinder_pivot)
	_build_cylinder(_cylinder_pivot)

	_hammer_pivot = Node3D.new()
	_hammer_pivot.name = "HammerPivot"
	_hammer_pivot.position = Vector3(0.0, 0.016, 0.040)
	add_child(_hammer_pivot)
	_build_hammer(_hammer_pivot)

	_trigger_pivot = Node3D.new()
	_trigger_pivot.name = "TriggerPivot"
	_trigger_pivot.position = Vector3(0.0, -0.020, 0.012)
	add_child(_trigger_pivot)
	_build_trigger(_trigger_pivot)

	_build_muzzle_fx()


func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, rot_deg: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, node_name: String, top_r: float, bottom_r: float, height: float, radial_segs: int, pos: Vector3, rot_deg: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bottom_r
	mesh.height = height
	mesh.radial_segments = radial_segs
	mesh.rings = 1
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _build_frame(parent: Node3D) -> void:
	# Top strap over cylinder
	_add_box(parent, "TopStrap", Vector3(0.020, 0.008, 0.072), Vector3(0.0, 0.045, -0.006), Vector3.ZERO, _mat_gunmetal)
	# Rear sight notch
	_add_box(parent, "RearSightLeft", Vector3(0.0048, 0.0045, 0.012), Vector3(-0.006, 0.0505, 0.022), Vector3.ZERO, _mat_gunmetal_dark)
	_add_box(parent, "RearSightRight", Vector3(0.0048, 0.0045, 0.012), Vector3(0.006, 0.0505, 0.022), Vector3.ZERO, _mat_gunmetal_dark)
	# Bottom frame under cylinder
	_add_box(parent, "BottomFrame", Vector3(0.020, 0.014, 0.066), Vector3(0.0, -0.021, -0.006), Vector3.ZERO, _mat_gunmetal)
	# Front bridge (barrel mount)
	_add_box(parent, "FrontBridge", Vector3(0.022, 0.064, 0.015), Vector3(0.0, 0.012, -0.046), Vector3.ZERO, _mat_gunmetal)
	# Rear receiver body + machined sideplate
	_add_box(parent, "ReceiverRear", Vector3(0.023, 0.062, 0.032), Vector3(0.0, 0.008, 0.034), Vector3.ZERO, _mat_gunmetal)
	_add_box(parent, "SidePlate", Vector3(0.0246, 0.044, 0.024), Vector3(0.0, 0.004, 0.034), Vector3.ZERO, _mat_gunmetal_dark)
	# Sculpted recoil shield & beveled collar behind cylinder
	_add_cyl(parent, "RecoilShield", 0.0275, 0.0275, 0.007, 28, Vector3(0.0, 0.012, 0.021), Vector3(90.0, 0.0, 0.0), _mat_gunmetal)
	_add_cyl(parent, "RecoilShieldCollar", 0.0252, 0.0282, 0.004, 28, Vector3(0.0, 0.012, 0.025), Vector3(90.0, 0.0, 0.0), _mat_gunmetal_dark)
	# Firing pin bushing
	_add_cyl(parent, "FiringPinBushing", 0.0038, 0.0038, 0.008, 12, Vector3(0.0, 0.0275, 0.021), Vector3(90.0, 0.0, 0.0), _mat_steel_bright)
	# Cylinder release thumb latch
	_add_box(parent, "CylinderLatch", Vector3(0.0048, 0.011, 0.016), Vector3(-0.0135, 0.018, 0.034), Vector3.ZERO, _mat_steel_bright)
	# Crane / Yoke hinge
	_add_cyl(parent, "CraneHinge", 0.0055, 0.0055, 0.020, 12, Vector3(-0.011, -0.014, -0.035), Vector3(90.0, 0.0, 0.0), _mat_steel_bright)
	# Steel backstrap & frontstrap framing the walnut grip
	_add_box(parent, "GripBackStrap", Vector3(0.012, 0.118, 0.007), Vector3(0.0, -0.052, 0.088), Vector3(-30.0, 0.0, 0.0), _mat_gunmetal_dark)
	_add_box(parent, "GripFrontStrap", Vector3(0.012, 0.105, 0.006), Vector3(0.0, -0.054, 0.052), Vector3(-29.0, 0.0, 0.0), _mat_gunmetal_dark)
	# Smooth curved trigger guard (TorusMesh segment / clean ring)
	var tg := MeshInstance3D.new()
	tg.name = "TriggerGuardLoop"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.0185
	torus.outer_radius = 0.0225
	torus.rings = 24
	torus.ring_segments = 10
	tg.mesh = torus
	tg.material_override = _mat_gunmetal_dark
	tg.position = Vector3(0.0, -0.030, 0.008)
	tg.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	tg.scale = Vector3(0.95, 0.55, 1.15)
	parent.add_child(tg)
	# Decorative sideplate screws (3 flush machined heads)
	_add_cyl(parent, "SideScrew1", 0.0026, 0.0026, 0.0262, 10, Vector3(0.0, 0.006, 0.031), Vector3(0.0, 0.0, 90.0), _mat_steel_bright)
	_add_cyl(parent, "SideScrew2", 0.0023, 0.0023, 0.0262, 10, Vector3(0.0, -0.012, 0.042), Vector3(0.0, 0.0, 90.0), _mat_steel_bright)
	_add_cyl(parent, "SideScrew3", 0.0022, 0.0022, 0.0262, 10, Vector3(0.0, 0.020, 0.041), Vector3(0.0, 0.0, 90.0), _mat_steel_bright)


func _build_barrel(parent: Node3D) -> void:
	# Chamfered barrel-to-frame forcing cone collar
	_add_cyl(parent, "ForcingConeCollar", 0.0138, 0.0156, 0.012, 20, Vector3(0.0, 0.0275, -0.056), Vector3(90.0, 0.0, 0.0), _mat_gunmetal_dark)
	# Main heavy barrel aligned with -Z
	_add_cyl(parent, "BarrelTube", 0.0122, 0.0132, 0.138, 22, Vector3(0.0, 0.0275, -0.120), Vector3(90.0, 0.0, 0.0), _mat_gunmetal)
	# Polished muzzle crown & recessed chamfer bevel
	_add_cyl(parent, "MuzzleCrownBevel", 0.0124, 0.0130, 0.005, 22, Vector3(0.0, 0.0275, -0.1865), Vector3(90.0, 0.0, 0.0), _mat_gunmetal_dark)
	_add_cyl(parent, "MuzzleCrown", 0.0112, 0.0123, 0.0045, 22, Vector3(0.0, 0.0275, -0.190), Vector3(90.0, 0.0, 0.0), _mat_steel_bright)
	# Deep dark muzzle bore
	_add_cyl(parent, "MuzzleBore", 0.0060, 0.0060, 0.012, 16, Vector3(0.0, 0.0275, -0.187), Vector3(90.0, 0.0, 0.0), _mat_dark_bore)
	# Full-length ventilated top rib with crisp bridge posts
	_add_box(parent, "TopRib", Vector3(0.010, 0.0065, 0.134), Vector3(0.0, 0.0425, -0.118), Vector3.ZERO, _mat_gunmetal_dark)
	for i in range(4):
		var z_vent: float = -0.072 - float(i) * 0.027
		_add_box(parent, "RibVent_%d" % i, Vector3(0.0112, 0.0036, 0.013), Vector3(0.0, 0.039, z_vent), Vector3.ZERO, _mat_dark_bore)
	# Tapered under-barrel lug & ejector rod shroud
	_add_box(parent, "UnderLug", Vector3(0.0124, 0.016, 0.116), Vector3(0.0, 0.012, -0.109), Vector3.ZERO, _mat_gunmetal_dark)
	_add_box(parent, "UnderLugStep", Vector3(0.0142, 0.0055, 0.098), Vector3(0.0, 0.019, -0.100), Vector3.ZERO, _mat_gunmetal)
	_add_cyl(parent, "EjectorRod", 0.0036, 0.0036, 0.092, 12, Vector3(0.0, 0.011, -0.096), Vector3(90.0, 0.0, 0.0), _mat_steel_bright)
	_add_cyl(parent, "EjectorTip", 0.0052, 0.0050, 0.010, 12, Vector3(0.0, 0.011, -0.143), Vector3(90.0, 0.0, 0.0), _mat_steel_bright)
	_add_cyl(parent, "EjectorKnurlRing", 0.0056, 0.0056, 0.0035, 12, Vector3(0.0, 0.011, -0.145), Vector3(90.0, 0.0, 0.0), _mat_gunmetal_dark)
	# Ramped front sight + brass bead
	_add_box(parent, "FrontSightBase", Vector3(0.0046, 0.0115, 0.022), Vector3(0.0, 0.0495, -0.174), Vector3(-14.0, 0.0, 0.0), _mat_gunmetal_dark)
	_add_box(parent, "FrontSightBead", Vector3(0.0050, 0.0042, 0.0042), Vector3(0.0, 0.0535, -0.165), Vector3.ZERO, _mat_brass)


func _build_sculpted_grip(parent: Node3D) -> void:
	# Single-piece lofted ergonomic walnut grip mesh (no stacked boxes!)
	var rings_data: Array[Dictionary] = [
		{"center": Vector3(0.0, -0.006, 0.046), "rx": 0.0125, "rz": 0.0155, "tilt": -0.25},
		{"center": Vector3(0.0, -0.026, 0.056), "rx": 0.0135, "rz": 0.0170, "tilt": -0.40},
		{"center": Vector3(0.0, -0.048, 0.068), "rx": 0.0145, "rz": 0.0185, "tilt": -0.48},
		{"center": Vector3(0.0, -0.072, 0.083), "rx": 0.0155, "rz": 0.0205, "tilt": -0.52},
		{"center": Vector3(0.0, -0.094, 0.099), "rx": 0.0165, "rz": 0.0220, "tilt": -0.50},
		{"center": Vector3(0.0, -0.104, 0.106), "rx": 0.0130, "rz": 0.0180, "tilt": -0.46},
	]
	var segs: int = 16
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var ring_verts: Array[Array] = []
	for r_idx in range(rings_data.size()):
		var rd: Dictionary = rings_data[r_idx]
		var center: Vector3 = rd["center"]
		var rx: float = rd["rx"]
		var rz: float = rd["rz"]
		var tilt: float = rd["tilt"]
		var verts: Array[Vector3] = []
		for s in range(segs):
			var a: float = float(s) * TAU / float(segs)
			var lx: float = cos(a) * rx
			var lz: float = sin(a) * rz
			# Apply slight ergonomic pitch tilt to cross-section
			var vy: float = center.y + lz * sin(tilt)
			var vz: float = center.z + lz * cos(tilt)
			verts.append(Vector3(center.x + lx, vy, vz))
		ring_verts.append(verts)

	# Loft quads between consecutive rings
	for r_idx in range(ring_verts.size() - 1):
		var v_top: float = float(r_idx) / float(ring_verts.size() - 1)
		var v_bot: float = float(r_idx + 1) / float(ring_verts.size() - 1)
		for s in range(segs):
			var s_next: int = (s + 1) % segs
			var u0: float = float(s) / float(segs)
			var u1: float = float(s + 1) / float(segs)
			var p00: Vector3 = ring_verts[r_idx][s]
			var p10: Vector3 = ring_verts[r_idx][s_next]
			var p01: Vector3 = ring_verts[r_idx + 1][s]
			var p11: Vector3 = ring_verts[r_idx + 1][s_next]

			st.set_uv(Vector2(u0, v_top))
			st.add_vertex(p00)
			st.set_uv(Vector2(u0, v_bot))
			st.add_vertex(p01)
			st.set_uv(Vector2(u1, v_bot))
			st.add_vertex(p11)

			st.set_uv(Vector2(u0, v_top))
			st.add_vertex(p00)
			st.set_uv(Vector2(u1, v_bot))
			st.add_vertex(p11)
			st.set_uv(Vector2(u1, v_top))
			st.add_vertex(p10)

	# Cap the bottom butt smoothly
	var bot_ring: Array = ring_verts[ring_verts.size() - 1]
	var bot_center: Vector3 = rings_data[rings_data.size() - 1]["center"] + Vector3(0.0, -0.004, 0.002)
	for s in range(segs):
		var s_next: int = (s + 1) % segs
		st.set_uv(Vector2(0.5, 1.0))
		st.add_vertex(bot_center)
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(bot_ring[s_next])
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(bot_ring[s])

	st.generate_normals()
	var grip_mesh: ArrayMesh = st.commit()

	var grip_mi := MeshInstance3D.new()
	grip_mi.name = "SculptedWalnutGrip"
	grip_mi.mesh = grip_mesh
	grip_mi.material_override = _mat_wood_grip
	parent.add_child(grip_mi)

	# Tactile darker checkered walnut side inlay panels
	_add_box(parent, "GripInlayL", Vector3(0.003, 0.056, 0.022), Vector3(-0.0142, -0.058, 0.075), Vector3(-30.0, 0.0, 0.0), _mat_grip_checkered)
	_add_box(parent, "GripInlayR", Vector3(0.003, 0.056, 0.022), Vector3(0.0142, -0.058, 0.075), Vector3(-30.0, 0.0, 0.0), _mat_grip_checkered)

	# Gleaming steel butt cap closing base of grip
	var butt_cap := _add_cyl(parent, "GripButtCap", 0.0155, 0.0142, 0.006, 16, Vector3(0.0, -0.107, 0.108), Vector3(-26.0, 0.0, 0.0), _mat_gunmetal_dark)
	butt_cap.scale = Vector3(0.88, 1.0, 1.18)

	# Subtle brass side medallions & recessed brass grip screw
	_add_cyl(parent, "BrassMedallionL", 0.0048, 0.0048, 0.0022, 14, Vector3(-0.0152, -0.044, 0.066), Vector3(0.0, 0.0, 90.0), _mat_brass)
	_add_cyl(parent, "BrassMedallionR", 0.0048, 0.0048, 0.0022, 14, Vector3(0.0152, -0.044, 0.066), Vector3(0.0, 0.0, 90.0), _mat_brass)
	_add_cyl(parent, "GripScrewBrass", 0.0028, 0.0028, 0.032, 10, Vector3(0.0, -0.068, 0.081), Vector3(0.0, 0.0, 90.0), _mat_brass)


func _build_cylinder(parent: Node3D) -> void:
	# Clean solid chamfered gunmetal cylinder (NO protruding flute pipes!)
	_add_cyl(parent, "CylinderBody", CYLINDER_RADIUS, CYLINDER_RADIUS, CYLINDER_LENGTH - 0.003, 36, Vector3.ZERO, Vector3(90.0, 0.0, 0.0), _mat_gunmetal)
	# Subtle beveled front & rear steel collars
	_add_cyl(parent, "CylinderBevelFront", CYLINDER_RADIUS - 0.0018, CYLINDER_RADIUS, 0.002, 36, Vector3(0.0, 0.0, -(CYLINDER_LENGTH * 0.5 - 0.0008)), Vector3(90.0, 0.0, 0.0), _mat_steel_bright)
	_add_cyl(parent, "CylinderBevelRear", CYLINDER_RADIUS, CYLINDER_RADIUS - 0.0018, 0.002, 36, Vector3(0.0, 0.0, CYLINDER_LENGTH * 0.5 - 0.0008), Vector3(90.0, 0.0, 0.0), _mat_steel_bright)
	# Center arbor pin & 6-tooth rear extractor star
	_add_cyl(parent, "CenterArbor", 0.0045, 0.0045, CYLINDER_LENGTH + 0.006, 12, Vector3.ZERO, Vector3(90.0, 0.0, 0.0), _mat_steel_bright)
	for s_i in range(CHAMBER_COUNT):
		var sa: float = float(s_i) * CHAMBER_STEP_RAD + CHAMBER_STEP_RAD * 0.5
		var sx: float = sin(sa) * 0.0062
		var sy: float = cos(sa) * 0.0062
		var tooth := _add_box(parent, "ExtractorStar_%d" % s_i, Vector3(0.0024, 0.0065, 0.0018), Vector3(sx, sy, CYLINDER_LENGTH * 0.5 + 0.0014), Vector3(0.0, 0.0, -rad_to_deg(sa)), _mat_steel_bright)
		tooth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 6 subtle flush dark-blued indexing flutes along the cylinder exterior (inset, NOT protruding)
	for i in range(CHAMBER_COUNT):
		var groove_angle: float = float(i) * CHAMBER_STEP_RAD + CHAMBER_STEP_RAD * 0.5
		var gx: float = sin(groove_angle) * (CYLINDER_RADIUS - 0.0006)
		var gy: float = cos(groove_angle) * (CYLINDER_RADIUS - 0.0006)
		var groove := _add_box(parent, "CylinderGroove_%d" % i, Vector3(0.0042, 0.0018, CYLINDER_LENGTH * 0.64), Vector3(gx, gy, -0.001), Vector3(0.0, 0.0, -rad_to_deg(groove_angle)), _mat_gunmetal_dark)
		groove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var notch := _add_box(parent, "CylinderStopNotch_%d" % i, Vector3(0.0028, 0.0015, 0.0055), Vector3(gx, gy, 0.016), Vector3(0.0, 0.0, -rad_to_deg(groove_angle)), _mat_dark_bore)
		notch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 6 cleanly recessed bullet chambers inside the cylinder faces
	_bullet_nodes.clear()
	for i in range(CHAMBER_COUNT):
		var angle: float = float(i) * CHAMBER_STEP_RAD
		var cx: float = sin(angle) * CHAMBER_RING_RADIUS
		var cy: float = cos(angle) * CHAMBER_RING_RADIUS

		var chamber_root := Node3D.new()
		chamber_root.name = "Chamber_%d" % i
		chamber_root.position = Vector3(cx, cy, 0.0)
		parent.add_child(chamber_root)

		# Flush bright steel chamber lip on rear & front faces
		_add_cyl(chamber_root, "ChamberLipRear", 0.0059, 0.0059, 0.0008, 16, Vector3(0.0, 0.0, CYLINDER_LENGTH * 0.5), Vector3(90.0, 0.0, 0.0), _mat_steel_bright)
		_add_cyl(chamber_root, "ChamberLipFront", 0.0059, 0.0059, 0.0008, 16, Vector3(0.0, 0.0, -CYLINDER_LENGTH * 0.5), Vector3(90.0, 0.0, 0.0), _mat_steel_bright)
		# Dark matte recessed chamber bore (flush, zero protrusion)
		_add_cyl(chamber_root, "ChamberBore", 0.0052, 0.0052, CYLINDER_LENGTH + 0.0012, 16, Vector3.ZERO, Vector3(90.0, 0.0, 0.0), _mat_dark_bore)

		# Loaded brass cartridge (only visible in loaded chamber)
		var bullet := Node3D.new()
		bullet.name = "BrassCartridge_%d" % i
		chamber_root.add_child(bullet)
		# Gleaming yellow brass casing body so cartridge visibly slides in during reload
		_add_cyl(bullet, "BrassCasing", 0.0049, 0.0050, CYLINDER_LENGTH * 0.82, 14, Vector3.ZERO, Vector3(90.0, 0.0, 0.0), _mat_brass)
		# Gleaming yellow brass rim seated cleanly at rear face
		_add_cyl(bullet, "BrassRim", 0.0057, 0.0057, 0.0016, 18, Vector3(0.0, 0.0, CYLINDER_LENGTH * 0.5 + 0.0008), Vector3(90.0, 0.0, 0.0), _mat_brass)
		# Center primer dot on rear brass face
		_add_cyl(bullet, "Primer", 0.0023, 0.0023, 0.0019, 12, Vector3(0.0, 0.0, CYLINDER_LENGTH * 0.5 + 0.0009), Vector3(90.0, 0.0, 0.0), _mat_primer)
		# Copper-jacketed bullet nose seated just inside front bore
		_add_cyl(bullet, "BulletNose", 0.0022, 0.0049, 0.009, 14, Vector3(0.0, 0.0, -CYLINDER_LENGTH * 0.5 + 0.004), Vector3(90.0, 0.0, 0.0), _mat_copper_tip)

		_bullet_nodes.append(bullet)


func _build_hammer(parent: Node3D) -> void:
	_add_box(parent, "HammerBody", Vector3(0.0075, 0.025, 0.013), Vector3(0.0, 0.012, 0.004), Vector3(-16.0, 0.0, 0.0), _mat_steel_bright)
	_add_box(parent, "HammerNose", Vector3(0.0042, 0.0065, 0.009), Vector3(0.0, 0.014, -0.005), Vector3(8.0, 0.0, 0.0), _mat_steel_bright)
	_add_box(parent, "HammerSpur", Vector3(0.0085, 0.0055, 0.017), Vector3(0.0, 0.026, 0.013), Vector3(24.0, 0.0, 0.0), _mat_steel_bright)
	_add_box(parent, "HammerKnurl", Vector3(0.0090, 0.0022, 0.008), Vector3(0.0, 0.0295, 0.015), Vector3(24.0, 0.0, 0.0), _mat_gunmetal_dark)


func _build_trigger(parent: Node3D) -> void:
	_add_box(parent, "TriggerUpper", Vector3(0.005, 0.015, 0.0045), Vector3(0.0, -0.008, -0.001), Vector3(-12.0, 0.0, 0.0), _mat_steel_bright)
	_add_box(parent, "TriggerTip", Vector3(0.005, 0.010, 0.0045), Vector3(0.0, -0.017, -0.005), Vector3(26.0, 0.0, 0.0), _mat_steel_bright)


func _build_muzzle_fx() -> void:
	_muzzle_point = Node3D.new()
	_muzzle_point.name = "MuzzlePoint"
	_muzzle_point.position = Vector3(0.0, 0.0275, -0.198)
	add_child(_muzzle_point)

	# Instant bright muzzle flash OmniLight3D (off until live shot)
	_muzzle_flash_light = OmniLight3D.new()
	_muzzle_flash_light.name = "MuzzleFlashLight"
	_muzzle_flash_light.light_color = Color(1.0, 0.76, 0.35)
	_muzzle_flash_light.light_energy = 0.0
	_muzzle_flash_light.omni_range = 4.5
	_muzzle_flash_light.shadow_enabled = false
	_muzzle_point.add_child(_muzzle_flash_light)

	# Prominent glowing muzzle flame starburst (visible 0.18-0.22s on live shot)
	_muzzle_flash_mesh = MeshInstance3D.new()
	_muzzle_flash_mesh.name = "MuzzleFlashCore"
	var cone := CylinderMesh.new()
	cone.top_radius = 0.008
	cone.bottom_radius = 0.055
	cone.height = 0.15
	cone.radial_segments = 12
	_muzzle_flash_mesh.mesh = cone
	_muzzle_flash_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_muzzle_flash_mesh.position = Vector3(0.0, 0.0, -0.075)
	var flash_mat := StandardMaterial3D.new()
	flash_mat.albedo_color = Color(1.0, 0.94, 0.68)
	flash_mat.emission_enabled = true
	flash_mat.emission = Color(1.0, 0.72, 0.22)
	flash_mat.emission_energy_multiplier = 10.0
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_muzzle_flash_mesh.material_override = flash_mat
	_muzzle_flash_mesh.visible = false
	_muzzle_flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_point.add_child(_muzzle_flash_mesh)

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

	# Hot orange-gold muzzle spark burst
	_muzzle_sparks = GPUParticles3D.new()
	_muzzle_sparks.name = "MuzzleSparks"
	_muzzle_sparks.amount = 22
	_muzzle_sparks.lifetime = 0.32
	_muzzle_sparks.one_shot = true
	_muzzle_sparks.explosiveness = 0.96
	_muzzle_sparks.emitting = false
	_muzzle_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var spark_proc := ParticleProcessMaterial.new()
	spark_proc.direction = Vector3(0.0, 0.05, -1.0)
	spark_proc.spread = 38.0
	spark_proc.gravity = Vector3(0.0, -3.5, 0.0)
	spark_proc.initial_velocity_min = 1.6
	spark_proc.initial_velocity_max = 4.2
	spark_proc.scale_min = 0.6
	spark_proc.scale_max = 1.4
	spark_proc.color = Color(1.0, 0.78, 0.28, 1.0)
	_muzzle_sparks.process_material = spark_proc

	var spark_mat := StandardMaterial3D.new()
	spark_mat.albedo_color = Color(1.0, 0.85, 0.38)
	spark_mat.emission_enabled = true
	spark_mat.emission = Color(1.0, 0.68, 0.18)
	spark_mat.emission_energy_multiplier = 6.0
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES

	var spark_quad := QuadMesh.new()
	spark_quad.size = Vector2(0.016, 0.016)
	spark_quad.material = spark_mat
	_muzzle_sparks.draw_pass_1 = spark_quad
	_muzzle_point.add_child(_muzzle_sparks)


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

	_add_cyl(shell, "Casing", 0.0049, 0.0050, CYLINDER_LENGTH * 0.80, 10, Vector3.ZERO, Vector3(90.0, 0.0, 0.0), _mat_brass)
	_add_cyl(shell, "Rim", 0.0057, 0.0057, 0.0018, 10, Vector3(0.0, 0.0, CYLINDER_LENGTH * 0.40), Vector3(90.0, 0.0, 0.0), _mat_brass)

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
	if _muzzle_flash_light and _muzzle_flash_mesh:
		_muzzle_flash_mesh.visible = true
		_muzzle_flash_mesh.scale = Vector3.ONE * 1.45
		_muzzle_flash_light.light_energy = 32.0
		var flash_tw := create_tween()
		flash_tw.tween_interval(0.06)
		flash_tw.set_parallel(true)
		flash_tw.tween_property(_muzzle_flash_light, "light_energy", 0.0, 0.18) \
			.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		flash_tw.tween_property(_muzzle_flash_mesh, "scale", Vector3.ONE * 0.15, 0.15) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		flash_tw.chain().tween_callback(func() -> void:
			_muzzle_flash_mesh.visible = false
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
