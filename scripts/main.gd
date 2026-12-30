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

	# Hydrate HUD with saved profile & server URL status
	main_hud.set_profile_values(OnlineManager.player_name, OnlineManager.appearance_id)
	main_hud.set_server_configured(OnlineManager.has_database_url())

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
	match_controller.afk_timer_updated.connect(main_hud.update_afk_timer)
	match_controller.remote_spectator_emote.connect(func(pname: String, txt: String) -> void:
		main_hud.show_player_emote_2d(txt, 2.2, pname)
	)

	# Wire HUD -> MatchController, OnlineManager & SoundManager
	main_hud.start_match_requested.connect(_on_start_match_requested)
	main_hud.spin_pressed.connect(match_controller.request_player_spin)
	main_hud.pull_trigger_pressed.connect(match_controller.request_player_pull)
	main_hud.card_used.connect(match_controller.request_player_use_card)
	main_hud.emote_selected.connect(_on_emote_selected)
	main_hud.mute_toggled.connect(_on_mute_toggled)
	main_hud.restart_requested.connect(_on_restart_requested)

	main_hud.profile_updated.connect(OnlineManager.set_profile)
	main_hud.create_room_requested.connect(_on_create_room_requested)
	main_hud.join_room_requested.connect(_on_join_room_requested)
	main_hud.leave_room_requested.connect(_on_leave_room_requested)
	main_hud.lobby_settings_changed.connect(OnlineManager.update_host_settings)
	main_hud.lobby_start_requested.connect(_on_lobby_start_requested)
	main_hud.online_rematch_requested.connect(_on_online_rematch_requested)
	main_hud.online_return_lobby_requested.connect(_on_online_return_lobby_requested)
	main_hud.return_to_menu_requested.connect(_on_return_to_menu_requested)
	main_hud.online_url_saved.connect(_on_online_url_saved)
	main_hud.online_url_reset.connect(_on_online_url_reset)
	main_hud.online_url_test_requested.connect(_on_online_url_test_requested)

	# Wire OnlineManager -> MatchController & HUD
	OnlineManager.config_changed.connect(main_hud.set_server_configured)
	OnlineManager.room_created.connect(_on_room_created)
	OnlineManager.room_joined.connect(_on_room_joined)
	OnlineManager.room_updated.connect(_on_room_updated)
	OnlineManager.room_error.connect(main_hud.show_network_error)
	OnlineManager.host_disconnected.connect(_on_host_disconnected)
	OnlineManager.guest_disconnected.connect(match_controller.handle_guest_disconnected)

	# Start on Main Menu with slowly orbiting 3D bar table
	table_camera.focus_menu_orbit()
	main_hud.show_main_menu()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if OnlineManager.is_in_room:
			OnlineManager.leave_room()


func _on_start_match_requested(config: Dictionary) -> void:
	match_controller.start_match(config)


func _on_emote_selected(text: String) -> void:
	main_hud.show_player_emote_2d(text, 2.0, "Sen")
	if OnlineManager.is_in_room:
		OnlineManager.send_emote(text)


func _on_mute_toggled() -> void:
	var muted: bool = sound_manager.toggle_mute()
	main_hud.set_muted_state(muted)


func _on_restart_requested() -> void:
	match_controller.stop_and_return_to_menu()
	main_hud.show_offline_setup_overlay()


func _on_create_room_requested(settings: Dictionary) -> void:
	if not OnlineManager.has_database_url():
		main_hud.show_online_settings_modal("Önce Firebase Sunucu URL'sini girin!")
		return
	OnlineManager.create_room(settings)


func _on_join_room_requested(code: String) -> void:
	if not OnlineManager.has_database_url():
		main_hud.show_online_settings_modal("Önce Firebase Sunucu URL'sini girin!")
		return
	OnlineManager.join_room(code)


func _on_leave_room_requested() -> void:
	OnlineManager.leave_room()
	match_controller.stop_and_return_to_menu()
	main_hud.show_main_menu()


func _on_lobby_start_requested() -> void:
	if not OnlineManager.is_in_room or not OnlineManager.is_host:
		return
	main_hud.show_in_match_hud(true, OnlineManager.room_code)
	if not match_controller.host_start_online_match(OnlineManager.current_room_data):
		main_hud.show_online_lobby(OnlineManager.room_code, OnlineManager.current_room_data, true)


func _on_online_rematch_requested() -> void:
	if not OnlineManager.is_in_room or not OnlineManager.is_host:
		return
	main_hud.show_in_match_hud(true, OnlineManager.room_code)
	if not match_controller.host_start_online_match(OnlineManager.current_room_data):
		main_hud.show_online_lobby(OnlineManager.room_code, OnlineManager.current_room_data, true)


func _on_online_return_lobby_requested() -> void:
	if not OnlineManager.is_in_room or not OnlineManager.is_host:
		return
	match_controller.host_return_to_lobby()
	main_hud.show_online_lobby(OnlineManager.room_code, OnlineManager.current_room_data, true)


func _on_return_to_menu_requested() -> void:
	if OnlineManager.is_in_room:
		OnlineManager.leave_room()
	match_controller.stop_and_return_to_menu()
	main_hud.show_main_menu()


func _on_online_url_saved(raw_url: String) -> void:
	if OnlineManager.set_custom_database_url(raw_url):
		main_hud.set_server_configured(OnlineManager.has_database_url())
		main_hud.show_online_settings_feedback(true, "Kaydedildi! Artık Oda Kur veya Odaya Katıl diyebilirsin.")
	else:
		main_hud.show_online_settings_feedback(false, "Geçersiz URL. https:// ile başlayan Firebase RTDB adresini girin.")


func _on_online_url_reset() -> void:
	OnlineManager.reset_custom_database_url()
	main_hud.set_server_configured(OnlineManager.has_database_url())
	if OnlineManager.has_database_url():
		main_hud.show_online_settings_feedback(true, "Özel URL sıfırlandı; derleme içi URL kullanılıyor.")
	else:
		main_hud.show_online_settings_feedback(true, "Özel URL temizlendi.")


func _on_online_url_test_requested(raw_url: String) -> void:
	OnlineManager.test_database_url(raw_url, func(ok: bool, msg: String) -> void:
		main_hud.show_online_settings_feedback(ok, msg)
	)


func _on_room_created(code: String, room_data: Dictionary) -> void:
	match_controller.enter_online_lobby(room_data)
	main_hud.show_online_lobby(code, room_data, true)


func _on_room_joined(code: String, room_data: Dictionary) -> void:
	match_controller.enter_online_lobby(room_data)
	main_hud.show_online_lobby(code, room_data, false)


func _on_room_updated(room_data: Dictionary) -> void:
	var status: String = str(room_data.get("status", "lobby"))
	if status == "lobby":
		if main_hud.get_ui_mode() != MainHUD.UIMode.ONLINE_LOBBY:
			main_hud.show_online_lobby(OnlineManager.room_code, room_data, OnlineManager.is_host)
		else:
			main_hud.update_online_lobby(room_data, OnlineManager.is_host)
	elif status == "playing":
		if main_hud.get_ui_mode() != MainHUD.UIMode.IN_MATCH:
			main_hud.show_in_match_hud(true, OnlineManager.room_code)
	match_controller.sync_online_room(room_data)


func _on_host_disconnected(reason: String) -> void:
	match_controller.stop_and_return_to_menu()
	main_hud.show_main_menu()
	main_hud.show_toast(reason, "red", 3.5)
