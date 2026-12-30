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
@export var coat_color: Color = Color(0.11, 0.10, 0.12)
@export var accent_color: Color = Color(0.58, 0.14, 0.14)
@export var phase_offset: float = 0.0

var _torso_pivot: Node3D
var _head_pivot: Node3D
var _left_hand_pivot: Node3D
var _right_hand_pivot: Node3D
var _time: float = 0.0
var _base_torso_y: float = 0.0
var _base_right_hand_y: float = 0.0


func _ready() -> void:
	_time = phase_offset
	_build_character()


func _process(delta: float) -> void:
	_time += delta
	# Calm, eerie breathing on TorsoPivot
	if _torso_pivot:
		var breath: float = sin(_time * 1.45)
		_torso_pivot.position.y = _base_torso_y + breath * 0.008
		_torso_pivot.rotation.x = deg_to_rad(2.5 + breath * 1.1)

	# Subtle watchful head glance toward center revolver and neighboring seats
	if _head_pivot:
		var yaw: float = sin(_time * 0.55) * 10.0 + sin(_time * 0.23) * 6.0
		var pitch: float = -8.0 + cos(_time * 0.72) * 2.5
		_head_pivot.rotation_degrees = Vector3(pitch, yaw, sin(_time * 0.4) * 1.8)

	# Occasional nervous right-hand tap on the table edge
	if _right_hand_pivot:
		var tap_wave: float = maxf(0.0, sin(_time * 4.2) - 0.72) * 3.5
		var gate: float = 1.0 if sin(_time * 0.48) > 0.35 else 0.0
		_right_hand_pivot.position.y = _base_right_hand_y + tap_wave * gate * 0.012
		_right_hand_pivot.rotation_degrees.x = -tap_wave * gate * 8.0


func _make_mat(color: Color, roughness: float = 0.75, metallic: float = 0.05, emission: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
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
	var mat_coat := _make_mat(coat_color, 0.82, 0.04)
	var mat_shirt := _make_mat(Color(0.76, 0.72, 0.66), 0.75, 0.0)
	var mat_accent := _make_mat(accent_color, 0.58, 0.08)
	var mat_skin := _make_mat(Color(0.58, 0.50, 0.44), 0.68, 0.02)
	var mat_glove := _make_mat(Color(0.10, 0.085, 0.08), 0.52, 0.12)
	var mat_hat := _make_mat(coat_color.darkened(0.25), 0.85, 0.04)
	var mat_brass := _make_mat(Color(0.82, 0.64, 0.28), 0.25, 0.90)
	var mat_eye := _make_mat(Color(0.95, 0.82, 0.62), 0.2, 0.0, Color(0.95, 0.74, 0.45), 0.65)
	var mat_mask := _make_mat(Color(0.86, 0.82, 0.74), 0.36, 0.12)
	var mat_glass := _make_mat(Color(0.85, 0.48, 0.16), 0.15, 0.25, Color(0.85, 0.45, 0.15), 0.35)

	# Character local origin is on the floor at the stool center, facing -Z (toward table center)
	# Seated pelvis/lower coat resting on stool (stool seat height ~0.58m)
	var seat_block := CylinderMesh.new()
	seat_block.top_radius = 0.19
	seat_block.bottom_radius = 0.21
	seat_block.height = 0.22
	seat_block.radial_segments = 16
	_add_mesh(self, "SeatedBase", seat_block, Vector3(0.0, 0.67, 0.02), Vector3.ZERO, mat_coat)

	# Torso pivot
	_torso_pivot = Node3D.new()
	_torso_pivot.name = "TorsoPivot"
	_torso_pivot.position = Vector3(0.0, 0.76, 0.0)
	_base_torso_y = _torso_pivot.position.y
	add_child(_torso_pivot)

	# Main Noir coat torso
	var torso_mesh := CylinderMesh.new()
	torso_mesh.top_radius = 0.22
	torso_mesh.bottom_radius = 0.17
	torso_mesh.height = 0.46
	torso_mesh.radial_segments = 16
	_add_mesh(_torso_pivot, "TorsoCoat", torso_mesh, Vector3(0.0, 0.22, 0.0), Vector3.ZERO, mat_coat)

	# Structured shoulders
	var shoulder_mesh := CapsuleMesh.new()
	shoulder_mesh.radius = 0.095
	shoulder_mesh.height = 0.48
	shoulder_mesh.radial_segments = 12
	_add_mesh(_torso_pivot, "Shoulders", shoulder_mesh, Vector3(0.0, 0.40, 0.0), Vector3(0.0, 0.0, 90.0), mat_coat)

	# Shirt front & Noir tie
	var shirt_mesh := BoxMesh.new()
	shirt_mesh.size = Vector3(0.11, 0.24, 0.04)
	_add_mesh(_torso_pivot, "ShirtFront", shirt_mesh, Vector3(0.0, 0.31, -0.175), Vector3(8.0, 0.0, 0.0), mat_shirt)

	var tie_mesh := BoxMesh.new()
	tie_mesh.size = Vector3(0.036, 0.22, 0.02)
	_add_mesh(_torso_pivot, "Tie", tie_mesh, Vector3(0.0, 0.29, -0.195), Vector3(8.0, 0.0, 0.0), mat_accent)

	# High Noir lapels
	var lapel_mesh := BoxMesh.new()
	lapel_mesh.size = Vector3(0.055, 0.24, 0.045)
	_add_mesh(_torso_pivot, "LapelLeft", lapel_mesh, Vector3(-0.075, 0.32, -0.175), Vector3(6.0, 14.0, -10.0), mat_coat)
	_add_mesh(_torso_pivot, "LapelRight", lapel_mesh, Vector3(0.075, 0.32, -0.175), Vector3(6.0, -14.0, 10.0), mat_coat)

	# Neck
	var neck_mesh := CylinderMesh.new()
	neck_mesh.top_radius = 0.056
	neck_mesh.bottom_radius = 0.064
	neck_mesh.height = 0.11
	neck_mesh.radial_segments = 12
	_add_mesh(_torso_pivot, "Neck", neck_mesh, Vector3(0.0, 0.48, -0.01), Vector3.ZERO, mat_skin)

	# Head pivot
	_head_pivot = Node3D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = Vector3(0.0, 0.54, -0.015)
	_torso_pivot.add_child(_head_pivot)

	# Stylized sculpted Noir head
	var head_mesh := CapsuleMesh.new()
	head_mesh.radius = 0.105
	head_mesh.height = 0.25
	head_mesh.radial_segments = 16
	_add_mesh(_head_pivot, "HeadMesh", head_mesh, Vector3(0.0, 0.10, 0.0), Vector3.ZERO, mat_skin)

	# Nose ridge
	var nose_mesh := BoxMesh.new()
	nose_mesh.size = Vector3(0.022, 0.042, 0.032)
	_add_mesh(_head_pivot, "Nose", nose_mesh, Vector3(0.0, 0.095, -0.104), Vector3(-12.0, 0.0, 0.0), mat_skin)

	# Subtle shadowed brow + faint warm-lit eyes
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.012
	eye_mesh.height = 0.018
	_add_mesh(_head_pivot, "EyeLeft", eye_mesh, Vector3(-0.036, 0.118, -0.096), Vector3.ZERO, mat_eye)
	_add_mesh(_head_pivot, "EyeRight", eye_mesh, Vector3(0.036, 0.118, -0.096), Vector3.ZERO, mat_eye)

	# Style-specific Noir headgear & accessories
	match style:
		Style.FEDORA_DETECTIVE:
			var brim := CylinderMesh.new()
			brim.top_radius = 0.195
			brim.bottom_radius = 0.205
			brim.height = 0.014
			brim.radial_segments = 24
			_add_mesh(_head_pivot, "FedoraBrim", brim, Vector3(0.0, 0.185, -0.01), Vector3(8.0, 0.0, -3.0), mat_hat)
			var crown := CylinderMesh.new()
			crown.top_radius = 0.098
			crown.bottom_radius = 0.118
			crown.height = 0.115
			crown.radial_segments = 20
			_add_mesh(_head_pivot, "FedoraCrown", crown, Vector3(0.0, 0.24, -0.005), Vector3(8.0, 0.0, -3.0), mat_hat)
			var ribbon := CylinderMesh.new()
			ribbon.top_radius = 0.119
			ribbon.bottom_radius = 0.121
			ribbon.height = 0.022
			ribbon.radial_segments = 20
			_add_mesh(_head_pivot, "FedoraRibbon", ribbon, Vector3(0.0, 0.198, -0.008), Vector3(8.0, 0.0, -3.0), mat_accent)

		Style.MASQUERADE_MASK:
			var mask_bar := BoxMesh.new()
			mask_bar.size = Vector3(0.175, 0.068, 0.048)
			_add_mesh(_head_pivot, "NoirMask", mask_bar, Vector3(0.0, 0.118, -0.088), Vector3.ZERO, mat_mask)
			var mask_trim := BoxMesh.new()
			mask_trim.size = Vector3(0.182, 0.010, 0.052)
			_add_mesh(_head_pivot, "MaskTrim", mask_trim, Vector3(0.0, 0.150, -0.088), Vector3.ZERO, mat_brass)
			var hair := SphereMesh.new()
			hair.radius = 0.112
			hair.height = 0.16
			_add_mesh(_head_pivot, "SlickHair", hair, Vector3(0.0, 0.165, 0.012), Vector3.ZERO, mat_hat)

		Style.FLATCAP_GLASSES:
			var cap_top := CylinderMesh.new()
			cap_top.top_radius = 0.135
			cap_top.bottom_radius = 0.118
			cap_top.height = 0.065
			cap_top.radial_segments = 20
			_add_mesh(_head_pivot, "FlatCapTop", cap_top, Vector3(0.0, 0.215, -0.012), Vector3(12.0, 0.0, 0.0), mat_hat)
			var visor := BoxMesh.new()
			visor.size = Vector3(0.14, 0.012, 0.085)
			_add_mesh(_head_pivot, "FlatCapVisor", visor, Vector3(0.0, 0.182, -0.105), Vector3(16.0, 0.0, 0.0), mat_hat)
			# Round tinted Noir glasses
			var lens := CylinderMesh.new()
			lens.top_radius = 0.028
			lens.bottom_radius = 0.028
			lens.height = 0.008
			lens.radial_segments = 16
			_add_mesh(_head_pivot, "LensLeft", lens, Vector3(-0.042, 0.116, -0.106), Vector3(90.0, 0.0, 0.0), mat_glass)
			_add_mesh(_head_pivot, "LensRight", lens, Vector3(0.042, 0.116, -0.106), Vector3(90.0, 0.0, 0.0), mat_glass)
			var bridge := BoxMesh.new()
			bridge.size = Vector3(0.032, 0.006, 0.006)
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
			# Brass monocle on right eye
			var monocle := CylinderMesh.new()
			monocle.top_radius = 0.027
			monocle.bottom_radius = 0.027
			monocle.height = 0.006
			monocle.radial_segments = 16
			_add_mesh(_head_pivot, "Monocle", monocle, Vector3(0.038, 0.118, -0.108), Vector3(90.0, 0.0, 0.0), mat_brass)

	# Simple detached stylized Hands resting on the round table edge (table top is at y=0.82m)
	var hands_root := Node3D.new()
	hands_root.name = "HandsRoot"
	add_child(hands_root)

	_left_hand_pivot = _build_table_hand("LeftHandPivot", Vector3(-0.22, 0.845, -0.42), Vector3(0.0, -14.0, 0.0), mat_glove, mat_coat)
	hands_root.add_child(_left_hand_pivot)

	_right_hand_pivot = _build_table_hand("RightHandPivot", Vector3(0.22, 0.845, -0.42), Vector3(0.0, 14.0, 0.0), mat_glove, mat_coat)
	_base_right_hand_y = _right_hand_pivot.position.y
	hands_root.add_child(_right_hand_pivot)


func _build_table_hand(node_name: String, pos: Vector3, rot_deg: Vector3, mat_glove: Material, mat_coat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = pos
	pivot.rotation_degrees = rot_deg

	# Short coat cuff resting at table edge
	var cuff := CylinderMesh.new()
	cuff.top_radius = 0.044
	cuff.bottom_radius = 0.048
	cuff.height = 0.10
	cuff.radial_segments = 12
	_add_mesh(pivot, "Cuff", cuff, Vector3(0.0, 0.005, 0.07), Vector3(90.0, 0.0, 0.0), mat_coat)

	# Stylized gloved palm
	var palm := BoxMesh.new()
	palm.size = Vector3(0.078, 0.026, 0.095)
	_add_mesh(pivot, "Palm", palm, Vector3(0.0, 0.0, -0.02), Vector3.ZERO, mat_glove)

	# Tapered fingers block resting forward
	var fingers := BoxMesh.new()
	fingers.size = Vector3(0.070, 0.020, 0.068)
	_add_mesh(pivot, "Fingers", fingers, Vector3(0.0, -0.003, -0.088), Vector3(4.0, 0.0, 0.0), mat_glove)

	return pivot
