extends Node3D

@onready var bar_scene: BarScene = $BarScene
@onready var table_camera: TableCamera = $TableCamera
@onready var main_hud: MainHUD = $MainHUD


func _ready() -> void:
	Engine.max_fps = 60

	if main_hud:
		main_hud.test_cylinder_pressed.connect(_on_test_cylinder_pressed)
		main_hud.closeup_toggled.connect(_on_closeup_toggled)

	if table_camera and main_hud:
		table_camera.first_drag_completed.connect(main_hud.soften_drag_hint)

	if bar_scene and bar_scene.revolver:
		bar_scene.revolver.spin_started.connect(_on_revolver_spin_started)
		bar_scene.revolver.spin_finished.connect(_on_revolver_spin_finished)


func _on_test_cylinder_pressed() -> void:
	if bar_scene and bar_scene.revolver:
		bar_scene.revolver.spin_cylinder(3)


func _on_closeup_toggled() -> void:
	if table_camera and main_hud:
		var active: bool = table_camera.toggle_closeup_mode()
		main_hud.set_closeup_active(active)


func _on_revolver_spin_started() -> void:
	if main_hud:
		main_hud.set_spinning_state(true)


func _on_revolver_spin_finished(active_chamber: int, is_loaded: bool) -> void:
	if main_hud:
		main_hud.set_spinning_state(false)
		main_hud.set_chamber_result(active_chamber, is_loaded)
