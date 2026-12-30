extends Node3D

@onready var bar_scene: BarScene = $BarScene
@onready var table_camera: TableCamera = $TableCamera
@onready var main_hud: MainHUD = $MainHUD

var sound_manager: SoundManager
var match_controller: MatchController


func _ready() -> void:
	Engine.max_fps = 60

	sound_manager = SoundManager.new()
	sound_manager.name = "SoundManager"
	add_child(sound_manager)

	match_controller = MatchController.new()
	match_controller.name = "MatchController"
	add_child(match_controller)
	match_controller.setup(bar_scene, table_camera, sound_manager)

	# Wire MatchController -> HUD
	match_controller.match_state_updated.connect(main_hud.update_match_snapshot)
	match_controller.player_controls_changed.connect(main_hud.set_player_controls)
	match_controller.player_cards_updated.connect(main_hud.update_player_cards)
	match_controller.toast_requested.connect(main_hud.show_toast)
	match_controller.clear_toast_requested.connect(main_hud.clear_toast)
	match_controller.spectator_mode_changed.connect(main_hud.set_spectator_mode)
	match_controller.tension_vignette_changed.connect(main_hud.set_tension_vignette)
	match_controller.player_hit_flash_requested.connect(main_hud.play_crimson_hit_flash)
	match_controller.match_ended.connect(main_hud.show_match_end_overlay)

	# Wire HUD -> MatchController & SoundManager
	main_hud.start_match_requested.connect(_on_start_match_requested)
	main_hud.spin_pressed.connect(match_controller.request_player_spin)
	main_hud.pull_trigger_pressed.connect(match_controller.request_player_pull)
	main_hud.card_used.connect(match_controller.request_player_use_card)
	main_hud.emote_selected.connect(main_hud.show_player_emote_2d)
	main_hud.mute_toggled.connect(_on_mute_toggled)
	main_hud.restart_requested.connect(_on_restart_requested)


func _on_start_match_requested(config: Dictionary) -> void:
	match_controller.start_match(config)


func _on_mute_toggled() -> void:
	var muted: bool = sound_manager.toggle_mute()
	main_hud.set_muted_state(muted)


func _on_restart_requested() -> void:
	main_hud.show_start_overlay()
