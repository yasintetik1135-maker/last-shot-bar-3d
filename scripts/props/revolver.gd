extends Node3D
class_name Revolver3D

signal spin_started
signal spin_finished(active_chamber: int, is_loaded: bool)

const CHAMBER_COUNT: int = 6
const CHAMBER_STEP_RAD: float = TAU / float(CHAMBER_COUNT)
const CHAMBER_RING_RADIUS: float = 0.0155
const CYLINDER_RADIUS: float = 0.0285
const CYLINDER_LENGTH: float = 0.056

@export var loaded_chambers: Array[int] = [0]
@export var heroic_scale: float = 1.38

var current_chamber: int = 0
var is_spinning: bool = false

var _frame: Node3D
var _barrel: Node3D
var _grip: Node3D
var _cylinder_pivot: Node3D
var _hammer_pivot: Node3D
var _trigger_pivot: Node3D
var _bullet_nodes: Array[Node3D] = []

var _mat_gunmetal: StandardMaterial3D
var _mat_steel_bright: StandardMaterial3D
var _mat_dark_bore: StandardMaterial3D
var _mat_wood_grip: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_primer: StandardMaterial3D
var _mat_copper_tip: StandardMaterial3D

var _spin_tween: Tween
var _rest_position: Vector3
var _rest_rotation: Vector3


func _ready() -> void:
	scale = Vector3.ONE * heroic_scale
	_create_materials()
	_build_revolver_hierarchy()
	_refresh_loaded_visuals()
	_rest_position = position
	_rest_rotation = rotation


func _create_materials() -> void:
	var metal_noise := FastNoiseLite.new()
	metal_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	metal_noise.frequency = 0.08
	var metal_tex := NoiseTexture2D.new()
	metal_tex.width = 128
	metal_tex.height = 128
	metal_tex.seamless = true
	metal_tex.noise = metal_noise
	metal_tex.as_normal_map = true
	metal_tex.bump_strength = 1.4

	_mat_gunmetal = StandardMaterial3D.new()
	_mat_gunmetal.albedo_color = Color(0.11, 0.12, 0.145)
	_mat_gunmetal.metallic = 0.92
	_mat_gunmetal.roughness = 0.28
	_mat_gunmetal.normal_enabled = true
	_mat_gunmetal.normal_texture = metal_tex
	_mat_gunmetal.normal_scale = 0.25

	_mat_steel_bright = StandardMaterial3D.new()
	_mat_steel_bright.albedo_color = Color(0.32, 0.34, 0.38)
	_mat_steel_bright.metallic = 0.95
	_mat_steel_bright.roughness = 0.22

	_mat_dark_bore = StandardMaterial3D.new()
	_mat_dark_bore.albedo_color = Color(0.018, 0.016, 0.016)
	_mat_dark_bore.metallic = 0.35
	_mat_dark_bore.roughness = 0.85

	var wood_noise := FastNoiseLite.new()
	wood_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	wood_noise.frequency = 0.06
	wood_noise.fractal_octaves = 3
	var wood_grad := Gradient.new()
	wood_grad.offsets = PackedFloat32Array([0.0, 0.45, 0.78, 1.0])
	wood_grad.colors = PackedColorArray([
		Color(0.14, 0.065, 0.032),
		Color(0.24, 0.115, 0.055),
		Color(0.18, 0.085, 0.04),
		Color(0.29, 0.145, 0.072),
	])
	var wood_tex := NoiseTexture2D.new()
	wood_tex.width = 128
	wood_tex.height = 128
	wood_tex.seamless = true
	wood_tex.noise = wood_noise
	wood_tex.color_ramp = wood_grad

	_mat_wood_grip = StandardMaterial3D.new()
	_mat_wood_grip.albedo_texture = wood_tex
	_mat_wood_grip.metallic = 0.04
	_mat_wood_grip.roughness = 0.48

	_mat_brass = StandardMaterial3D.new()
	_mat_brass.albedo_color = Color(0.88, 0.68, 0.24)
	_mat_brass.metallic = 0.94
	_mat_brass.roughness = 0.20

	_mat_primer = StandardMaterial3D.new()
	_mat_primer.albedo_color = Color(0.76, 0.50, 0.30)
	_mat_primer.metallic = 0.90
	_mat_primer.roughness = 0.26

	_mat_copper_tip = StandardMaterial3D.new()
	_mat_copper_tip.albedo_color = Color(0.72, 0.42, 0.22)
	_mat_copper_tip.metallic = 0.85
	_mat_copper_tip.roughness = 0.32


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
	_build_grip(_grip)

	_cylinder_pivot = Node3D.new()
	_cylinder_pivot.name = "CylinderPivot"
	_cylinder_pivot.position = Vector3(0.0, 0.012, -0.010)
	add_child(_cylinder_pivot)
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
	_add_box(parent, "TopStrap", Vector3(0.020, 0.0085, 0.072), Vector3(0.0, 0.045, -0.006), Vector3.ZERO, _mat_gunmetal)
	# Rear sight notch blocks
	_add_box(parent, "RearSightLeft", Vector3(0.005, 0.005, 0.012), Vector3(-0.006, 0.051, 0.022), Vector3.ZERO, _mat_gunmetal)
	_add_box(parent, "RearSightRight", Vector3(0.005, 0.005, 0.012), Vector3(0.006, 0.051, 0.022), Vector3.ZERO, _mat_gunmetal)
	# Bottom frame under cylinder
	_add_box(parent, "BottomFrame", Vector3(0.020, 0.014, 0.068), Vector3(0.0, -0.021, -0.006), Vector3.ZERO, _mat_gunmetal)
	# Front frame bridge (barrel mount)
	_add_box(parent, "FrontBridge", Vector3(0.022, 0.066, 0.016), Vector3(0.0, 0.012, -0.046), Vector3.ZERO, _mat_gunmetal)
	# Rear receiver body & recoil shield
	_add_box(parent, "ReceiverRear", Vector3(0.024, 0.064, 0.032), Vector3(0.0, 0.008, 0.034), Vector3.ZERO, _mat_gunmetal)
	# Circular recoil shield flare behind cylinder
	_add_cyl(parent, "RecoilShield", 0.0285, 0.0285, 0.008, 24, Vector3(0.0, 0.012, 0.022), Vector3(90.0, 0.0, 0.0), _mat_gunmetal)
	# Firing pin bushing
	_add_cyl(parent, "FiringPinBushing", 0.004, 0.004, 0.009, 12, Vector3(0.0, 0.0275, 0.022), Vector3(90.0, 0.0, 0.0), _mat_steel_bright)
	# Cylinder release thumb latch (left side)
	_add_box(parent, "CylinderLatch", Vector3(0.005, 0.011, 0.016), Vector3(-0.014, 0.018, 0.034), Vector3.ZERO, _mat_steel_bright)
	# Crane / Yoke hinge under left side of cylinder
	_add_cyl(parent, "CraneHinge", 0.006, 0.006, 0.022, 12, Vector3(-0.011, -0.014, -0.035), Vector3(90.0, 0.0, 0.0), _mat_steel_bright)
	# Trigger guard loop
	_add_box(parent, "TriggerGuardBottom", Vector3(0.011, 0.0045, 0.040), Vector3(0.0, -0.047, 0.008), Vector3.ZERO, _mat_gunmetal)
	_add_box(parent, "TriggerGuardFront", Vector3(0.011, 0.028, 0.0045), Vector3(0.0, -0.035, -0.014), Vector3(-18.0, 0.0, 0.0), _mat_gunmetal)
	_add_box(parent, "TriggerGuardRear", Vector3(0.011, 0.026, 0.0045), Vector3(0.0, -0.035, 0.029), Vector3(22.0, 0.0, 0.0), _mat_gunmetal)
	# Sideplate decorative screws
	_add_cyl(parent, "SideScrew1", 0.0028, 0.0028, 0.026, 10, Vector3(0.0, 0.002, 0.032), Vector3(0.0, 0.0, 90.0), _mat_steel_bright)
	_add_cyl(parent, "SideScrew2", 0.0025, 0.0025, 0.026, 10, Vector3(0.0, -0.012, 0.042), Vector3(0.0, 0.0, 90.0), _mat_steel_bright)


func _build_barrel(parent: Node3D) -> void:
	# Main heavy barrel (aligned with -Z, centered at Y=0.0275 where top chamber aligns)
	_add_cyl(parent, "BarrelTube", 0.0125, 0.0135, 0.135, 16, Vector3(0.0, 0.0275, -0.118), Vector3(90.0, 0.0, 0.0), _mat_gunmetal)
	# Muzzle crown chamfer ring
	_add_cyl(parent, "MuzzleCrown", 0.0115, 0.0126, 0.005, 16, Vector3(0.0, 0.0275, -0.186), Vector3(90.0, 0.0, 0.0), _mat_steel_bright)
	# Deep dark muzzle bore
	_add_cyl(parent, "MuzzleBore", 0.0062, 0.0062, 0.014, 14, Vector3(0.0, 0.0275, -0.183), Vector3(90.0, 0.0, 0.0), _mat_dark_bore)
	# Full-length ventilated top rib
	_add_box(parent, "TopRib", Vector3(0.011, 0.007, 0.132), Vector3(0.0, 0.043, -0.116), Vector3.ZERO, _mat_gunmetal)
	for i in range(4):
		var z_vent: float = -0.072 - float(i) * 0.026
		_add_box(parent, "RibVent_%d" % i, Vector3(0.0122, 0.004, 0.014), Vector3(0.0, 0.039, z_vent), Vector3.ZERO, _mat_dark_bore)
	# Under-barrel lug & ejector rod shroud
	_add_box(parent, "UnderLug", Vector3(0.013, 0.017, 0.110), Vector3(0.0, 0.012, -0.106), Vector3.ZERO, _mat_gunmetal)
	# Ejector rod + knurled tip
	_add_cyl(parent, "EjectorRod", 0.0036, 0.0036, 0.088, 12, Vector3(0.0, 0.011, -0.095), Vector3(90.0, 0.0, 0.0), _mat_steel_bright)
	_add_cyl(parent, "EjectorTip", 0.0052, 0.0052, 0.010, 12, Vector3(0.0, 0.011, -0.141), Vector3(90.0, 0.0, 0.0), _mat_steel_bright)
	# Ramped front sight + warm brass bead
	_add_box(parent, "FrontSightBase", Vector3(0.005, 0.012, 0.022), Vector3(0.0, 0.050, -0.172), Vector3(-14.0, 0.0, 0.0), _mat_gunmetal)
	_add_box(parent, "FrontSightBead", Vector3(0.0054, 0.0045, 0.0045), Vector3(0.0, 0.054, -0.163), Vector3.ZERO, _mat_brass)


func _build_grip(parent: Node3D) -> void:
	var grip_pivot := Node3D.new()
	grip_pivot.name = "GripAnglePivot"
	grip_pivot.position = Vector3(0.0, -0.018, 0.054)
	grip_pivot.rotation_degrees = Vector3(-28.0, 0.0, 0.0)
	parent.add_child(grip_pivot)

	# Steel inner grip frame / backstrap
	_add_box(grip_pivot, "Backstrap", Vector3(0.018, 0.096, 0.030), Vector3(0.0, -0.044, 0.014), Vector3.ZERO, _mat_gunmetal)
	# Left & Right walnut wooden grip scales
	_add_box(grip_pivot, "WoodScaleLeft", Vector3(0.009, 0.092, 0.036), Vector3(-0.011, -0.046, 0.014), Vector3(0.0, 0.0, 3.5), _mat_wood_grip)
	_add_box(grip_pivot, "WoodScaleRight", Vector3(0.009, 0.092, 0.036), Vector3(0.011, -0.046, 0.014), Vector3(0.0, 0.0, -3.5), _mat_wood_grip)
	# Flared lower walnut grip swell
	_add_box(grip_pivot, "WoodSwellBottom", Vector3(0.030, 0.026, 0.042), Vector3(0.0, -0.082, 0.018), Vector3(6.0, 0.0, 0.0), _mat_wood_grip)
	# Steel butt cap + lanyard ring nub
	_add_box(grip_pivot, "ButtCap", Vector3(0.028, 0.007, 0.040), Vector3(0.0, -0.097, 0.020), Vector3(6.0, 0.0, 0.0), _mat_gunmetal)
	# Brass grip medallions
	_add_cyl(grip_pivot, "BrassMedallionL", 0.0055, 0.0055, 0.003, 14, Vector3(-0.016, -0.036, 0.014), Vector3(0.0, 0.0, 90.0), _mat_brass)
	_add_cyl(grip_pivot, "BrassMedallionR", 0.0055, 0.0055, 0.003, 14, Vector3(0.016, -0.036, 0.014), Vector3(0.0, 0.0, 90.0), _mat_brass)


func _build_cylinder(parent: Node3D) -> void:
	# Main blued-steel cylinder body
	_add_cyl(parent, "CylinderBody", CYLINDER_RADIUS, CYLINDER_RADIUS, CYLINDER_LENGTH, 36, Vector3.ZERO, Vector3(90.0, 0.0, 0.0), _mat_gunmetal)
	# Subtle polished chamfer rings on front and rear rims
	_add_cyl(parent, "CylinderRimFront", CYLINDER_RADIUS - 0.001, CYLINDER_RADIUS, 0.003, 36, Vector3(0.0, 0.0, -CYLINDER_LENGTH * 0.5 + 0.0015), Vector3(90.0, 0.0, 0.0), _mat_steel_bright)
	_add_cyl(parent, "CylinderRimRear", CYLINDER_RADIUS, CYLINDER_RADIUS - 0.001, 0.003, 36, Vector3(0.0, 0.0, CYLINDER_LENGTH * 0.5 - 0.0015), Vector3(90.0, 0.0, 0.0), _mat_steel_bright)
	# Center extractor star & arbor rod
	_add_cyl(parent, "CenterArbor", 0.0048, 0.0048, CYLINDER_LENGTH + 0.008, 12, Vector3.ZERO, Vector3(90.0, 0.0, 0.0), _mat_steel_bright)

	_bullet_nodes.clear()
	for i in range(CHAMBER_COUNT):
		var angle: float = float(i) * CHAMBER_STEP_RAD
		# Chamber 0 sits at top (12 o'clock: x=0, y=+R)
		var cx: float = sin(angle) * CHAMBER_RING_RADIUS
		var cy: float = cos(angle) * CHAMBER_RING_RADIUS

		# Outer decorative flute between chambers (offset by 30 deg)
		var flute_angle: float = angle + CHAMBER_STEP_RAD * 0.5
		var fx: float = sin(flute_angle) * (CYLINDER_RADIUS - 0.0005)
		var fy: float = cos(flute_angle) * (CYLINDER_RADIUS - 0.0005)
		_add_cyl(parent, "Flute_%d" % i, 0.0058, 0.0058, CYLINDER_LENGTH * 0.72, 10, Vector3(fx, fy, -0.002), Vector3(90.0, 0.0, 0.0), _mat_dark_bore)

		# Deep bored chamber opening visible on BOTH front and rear faces
		var chamber_root := Node3D.new()
		chamber_root.name = "Chamber_%d" % i
		chamber_root.position = Vector3(cx, cy, 0.0)
		parent.add_child(chamber_root)

		# Metallic chamber rim bevel
		_add_cyl(chamber_root, "ChamberRimRear", 0.0064, 0.0064, 0.0014, 16, Vector3(0.0, 0.0, CYLINDER_LENGTH * 0.5 + 0.0002), Vector3(90.0, 0.0, 0.0), _mat_steel_bright)
		_add_cyl(chamber_root, "ChamberRimFront", 0.0064, 0.0064, 0.0014, 16, Vector3(0.0, 0.0, -CYLINDER_LENGTH * 0.5 - 0.0002), Vector3(90.0, 0.0, 0.0), _mat_steel_bright)
		# Dark recessed bore hole
		_add_cyl(chamber_root, "ChamberBore", 0.0056, 0.0056, CYLINDER_LENGTH + 0.0022, 16, Vector3.ZERO, Vector3(90.0, 0.0, 0.0), _mat_dark_bore)

		# Brass cartridge (shown when chamber is loaded)
		var bullet := Node3D.new()
		bullet.name = "BrassCartridge_%d" % i
		chamber_root.add_child(bullet)
		# Gleaming brass rim at rear face
		_add_cyl(bullet, "BrassRim", 0.0062, 0.0062, 0.0026, 18, Vector3(0.0, 0.0, CYLINDER_LENGTH * 0.5 + 0.0012), Vector3(90.0, 0.0, 0.0), _mat_brass)
		# Center primer dot on rear face
		_add_cyl(bullet, "Primer", 0.0026, 0.0026, 0.0030, 12, Vector3(0.0, 0.0, CYLINDER_LENGTH * 0.5 + 0.0014), Vector3(90.0, 0.0, 0.0), _mat_primer)
		# Brass casing body inside chamber
		_add_cyl(bullet, "BrassCase", 0.0053, 0.0053, CYLINDER_LENGTH * 0.86, 14, Vector3(0.0, 0.0, 0.003), Vector3(90.0, 0.0, 0.0), _mat_brass)
		# Copper-jacketed bullet nose slightly recessed at front face
		_add_cyl(bullet, "BulletNose", 0.0024, 0.0051, 0.011, 14, Vector3(0.0, 0.0, -CYLINDER_LENGTH * 0.5 + 0.006), Vector3(90.0, 0.0, 0.0), _mat_copper_tip)

		_bullet_nodes.append(bullet)


func _build_hammer(parent: Node3D) -> void:
	_add_box(parent, "HammerBody", Vector3(0.008, 0.026, 0.014), Vector3(0.0, 0.012, 0.004), Vector3(-16.0, 0.0, 0.0), _mat_steel_bright)
	_add_box(parent, "HammerSpur", Vector3(0.009, 0.006, 0.018), Vector3(0.0, 0.027, 0.014), Vector3(24.0, 0.0, 0.0), _mat_steel_bright)


func _build_trigger(parent: Node3D) -> void:
	_add_box(parent, "TriggerUpper", Vector3(0.0055, 0.016, 0.005), Vector3(0.0, -0.008, -0.001), Vector3(-12.0, 0.0, 0.0), _mat_steel_bright)
	_add_box(parent, "TriggerTip", Vector3(0.0055, 0.011, 0.005), Vector3(0.0, -0.018, -0.005), Vector3(26.0, 0.0, 0.0), _mat_steel_bright)


func _refresh_loaded_visuals() -> void:
	for i in range(_bullet_nodes.size()):
		_bullet_nodes[i].visible = loaded_chambers.has(i)


func set_loaded_chambers(chambers: Array[int]) -> void:
	loaded_chambers = chambers.duplicate()
	_refresh_loaded_visuals()


func spin_cylinder(extra_full_turns: int = 3) -> void:
	if is_spinning:
		return
	is_spinning = true
	spin_started.emit()

	var target_chamber: int = randi() % CHAMBER_COUNT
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

	# Smoothly spin the 6-chamber cylinder with realistic friction deceleration
	_spin_tween.tween_property(_cylinder_pivot, "rotation:z", end_z, 1.45) \
		.set_trans(Tween.TRANS_QUART) \
		.set_ease(Tween.EASE_OUT)

	# Subtle dramatic hammer cock & settle + gentle micro-lift of the revolver
	_spin_tween.tween_property(_hammer_pivot, "rotation_degrees:x", -34.0, 0.22) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_spin_tween.tween_property(_hammer_pivot, "rotation_degrees:x", 0.0, 0.18) \
		.set_delay(1.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_spin_tween.tween_property(_trigger_pivot, "rotation_degrees:x", 18.0, 0.15) \
		.set_delay(1.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_spin_tween.tween_property(_trigger_pivot, "rotation_degrees:x", 0.0, 0.20) \
		.set_delay(1.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

	_spin_tween.chain().tween_callback(func() -> void:
		current_chamber = target_chamber
		_cylinder_pivot.rotation.z = fposmod(_cylinder_pivot.rotation.z, TAU)
		is_spinning = false
		spin_finished.emit(current_chamber, loaded_chambers.has(current_chamber))
	)
