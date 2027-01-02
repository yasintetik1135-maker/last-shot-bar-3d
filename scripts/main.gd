extends Node3D

@onready var bar_scene: BarScene = $BarScene
@onready var table_camera: TableCamera = $TableCamera
@onready var main_hud: MainHUD = $MainHUD

var sound_manager: SoundManager
var match_controller: MatchController
var _tap_start_pos: Vector2 = Vector2.ZERO
var _tap_active: bool = false
var _tap_moved: bool = false


func _ready() -> void:
	Engine.max_fps = 60

	sound_manager = SoundManager.new()
	sound_manager.name = "SoundManager"
	add_child(sound_manager)

	match_controller = MatchController.new()
	match_controller.name = "MatchController"
	add_child(match_controller)
	match_controller.setup(bar_scene, table_camera, sound_manager)

	# Hydrate HUD with saved profile, Fast Sync preference & server URL status
	main_hud.set_custom_profile_values(
		OnlineManager.player_name,
		OnlineManager.hat_style,
		OnlineManager.glasses_enabled,
		OnlineManager.coat_tone
	)
	main_hud.set_fast_sync_state(OnlineManager.fast_sync_enabled)
	main_hud.set_server_configured(OnlineManager.has_database_url())

	# Wire MatchController -> HUD
	match_controller.match_state_updated.connect(main_hud.update_match_snapshot)
	match_controller.player_controls_changed.connect(main_hud.set_player_controls)
	match_controller.target_selection_changed.connect(main_hud.set_target_selection)
	match_controller.player_cards_updated.connect(main_hud.update_player_cards)
	match_controller.toast_requested.connect(main_hud.show_toast)
	match_controller.clear_toast_requested.connect(main_hud.clear_toast)
	match_controller.shell_sequence_requested.connect(main_hud.show_shell_sequence_strip)
	match_controller.spectator_mode_changed.connect(main_hud.set_spectator_mode)
	match_controller.spectator_target_changed.connect(main_hud.update_spectator_target)
	match_controller.eyelids_open_requested.connect(main_hud.open_eyelids)
	match_controller.spectator_blink_requested.connect(main_hud.play_spectator_blink)
	match_controller.tension_vignette_changed.connect(main_hud.set_tension_vignette)
	match_controller.player_hit_flash_requested.connect(main_hud.play_crimson_hit_flash)
	match_controller.local_player_eliminated.connect(main_hud.play_death_sequence)
	match_controller.match_ended.connect(main_hud.show_match_end_overlay)
	match_controller.afk_timer_updated.connect(main_hud.update_afk_timer)
	match_controller.remote_spectator_emote.connect(func(pname: String, txt: String) -> void:
		main_hud.show_player_emote_2d(txt, 2.2, pname)
	)

	# Wire HUD -> MatchController, OnlineManager & SoundManager
	main_hud.start_match_requested.connect(_on_start_match_requested)
	main_hud.spin_pressed.connect(match_controller.request_player_spin)
	main_hud.shoot_self_pressed.connect(match_controller.request_player_shoot_self)
	main_hud.shoot_other_pressed.connect(match_controller.request_player_open_target_select)
	main_hud.target_selected.connect(match_controller.request_player_select_target)
	main_hud.target_fire_confirmed.connect(match_controller.request_player_shoot_target)
	main_hud.target_select_cancelled.connect(match_controller.request_player_cancel_target_select)
	main_hud.spectator_prev_pressed.connect(match_controller.request_spectator_prev)
	main_hud.spectator_next_pressed.connect(match_controller.request_spectator_next)
	main_hud.spectator_auto_follow_toggled.connect(match_controller.request_spectator_toggle_auto_follow)
	main_hud.card_used.connect(match_controller.request_player_use_card)
	main_hud.emote_selected.connect(_on_emote_selected)
	main_hud.mute_toggled.connect(_on_mute_toggled)
	main_hud.restart_requested.connect(_on_restart_requested)

	main_hud.custom_profile_updated.connect(_on_custom_profile_updated)
	main_hud.create_room_requested.connect(_on_create_room_requested)
	main_hud.join_room_requested.connect(_on_join_room_requested)
	main_hud.leave_room_requested.connect(_on_leave_room_requested)
	main_hud.ready_toggled.connect(OnlineManager.set_local_ready)
	main_hud.lobby_settings_changed.connect(OnlineManager.update_host_settings)
	main_hud.lobby_start_requested.connect(_on_lobby_start_requested)
	main_hud.online_rematch_requested.connect(_on_online_rematch_requested)
	main_hud.online_return_lobby_requested.connect(_on_online_return_lobby_requested)
	main_hud.return_to_menu_requested.connect(_on_return_to_menu_requested)
	main_hud.online_url_saved.connect(_on_online_url_saved)
	main_hud.online_url_reset.connect(_on_online_url_reset)
	main_hud.online_url_test_requested.connect(_on_online_url_test_requested)
	main_hud.fast_sync_toggled.connect(_on_fast_sync_toggled)

	# Wire OnlineManager -> MatchController & HUD
	OnlineManager.config_changed.connect(main_hud.set_server_configured)
	OnlineManager.ping_updated.connect(main_hud.update_ping_display)
	OnlineManager.aim_preview_updated.connect(match_controller.handle_remote_aim_preview)
	OnlineManager.room_created.connect(_on_room_created)
	OnlineManager.room_joined.connect(_on_room_joined)
	OnlineManager.room_updated.connect(_on_room_updated)
	OnlineManager.room_error.connect(main_hud.show_network_error)
	OnlineManager.host_disconnected.connect(_on_host_disconnected)
	OnlineManager.guest_disconnected.connect(match_controller.handle_guest_disconnected)

	# Start on Polished Retro-Noir Main Menu with live rotating 3D character preview on the table
	_enter_main_menu_view()


func _unhandled_input(event: InputEvent) -> void:
	if not match_controller:
		return
	# Distinguish quick tap from Free-Look camera swipe (< 18px movement) so looking around NEVER misfires!
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		if te.pressed:
			_tap_start_pos = te.position
			_tap_active = true
			_tap_moved = false
		elif _tap_active:
			_tap_active = false
			if not _tap_moved and te.position.distance_to(_tap_start_pos) < 18.0:
				match_controller.try_select_3d_target_at_screen_pos(te.position)
	elif event is InputEventScreenDrag and _tap_active:
		var de := event as InputEventScreenDrag
		if de.position.distance_to(_tap_start_pos) >= 18.0:
			_tap_moved = true
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_tap_start_pos = mb.position
				_tap_active = true
				_tap_moved = false
			elif _tap_active:
				_tap_active = false
				if not _tap_moved and mb.position.distance_to(_tap_start_pos) < 18.0:
					match_controller.try_select_3d_target_at_screen_pos(mb.position)
	elif event is InputEventMouseMotion and _tap_active:
		var mm := event as InputEventMouseMotion
		if mm.position.distance_to(_tap_start_pos) >= 18.0:
			_tap_moved = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if OnlineManager.is_in_room:
			OnlineManager.leave_room()


func _enter_main_menu_view() -> void:
	if bar_scene:
		bar_scene.show_character_preview(
			OnlineManager.hat_style,
			OnlineManager.glasses_enabled,
			OnlineManager.coat_tone,
			OnlineManager.player_name
		)
	if table_camera:
		table_camera.focus_character_preview()
	main_hud.show_main_menu()


func _on_custom_profile_updated(pname: String, hat: int, glasses: bool, coat: int) -> void:
	OnlineManager.set_custom_profile(pname, hat, glasses, coat)
	if main_hud.get_ui_mode() == MainHUD.UIMode.MAIN_MENU and bar_scene:
		bar_scene.show_character_preview(hat, glasses, coat, OnlineManager.player_name)


func _on_fast_sync_toggled(enabled: bool) -> void:
	OnlineManager.set_fast_sync_enabled(enabled)
	main_hud.set_fast_sync_state(enabled)


func _on_start_match_requested(config: Dictionary) -> void:
	if bar_scene:
		bar_scene.hide_character_preview()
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
	if bar_scene:
		bar_scene.hide_character_preview()
	if table_camera:
		table_camera.focus_menu_orbit()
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
	_enter_main_menu_view()


func _on_lobby_start_requested() -> void:
	if not OnlineManager.is_in_room or not OnlineManager.is_host:
		return
	main_hud.show_in_match_hud(true, OnlineManager.room_code)
	if not match_controller.host_start_online_match(OnlineManager.current_room_data, main_hud.get_lobby_settings()):
		main_hud.show_online_lobby(OnlineManager.room_code, OnlineManager.current_room_data, true)


func _on_online_rematch_requested() -> void:
	if not OnlineManager.is_in_room or not OnlineManager.is_host:
		return
	main_hud.show_in_match_hud(true, OnlineManager.room_code)
	if not match_controller.host_start_online_match(OnlineManager.current_room_data, main_hud.get_lobby_settings()):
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
	_enter_main_menu_view()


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
	if bar_scene:
		bar_scene.hide_character_preview()
	match_controller.enter_online_lobby(room_data)
	main_hud.show_online_lobby(code, room_data, true)


func _on_room_joined(code: String, room_data: Dictionary) -> void:
	if bar_scene:
		bar_scene.hide_character_preview()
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
	_enter_main_menu_view()
	main_hud.show_toast(reason, "red", 3.5)
