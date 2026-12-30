extends Node3D

@onready var bar_scene: BarScene = $BarScene
@onready var table_camera: TableCamera = $TableCamera
@onready var main_hud: MainHUD = $MainHUD

var match_controller: MatchController


func _ready() -> void:
	Engine.max_fps = 60

	match_controller = MatchController.new()
	match_controller.name = "MatchController"
	add_child(match_controller)
	match_controller.setup(bar_scene, table_camera)

	# Wire MatchController -> HUD
	match_controller.match_state_updated.connect(main_hud.update_match_snapshot)
	match_controller.player_controls_changed.connect(main_hud.set_player_controls)
	match_controller.toast_requested.connect(main_hud.show_toast)
	match_controller.spectator_mode_changed.connect(main_hud.set_spectator_mode)
	match_controller.match_ended.connect(main_hud.show_match_end_overlay)

	# Wire HUD -> MatchController
	main_hud.start_match_requested.connect(_on_start_match_requested)
	main_hud.spin_pressed.connect(match_controller.request_player_spin)
	main_hud.pull_trigger_pressed.connect(match_controller.request_player_pull)
	main_hud.restart_requested.connect(_on_restart_requested)


func _on_start_match_requested(rule_mode: int) -> void:
	match_controller.start_match(rule_mode as MatchController.RuleMode)


func _on_restart_requested() -> void:
	main_hud.show_start_overlay()
