extends CanvasLayer
class_name MainHUD

signal start_match_requested(config: Dictionary)
signal spin_pressed
signal pull_trigger_pressed
signal shoot_self_pressed
signal shoot_other_pressed
signal target_selected(target_id: String)
signal target_fire_confirmed(target_id: String)
signal target_select_cancelled
signal spectator_prev_pressed
signal spectator_next_pressed
signal spectator_auto_follow_toggled
signal card_used(slot_index: int)
signal emote_selected(text: String)
signal mute_toggled
signal restart_requested

signal profile_updated(player_name: String, appearance_id: int)
signal custom_profile_updated(player_name: String, hat_style: int, glasses_enabled: bool, coat_tone: int)
signal create_room_requested(settings: Dictionary)
signal join_room_requested(code: String)
signal leave_room_requested
signal ready_toggled(ready: bool)
signal lobby_settings_changed(settings: Dictionary)
signal lobby_start_requested
signal online_rematch_requested
signal online_return_lobby_requested
signal return_to_menu_requested
signal online_url_saved(url: String)
signal online_url_reset
signal online_url_test_requested(url: String)
signal fast_sync_toggled(enabled: bool)

enum UIMode {
	MAIN_MENU = 0,
	OFFLINE_SETUP = 1,
	ONLINE_LOBBY = 2,
	IN_MATCH = 3,
	MATCH_END = 4,
}

const EMOTE_LINES: Array[String] = [
	"Terledin mi?",
	"Sıra sende",
	"Ucuz yırttım!",
	"Bol şans",
]

var _vignette_rect: TextureRect
var _hit_flash_rect: ColorRect
var _death_vignette_rect: TextureRect
var _death_dim_rect: ColorRect
var _eyelid_top: TextureRect
var _eyelid_bottom: TextureRect
var _eyelid_blackout: ColorRect
var _eyelid_tween: Tween
var _death_stamp_panel: PanelContainer
var _death_stamp_title: Label
var _death_stamp_sub: Label
var _death_tween: Tween
var _card_icons: Dictionary = {}
var _last_cards_cache: Array = []
var _vignette_tween: Tween
var _flash_tween: Tween

var _safe_margin: MarginContainer
var _root_vbox: VBoxContainer
var _top_bar: HBoxContainer
var _bottom_bar: HBoxContainer

var _inmatch_left_panel: PanelContainer
var _fps_label: Label
var _round_alive_label: Label
var _ping_panel: PanelContainer
var _ping_label: Label
var _mute_btn: Button
var _exit_match_btn: Button
var _room_badge_panel: PanelContainer
var _room_badge_label: Label

var _turn_panel: PanelContainer
var _turn_banner_label: Label
var _odds_label: Label
var _afk_panel: PanelContainer
var _afk_label: Label
var _spectator_panel: PanelContainer
var _spectator_sub_label: Label
var _spectator_nav_panel: PanelContainer
var _spec_prev_btn: Button
var _spec_target_label: Label
var _spec_next_btn: Button
var _spec_auto_btn: Button

# Lobby top elements inside _top_bar
var _lobby_code_panel: PanelContainer
var _lobby_code_label: Label
var _lobby_copy_btn: Button
var _lobby_seats_count_label: Label
var _lobby_roster_panel: PanelContainer
var _lobby_roster_vbox: VBoxContainer

var _roster_panel: PanelContainer
var _roster_vbox: VBoxContainer

var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween

# Round-start 2-second Buckshot Shell Sequence Strip
var _shell_strip_panel: PanelContainer
var _shell_strip_label: Label
var _shell_strip_hbox: HBoxContainer
var _shell_strip_tween: Tween

# Secret Bar Cards Panel (Bottom-Left)
var _cards_panel: PanelContainer
var _cards_hbox: HBoxContainer

# Action Bar + Target Selection Bar (Bottom-Center)
var _center_bottom_vbox: VBoxContainer
var _target_panel: PanelContainer
var _target_hbox: HBoxContainer
var _action_bar: HBoxContainer
var _spin_btn: Button
var _shoot_self_btn: Button
var _shoot_other_btn: Button

var _emote_btn: Button
var _emote_popup: PanelContainer
var _player_emote_bubble: PanelContainer
var _player_emote_label: Label
var _player_emote_tween: Tween
var _spectator_restart_btn: Button

# Lobby bottom dock inside _bottom_bar
var _lobby_bottom_panel: PanelContainer
var _lobby_host_controls: VBoxContainer
var _lobby_preset_classic_btn: Button
var _lobby_preset_escalating_btn: Button
var _lobby_preset_cards_btn: Button
var _lobby_mode_btn: Button
var _lobby_bullet_btns: Array[Button] = []
var _lobby_hp_btns: Array[Button] = []
var _lobby_esc_btn: Button
var _lobby_cards_btn: Button
var _lobby_fill_bots_btn: Button
var _lobby_seats_btn: Button
var _lobby_guest_info_label: Label
var _lobby_leave_btn: Button
var _lobby_ready_btn: Button
var _lobby_start_btn: Button

# Polished Retro-Noir Main Menu (left-anchored so 3D character preview rotates on right!)
var _menu_backdrop: MarginContainer
var _menu_name_edit: LineEdit
var _menu_server_badge: Label
var _menu_hat_btns: Array[Button] = []
var _menu_glasses_btn: Button
var _menu_coat_btns: Array[Button] = []
var _menu_create_btn: Button
var _menu_join_btn: Button
var _menu_offline_btn: Button
var _menu_rules_btn: Button
var _menu_settings_btn: Button
var _menu_status_label: Label
var _menu_preview_caption: PanelContainer

# Join Room modal
var _join_modal: CenterContainer
var _join_code_edit: LineEdit
var _join_status_label: Label
var _join_confirm_btn: Button

# Online Settings modal (with Fast Sync toggle)
var _settings_modal: CenterContainer
var _settings_url_edit: LineEdit
var _settings_fast_sync_btn: Button
var _settings_status_label: Label

# Shared Offline Setup / Match End overlay
var _overlay_backdrop: CenterContainer
var _overlay_title: Label
var _overlay_subtitle: Label
var _overlay_stats: Label
var _overlay_offline_controls: VBoxContainer
var _mode_buckshot_btn: Button
var _mode_classic_btn: Button
var _mode_escalating_btn: Button
var _hp_btns: Array[Button] = []
var _bullet_btns: Array[Button] = []
var _escalating_toggle_btn: Button
var _cards_toggle_btn: Button
var _overlay_guest_wait_label: Label
var _overlay_btn_row: HBoxContainer
var _overlay_start_btn: Button
var _overlay_secondary_btn: Button
var _overlay_menu_btn: Button

var _ui_mode: UIMode = UIMode.MAIN_MENU
var _selected_mode: int = MatchController.RuleMode.BUCKSHOT
var _selected_hp: int = 3
var _selected_bullets: int = 2
var _escalating_table: bool = false
var _bar_cards_enabled: bool = true
var _lobby_fill_bots: bool = true
var _lobby_max_seats: int = 4
var _lobby_is_host: bool = false
var _lobby_local_ready: bool = false
var _current_room_code: String = ""
var _is_online_match: bool = false
var _is_online_end: bool = false
var _is_online_end_host: bool = false

var _profile_name: String = "Oyuncu"
var _profile_hat: int = 0
var _profile_glasses: bool = false
var _profile_coat: int = 0
var _fast_sync_on: bool = true
var _server_configured: bool = false
var _is_spectating: bool = false
var _target_select_active: bool = false
var _fps_timer: float = 0.0
var _copy_reset_gen: int = 0


func _ready() -> void:
	_build_screen_fx()
	_build_ui()
	_build_main_menu()
	_build_join_modal()
	_build_settings_modal()
	_build_overlay()
	_apply_safe_area_margins()
	get_viewport().size_changed.connect(_apply_safe_area_margins)
	show_main_menu()


func _process(delta: float) -> void:
	_fps_timer += delta
	if _fps_timer >= 0.25:
		_fps_timer = 0.0
		if _fps_label:
			_fps_label.text = "FPS: %d" % Engine.get_frames_per_second()


func _make_style(bg: Color, border: Color, radius: int = 11, pad_h: int = 12, pad_v: int = 7, border_w: int = 1, glow_shadow: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	if glow_shadow:
		sb.shadow_color = Color(border.r, border.g, border.b, 0.22)
		sb.shadow_size = 10
		sb.shadow_offset = Vector2(0, 2)
	return sb


func _style_button(btn: Button, bg: Color, border: Color, font_size: int = 15, min_size: Vector2 = Vector2(150, 44), glow: bool = false) -> void:
	btn.add_theme_stylebox_override("normal", _make_style(bg, border, 11, 13, 7, 1, glow))
	btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.15), border.lightened(0.15), 11, 13, 7, 2, glow))
	btn.add_theme_stylebox_override("pressed", _make_style(bg.darkened(0.18), border, 11, 13, 7, 1, false))
	btn.add_theme_stylebox_override("disabled", _make_style(Color(0.11, 0.09, 0.09, 0.48), Color(0.32, 0.28, 0.26, 0.28), 11, 13, 7))
	btn.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.92))
	btn.add_theme_color_override("font_disabled_color", Color(0.54, 0.50, 0.46))
	btn.add_theme_font_size_override("font_size", font_size)
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = min_size


func _style_line_edit(le: LineEdit, font_size: int = 15, min_size: Vector2 = Vector2(200, 40)) -> void:
	le.add_theme_stylebox_override("normal", _make_style(Color(0.05, 0.04, 0.038, 0.92), Color(0.80, 0.58, 0.28, 0.72), 10, 12, 6, 1))
	le.add_theme_stylebox_override("focus", _make_style(Color(0.07, 0.055, 0.048, 0.98), Color(1.0, 0.80, 0.38, 0.96), 10, 12, 6, 2, true))
	le.add_theme_color_override("font_color", Color(0.98, 0.94, 0.84))
	le.add_theme_color_override("font_placeholder_color", Color(0.56, 0.50, 0.44))
	le.add_theme_color_override("caret_color", Color(0.98, 0.78, 0.38))
	le.add_theme_font_size_override("font_size", font_size)
	le.custom_minimum_size = min_size


func _add_brass_divider(parent: Control) -> void:
	var line := ColorRect.new()
	line.color = Color(0.88, 0.64, 0.28, 0.52)
	line.custom_minimum_size = Vector2(0, 2)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)


func _build_screen_fx() -> void:
	var vig_tex := GradientTexture2D.new()
	vig_tex.width = 256
	vig_tex.height = 256
	vig_tex.fill = GradientTexture2D.FILL_RADIAL
	vig_tex.fill_from = Vector2(0.5, 0.5)
	vig_tex.fill_to = Vector2(0.5, 0.0)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	grad.colors = PackedColorArray([
		Color(0.0, 0.0, 0.0, 0.0),
		Color(0.02, 0.01, 0.01, 0.18),
		Color(0.02, 0.005, 0.005, 0.88),
	])
	vig_tex.gradient = grad

	_vignette_rect = TextureRect.new()
	_vignette_rect.name = "TensionVignette"
	_vignette_rect.texture = vig_tex
	_vignette_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_rect.modulate.a = 0.0
	add_child(_vignette_rect)

	_hit_flash_rect = ColorRect.new()
	_hit_flash_rect.name = "CrimsonHitFlash"
	_hit_flash_rect.color = Color(0.88, 0.05, 0.04, 0.0)
	_hit_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hit_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hit_flash_rect)

	# Blood-crimson edge vignette & subtle dim layer for 1st-person death sequence
	var blood_tex := GradientTexture2D.new()
	blood_tex.width = 256
	blood_tex.height = 256
	blood_tex.fill = GradientTexture2D.FILL_RADIAL
	blood_tex.fill_from = Vector2(0.5, 0.5)
	blood_tex.fill_to = Vector2(0.5, 0.0)
	var bgrad := Gradient.new()
	bgrad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	bgrad.colors = PackedColorArray([
		Color(0.20, 0.0, 0.0, 0.0),
		Color(0.42, 0.02, 0.02, 0.36),
		Color(0.32, 0.01, 0.01, 0.92),
	])
	blood_tex.gradient = bgrad

	_death_vignette_rect = TextureRect.new()
	_death_vignette_rect.name = "DeathCrimsonVignette"
	_death_vignette_rect.texture = blood_tex
	_death_vignette_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_death_vignette_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_death_vignette_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death_vignette_rect.modulate.a = 0.0
	add_child(_death_vignette_rect)

	_death_dim_rect = ColorRect.new()
	_death_dim_rect.name = "DeathDimOverlay"
	_death_dim_rect.color = Color(0.05, 0.04, 0.04, 0.0)
	_death_dim_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death_dim_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_death_dim_rect)

	# Eyelid shutter strips (top & bottom feathered black bands + center blackout)
	var lid_top_tex := GradientTexture2D.new()
	lid_top_tex.width = 16
	lid_top_tex.height = 128
	lid_top_tex.fill = GradientTexture2D.FILL_LINEAR
	lid_top_tex.fill_from = Vector2(0.5, 0.0)
	lid_top_tex.fill_to = Vector2(0.5, 1.0)
	var lid_top_grad := Gradient.new()
	lid_top_grad.offsets = PackedFloat32Array([0.0, 0.82, 1.0])
	lid_top_grad.colors = PackedColorArray([
		Color(0.01, 0.008, 0.008, 1.0),
		Color(0.01, 0.008, 0.008, 0.99),
		Color(0.01, 0.008, 0.008, 0.0),
	])
	lid_top_tex.gradient = lid_top_grad

	_eyelid_top = TextureRect.new()
	_eyelid_top.name = "EyelidTop"
	_eyelid_top.texture = lid_top_tex
	_eyelid_top.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_eyelid_top.stretch_mode = TextureRect.STRETCH_SCALE
	_eyelid_top.anchor_left = 0.0
	_eyelid_top.anchor_right = 1.0
	_eyelid_top.anchor_top = 0.0
	_eyelid_top.anchor_bottom = 0.0
	_eyelid_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eyelid_top.visible = false
	add_child(_eyelid_top)

	var lid_bot_tex := GradientTexture2D.new()
	lid_bot_tex.width = 16
	lid_bot_tex.height = 128
	lid_bot_tex.fill = GradientTexture2D.FILL_LINEAR
	lid_bot_tex.fill_from = Vector2(0.5, 1.0)
	lid_bot_tex.fill_to = Vector2(0.5, 0.0)
	lid_bot_tex.gradient = lid_top_grad

	_eyelid_bottom = TextureRect.new()
	_eyelid_bottom.name = "EyelidBottom"
	_eyelid_bottom.texture = lid_bot_tex
	_eyelid_bottom.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_eyelid_bottom.stretch_mode = TextureRect.STRETCH_SCALE
	_eyelid_bottom.anchor_left = 0.0
	_eyelid_bottom.anchor_right = 1.0
	_eyelid_bottom.anchor_top = 1.0
	_eyelid_bottom.anchor_bottom = 1.0
	_eyelid_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eyelid_bottom.visible = false
	add_child(_eyelid_bottom)

	_eyelid_blackout = ColorRect.new()
	_eyelid_blackout.name = "EyelidBlackout"
	_eyelid_blackout.color = Color(0.01, 0.008, 0.008, 0.0)
	_eyelid_blackout.set_anchors_preset(Control.PRESET_FULL_RECT)
	_eyelid_blackout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eyelid_blackout.visible = false
	add_child(_eyelid_blackout)

	var stamp_center := CenterContainer.new()
	stamp_center.name = "DeathStampCenter"
	stamp_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	stamp_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stamp_center)

	_death_stamp_panel = PanelContainer.new()
	_death_stamp_panel.add_theme_stylebox_override("panel", _make_style(Color(0.14, 0.02, 0.02, 0.90), Color(0.96, 0.24, 0.20, 0.95), 14, 34, 18, 2, true))
	_death_stamp_panel.visible = false
	_death_stamp_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp_center.add_child(_death_stamp_panel)

	var stamp_vb := VBoxContainer.new()
	stamp_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	stamp_vb.add_theme_constant_override("separation", 6)
	stamp_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death_stamp_panel.add_child(stamp_vb)

	_death_stamp_title = Label.new()
	_death_stamp_title.text = "ELENDİN"
	_death_stamp_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_stamp_title.add_theme_font_size_override("font_size", 40)
	_death_stamp_title.add_theme_color_override("font_color", Color(1.0, 0.30, 0.24))
	stamp_vb.add_child(_death_stamp_title)

	_death_stamp_sub = Label.new()
	_death_stamp_sub.text = ""
	_death_stamp_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_stamp_sub.add_theme_font_size_override("font_size", 15)
	_death_stamp_sub.add_theme_color_override("font_color", Color(0.96, 0.84, 0.78))
	stamp_vb.add_child(_death_stamp_sub)

	_build_card_icons()


func _build_card_icons() -> void:
	_card_icons[MatchController.CardType.HANDCUFFS] = _make_card_icon_handcuffs()
	_card_icons[MatchController.CardType.WHISKEY] = _make_card_icon_whiskey()
	_card_icons[MatchController.CardType.MAGNIFIER] = _make_card_icon_magnifier()
	_card_icons[MatchController.CardType.BEER] = _make_card_icon_beer()
	_card_icons[MatchController.CardType.INVERTER] = _make_card_icon_inverter()
	_card_icons[MatchController.CardType.HEAVY_ROUND] = _make_card_icon_heavy()
	_card_icons[MatchController.CardType.CIGARETTE] = _make_card_icon_cigarette()


func _make_card_icon_inverter() -> ImageTexture:
	var img := Image.create(28, 28, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var violet := Color(0.84, 0.56, 1.0, 1.0)
	var accent := Color(1.0, 0.44, 0.72, 1.0)
	_draw_circle_outline(img, 14, 14, 8.2, 1.4, violet)
	_draw_rect_fill(img, 8, 12, 20, 15, accent)
	_draw_rect_fill(img, 12, 8, 16, 20, violet)
	return ImageTexture.create_from_image(img)


func _make_card_icon_heavy() -> ImageTexture:
	var img := Image.create(28, 28, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var brass := Color(0.96, 0.72, 0.24, 1.0)
	var hot_red := Color(1.0, 0.24, 0.16, 1.0)
	_draw_rect_fill(img, 10, 12, 18, 24, brass)
	_draw_rect_fill(img, 11, 5, 17, 13, hot_red)
	_draw_rect_fill(img, 12, 3, 16, 6, Color(1.0, 0.68, 0.22, 1.0))
	return ImageTexture.create_from_image(img)


func _make_card_icon_cigarette() -> ImageTexture:
	var img := Image.create(28, 28, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var filter := Color(0.88, 0.58, 0.26, 1.0)
	var paper := Color(0.96, 0.94, 0.90, 1.0)
	var ember := Color(1.0, 0.34, 0.14, 1.0)
	var smoke := Color(0.78, 0.84, 0.92, 0.85)
	_draw_rect_fill(img, 4, 16, 10, 21, filter)
	_draw_rect_fill(img, 10, 16, 22, 21, paper)
	_draw_rect_fill(img, 22, 16, 25, 21, ember)
	_draw_rect_fill(img, 21, 10, 24, 15, smoke)
	_draw_rect_fill(img, 19, 6, 22, 10, smoke)
	return ImageTexture.create_from_image(img)


func _draw_circle_outline(img: Image, cx: int, cy: int, r: float, thick: float, col: Color) -> void:
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var d: float = Vector2(x - cx, y - cy).length()
			if absf(d - r) <= thick:
				img.set_pixel(x, y, col)


func _draw_rect_fill(img: Image, x0: int, y0: int, x1: int, y1: int, col: Color) -> void:
	for y in range(maxi(0, y0), mini(img.get_height(), y1)):
		for x in range(maxi(0, x0), mini(img.get_width(), x1)):
			img.set_pixel(x, y, col)


func _make_card_icon_handcuffs() -> ImageTexture:
	var img := Image.create(28, 28, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var steel := Color(0.76, 0.90, 1.0, 1.0)
	_draw_circle_outline(img, 8, 16, 5.2, 1.5, steel)
	_draw_circle_outline(img, 20, 16, 5.2, 1.5, steel)
	_draw_rect_fill(img, 12, 10, 16, 13, Color(0.92, 0.96, 1.0, 1.0))
	_draw_rect_fill(img, 10, 12, 12, 14, steel)
	_draw_rect_fill(img, 16, 12, 18, 14, steel)
	return ImageTexture.create_from_image(img)


func _make_card_icon_whiskey() -> ImageTexture:
	var img := Image.create(28, 28, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var glass := Color(0.86, 0.92, 0.98, 0.92)
	var amber := Color(0.96, 0.56, 0.14, 1.0)
	var ice := Color(0.94, 0.96, 1.0, 0.85)
	_draw_rect_fill(img, 7, 7, 21, 23, glass)
	_draw_rect_fill(img, 9, 9, 19, 21, Color(0.14, 0.08, 0.05, 0.9))
	_draw_rect_fill(img, 9, 13, 19, 21, amber)
	_draw_rect_fill(img, 11, 14, 15, 18, ice)
	return ImageTexture.create_from_image(img)


func _make_card_icon_magnifier() -> ImageTexture:
	var img := Image.create(28, 28, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rim := Color(0.54, 0.98, 0.66, 1.0)
	var lens := Color(0.28, 0.78, 0.48, 0.55)
	for y in range(28):
		for x in range(28):
			var d: float = Vector2(x - 11, y - 11).length()
			if d < 5.5:
				img.set_pixel(x, y, lens)
	_draw_circle_outline(img, 11, 11, 6.2, 1.5, rim)
	for i in range(8):
		_draw_rect_fill(img, 15 + i, 15 + i, 18 + i, 18 + i, Color(0.94, 0.76, 0.34, 1.0))
	return ImageTexture.create_from_image(img)


func _make_card_icon_beer() -> ImageTexture:
	var img := Image.create(28, 28, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var gold := Color(0.98, 0.76, 0.22, 1.0)
	var foam := Color(1.0, 0.97, 0.88, 1.0)
	var handle := Color(0.92, 0.78, 0.42, 1.0)
	_draw_rect_fill(img, 7, 10, 19, 23, gold)
	_draw_rect_fill(img, 6, 6, 20, 11, foam)
	_draw_rect_fill(img, 19, 12, 23, 14, handle)
	_draw_rect_fill(img, 21, 12, 23, 20, handle)
	_draw_rect_fill(img, 19, 18, 23, 20, handle)
	return ImageTexture.create_from_image(img)


func _build_ui() -> void:
	_safe_margin = MarginContainer.new()
	_safe_margin.name = "SafeAreaMargin"
	_safe_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_safe_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_safe_margin)

	_root_vbox = VBoxContainer.new()
	_root_vbox.name = "RootVBox"
	_root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe_margin.add_child(_root_vbox)

	# --- TOP HUD ROW ---
	_top_bar = HBoxContainer.new()
	_top_bar.name = "TopBar"
	_top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_vbox.add_child(_top_bar)

	# Top-Left: FPS + Round/Alive + Live Ping Pill + Mute + Exit/Room
	var left_col := VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 5)
	left_col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(left_col)

	var left_hbox := HBoxContainer.new()
	left_hbox.add_theme_constant_override("separation", 6)
	left_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_child(left_hbox)

	_inmatch_left_panel = PanelContainer.new()
	_inmatch_left_panel.add_theme_stylebox_override("panel", _make_style(Color(0.025, 0.020, 0.020, 0.94), Color(0.86, 0.64, 0.30, 0.72), 10, 10, 5))
	_inmatch_left_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_hbox.add_child(_inmatch_left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 2)
	left_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inmatch_left_panel.add_child(left_vbox)

	_fps_label = Label.new()
	_fps_label.text = "FPS: 60"
	_fps_label.add_theme_font_size_override("font_size", 13)
	_fps_label.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42))
	left_vbox.add_child(_fps_label)

	_round_alive_label = Label.new()
	_round_alive_label.text = "TUR 1 • 4 / 4 HAYATTA"
	_round_alive_label.add_theme_font_size_override("font_size", 12)
	_round_alive_label.add_theme_color_override("font_color", Color(0.90, 0.84, 0.74))
	left_vbox.add_child(_round_alive_label)

	_mute_btn = Button.new()
	_mute_btn.text = "SES: AÇIK"
	_style_button(_mute_btn, Color(0.10, 0.085, 0.075, 0.86), Color(0.78, 0.58, 0.30, 0.62), 12, Vector2(82, 38))
	_mute_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_mute_btn.pressed.connect(func() -> void: mute_toggled.emit())
	left_hbox.add_child(_mute_btn)

	_exit_match_btn = Button.new()
	_exit_match_btn.text = "MENÜ"
	_style_button(_exit_match_btn, Color(0.26, 0.10, 0.10, 0.88), Color(0.88, 0.40, 0.34, 0.68), 12, Vector2(66, 38))
	_exit_match_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_exit_match_btn.pressed.connect(func() -> void:
		if _is_online_match:
			leave_room_requested.emit()
		else:
			return_to_menu_requested.emit()
	)
	left_hbox.add_child(_exit_match_btn)

	_room_badge_panel = PanelContainer.new()
	_room_badge_panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.12, 0.18, 0.86), Color(0.46, 0.74, 0.96, 0.70), 10, 10, 6))
	_room_badge_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_room_badge_panel.visible = false
	_room_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_hbox.add_child(_room_badge_panel)

	_room_badge_label = Label.new()
	_room_badge_label.text = "ODA: ----"
	_room_badge_label.add_theme_font_size_override("font_size", 12)
	_room_badge_label.add_theme_color_override("font_color", Color(0.76, 0.90, 1.0))
	_room_badge_panel.add_child(_room_badge_label)

	# Live Online Ping & Sync Status Pill (Top-Left, right below FPS/buttons)
	_ping_panel = PanelContainer.new()
	_ping_panel.add_theme_stylebox_override("panel", _make_style(Color(0.03, 0.12, 0.06, 0.95), Color(0.36, 0.92, 0.52, 0.86), 9, 10, 4))
	_ping_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_ping_panel.visible = false
	_ping_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_child(_ping_panel)

	_ping_label = Label.new()
	_ping_label.text = "PING: --ms • SENKRONİZE (OPTİMİZE)"
	_ping_label.add_theme_font_size_override("font_size", 11)
	_ping_label.add_theme_color_override("font_color", Color(0.68, 1.0, 0.76))
	_ping_panel.add_child(_ping_label)

	var sp_l := Control.new()
	sp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(sp_l)

	# Top-Center: Active Turn + AFK Timer OR Single Spectator Strip OR Lobby Code Pill
	var center_vbox := VBoxContainer.new()
	center_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center_vbox.add_theme_constant_override("separation", 4)
	center_vbox.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	center_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(center_vbox)

	_turn_panel = PanelContainer.new()
	_turn_panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.055, 0.05, 0.88), Color(0.90, 0.66, 0.30, 0.78), 12, 16, 7, 1, true))
	_turn_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_vbox.add_child(_turn_panel)

	var turn_hbox := HBoxContainer.new()
	turn_hbox.add_theme_constant_override("separation", 12)
	turn_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn_panel.add_child(turn_hbox)

	_turn_banner_label = Label.new()
	_turn_banner_label.text = "LAST SHOT BAR"
	_turn_banner_label.add_theme_font_size_override("font_size", 17)
	_turn_banner_label.add_theme_color_override("font_color", Color(0.98, 0.90, 0.74))
	turn_hbox.add_child(_turn_banner_label)

	_odds_label = Label.new()
	_odds_label.text = "MERMİ: 1 / 6"
	_odds_label.add_theme_font_size_override("font_size", 14)
	_odds_label.add_theme_color_override("font_color", Color(0.96, 0.56, 0.32))
	turn_hbox.add_child(_odds_label)

	_afk_panel = PanelContainer.new()
	_afk_panel.add_theme_stylebox_override("panel", _make_style(Color(0.24, 0.14, 0.05, 0.90), Color(0.95, 0.70, 0.28, 0.85), 8, 9, 2))
	_afk_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_afk_panel.visible = false
	_afk_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turn_hbox.add_child(_afk_panel)

	_afk_label = Label.new()
	_afk_label.text = "⏱ 15s"
	_afk_label.add_theme_font_size_override("font_size", 12)
	_afk_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.56))
	_afk_panel.add_child(_afk_label)

	_spectator_panel = PanelContainer.new()
	_spectator_panel.add_theme_stylebox_override("panel", _make_style(Color(0.42, 0.09, 0.09, 0.90), Color(0.96, 0.42, 0.36, 0.84), 12, 18, 7))
	_spectator_panel.visible = false
	_spectator_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_vbox.add_child(_spectator_panel)

	var spec_hbox := HBoxContainer.new()
	spec_hbox.add_theme_constant_override("separation", 12)
	spec_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spectator_panel.add_child(spec_hbox)

	var spec_lbl := Label.new()
	spec_lbl.text = "ELENDİN — İZLEYİCİ MODU"
	spec_lbl.add_theme_font_size_override("font_size", 15)
	spec_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.86))
	spec_hbox.add_child(spec_lbl)

	_spectator_sub_label = Label.new()
	_spectator_sub_label.text = ""
	_spectator_sub_label.add_theme_font_size_override("font_size", 13)
	_spectator_sub_label.add_theme_color_override("font_color", Color(1.0, 0.80, 0.55))
	spec_hbox.add_child(_spectator_sub_label)

	# Polished Retro-Noir Online Lobby Code Pill
	_lobby_code_panel = PanelContainer.new()
	_lobby_code_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.048, 0.044, 0.92), Color(0.96, 0.72, 0.30, 0.92), 14, 16, 8, 2, true))
	_lobby_code_panel.visible = false
	center_vbox.add_child(_lobby_code_panel)

	var lcode_hbox := HBoxContainer.new()
	lcode_hbox.add_theme_constant_override("separation", 12)
	lcode_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_lobby_code_panel.add_child(lcode_hbox)

	_lobby_code_label = Label.new()
	_lobby_code_label.text = "ODA: ----"
	_lobby_code_label.add_theme_font_size_override("font_size", 21)
	_lobby_code_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.44))
	lcode_hbox.add_child(_lobby_code_label)

	_lobby_copy_btn = Button.new()
	_lobby_copy_btn.text = "KODU KOPYALA"
	_style_button(_lobby_copy_btn, Color(0.16, 0.30, 0.44, 0.94), Color(0.50, 0.78, 0.98, 0.88), 12, Vector2(130, 34))
	_lobby_copy_btn.pressed.connect(_on_copy_code_pressed)
	lcode_hbox.add_child(_lobby_copy_btn)

	_lobby_seats_count_label = Label.new()
	_lobby_seats_count_label.text = "1 / 4 KOLTUK"
	_lobby_seats_count_label.add_theme_font_size_override("font_size", 13)
	_lobby_seats_count_label.add_theme_color_override("font_color", Color(0.86, 0.82, 0.74))
	lcode_hbox.add_child(_lobby_seats_count_label)

	var sp_r := Control.new()
	sp_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(sp_r)

	# Top-Right: In-Match Roster
	_roster_panel = PanelContainer.new()
	_roster_panel.add_theme_stylebox_override("panel", _make_style(Color(0.065, 0.052, 0.048, 0.86), Color(0.78, 0.58, 0.30, 0.56), 10, 12, 7))
	_roster_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_roster_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(_roster_panel)

	_roster_vbox = VBoxContainer.new()
	_roster_vbox.add_theme_constant_override("separation", 3)
	_roster_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roster_panel.add_child(_roster_vbox)

	# Top-Right: Lobby Live Seats + Ready Status Panel
	_lobby_roster_panel = PanelContainer.new()
	_lobby_roster_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.048, 0.044, 0.90), Color(0.88, 0.64, 0.28, 0.72), 12, 12, 8, 1, true))
	_lobby_roster_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_lobby_roster_panel.visible = false
	_top_bar.add_child(_lobby_roster_panel)

	_lobby_roster_vbox = VBoxContainer.new()
	_lobby_roster_vbox.add_theme_constant_override("separation", 4)
	_lobby_roster_panel.add_child(_lobby_roster_vbox)

	# --- MIDDLE AREA: SHELL SEQUENCE STRIP & DRAMATIC TOAST ---
	var mid_center := CenterContainer.new()
	mid_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_vbox.add_child(mid_center)

	var mid_vbox := VBoxContainer.new()
	mid_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	mid_vbox.add_theme_constant_override("separation", 10)
	mid_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_center.add_child(mid_vbox)

	_shell_strip_panel = PanelContainer.new()
	_shell_strip_panel.add_theme_stylebox_override("panel", _make_style(Color(0.045, 0.036, 0.034, 0.94), Color(0.96, 0.36, 0.24, 0.92), 14, 22, 12, 2, true))
	_shell_strip_panel.visible = false
	_shell_strip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_vbox.add_child(_shell_strip_panel)

	var strip_vb := VBoxContainer.new()
	strip_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	strip_vb.add_theme_constant_override("separation", 8)
	strip_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shell_strip_panel.add_child(strip_vb)

	_shell_strip_label = Label.new()
	_shell_strip_label.text = "MERMİ DİZİLİMİ"
	_shell_strip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shell_strip_label.add_theme_font_size_override("font_size", 15)
	_shell_strip_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.62))
	strip_vb.add_child(_shell_strip_label)

	_shell_strip_hbox = HBoxContainer.new()
	_shell_strip_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_shell_strip_hbox.add_theme_constant_override("separation", 10)
	_shell_strip_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip_vb.add_child(_shell_strip_hbox)

	_toast_panel = PanelContainer.new()
	_toast_panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.055, 0.05, 0.90), Color(0.92, 0.68, 0.30, 0.88), 14, 24, 12, 1, true))
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_vbox.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.text = ""
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 20)
	_toast_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.82))
	_toast_panel.add_child(_toast_label)

	# --- BOTTOM CONTROLS ROW ---
	_bottom_bar = HBoxContainer.new()
	_bottom_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bottom_bar.alignment = BoxContainer.ALIGNMENT_END
	_bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_vbox.add_child(_bottom_bar)

	# Bottom-Left: Secret Private Bar Cards Panel ("KARTLARIN (YALNIZCA SANA GÖRÜNÜR)")
	_cards_panel = PanelContainer.new()
	_cards_panel.add_theme_stylebox_override("panel", _make_style(Color(0.055, 0.044, 0.040, 0.82), Color(0.86, 0.64, 0.28, 0.72), 12, 10, 7, 1, true))
	_cards_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	_cards_panel.visible = false
	_bottom_bar.add_child(_cards_panel)

	var cards_vbox := VBoxContainer.new()
	cards_vbox.add_theme_constant_override("separation", 5)
	_cards_panel.add_child(cards_vbox)

	var cards_title := Label.new()
	cards_title.text = "KARTLARIN (YALNIZCA SANA GÖRÜNÜR)"
	cards_title.add_theme_font_size_override("font_size", 10)
	cards_title.add_theme_color_override("font_color", Color(0.96, 0.78, 0.42))
	cards_vbox.add_child(cards_title)

	_cards_hbox = HBoxContainer.new()
	_cards_hbox.add_theme_constant_override("separation", 6)
	cards_vbox.add_child(_cards_hbox)

	# Bottom-Left/Center: Online Lobby Compact Dock
	_build_lobby_bottom_dock()

	var b_sp_l := Control.new()
	b_sp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_sp_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_bar.add_child(b_sp_l)

	# Bottom-Center: Target Selection Bar + Action Buttons (Spin / Shoot Self / Shoot Another)
	_center_bottom_vbox = VBoxContainer.new()
	_center_bottom_vbox.add_theme_constant_override("separation", 8)
	_center_bottom_vbox.size_flags_vertical = Control.SIZE_SHRINK_END
	_center_bottom_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_bar.add_child(_center_bottom_vbox)

	_target_panel = PanelContainer.new()
	_target_panel.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.16, 0.09, 0.92), Color(0.32, 0.96, 0.52, 0.92), 13, 14, 9, 2, true))
	_target_panel.visible = false
	_center_bottom_vbox.add_child(_target_panel)

	var tgt_vbox := VBoxContainer.new()
	tgt_vbox.add_theme_constant_override("separation", 6)
	_target_panel.add_child(tgt_vbox)

	var tgt_hdr := Label.new()
	tgt_hdr.text = "HEDEF SEÇ — MASADAKİ KARAKTERE VEYA İSME DOKUN"
	tgt_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tgt_hdr.add_theme_font_size_override("font_size", 12)
	tgt_hdr.add_theme_color_override("font_color", Color(0.56, 1.0, 0.70))
	tgt_vbox.add_child(tgt_hdr)

	_target_hbox = HBoxContainer.new()
	_target_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_target_hbox.add_theme_constant_override("separation", 8)
	tgt_vbox.add_child(_target_hbox)

	_action_bar = HBoxContainer.new()
	_action_bar.add_theme_constant_override("separation", 10)
	_action_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_action_bar.visible = false
	_action_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center_bottom_vbox.add_child(_action_bar)

	_spin_btn = Button.new()
	_spin_btn.text = "SİLİNDİRİ ÇEVİR"
	_style_button(_spin_btn, Color(0.54, 0.30, 0.09, 0.95), Color(0.96, 0.74, 0.34, 0.94), 15, Vector2(158, 54), true)
	_spin_btn.pressed.connect(func() -> void: spin_pressed.emit())
	_action_bar.add_child(_spin_btn)

	_shoot_self_btn = Button.new()
	_shoot_self_btn.text = "KENDİNE ATEŞ ET"
	_style_button(_shoot_self_btn, Color(0.62, 0.12, 0.12, 0.95), Color(0.98, 0.44, 0.38, 0.94), 15, Vector2(174, 54), true)
	_shoot_self_btn.pressed.connect(func() -> void:
		shoot_self_pressed.emit()
		pull_trigger_pressed.emit()
	)
	_action_bar.add_child(_shoot_self_btn)

	_shoot_other_btn = Button.new()
	_shoot_other_btn.text = "BAŞKASINA ATEŞ ET"
	_style_button(_shoot_other_btn, Color(0.11, 0.36, 0.22, 0.95), Color(0.36, 0.96, 0.56, 0.94), 15, Vector2(184, 54), true)
	_shoot_other_btn.pressed.connect(func() -> void: shoot_other_pressed.emit())
	_action_bar.add_child(_shoot_other_btn)

	# Bottom-Center: Compact 1st-Person Spectator Switcher Bar
	_spectator_nav_panel = PanelContainer.new()
	_spectator_nav_panel.add_theme_stylebox_override("panel", _make_style(Color(0.035, 0.030, 0.028, 0.92), Color(0.88, 0.64, 0.30, 0.80), 12, 12, 7, 1, true))
	_spectator_nav_panel.visible = false
	_center_bottom_vbox.add_child(_spectator_nav_panel)

	var spec_nav_hbox := HBoxContainer.new()
	spec_nav_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	spec_nav_hbox.add_theme_constant_override("separation", 8)
	_spectator_nav_panel.add_child(spec_nav_hbox)

	_spec_prev_btn = Button.new()
	_spec_prev_btn.text = "◀ ÖNCEKİ"
	_style_button(_spec_prev_btn, Color(0.14, 0.12, 0.11, 0.94), Color(0.76, 0.58, 0.32, 0.72), 12, Vector2(96, 36))
	_spec_prev_btn.pressed.connect(func() -> void: spectator_prev_pressed.emit())
	spec_nav_hbox.add_child(_spec_prev_btn)

	_spec_target_label = Label.new()
	_spec_target_label.text = "İZLENEN: ---"
	_spec_target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spec_target_label.custom_minimum_size = Vector2(150, 0)
	_spec_target_label.add_theme_font_size_override("font_size", 13)
	_spec_target_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.64))
	spec_nav_hbox.add_child(_spec_target_label)

	_spec_next_btn = Button.new()
	_spec_next_btn.text = "SONRAKİ ▶"
	_style_button(_spec_next_btn, Color(0.14, 0.12, 0.11, 0.94), Color(0.76, 0.58, 0.32, 0.72), 12, Vector2(102, 36))
	_spec_next_btn.pressed.connect(func() -> void: spectator_next_pressed.emit())
	spec_nav_hbox.add_child(_spec_next_btn)

	_spec_auto_btn = Button.new()
	_spec_auto_btn.text = "OTO TAKİP: AÇIK"
	_style_button(_spec_auto_btn, Color(0.10, 0.34, 0.20, 0.95), Color(0.42, 0.94, 0.56, 0.88), 11, Vector2(126, 36))
	_spec_auto_btn.pressed.connect(func() -> void: spectator_auto_follow_toggled.emit())
	spec_nav_hbox.add_child(_spec_auto_btn)

	var b_sp_r := Control.new()
	b_sp_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_sp_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_bar.add_child(b_sp_r)

	# Bottom-Right: Emote Menu + Spectator Restart Button
	var right_bottom_vbox := VBoxContainer.new()
	right_bottom_vbox.add_theme_constant_override("separation", 8)
	right_bottom_vbox.size_flags_vertical = Control.SIZE_SHRINK_END
	right_bottom_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_bar.add_child(right_bottom_vbox)

	_player_emote_bubble = PanelContainer.new()
	_player_emote_bubble.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.065, 0.055, 0.88), Color(0.92, 0.72, 0.34, 0.78), 12, 14, 7))
	_player_emote_bubble.visible = false
	_player_emote_bubble.size_flags_horizontal = Control.SIZE_SHRINK_END
	_player_emote_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_bottom_vbox.add_child(_player_emote_bubble)

	_player_emote_label = Label.new()
	_player_emote_label.text = ""
	_player_emote_label.add_theme_font_size_override("font_size", 14)
	_player_emote_label.add_theme_color_override("font_color", Color(1.0, 0.93, 0.78))
	_player_emote_bubble.add_child(_player_emote_label)

	_emote_popup = PanelContainer.new()
	_emote_popup.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.058, 0.052, 0.95), Color(0.86, 0.64, 0.30, 0.78), 12, 8, 8))
	_emote_popup.visible = false
	right_bottom_vbox.add_child(_emote_popup)

	var emote_list := VBoxContainer.new()
	emote_list.add_theme_constant_override("separation", 5)
	_emote_popup.add_child(emote_list)
	for line in EMOTE_LINES:
		var eb := Button.new()
		eb.text = line
		_style_button(eb, Color(0.16, 0.13, 0.11, 0.92), Color(0.65, 0.50, 0.30, 0.50), 13, Vector2(146, 36))
		eb.pressed.connect(func() -> void:
			_emote_popup.visible = false
			emote_selected.emit(line)
		)
		emote_list.add_child(eb)

	var right_btn_hbox := HBoxContainer.new()
	right_btn_hbox.add_theme_constant_override("separation", 8)
	right_btn_hbox.alignment = BoxContainer.ALIGNMENT_END
	right_btn_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_bottom_vbox.add_child(right_btn_hbox)

	_emote_btn = Button.new()
	_emote_btn.text = "TEPKİ"
	_style_button(_emote_btn, Color(0.14, 0.12, 0.10, 0.90), Color(0.82, 0.62, 0.32, 0.72), 14, Vector2(88, 46))
	_emote_btn.pressed.connect(func() -> void:
		_emote_popup.visible = not _emote_popup.visible
	)
	right_btn_hbox.add_child(_emote_btn)

	_spectator_restart_btn = Button.new()
	_spectator_restart_btn.text = "YENİDEN OYNA"
	_style_button(_spectator_restart_btn, Color(0.54, 0.28, 0.09, 0.94), Color(0.94, 0.72, 0.34, 0.90), 14, Vector2(150, 46))
	_spectator_restart_btn.visible = false
	_spectator_restart_btn.pressed.connect(func() -> void: restart_requested.emit())
	right_btn_hbox.add_child(_spectator_restart_btn)


func _build_lobby_bottom_dock() -> void:
	_lobby_bottom_panel = PanelContainer.new()
	_lobby_bottom_panel.add_theme_stylebox_override("panel", _make_style(Color(0.055, 0.045, 0.040, 0.90), Color(0.88, 0.64, 0.28, 0.78), 14, 14, 10, 1, true))
	_lobby_bottom_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	_lobby_bottom_panel.visible = false
	_bottom_bar.add_child(_lobby_bottom_panel)

	var dock_vbox := VBoxContainer.new()
	dock_vbox.add_theme_constant_override("separation", 7)
	_lobby_bottom_panel.add_child(dock_vbox)

	_lobby_host_controls = VBoxContainer.new()
	_lobby_host_controls.add_theme_constant_override("separation", 5)
	dock_vbox.add_child(_lobby_host_controls)

	# Rule Preset Cards Row: Klasik / Kızışan / Kartlı
	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 6)
	_lobby_host_controls.add_child(preset_row)

	var p_lbl := Label.new()
	p_lbl.text = "KURAL KARTLARI:"
	p_lbl.add_theme_font_size_override("font_size", 11)
	p_lbl.add_theme_color_override("font_color", Color(0.92, 0.78, 0.46))
	preset_row.add_child(p_lbl)

	_lobby_preset_classic_btn = Button.new()
	_lobby_preset_classic_btn.text = "BUCKSHOT"
	_lobby_preset_classic_btn.pressed.connect(func() -> void:
		_selected_mode = MatchController.RuleMode.BUCKSHOT
		_selected_hp = 3
		_escalating_table = false
		_bar_cards_enabled = true
		_refresh_lobby_controls()
		_emit_lobby_settings()
	)
	preset_row.add_child(_lobby_preset_classic_btn)

	_lobby_preset_escalating_btn = Button.new()
	_lobby_preset_escalating_btn.text = "KLASİK 1 CAN"
	_lobby_preset_escalating_btn.pressed.connect(func() -> void:
		_selected_mode = MatchController.RuleMode.SPIN_EVERY_TURN
		_selected_hp = 1
		_selected_bullets = 1
		_escalating_table = false
		_bar_cards_enabled = false
		_refresh_lobby_controls()
		_emit_lobby_settings()
	)
	preset_row.add_child(_lobby_preset_escalating_btn)

	_lobby_preset_cards_btn = Button.new()
	_lobby_preset_cards_btn.text = "KARTLI HIZLI"
	_lobby_preset_cards_btn.pressed.connect(func() -> void:
		_selected_mode = MatchController.RuleMode.BUCKSHOT
		_selected_hp = 2
		_escalating_table = false
		_bar_cards_enabled = true
		_refresh_lobby_controls()
		_emit_lobby_settings()
	)
	preset_row.add_child(_lobby_preset_cards_btn)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 6)
	_lobby_host_controls.add_child(row1)

	_lobby_mode_btn = Button.new()
	_lobby_mode_btn.pressed.connect(func() -> void:
		_selected_mode = (_selected_mode + 1) % 3
		_refresh_lobby_controls()
		_emit_lobby_settings()
	)
	row1.add_child(_lobby_mode_btn)

	_lobby_hp_btns.clear()
	for h in [3, 2, 1]:
		var hb := Button.new()
		hb.text = "%d Can" % h
		var h_val: int = h
		hb.pressed.connect(func() -> void:
			_selected_hp = h_val
			_refresh_lobby_controls()
			_emit_lobby_settings()
		)
		row1.add_child(hb)
		_lobby_hp_btns.append(hb)

	_lobby_bullet_btns.clear()
	for b in [1, 2, 3]:
		var bb := Button.new()
		bb.text = "%d M" % b
		var b_val: int = b
		bb.pressed.connect(func() -> void:
			_selected_bullets = b_val
			_refresh_lobby_controls()
			_emit_lobby_settings()
		)
		row1.add_child(bb)
		_lobby_bullet_btns.append(bb)

	_lobby_seats_btn = Button.new()
	_lobby_seats_btn.pressed.connect(func() -> void:
		if _lobby_max_seats <= 2:
			_lobby_max_seats = 4
		elif _lobby_max_seats <= 4:
			_lobby_max_seats = 6
		else:
			_lobby_max_seats = 2
		_refresh_lobby_controls()
		_emit_lobby_settings()
	)
	row1.add_child(_lobby_seats_btn)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	_lobby_host_controls.add_child(row2)

	_lobby_esc_btn = Button.new()
	_lobby_esc_btn.pressed.connect(func() -> void:
		_escalating_table = not _escalating_table
		_refresh_lobby_controls()
		_emit_lobby_settings()
	)
	row2.add_child(_lobby_esc_btn)

	_lobby_cards_btn = Button.new()
	_lobby_cards_btn.pressed.connect(func() -> void:
		_bar_cards_enabled = not _bar_cards_enabled
		_refresh_lobby_controls()
		_emit_lobby_settings()
	)
	row2.add_child(_lobby_cards_btn)

	_lobby_fill_bots_btn = Button.new()
	_lobby_fill_bots_btn.pressed.connect(func() -> void:
		_lobby_fill_bots = not _lobby_fill_bots
		_refresh_lobby_controls()
		_emit_lobby_settings()
	)
	row2.add_child(_lobby_fill_bots_btn)

	_lobby_guest_info_label = Label.new()
	_lobby_guest_info_label.text = "Oda kurucusunun oyunu başlatması bekleniyor..."
	_lobby_guest_info_label.add_theme_font_size_override("font_size", 13)
	_lobby_guest_info_label.add_theme_color_override("font_color", Color(0.92, 0.84, 0.72))
	_lobby_guest_info_label.visible = false
	dock_vbox.add_child(_lobby_guest_info_label)

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	dock_vbox.add_child(action_row)

	_lobby_leave_btn = Button.new()
	_lobby_leave_btn.text = "ODADAN ÇIK"
	_style_button(_lobby_leave_btn, Color(0.32, 0.11, 0.11, 0.92), Color(0.88, 0.40, 0.36, 0.78), 13, Vector2(126, 40))
	_lobby_leave_btn.pressed.connect(func() -> void: leave_room_requested.emit())
	action_row.add_child(_lobby_leave_btn)

	_lobby_ready_btn = Button.new()
	_lobby_ready_btn.text = "HAZIR DEĞİL"
	_lobby_ready_btn.visible = false
	_lobby_ready_btn.pressed.connect(func() -> void:
		_lobby_local_ready = not _lobby_local_ready
		_refresh_ready_button()
		ready_toggled.emit(_lobby_local_ready)
	)
	action_row.add_child(_lobby_ready_btn)

	_lobby_start_btn = Button.new()
	_lobby_start_btn.text = "OYUNU BAŞLAT"
	_style_button(_lobby_start_btn, Color(0.58, 0.30, 0.08, 0.96), Color(0.98, 0.76, 0.36, 0.95), 15, Vector2(226, 42), true)
	_lobby_start_btn.pressed.connect(func() -> void: lobby_start_requested.emit())
	action_row.add_child(_lobby_start_btn)


func _build_main_menu() -> void:
	# Left-anchored Retro-Noir glass panel so the RIGHT side showcases the live rotating 3D preview on the bar table!
	_menu_backdrop = MarginContainer.new()
	_menu_backdrop.name = "MainMenuOverlay"
	_menu_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_backdrop.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_menu_backdrop)

	var split_hbox := HBoxContainer.new()
	split_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_backdrop.add_child(split_hbox)

	var left_align := VBoxContainer.new()
	left_align.alignment = BoxContainer.ALIGNMENT_CENTER
	left_align.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_align.mouse_filter = Control.MOUSE_FILTER_IGNORE
	split_hbox.add_child(left_align)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_style(Color(0.052, 0.040, 0.038, 0.86), Color(0.88, 0.64, 0.28, 0.86), 16, 22, 16, 2, true))
	card.custom_minimum_size = Vector2(560, 0)
	left_align.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	card.add_child(vbox)

	# Retro-Noir Header with Brass Bar
	var title_hbox := HBoxContainer.new()
	title_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	title_hbox.add_theme_constant_override("separation", 10)
	vbox.add_child(title_hbox)

	var title := Label.new()
	title.text = "LAST SHOT BAR"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(1.0, 0.80, 0.40))
	title_hbox.add_child(title)

	var ver_lbl := Label.new()
	ver_lbl.text = "NOİR 3D"
	ver_lbl.add_theme_font_size_override("font_size", 11)
	ver_lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.28))
	title_hbox.add_child(ver_lbl)

	_add_brass_divider(vbox)

	# Profile Name + Server Status
	var profile_hbox := HBoxContainer.new()
	profile_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	profile_hbox.add_theme_constant_override("separation", 8)
	vbox.add_child(profile_hbox)

	var name_lbl := Label.new()
	name_lbl.text = "ADIN:"
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", Color(0.92, 0.80, 0.58))
	profile_hbox.add_child(name_lbl)

	_menu_name_edit = LineEdit.new()
	_menu_name_edit.max_length = 14
	_menu_name_edit.placeholder_text = "Oyuncu Adı"
	_menu_name_edit.text = _profile_name
	_style_line_edit(_menu_name_edit, 14, Vector2(190, 36))
	_menu_name_edit.text_changed.connect(func(new_txt: String) -> void:
		_profile_name = new_txt
		_emit_custom_profile()
	)
	profile_hbox.add_child(_menu_name_edit)

	_menu_server_badge = Label.new()
	_menu_server_badge.text = "● Sunucu: Ayarlanmadı"
	_menu_server_badge.add_theme_font_size_override("font_size", 12)
	_menu_server_badge.add_theme_color_override("font_color", Color(0.98, 0.72, 0.34))
	profile_hbox.add_child(_menu_server_badge)

	# Character Customization Box (Hat + Glasses + Coat Tone -> rotates live in 3D!)
	var cust_panel := PanelContainer.new()
	cust_panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.062, 0.056, 0.72), Color(0.76, 0.54, 0.26, 0.52), 11, 10, 8))
	vbox.add_child(cust_panel)

	var cust_vbox := VBoxContainer.new()
	cust_vbox.add_theme_constant_override("separation", 6)
	cust_panel.add_child(cust_vbox)

	# Row A: Hat + Glasses
	var hat_row := HBoxContainer.new()
	hat_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hat_row.add_theme_constant_override("separation", 5)
	cust_vbox.add_child(hat_row)

	var hat_lbl := Label.new()
	hat_lbl.text = "ŞAPKA:"
	hat_lbl.add_theme_font_size_override("font_size", 11)
	hat_lbl.add_theme_color_override("font_color", Color(0.88, 0.76, 0.54))
	hat_row.add_child(hat_lbl)

	_menu_hat_btns.clear()
	for idx in range(NoirCharacter.HAT_NAMES.size()):
		var hb := Button.new()
		hb.text = NoirCharacter.HAT_NAMES[idx]
		var h_id: int = idx
		hb.pressed.connect(func() -> void:
			_profile_hat = h_id
			_refresh_customization_ui()
			_emit_custom_profile()
		)
		hat_row.add_child(hb)
		_menu_hat_btns.append(hb)

	_menu_glasses_btn = Button.new()
	_menu_glasses_btn.pressed.connect(func() -> void:
		_profile_glasses = not _profile_glasses
		_refresh_customization_ui()
		_emit_custom_profile()
	)
	hat_row.add_child(_menu_glasses_btn)

	# Row B: Coat Tone Swatches (3x2 GridContainer so buttons NEVER overflow the menu panel!)
	var coat_row := HBoxContainer.new()
	coat_row.alignment = BoxContainer.ALIGNMENT_CENTER
	coat_row.add_theme_constant_override("separation", 8)
	cust_vbox.add_child(coat_row)

	var coat_lbl := Label.new()
	coat_lbl.text = "CEKET:"
	coat_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coat_lbl.add_theme_font_size_override("font_size", 11)
	coat_lbl.add_theme_color_override("font_color", Color(0.88, 0.76, 0.54))
	coat_row.add_child(coat_lbl)

	var coat_grid := GridContainer.new()
	coat_grid.columns = 3
	coat_grid.add_theme_constant_override("h_separation", 6)
	coat_grid.add_theme_constant_override("v_separation", 5)
	coat_row.add_child(coat_grid)

	_menu_coat_btns.clear()
	for idx in range(NoirCharacter.COAT_TONES.size()):
		var ct: Dictionary = NoirCharacter.COAT_TONES[idx]
		var cb := Button.new()
		cb.text = str(ct["name"])
		var c_id: int = idx
		cb.pressed.connect(func() -> void:
			_profile_coat = c_id
			_refresh_customization_ui()
			_emit_custom_profile()
		)
		coat_grid.add_child(cb)
		_menu_coat_btns.append(cb)

	_refresh_customization_ui()

	# Online Row: ODA KUR + ODAYA KATIL
	var online_hbox := HBoxContainer.new()
	online_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	online_hbox.add_theme_constant_override("separation", 10)
	vbox.add_child(online_hbox)

	_menu_create_btn = Button.new()
	_menu_create_btn.text = "ODA KUR (ONLİNE)"
	_style_button(_menu_create_btn, Color(0.56, 0.28, 0.08, 0.96), Color(0.98, 0.76, 0.36, 0.95), 15, Vector2(246, 46), true)
	_menu_create_btn.pressed.connect(func() -> void:
		_emit_custom_profile()
		if OnlineManager.has_database_url():
			_menu_status_label.text = "Oda oluşturuluyor..."
			_menu_status_label.add_theme_color_override("font_color", Color(0.98, 0.82, 0.44))
			_menu_status_label.visible = true
		else:
			_menu_status_label.text = ""
			_menu_status_label.visible = false
		create_room_requested.emit(_collect_lobby_settings())
	)
	online_hbox.add_child(_menu_create_btn)

	_menu_join_btn = Button.new()
	_menu_join_btn.text = "ODAYA KATIL (ONLİNE)"
	_style_button(_menu_join_btn, Color(0.14, 0.28, 0.42, 0.95), Color(0.46, 0.78, 0.98, 0.94), 15, Vector2(246, 46), true)
	_menu_join_btn.pressed.connect(func() -> void:
		_emit_custom_profile()
		show_join_modal()
	)
	online_hbox.add_child(_menu_join_btn)

	# Offline + Rules + Online Settings Row
	var bottom_row := HBoxContainer.new()
	bottom_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom_row.add_theme_constant_override("separation", 8)
	vbox.add_child(bottom_row)

	_menu_offline_btn = Button.new()
	_menu_offline_btn.text = "BOTLARLA OYNA (ÇEVRİMDIŞI)"
	_style_button(_menu_offline_btn, Color(0.46, 0.12, 0.12, 0.95), Color(0.96, 0.44, 0.36, 0.90), 13, Vector2(236, 42), true)
	_menu_offline_btn.pressed.connect(func() -> void:
		_emit_custom_profile()
		_start_offline_match_now()
	)
	bottom_row.add_child(_menu_offline_btn)

	_menu_rules_btn = Button.new()
	_menu_rules_btn.text = "KURALLAR"
	_style_button(_menu_rules_btn, Color(0.16, 0.12, 0.10, 0.90), Color(0.72, 0.56, 0.34, 0.68), 12, Vector2(102, 42))
	_menu_rules_btn.pressed.connect(func() -> void: show_offline_setup_overlay())
	bottom_row.add_child(_menu_rules_btn)

	_menu_settings_btn = Button.new()
	_menu_settings_btn.text = "ONLİNE AYARLARI"
	_style_button(_menu_settings_btn, Color(0.12, 0.14, 0.18, 0.90), Color(0.60, 0.72, 0.84, 0.74), 12, Vector2(148, 42))
	_menu_settings_btn.pressed.connect(func() -> void: show_online_settings_modal(""))
	bottom_row.add_child(_menu_settings_btn)

	_menu_status_label = Label.new()
	_menu_status_label.text = ""
	_menu_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_status_label.add_theme_font_size_override("font_size", 12)
	_menu_status_label.add_theme_color_override("font_color", Color(1.0, 0.76, 0.44))
	_menu_status_label.visible = false
	vbox.add_child(_menu_status_label)

	# Right side: Open viewport window over the rotating 3D preview + subtle bottom-right caption
	var right_sp := VBoxContainer.new()
	right_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_sp.alignment = BoxContainer.ALIGNMENT_END
	right_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	split_hbox.add_child(right_sp)

	_menu_preview_caption = PanelContainer.new()
	_menu_preview_caption.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.04, 0.038, 0.78), Color(0.86, 0.64, 0.30, 0.62), 10, 14, 6))
	_menu_preview_caption.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_menu_preview_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_sp.add_child(_menu_preview_caption)

	var cap_lbl := Label.new()
	cap_lbl.text = "CANLI 3D KARAKTER ÖNİZLEMESİ"
	cap_lbl.add_theme_font_size_override("font_size", 11)
	cap_lbl.add_theme_color_override("font_color", Color(0.95, 0.80, 0.46))
	_menu_preview_caption.add_child(cap_lbl)


func _build_join_modal() -> void:
	_join_modal = CenterContainer.new()
	_join_modal.name = "JoinRoomModal"
	_join_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_join_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	_join_modal.visible = false
	add_child(_join_modal)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_style(Color(0.055, 0.045, 0.042, 0.96), Color(0.50, 0.78, 0.98, 0.90), 16, 28, 20, 2, true))
	card.custom_minimum_size = Vector2(400, 0)
	_join_modal.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "ODAYA KATIL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.76, 0.90, 1.0))
	vbox.add_child(title)

	var info := Label.new()
	info.text = "Arkadaşının paylaştığı 4 haneli oda kodunu gir:"
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 13)
	info.add_theme_color_override("font_color", Color(0.84, 0.80, 0.74))
	vbox.add_child(info)

	var code_row := HBoxContainer.new()
	code_row.alignment = BoxContainer.ALIGNMENT_CENTER
	code_row.add_theme_constant_override("separation", 8)
	vbox.add_child(code_row)

	_join_code_edit = LineEdit.new()
	_join_code_edit.max_length = 4
	_join_code_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_join_code_edit.placeholder_text = "4581"
	_join_code_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_style_line_edit(_join_code_edit, 26, Vector2(180, 50))
	code_row.add_child(_join_code_edit)

	var paste_btn := Button.new()
	paste_btn.text = "YAPIŞTIR"
	_style_button(paste_btn, Color(0.18, 0.16, 0.14, 0.92), Color(0.68, 0.60, 0.44, 0.68), 13, Vector2(104, 50))
	paste_btn.pressed.connect(func() -> void:
		var clip: String = DisplayServer.clipboard_get().strip_edges()
		if clip.length() > 4:
			clip = clip.substr(0, 4)
		_join_code_edit.text = clip
	)
	code_row.add_child(paste_btn)

	_join_status_label = Label.new()
	_join_status_label.text = ""
	_join_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_join_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_join_status_label.add_theme_font_size_override("font_size", 13)
	_join_status_label.add_theme_color_override("font_color", Color(1.0, 0.62, 0.46))
	_join_status_label.visible = false
	vbox.add_child(_join_status_label)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)
	vbox.add_child(btn_row)

	var back_btn := Button.new()
	back_btn.text = "GERİ"
	_style_button(back_btn, Color(0.18, 0.14, 0.13, 0.92), Color(0.55, 0.48, 0.42, 0.65), 14, Vector2(118, 44))
	back_btn.pressed.connect(func() -> void: _join_modal.visible = false)
	btn_row.add_child(back_btn)

	_join_confirm_btn = Button.new()
	_join_confirm_btn.text = "KATIL"
	_style_button(_join_confirm_btn, Color(0.16, 0.34, 0.48, 0.96), Color(0.50, 0.80, 1.0, 0.94), 16, Vector2(150, 44), true)
	_join_confirm_btn.pressed.connect(func() -> void:
		_join_status_label.text = "Odaya bağlanılıyor..."
		_join_status_label.add_theme_color_override("font_color", Color(0.95, 0.82, 0.48))
		_join_status_label.visible = true
		join_room_requested.emit(_join_code_edit.text.strip_edges())
	)
	btn_row.add_child(_join_confirm_btn)


func _build_settings_modal() -> void:
	_settings_modal = CenterContainer.new()
	_settings_modal.name = "OnlineSettingsModal"
	_settings_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_modal.visible = false
	add_child(_settings_modal)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_style(Color(0.055, 0.045, 0.040, 0.96), Color(0.90, 0.66, 0.30, 0.90), 16, 26, 18, 2, true))
	card.custom_minimum_size = Vector2(560, 0)
	_settings_modal.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "ONLİNE AYARLARI — SUNUCU & PERFORMANS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color(0.98, 0.82, 0.46))
	vbox.add_child(title)

	var hint := Label.new()
	hint.text = "Ücretsiz Firebase Realtime Database URL'sini yapıştırın (rehber: ONLINE_KURULUM.md)."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.82, 0.78, 0.70))
	vbox.add_child(hint)

	_settings_url_edit = LineEdit.new()
	_settings_url_edit.placeholder_text = "https://proje-id-default-rtdb.europe-west1.firebasedatabase.app"
	_settings_url_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
	_style_line_edit(_settings_url_edit, 13, Vector2(500, 42))
	vbox.add_child(_settings_url_edit)

	# Fast Sync Toggle (reduces polling latency to 180ms + optimistic sync)
	_settings_fast_sync_btn = Button.new()
	_settings_fast_sync_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_settings_fast_sync_btn.pressed.connect(func() -> void:
		_fast_sync_on = not _fast_sync_on
		_refresh_fast_sync_button()
		fast_sync_toggled.emit(_fast_sync_on)
	)
	vbox.add_child(_settings_fast_sync_btn)
	_refresh_fast_sync_button()

	_settings_status_label = Label.new()
	_settings_status_label.text = ""
	_settings_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_settings_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_settings_status_label.add_theme_font_size_override("font_size", 13)
	_settings_status_label.add_theme_color_override("font_color", Color(0.95, 0.80, 0.46))
	_settings_status_label.visible = false
	vbox.add_child(_settings_status_label)

	var row1 := HBoxContainer.new()
	row1.alignment = BoxContainer.ALIGNMENT_CENTER
	row1.add_theme_constant_override("separation", 8)
	vbox.add_child(row1)

	var paste_btn := Button.new()
	paste_btn.text = "YAPIŞTIR"
	_style_button(paste_btn, Color(0.18, 0.16, 0.14, 0.92), Color(0.68, 0.60, 0.44, 0.68), 13, Vector2(120, 40))
	paste_btn.pressed.connect(func() -> void:
		_settings_url_edit.text = DisplayServer.clipboard_get().strip_edges()
	)
	row1.add_child(paste_btn)

	var test_btn := Button.new()
	test_btn.text = "TEST ET"
	_style_button(test_btn, Color(0.18, 0.30, 0.44, 0.94), Color(0.50, 0.78, 0.98, 0.88), 13, Vector2(120, 40))
	test_btn.pressed.connect(func() -> void:
		_settings_status_label.text = "Bağlantı test ediliyor..."
		_settings_status_label.add_theme_color_override("font_color", Color(0.95, 0.82, 0.48))
		_settings_status_label.visible = true
		online_url_test_requested.emit(_settings_url_edit.text.strip_edges())
	)
	row1.add_child(test_btn)

	var save_btn := Button.new()
	save_btn.text = "KAYDET"
	_style_button(save_btn, Color(0.14, 0.38, 0.22, 0.96), Color(0.46, 0.92, 0.56, 0.92), 14, Vector2(140, 40), true)
	save_btn.pressed.connect(func() -> void:
		online_url_saved.emit(_settings_url_edit.text.strip_edges())
	)
	row1.add_child(save_btn)

	var row2 := HBoxContainer.new()
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	row2.add_theme_constant_override("separation", 10)
	vbox.add_child(row2)

	var reset_btn := Button.new()
	reset_btn.text = "ÖZEL URL SIFIRLA"
	_style_button(reset_btn, Color(0.30, 0.14, 0.12, 0.90), Color(0.84, 0.42, 0.36, 0.65), 12, Vector2(160, 38))
	reset_btn.pressed.connect(func() -> void:
		_settings_url_edit.text = ""
		online_url_reset.emit()
	)
	row2.add_child(reset_btn)

	var close_btn := Button.new()
	close_btn.text = "KAPAT"
	_style_button(close_btn, Color(0.20, 0.17, 0.15, 0.92), Color(0.66, 0.58, 0.46, 0.70), 13, Vector2(130, 38))
	close_btn.pressed.connect(func() -> void: _settings_modal.visible = false)
	row2.add_child(close_btn)


func _build_overlay() -> void:
	_overlay_backdrop = CenterContainer.new()
	_overlay_backdrop.name = "MatchOverlay"
	_overlay_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay_backdrop.visible = false
	add_child(_overlay_backdrop)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_style(Color(0.055, 0.044, 0.040, 0.94), Color(0.88, 0.66, 0.28, 0.86), 16, 26, 18, 2, true))
	card.custom_minimum_size = Vector2(540, 0)
	_overlay_backdrop.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	_overlay_title = Label.new()
	_overlay_title.text = "LAST SHOT BAR"
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_title.add_theme_font_size_override("font_size", 26)
	_overlay_title.add_theme_color_override("font_color", Color(0.98, 0.80, 0.44))
	vbox.add_child(_overlay_title)

	_overlay_subtitle = Label.new()
	_overlay_subtitle.text = "4 Kişilik 3D Rus Ruleti • 1 Oyuncu + 3 Bot"
	_overlay_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_subtitle.add_theme_font_size_override("font_size", 14)
	_overlay_subtitle.add_theme_color_override("font_color", Color(0.84, 0.78, 0.70))
	vbox.add_child(_overlay_subtitle)

	_overlay_stats = Label.new()
	_overlay_stats.text = ""
	_overlay_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_stats.add_theme_font_size_override("font_size", 13)
	_overlay_stats.add_theme_color_override("font_color", Color(0.78, 0.72, 0.64))
	_overlay_stats.visible = false
	vbox.add_child(_overlay_stats)

	_overlay_offline_controls = VBoxContainer.new()
	_overlay_offline_controls.add_theme_constant_override("separation", 8)
	vbox.add_child(_overlay_offline_controls)

	var mode_hbox := HBoxContainer.new()
	mode_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	mode_hbox.add_theme_constant_override("separation", 8)
	_overlay_offline_controls.add_child(mode_hbox)

	_mode_buckshot_btn = Button.new()
	_mode_buckshot_btn.text = "BUCKSHOT (Varsayılan)"
	_mode_buckshot_btn.pressed.connect(func() -> void:
		_selected_mode = MatchController.RuleMode.BUCKSHOT
		_escalating_table = false
		_refresh_overlay_selectors()
	)
	mode_hbox.add_child(_mode_buckshot_btn)

	_mode_classic_btn = Button.new()
	_mode_classic_btn.text = "Klasik Her Turda Çevir"
	_mode_classic_btn.pressed.connect(func() -> void:
		_selected_mode = MatchController.RuleMode.SPIN_EVERY_TURN
		_refresh_overlay_selectors()
	)
	mode_hbox.add_child(_mode_classic_btn)

	_mode_escalating_btn = Button.new()
	_mode_escalating_btn.text = "Artan Gerilim"
	_mode_escalating_btn.pressed.connect(func() -> void:
		_selected_mode = MatchController.RuleMode.NO_RESPIN_ESCALATING
		_refresh_overlay_selectors()
	)
	mode_hbox.add_child(_mode_escalating_btn)

	var hp_hbox := HBoxContainer.new()
	hp_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hp_hbox.add_theme_constant_override("separation", 8)
	_overlay_offline_controls.add_child(hp_hbox)

	var hp_configs: Array[Array] = [[3, "3 Can (Buckshot)"], [2, "2 Can (Hızlı)"], [1, "1 Can (Klasik)"]]
	_hp_btns.clear()
	for cfg in hp_configs:
		var hv: int = int(cfg[0])
		var hbtn := Button.new()
		hbtn.text = str(cfg[1])
		hbtn.pressed.connect(func() -> void:
			_selected_hp = hv
			_refresh_overlay_selectors()
		)
		hp_hbox.add_child(hbtn)
		_hp_btns.append(hbtn)

	var bullet_hbox := HBoxContainer.new()
	bullet_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bullet_hbox.add_theme_constant_override("separation", 8)
	_overlay_offline_controls.add_child(bullet_hbox)

	var bullet_labels: Array[String] = ["1 Mermi (Klasik)", "2 Mermi (Hızlı)", "3 Mermi (Kaos)"]
	_bullet_btns.clear()
	for idx in range(bullet_labels.size()):
		var b_count: int = idx + 1
		var bb := Button.new()
		bb.text = bullet_labels[idx]
		bb.pressed.connect(func() -> void:
			_selected_bullets = b_count
			_refresh_overlay_selectors()
		)
		bullet_hbox.add_child(bb)
		_bullet_btns.append(bb)

	var toggles_hbox := HBoxContainer.new()
	toggles_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	toggles_hbox.add_theme_constant_override("separation", 10)
	_overlay_offline_controls.add_child(toggles_hbox)

	_escalating_toggle_btn = Button.new()
	_escalating_toggle_btn.pressed.connect(func() -> void:
		_escalating_table = not _escalating_table
		_refresh_overlay_selectors()
	)
	toggles_hbox.add_child(_escalating_toggle_btn)

	_cards_toggle_btn = Button.new()
	_cards_toggle_btn.pressed.connect(func() -> void:
		_bar_cards_enabled = not _bar_cards_enabled
		_refresh_overlay_selectors()
	)
	toggles_hbox.add_child(_cards_toggle_btn)

	_refresh_overlay_selectors()

	_overlay_guest_wait_label = Label.new()
	_overlay_guest_wait_label.text = "Host'un yeni maç başlatması bekleniyor..."
	_overlay_guest_wait_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_guest_wait_label.add_theme_font_size_override("font_size", 14)
	_overlay_guest_wait_label.add_theme_color_override("font_color", Color(0.95, 0.80, 0.46))
	_overlay_guest_wait_label.visible = false
	vbox.add_child(_overlay_guest_wait_label)

	_overlay_btn_row = HBoxContainer.new()
	_overlay_btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_overlay_btn_row.add_theme_constant_override("separation", 10)
	vbox.add_child(_overlay_btn_row)

	_overlay_start_btn = Button.new()
	_overlay_start_btn.text = "MAÇI BAŞLAT"
	_style_button(_overlay_start_btn, Color(0.58, 0.30, 0.08, 0.96), Color(0.98, 0.76, 0.36, 0.95), 16, Vector2(210, 48), true)
	_overlay_start_btn.pressed.connect(_on_overlay_primary_pressed)
	_overlay_btn_row.add_child(_overlay_start_btn)

	_overlay_secondary_btn = Button.new()
	_overlay_secondary_btn.text = "LOBİYE DÖN"
	_style_button(_overlay_secondary_btn, Color(0.16, 0.28, 0.42, 0.95), Color(0.48, 0.78, 0.98, 0.90), 14, Vector2(138, 48))
	_overlay_secondary_btn.visible = false
	_overlay_secondary_btn.pressed.connect(func() -> void: online_return_lobby_requested.emit())
	_overlay_btn_row.add_child(_overlay_secondary_btn)

	_overlay_menu_btn = Button.new()
	_overlay_menu_btn.text = "ANA MENÜ"
	_style_button(_overlay_menu_btn, Color(0.24, 0.12, 0.11, 0.92), Color(0.76, 0.46, 0.38, 0.75), 14, Vector2(134, 48))
	_overlay_menu_btn.pressed.connect(func() -> void:
		if _is_online_end:
			leave_room_requested.emit()
		else:
			return_to_menu_requested.emit()
	)
	_overlay_btn_row.add_child(_overlay_menu_btn)


func _on_overlay_primary_pressed() -> void:
	if _ui_mode == UIMode.MATCH_END and _is_online_end:
		if _is_online_end_host:
			online_rematch_requested.emit()
		return
	_start_offline_match_now()


func _start_offline_match_now() -> void:
	_is_online_match = false
	_is_online_end = false
	_is_spectating = false
	_target_select_active = false
	_ui_mode = UIMode.IN_MATCH
	_menu_backdrop.visible = false
	_join_modal.visible = false
	_settings_modal.visible = false
	_overlay_backdrop.visible = false
	_emote_popup.visible = false
	_apply_chrome_for_mode()
	start_match_requested.emit({
		"rule_mode": _selected_mode,
		"max_hp": _selected_hp,
		"initial_bullets": _selected_bullets,
		"escalating_table": _escalating_table,
		"bar_cards_enabled": _bar_cards_enabled,
	})


func _emit_custom_profile() -> void:
	var nm: String = _menu_name_edit.text if _menu_name_edit else _profile_name
	profile_updated.emit(nm, _profile_coat)
	custom_profile_updated.emit(nm, _profile_hat, _profile_glasses, _profile_coat)


func _refresh_customization_ui() -> void:
	var on_bg := Color(0.48, 0.26, 0.09, 0.95)
	var on_bd := Color(0.98, 0.78, 0.36, 0.96)
	var off_bg := Color(0.13, 0.10, 0.09, 0.88)
	var off_bd := Color(0.48, 0.40, 0.32, 0.52)

	for i in range(_menu_hat_btns.size()):
		var sel: bool = (i == _profile_hat)
		_style_button(_menu_hat_btns[i], on_bg if sel else off_bg, on_bd if sel else off_bd, 11, Vector2(72, 32))

	if _menu_glasses_btn:
		_menu_glasses_btn.text = "Gözlük: %s" % ("AÇIK" if _profile_glasses else "KAPALI")
		_style_button(_menu_glasses_btn, Color(0.16, 0.32, 0.24, 0.95) if _profile_glasses else off_bg, Color(0.48, 0.92, 0.62, 0.90) if _profile_glasses else off_bd, 11, Vector2(102, 32))

	for i in range(_menu_coat_btns.size()):
		var ct: Dictionary = NoirCharacter.COAT_TONES[i]
		var coat: Color = ct["coat"] as Color
		var accent: Color = ct["accent"] as Color
		var sel: bool = (i == _profile_coat)
		var bg: Color = coat.lightened(0.20 if sel else 0.04)
		bg.a = 0.95
		var bd: Color = Color(1.0, 0.84, 0.38, 1.0) if sel else accent.lightened(0.12)
		var btn: Button = _menu_coat_btns[i]
		_style_button(btn, bg, bd, 11, Vector2(104, 28))
		if sel:
			var sb: StyleBoxFlat = _make_style(bg, bd, 8, 6, 4, 3)
			btn.add_theme_stylebox_override("normal", sb)
			btn.add_theme_stylebox_override("hover", sb)


func _refresh_fast_sync_button() -> void:
	if not _settings_fast_sync_btn:
		return
	_settings_fast_sync_btn.text = "SSE Canlı Akış & Hızlı Yedek: %s" % ("AÇIK (Düşük Ping)" if _fast_sync_on else "STANDART")
	_style_button(
		_settings_fast_sync_btn,
		Color(0.12, 0.34, 0.20, 0.95) if _fast_sync_on else Color(0.18, 0.14, 0.12, 0.90),
		Color(0.42, 0.94, 0.56, 0.90) if _fast_sync_on else Color(0.60, 0.50, 0.40, 0.65),
		13,
		Vector2(380, 38)
	)


func _refresh_ready_button() -> void:
	if not _lobby_ready_btn:
		return
	_lobby_ready_btn.text = "HAZIRIM ✓" if _lobby_local_ready else "HAZIR DEĞİL"
	_style_button(
		_lobby_ready_btn,
		Color(0.12, 0.40, 0.22, 0.96) if _lobby_local_ready else Color(0.42, 0.26, 0.08, 0.94),
		Color(0.42, 0.96, 0.58, 0.95) if _lobby_local_ready else Color(0.95, 0.72, 0.32, 0.88),
		14,
		Vector2(160, 42),
		_lobby_local_ready
	)


func _refresh_overlay_selectors() -> void:
	var on_bg := Color(0.46, 0.25, 0.09, 0.95)
	var on_bd := Color(0.96, 0.74, 0.34, 0.95)
	var off_bg := Color(0.12, 0.10, 0.09, 0.85)
	var off_bd := Color(0.45, 0.38, 0.32, 0.50)

	_style_button(_mode_buckshot_btn, on_bg if _selected_mode == 0 else off_bg, on_bd if _selected_mode == 0 else off_bd, 12, Vector2(180, 42))
	_style_button(_mode_classic_btn, on_bg if _selected_mode == 1 else off_bg, on_bd if _selected_mode == 1 else off_bd, 12, Vector2(174, 42))
	_style_button(_mode_escalating_btn, on_bg if _selected_mode == 2 else off_bg, on_bd if _selected_mode == 2 else off_bd, 12, Vector2(130, 42))

	var hp_order: Array[int] = [3, 2, 1]
	for i in range(_hp_btns.size()):
		var act_h: bool = (_selected_hp == hp_order[i])
		_style_button(_hp_btns[i], on_bg if act_h else off_bg, on_bd if act_h else off_bd, 12, Vector2(154, 38))

	for i in range(_bullet_btns.size()):
		var active: bool = (_selected_bullets == i + 1)
		_bullet_btns[i].visible = (_selected_mode != MatchController.RuleMode.BUCKSHOT)
		_style_button(_bullet_btns[i], on_bg if active else off_bg, on_bd if active else off_bd, 12, Vector2(154, 38))

	_escalating_toggle_btn.visible = (_selected_mode != MatchController.RuleMode.BUCKSHOT)
	_escalating_toggle_btn.text = "Kızışan Masa (+1/6 Boş): %s" % ("AÇIK" if _escalating_table else "KAPALI")
	_style_button(_escalating_toggle_btn, on_bg if _escalating_table else off_bg, on_bd if _escalating_table else off_bd, 12, Vector2(236, 38))

	_cards_toggle_btn.text = "Gizli Bar Kartları: %s" % ("AÇIK" if _bar_cards_enabled else "KAPALI")
	_style_button(_cards_toggle_btn, on_bg if _bar_cards_enabled else off_bg, on_bd if _bar_cards_enabled else off_bd, 12, Vector2(220, 38))


func _refresh_lobby_controls() -> void:
	var on_bg := Color(0.46, 0.25, 0.09, 0.95)
	var on_bd := Color(0.96, 0.74, 0.34, 0.95)
	var off_bg := Color(0.12, 0.10, 0.09, 0.85)
	var off_bd := Color(0.45, 0.38, 0.32, 0.50)

	var is_buck: bool = (_selected_mode == 0 and _selected_hp == 3 and _bar_cards_enabled)
	var is_classic: bool = (_selected_mode == 1 and _selected_hp == 1 and not _bar_cards_enabled)
	var is_fast: bool = (_selected_mode == 0 and _selected_hp == 2 and _bar_cards_enabled)
	_style_button(_lobby_preset_classic_btn, on_bg if is_buck else off_bg, on_bd if is_buck else off_bd, 11, Vector2(96, 30))
	_style_button(_lobby_preset_escalating_btn, on_bg if is_classic else off_bg, on_bd if is_classic else off_bd, 11, Vector2(106, 30))
	_style_button(_lobby_preset_cards_btn, on_bg if is_fast else off_bg, on_bd if is_fast else off_bd, 11, Vector2(104, 30))

	var mode_names: Array[String] = ["Mod: Buckshot", "Mod: Her Tur Çevir", "Mod: Artan Gerilim"]
	_lobby_mode_btn.text = mode_names[clampi(_selected_mode, 0, 2)]
	_style_button(_lobby_mode_btn, on_bg, on_bd, 11, Vector2(138, 32))

	var hp_vals: Array[int] = [3, 2, 1]
	for i in range(_lobby_hp_btns.size()):
		var act_lh: bool = (_selected_hp == hp_vals[i])
		_style_button(_lobby_hp_btns[i], on_bg if act_lh else off_bg, on_bd if act_lh else off_bd, 11, Vector2(62, 32))

	for i in range(_lobby_bullet_btns.size()):
		var active: bool = (_selected_bullets == i + 1)
		_lobby_bullet_btns[i].visible = (_selected_mode != MatchController.RuleMode.BUCKSHOT)
		_style_button(_lobby_bullet_btns[i], on_bg if active else off_bg, on_bd if active else off_bd, 11, Vector2(54, 32))

	_lobby_seats_btn.text = "Koltuk: %d" % _lobby_max_seats
	_style_button(_lobby_seats_btn, Color(0.18, 0.24, 0.32, 0.92), Color(0.56, 0.78, 0.96, 0.78), 11, Vector2(84, 32))

	_lobby_esc_btn.visible = (_selected_mode != MatchController.RuleMode.BUCKSHOT)
	_lobby_esc_btn.text = "Kızışan: %s" % ("AÇIK" if _escalating_table else "KAPALI")
	_style_button(_lobby_esc_btn, on_bg if _escalating_table else off_bg, on_bd if _escalating_table else off_bd, 11, Vector2(118, 32))

	_lobby_cards_btn.text = "Kartlar: %s" % ("AÇIK" if _bar_cards_enabled else "KAPALI")
	_style_button(_lobby_cards_btn, on_bg if _bar_cards_enabled else off_bg, on_bd if _bar_cards_enabled else off_bd, 11, Vector2(106, 32))

	_lobby_fill_bots_btn.text = "Bot Doldur: %s" % ("AÇIK" if _lobby_fill_bots else "KAPALI")
	_style_button(_lobby_fill_bots_btn, on_bg if _lobby_fill_bots else off_bg, on_bd if _lobby_fill_bots else off_bd, 11, Vector2(124, 32))


func _collect_lobby_settings() -> Dictionary:
	return {
		"rule_mode": _selected_mode,
		"max_hp": _selected_hp,
		"initial_bullets": _selected_bullets,
		"escalating_table": _escalating_table,
		"bar_cards_enabled": _bar_cards_enabled,
		"fill_bots": _lobby_fill_bots,
		"max_seats": _lobby_max_seats,
	}


func get_lobby_settings() -> Dictionary:
	return _collect_lobby_settings()


func _emit_lobby_settings() -> void:
	if _lobby_is_host:
		lobby_settings_changed.emit(_collect_lobby_settings())


func _on_copy_code_pressed() -> void:
	if _current_room_code.is_empty():
		return
	DisplayServer.clipboard_set(_current_room_code)
	_copy_reset_gen += 1
	var my_gen: int = _copy_reset_gen
	_lobby_copy_btn.text = "KOPYALANDI ✓"
	get_tree().create_timer(1.6).timeout.connect(func() -> void:
		if my_gen == _copy_reset_gen and _lobby_copy_btn:
			_lobby_copy_btn.text = "KODU KOPYALA"
	)


func _apply_chrome_for_mode() -> void:
	var in_match: bool = (_ui_mode == UIMode.IN_MATCH)
	var in_lobby: bool = (_ui_mode == UIMode.ONLINE_LOBBY)

	_inmatch_left_panel.visible = in_match
	_ping_panel.visible = (in_match and _is_online_match) or in_lobby
	_mute_btn.visible = in_match or in_lobby
	_exit_match_btn.visible = in_match
	_exit_match_btn.text = "ÇIK" if _is_online_match else "MENÜ"
	_room_badge_panel.visible = in_match and _is_online_match and not _current_room_code.is_empty()
	_room_badge_label.text = "ODA: %s" % _current_room_code

	_turn_panel.visible = in_match and not _is_spectating
	_spectator_panel.visible = in_match and _is_spectating
	if _spectator_nav_panel:
		_spectator_nav_panel.visible = in_match and _is_spectating
	if not in_match:
		_afk_panel.visible = false
	_roster_panel.visible = in_match

	_lobby_code_panel.visible = in_lobby
	_lobby_roster_panel.visible = in_lobby
	_lobby_bottom_panel.visible = in_lobby

	if not in_match:
		_cards_panel.visible = false
		_target_panel.visible = false
		_action_bar.visible = false
		_spectator_restart_btn.visible = false
	elif _is_spectating:
		_cards_panel.visible = false
		_target_panel.visible = false
		_spectator_restart_btn.visible = not _is_online_match

	_emote_btn.visible = in_match or in_lobby
	if not (in_match or in_lobby):
		_emote_popup.visible = false


func _apply_safe_area_margins() -> void:
	if not _safe_margin:
		return
	var base_pad: int = 16
	var screen_size: Vector2i = DisplayServer.screen_get_size()
	var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
	var vp_size: Vector2 = get_viewport().get_visible_rect().size

	var pad_left: int = base_pad
	var pad_right: int = base_pad
	var pad_top: int = base_pad
	var pad_bottom: int = base_pad

	if screen_size.x > 0 and screen_size.y > 0 and safe_rect.size.x > 0 and safe_rect.size.y > 0:
		var sx: float = vp_size.x / float(screen_size.x)
		var sy: float = vp_size.y / float(screen_size.y)
		pad_left = maxi(base_pad, int(ceil(float(safe_rect.position.x) * sx)) + 10)
		pad_top = maxi(base_pad, int(ceil(float(safe_rect.position.y) * sy)) + 8)
		var right_inset: int = screen_size.x - (safe_rect.position.x + safe_rect.size.x)
		var bottom_inset: int = screen_size.y - (safe_rect.position.y + safe_rect.size.y)
		pad_right = maxi(base_pad, int(ceil(float(right_inset) * sx)) + 10)
		pad_bottom = maxi(base_pad, int(ceil(float(bottom_inset) * sy)) + 8)

	_safe_margin.add_theme_constant_override("margin_left", pad_left)
	_safe_margin.add_theme_constant_override("margin_right", pad_right)
	_safe_margin.add_theme_constant_override("margin_top", pad_top)
	_safe_margin.add_theme_constant_override("margin_bottom", pad_bottom)

	if _menu_backdrop:
		_menu_backdrop.add_theme_constant_override("margin_left", pad_left + 12)
		_menu_backdrop.add_theme_constant_override("margin_right", pad_right + 12)
		_menu_backdrop.add_theme_constant_override("margin_top", pad_top + 8)
		_menu_backdrop.add_theme_constant_override("margin_bottom", pad_bottom + 8)


# ==============================================================================
# PUBLIC API
# ==============================================================================

func set_profile_values(pname: String, app_id: int) -> void:
	set_custom_profile_values(pname, app_id % 4, (app_id % 4) == 2, app_id)


func set_custom_profile_values(pname: String, hat: int, glasses: bool, coat: int) -> void:
	_profile_name = pname
	_profile_hat = clampi(hat, 0, 3)
	_profile_glasses = glasses
	_profile_coat = clampi(coat, 0, NoirCharacter.COAT_TONES.size() - 1)
	if _menu_name_edit and _menu_name_edit.text != _profile_name:
		_menu_name_edit.text = _profile_name
	_refresh_customization_ui()


func set_fast_sync_state(enabled: bool) -> void:
	_fast_sync_on = enabled
	_refresh_fast_sync_button()


func set_server_configured(configured: bool) -> void:
	_server_configured = configured
	if _menu_server_badge:
		if _server_configured:
			_menu_server_badge.text = "● Sunucu: Hazır"
			_menu_server_badge.add_theme_color_override("font_color", Color(0.46, 0.94, 0.56))
		else:
			_menu_server_badge.text = "● Sunucu: Ayarlanmadı"
			_menu_server_badge.add_theme_color_override("font_color", Color(0.98, 0.72, 0.34))


func update_ping_display(ping_ms: int, synced: bool, sse_live: bool) -> void:
	if not _ping_panel or not _ping_label:
		return
	var p_txt: String = ("%dms" % ping_ms) if ping_ms > 0 else "--ms"
	var mode_tag: String = "SSE CANLI" if sse_live else "YEDEK"
	if not synced or ping_ms > 280:
		_ping_panel.add_theme_stylebox_override("panel", _make_style(Color(0.22, 0.04, 0.04, 0.95), Color(0.96, 0.36, 0.32, 0.88), 9, 10, 4))
		_ping_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.76))
		_ping_label.text = "PING: %s • GECİKMELİ (%s)" % [p_txt, mode_tag]
	elif ping_ms > 140 or not sse_live:
		_ping_panel.add_theme_stylebox_override("panel", _make_style(Color(0.18, 0.12, 0.03, 0.95), Color(0.96, 0.78, 0.30, 0.86), 9, 10, 4))
		_ping_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62))
		_ping_label.text = "PING: %s • SENKRONİZE (%s)" % [p_txt, mode_tag]
	else:
		_ping_panel.add_theme_stylebox_override("panel", _make_style(Color(0.03, 0.12, 0.06, 0.95), Color(0.36, 0.94, 0.54, 0.86), 9, 10, 4))
		_ping_label.add_theme_color_override("font_color", Color(0.70, 1.0, 0.78))
		_ping_label.text = "PING: %s • %s" % [p_txt, mode_tag]


func show_main_menu() -> void:
	_ui_mode = UIMode.MAIN_MENU
	_is_online_match = false
	_is_online_end = false
	_is_spectating = false
	_target_select_active = false
	_current_room_code = ""
	clear_death_overlay()
	_menu_backdrop.visible = true
	_menu_status_label.text = ""
	_menu_status_label.visible = false
	_join_modal.visible = false
	_settings_modal.visible = false
	_overlay_backdrop.visible = false
	_apply_chrome_for_mode()


func show_start_overlay() -> void:
	show_offline_setup_overlay()


func show_offline_setup_overlay() -> void:
	_ui_mode = UIMode.OFFLINE_SETUP
	_is_online_end = false
	_is_spectating = false
	clear_death_overlay()
	_menu_backdrop.visible = false
	_join_modal.visible = false
	_settings_modal.visible = false
	_overlay_title.text = "LAST SHOT BAR"
	_overlay_title.add_theme_color_override("font_color", Color(0.98, 0.80, 0.44))
	_overlay_subtitle.text = "4 Kişilik 3D Rus Ruleti • 1 Oyuncu + 3 Bot"
	_overlay_stats.visible = false
	_overlay_offline_controls.visible = true
	_overlay_guest_wait_label.visible = false
	_overlay_start_btn.visible = true
	_overlay_start_btn.text = "MAÇI BAŞLAT"
	_overlay_secondary_btn.visible = false
	_overlay_menu_btn.text = "ANA MENÜ"
	_overlay_backdrop.visible = true
	_apply_chrome_for_mode()


func show_join_modal() -> void:
	_menu_status_label.text = ""
	_menu_status_label.visible = false
	_join_status_label.visible = false
	_join_modal.visible = true


func show_online_settings_modal(message: String = "", current_custom_url: String = "") -> void:
	if _menu_status_label:
		_menu_status_label.text = ""
		_menu_status_label.visible = false
	if _settings_url_edit:
		var prefill: String = current_custom_url if not current_custom_url.is_empty() else OnlineManager.get_custom_database_url()
		_settings_url_edit.text = prefill
	_fast_sync_on = OnlineManager.fast_sync_enabled
	_refresh_fast_sync_button()
	if not message.is_empty():
		_settings_status_label.text = message
		_settings_status_label.add_theme_color_override("font_color", Color(0.98, 0.76, 0.42))
		_settings_status_label.visible = true
	elif OnlineManager.get_custom_database_url().is_empty() and not OnlineManager.get_bundled_database_url().is_empty():
		_settings_status_label.text = "Derleme içi (GitHub Secret) sunucu URL'si aktif."
		_settings_status_label.add_theme_color_override("font_color", Color(0.52, 0.94, 0.58))
		_settings_status_label.visible = true
	else:
		_settings_status_label.visible = false
	_settings_modal.visible = true


func show_online_settings_feedback(ok: bool, message: String) -> void:
	if not _settings_status_label:
		return
	_settings_status_label.text = message
	_settings_status_label.add_theme_color_override("font_color", Color(0.52, 0.94, 0.58) if ok else Color(1.0, 0.54, 0.44))
	_settings_status_label.visible = true


func show_network_error(message: String) -> void:
	if _join_modal.visible:
		_join_status_label.text = message
		_join_status_label.add_theme_color_override("font_color", Color(1.0, 0.52, 0.42))
		_join_status_label.visible = true
	elif _menu_backdrop.visible:
		_menu_status_label.text = message
		_menu_status_label.add_theme_color_override("font_color", Color(1.0, 0.52, 0.42))
		_menu_status_label.visible = true
	else:
		show_toast(message, "red", 2.6)


func show_online_lobby(code: String, room_data: Dictionary, is_host: bool) -> void:
	_ui_mode = UIMode.ONLINE_LOBBY
	_is_online_match = true
	_is_online_end = false
	_is_spectating = false
	_target_select_active = false
	_lobby_is_host = is_host
	_lobby_local_ready = is_host or OnlineManager.is_local_ready()
	_current_room_code = code
	_menu_backdrop.visible = false
	_join_modal.visible = false
	_settings_modal.visible = false
	_overlay_backdrop.visible = false
	_apply_chrome_for_mode()
	update_online_lobby(room_data, is_host)


func update_online_lobby(room_data: Dictionary, is_host: bool) -> void:
	_lobby_is_host = is_host
	_current_room_code = str(room_data.get("code", _current_room_code))
	_lobby_code_label.text = "ODA: %s" % _current_room_code

	var settings_raw: Variant = room_data.get("settings", {})
	var settings: Dictionary = settings_raw if settings_raw is Dictionary else {}
	_selected_mode = int(settings.get("rule_mode", _selected_mode))
	_selected_hp = clampi(int(settings.get("max_hp", _selected_hp)), 1, 3)
	_selected_bullets = clampi(int(settings.get("initial_bullets", _selected_bullets)), 1, 3)
	_escalating_table = bool(settings.get("escalating_table", _escalating_table))
	_bar_cards_enabled = bool(settings.get("bar_cards_enabled", _bar_cards_enabled))
	_lobby_fill_bots = bool(settings.get("fill_bots", _lobby_fill_bots))
	_lobby_max_seats = clampi(int(settings.get("max_seats", _lobby_max_seats)), 2, 6)

	var active_players: Array[Dictionary] = OnlineManager.get_active_players_sorted(room_data)
	_lobby_seats_count_label.text = "%d / %d KOLTUK" % [active_players.size(), _lobby_max_seats]

	var ready_count: int = 0
	for p in active_players:
		if bool(p.get("ready", false)):
			ready_count += 1
		if str(p.get("id", "")) == OnlineManager.player_id:
			_lobby_local_ready = bool(p.get("ready", is_host))

	_lobby_host_controls.visible = is_host
	_lobby_guest_info_label.visible = not is_host
	_lobby_start_btn.visible = is_host
	_lobby_ready_btn.visible = not is_host

	if is_host:
		_refresh_lobby_controls()
		var can_start: bool = (active_players.size() >= 2) or (_lobby_fill_bots and active_players.size() >= 1)
		_lobby_start_btn.disabled = not can_start
		_lobby_start_btn.text = "OYUNU BAŞLAT (%d/%d HAZIR)" % [ready_count, active_players.size()]
	else:
		_refresh_ready_button()
		var mode_txt: String = "Buckshot Modu" if _selected_mode == 0 else ("Her Turda Çevir" if _selected_mode == 1 else "Artan Gerilim")
		var crd_txt: String = "Açık" if _bar_cards_enabled else "Kapalı"
		var bot_txt: String = "Açık" if _lobby_fill_bots else "Kapalı"
		_lobby_guest_info_label.text = "%s • %d Can • Kart: %s • Bot: %s\nHazır durumunu seç — Host başlatınca maç başlar." % [
			mode_txt, _selected_hp, crd_txt, bot_txt
		]

	for child in _lobby_roster_vbox.get_children():
		_lobby_roster_vbox.remove_child(child)
		child.queue_free()

	var hdr := Label.new()
	hdr.text = "MASADAKİLER (%d/%d)" % [active_players.size(), _lobby_max_seats]
	hdr.add_theme_font_size_override("font_size", 11)
	hdr.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42))
	_lobby_roster_vbox.add_child(hdr)

	for p in active_players:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_lobby_roster_vbox.add_child(row)

		var coat_idx: int = clampi(int(p.get("coat", int(p.get("appearance", 0)))), 0, NoirCharacter.COAT_TONES.size() - 1)
		var dot := ColorRect.new()
		dot.color = (NoirCharacter.COAT_TONES[coat_idx]["coat"] as Color).lightened(0.28)
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)

		var n_lbl := Label.new()
		var me_tag: String = " (SEN)" if bool(p.get("is_local", str(p.get("id", "")) == OnlineManager.player_id)) else ""
		var host_tag: String = " [HOST]" if bool(p.get("is_host", false)) else ""
		n_lbl.text = "%s%s%s" % [str(p.get("name", "Oyuncu")), me_tag, host_tag]
		n_lbl.custom_minimum_size = Vector2(138, 0)
		n_lbl.add_theme_font_size_override("font_size", 12)
		n_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.56) if bool(p.get("is_host", false)) else Color(0.92, 0.88, 0.80))
		row.add_child(n_lbl)

		var is_rdy: bool = bool(p.get("ready", false))
		var r_lbl := Label.new()
		r_lbl.text = "HAZIR" if is_rdy else "HAZIR DEĞİL"
		r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r_lbl.custom_minimum_size = Vector2(78, 0)
		r_lbl.add_theme_font_size_override("font_size", 11)
		r_lbl.add_theme_color_override("font_color", Color(0.46, 0.96, 0.56) if is_rdy else Color(0.96, 0.68, 0.34))
		row.add_child(r_lbl)


func show_in_match_hud(is_online: bool, code: String = "") -> void:
	_ui_mode = UIMode.IN_MATCH
	_is_online_match = is_online
	_is_online_end = false
	_is_spectating = false
	_target_select_active = false
	clear_death_overlay()
	if not code.is_empty():
		_current_room_code = code
	_menu_backdrop.visible = false
	_join_modal.visible = false
	_settings_modal.visible = false
	_overlay_backdrop.visible = false
	_apply_chrome_for_mode()


func get_ui_mode() -> UIMode:
	return _ui_mode


func show_match_end_overlay(winner_name: String, player_won: bool, summary: Dictionary) -> void:
	_ui_mode = UIMode.MATCH_END
	_is_online_end = bool(summary.get("is_online", _is_online_match))
	_is_online_end_host = bool(summary.get("is_host", false))
	_target_select_active = false
	clear_death_overlay()

	_spectator_panel.visible = false
	if _spectator_nav_panel:
		_spectator_nav_panel.visible = false
	_turn_panel.visible = false
	_afk_panel.visible = false
	_cards_panel.visible = false
	_target_panel.visible = false
	_action_bar.visible = false
	_emote_popup.visible = false
	_spectator_restart_btn.visible = false

	_overlay_title.text = "KAZANDIN!" if player_won else "KAZANAN: %s" % winner_name.to_upper()
	_overlay_title.add_theme_color_override("font_color", Color(0.55, 0.94, 0.56) if player_won else Color(0.98, 0.72, 0.36))
	_overlay_subtitle.text = "Masada hayatta kalan son kişi sen oldun!" if player_won else "Masada hayatta kalan tek kişi %s oldu." % winner_name
	_overlay_stats.text = "Toplam Tur: %d  •  Toplam Tetik: %d  •  Senin Boş Tetiklerin: %d" % [
		int(summary.get("rounds", 1)),
		int(summary.get("turns", 0)),
		int(summary.get("player_dry_fires", 0)),
	]
	_overlay_stats.visible = true

	if _is_online_end:
		_overlay_offline_controls.visible = false
		if _is_online_end_host:
			_overlay_guest_wait_label.visible = false
			_overlay_start_btn.visible = true
			_overlay_start_btn.text = "TEKRAR OYNA (AYNI ODA)"
			_overlay_secondary_btn.visible = true
			_overlay_secondary_btn.text = "LOBİYE DÖN"
		else:
			_overlay_guest_wait_label.visible = true
			_overlay_start_btn.visible = false
			_overlay_secondary_btn.visible = false
		_overlay_menu_btn.text = "ODADAN ÇIK"
	else:
		_overlay_offline_controls.visible = true
		_overlay_guest_wait_label.visible = false
		_overlay_start_btn.visible = true
		_overlay_start_btn.text = "YENİDEN OYNA"
		_overlay_secondary_btn.visible = false
		_overlay_menu_btn.text = "ANA MENÜ"

	_overlay_backdrop.visible = true


func set_muted_state(muted: bool) -> void:
	if _mute_btn:
		_mute_btn.text = "SES: KAPALI" if muted else "SES: AÇIK"


func update_afk_timer(active: bool, seconds_left: int, is_my_turn: bool) -> void:
	if not _afk_panel or not _afk_label:
		return
	if not active or _ui_mode != UIMode.IN_MATCH:
		_afk_panel.visible = false
		return
	_afk_panel.visible = true
	var urgent: bool = (seconds_left <= 5)
	_afk_label.text = ("⏱ SEN: %ds" % seconds_left) if is_my_turn else ("⏱ %ds" % seconds_left)
	if urgent:
		_afk_panel.add_theme_stylebox_override("panel", _make_style(Color(0.52, 0.08, 0.08, 0.94), Color(1.0, 0.36, 0.30, 0.96), 10, 12, 3))
		_afk_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.88))
	else:
		_afk_panel.add_theme_stylebox_override("panel", _make_style(Color(0.24, 0.14, 0.05, 0.90), Color(0.95, 0.70, 0.28, 0.85), 10, 12, 3))
		_afk_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.56))


func update_match_snapshot(snapshot: Dictionary) -> void:
	var alive_c: int = int(snapshot.get("alive_count", 4))
	var total_p: int = int(snapshot.get("total_players", 4))
	var round_n: int = int(snapshot.get("round_number", 1))
	var active_name: String = str(snapshot.get("active_name", "-"))
	var active_id: int = int(snapshot.get("active_id", 0))
	var local_id: int = int(snapshot.get("local_id", 0))
	var dir_arrow: String = "↻" if int(snapshot.get("direction", 1)) > 0 else "↺"

	_round_alive_label.text = "TUR %d • %d / %d HAYATTA %s" % [round_n, alive_c, total_p, dir_arrow]
	var odds_raw: String = str(snapshot.get("odds_text", "1 / 6"))
	var is_heavy: bool = bool(snapshot.get("heavy_round", false))
	if int(snapshot.get("rule_mode", 0)) == MatchController.RuleMode.BUCKSHOT:
		_odds_label.text = ("%s • [2x HASAR!]" % odds_raw) if is_heavy else odds_raw
	else:
		_odds_label.text = ("MERMİ: %s • [2x!]" % odds_raw) if is_heavy else ("MERMİ: %s" % odds_raw)
	_odds_label.add_theme_color_override("font_color", Color(1.0, 0.30, 0.20) if is_heavy else Color(0.96, 0.56, 0.32))

	var player_alive_flag: bool = bool(snapshot.get("player_alive", true))
	if not player_alive_flag and _ui_mode == UIMode.IN_MATCH:
		_is_spectating = true
		_cards_panel.visible = false
		_action_bar.visible = false
		_target_panel.visible = false

	if _ui_mode == UIMode.IN_MATCH:
		if _is_spectating:
			_turn_panel.visible = false
			_afk_panel.visible = false
			_spectator_panel.visible = true
			if _spectator_nav_panel:
				_spectator_nav_panel.visible = true
			_spectator_sub_label.text = "(Sıra: %s)" % active_name
		else:
			_turn_panel.visible = true
			_spectator_panel.visible = false
			if _spectator_nav_panel:
				_spectator_nav_panel.visible = false
			_turn_banner_label.text = "SIRA SENDE" if active_id == local_id else "SIRA: %s" % active_name.to_upper()

	for child in _roster_vbox.get_children():
		_roster_vbox.remove_child(child)
		child.queue_free()

	var roster: Array = snapshot.get("roster", [])
	var max_hp_snap: int = int(snapshot.get("max_hp", 3))
	var compact: bool = roster.size() > 4
	_roster_vbox.add_theme_constant_override("separation", 2 if compact else 4)
	var f_sz: int = 12 if compact else 13
	for item in roster:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_roster_vbox.add_child(row)

		var is_alive: bool = bool(item["alive"])
		var is_active: bool = bool(item["is_active"])
		var is_cuffed: bool = bool(item.get("handcuffed", false))
		var is_local_row: bool = bool(item.get("is_local", int(item.get("id", -1)) == local_id))
		var dry_c: int = int(item["dry_fires"])
		var hp_c: int = int(item.get("hp", max_hp_snap))
		var hp_m: int = int(item.get("max_hp", max_hp_snap))

		var name_lbl := Label.new()
		var base_n: String = str(item["name"])
		name_lbl.text = ("%s (SEN)" % base_n) if (is_local_row and base_n != "Sen") else base_n
		name_lbl.custom_minimum_size = Vector2(98 if compact else 88, 0)
		name_lbl.add_theme_font_size_override("font_size", f_sz)

		var hp_lbl := Label.new()
		if hp_m > 1:
			var pips: String = ""
			for hi in range(hp_m):
				pips += "●" if (is_alive and hi < hp_c) else "○"
			hp_lbl.text = pips
			hp_lbl.add_theme_color_override("font_color", Color(1.0, 0.34, 0.24) if hp_c == 1 else Color(0.42, 0.96, 0.56))
		else:
			hp_lbl.text = "Boş: %d" % dry_c
			hp_lbl.add_theme_color_override("font_color", Color(0.68, 0.72, 0.66) if is_alive else Color(0.45, 0.40, 0.40))
		hp_lbl.custom_minimum_size = Vector2(52, 0)
		hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hp_lbl.add_theme_font_size_override("font_size", f_sz - 1)

		var status_lbl := Label.new()
		status_lbl.custom_minimum_size = Vector2(64, 0)
		status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		status_lbl.add_theme_font_size_override("font_size", f_sz - 1)

		if not is_alive:
			name_lbl.add_theme_color_override("font_color", Color(0.52, 0.44, 0.44))
			status_lbl.text = "ELENDİ"
			status_lbl.add_theme_color_override("font_color", Color(0.96, 0.36, 0.32))
		elif is_cuffed:
			name_lbl.add_theme_color_override("font_color", Color(0.72, 0.88, 1.0))
			status_lbl.text = "KİLİTLİ"
			status_lbl.add_theme_color_override("font_color", Color(0.54, 0.84, 1.0))
		elif is_active:
			name_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.46))
			status_lbl.text = "SIRA"
			status_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.38))
		else:
			name_lbl.add_theme_color_override("font_color", Color(0.86, 0.82, 0.76))
			status_lbl.text = "—"
			status_lbl.add_theme_color_override("font_color", Color(0.52, 0.48, 0.45))

		row.add_child(name_lbl)
		row.add_child(hp_lbl)
		row.add_child(status_lbl)


func update_player_cards(cards: Array, can_use: bool) -> void:
	_last_cards_cache = cards.duplicate()
	for child in _cards_hbox.get_children():
		_cards_hbox.remove_child(child)
		child.queue_free()

	# Secret cards panel is strictly private to the living local player during an active match
	# Also hidden temporarily while Target Selection bar is open so they NEVER overlap!
	if _is_spectating or _ui_mode != UIMode.IN_MATCH or cards.is_empty() or _target_select_active:
		_cards_panel.visible = false
		return

	_cards_panel.visible = true
	var card_w: int = 108 if cards.size() >= 4 else 124
	for i in range(cards.size()):
		var ctype: int = int(cards[i])
		var title: String = "KELEPÇE\nSıradakini kilitle"
		var bg := Color(0.12, 0.22, 0.34, 0.92)
		var bd := Color(0.52, 0.82, 0.98, 0.88)
		match ctype:
			MatchController.CardType.HANDCUFFS:
				title = "KELEPÇE\n1 tur kilitle"
				bg = Color(0.12, 0.22, 0.34, 0.92)
				bd = Color(0.52, 0.82, 0.98, 0.88)
			MatchController.CardType.WHISKEY:
				title = "VİSKİ\nSıranı pas geç"
				bg = Color(0.36, 0.19, 0.08, 0.92)
				bd = Color(0.96, 0.72, 0.30, 0.88)
			MatchController.CardType.MAGNIFIER:
				title = "BÜYÜTEÇ\nHazneye bak"
				bg = Color(0.12, 0.30, 0.19, 0.92)
				bd = Color(0.46, 0.94, 0.60, 0.88)
			MatchController.CardType.BEER:
				title = "BİRA\nMermi boşalt"
				bg = Color(0.38, 0.24, 0.08, 0.92)
				bd = Color(0.98, 0.80, 0.36, 0.90)
			MatchController.CardType.INVERTER:
				title = "DEĞİŞTİRİCİ\nDolu↔Boş"
				bg = Color(0.24, 0.11, 0.34, 0.94)
				bd = Color(0.84, 0.56, 1.0, 0.92)
			MatchController.CardType.HEAVY_ROUND:
				title = "AĞIR MERMİ\n2x Hasar"
				bg = Color(0.42, 0.09, 0.09, 0.95)
				bd = Color(1.0, 0.36, 0.26, 0.96)
			MatchController.CardType.CIGARETTE:
				title = "SİGARA\n+1 Can"
				bg = Color(0.10, 0.30, 0.24, 0.94)
				bd = Color(0.46, 0.96, 0.74, 0.92)

		var btn := Button.new()
		btn.text = title
		if _card_icons.has(ctype):
			btn.icon = _card_icons[ctype] as Texture2D
			btn.expand_icon = false
		_style_button(btn, bg, bd, 10 if cards.size() >= 4 else 11, Vector2(card_w, 54))
		btn.disabled = not can_use
		var slot_idx: int = i
		btn.pressed.connect(func() -> void: card_used.emit(slot_idx))
		_cards_hbox.add_child(btn)


func set_target_selection(active: bool, targets: Array) -> void:
	_target_select_active = active and (_ui_mode == UIMode.IN_MATCH) and not _is_spectating
	for child in _target_hbox.get_children():
		_target_hbox.remove_child(child)
		child.queue_free()

	if not _target_select_active or targets.is_empty():
		_target_panel.visible = false
		if not _is_spectating and _ui_mode == UIMode.IN_MATCH and not _last_cards_cache.is_empty():
			_cards_panel.visible = true
		return

	_action_bar.visible = false
	_cards_panel.visible = false
	_target_panel.visible = true

	var locked_tid: String = ""
	for t in targets:
		var td: Dictionary = t as Dictionary
		var tid: String = str(td.get("id", ""))
		var tname: String = str(td.get("name", "Hedef"))
		var is_locked: bool = bool(td.get("locked", false))
		var tb := Button.new()
		if is_locked:
			locked_tid = tid
			tb.text = "▸ %s" % tname.to_upper()
			var sel_bg := Color(0.42, 0.28, 0.08, 0.98)
			var sel_bd := Color(1.0, 0.84, 0.32, 1.0)
			_style_button(tb, sel_bg, sel_bd, 13, Vector2(138, 46), true)
			var sel_sb: StyleBoxFlat = _make_style(sel_bg, sel_bd, 11, 13, 7, 3, true)
			tb.add_theme_stylebox_override("normal", sel_sb)
			tb.add_theme_stylebox_override("hover", sel_sb)
		else:
			tb.text = tname.to_upper()
			_style_button(tb, Color(0.08, 0.28, 0.16, 0.95), Color(0.32, 0.84, 0.50, 0.88), 13, Vector2(126, 46), false)
		tb.pressed.connect(_on_target_btn_pressed.bind(tid))
		_target_hbox.add_child(tb)

	var cancel_btn := Button.new()
	cancel_btn.text = "İPTAL"
	_style_button(cancel_btn, Color(0.18, 0.15, 0.14, 0.94), Color(0.62, 0.54, 0.48, 0.80), 13, Vector2(78, 46))
	cancel_btn.pressed.connect(func() -> void: target_select_cancelled.emit())
	_target_hbox.add_child(cancel_btn)

	# Single rightmost crimson confirm button!
	var fire_btn := Button.new()
	fire_btn.text = "TETİĞİ ÇEK"
	_style_button(fire_btn, Color(0.76, 0.10, 0.10, 0.98), Color(1.0, 0.44, 0.34, 0.98), 14, Vector2(148, 46), not locked_tid.is_empty())
	fire_btn.disabled = locked_tid.is_empty()
	if not locked_tid.is_empty():
		fire_btn.pressed.connect(_on_target_fire_pressed.bind(locked_tid))
	_target_hbox.add_child(fire_btn)


func _on_target_btn_pressed(tid: String) -> void:
	target_selected.emit(tid)


func _on_target_fire_pressed(tid: String) -> void:
	target_fire_confirmed.emit(tid)


func set_player_controls(can_spin: bool, can_pull: bool, show_spin: bool) -> void:
	if _ui_mode != UIMode.IN_MATCH or _is_spectating:
		_action_bar.visible = false
		_target_panel.visible = false
		return
	if _target_select_active and can_pull:
		_action_bar.visible = false
		return
	_action_bar.visible = can_spin or can_pull
	_spin_btn.visible = show_spin
	_spin_btn.disabled = not can_spin
	_shoot_self_btn.disabled = not can_pull
	_shoot_other_btn.disabled = not can_pull


func set_spectator_mode(is_spectating: bool) -> void:
	_is_spectating = is_spectating
	if is_spectating:
		_target_select_active = false
		_last_cards_cache.clear()
		_cards_panel.visible = false
		for child in _cards_hbox.get_children():
			_cards_hbox.remove_child(child)
			child.queue_free()
		for child in _target_hbox.get_children():
			_target_hbox.remove_child(child)
			child.queue_free()
		_target_panel.visible = false
		_action_bar.visible = false
		_emote_popup.visible = false
		_afk_panel.visible = false
	if _ui_mode == UIMode.IN_MATCH:
		_turn_panel.visible = not is_spectating
		_spectator_panel.visible = is_spectating
		if _spectator_nav_panel:
			_spectator_nav_panel.visible = is_spectating
		_spectator_restart_btn.visible = is_spectating and not _is_online_match
	else:
		_spectator_panel.visible = false
		if _spectator_nav_panel:
			_spectator_nav_panel.visible = false
		_spectator_restart_btn.visible = false


func update_spectator_target(target_name: String, auto_follow: bool) -> void:
	if _spec_target_label:
		_spec_target_label.text = "İZLENEN: %s" % target_name.to_upper()
	if _spec_auto_btn:
		_spec_auto_btn.text = "OTO TAKİP: %s" % ("AÇIK" if auto_follow else "KAPALI")
		_style_button(
			_spec_auto_btn,
			Color(0.10, 0.34, 0.20, 0.95) if auto_follow else Color(0.18, 0.14, 0.13, 0.92),
			Color(0.42, 0.94, 0.56, 0.88) if auto_follow else Color(0.58, 0.48, 0.40, 0.72),
			11,
			Vector2(126, 36)
		)


func _set_eyelid_progress(p: float) -> void:
	var c: float = clampf(p, 0.0, 1.0)
	var show_any: bool = (c > 0.001)
	if _eyelid_top:
		_eyelid_top.visible = show_any
		_eyelid_top.anchor_top = 0.0
		_eyelid_top.anchor_bottom = 0.58 * c
	if _eyelid_bottom:
		_eyelid_bottom.visible = show_any
		_eyelid_bottom.anchor_top = 1.0 - 0.58 * c
		_eyelid_bottom.anchor_bottom = 1.0
	if _eyelid_blackout:
		var blk_a: float = clampf((c - 0.82) / 0.18, 0.0, 1.0)
		_eyelid_blackout.visible = (blk_a > 0.001)
		_eyelid_blackout.color.a = blk_a


func open_eyelids(duration: float = 0.50) -> void:
	if _eyelid_tween and _eyelid_tween.is_valid():
		_eyelid_tween.kill()
	_eyelid_tween = create_tween()
	_eyelid_tween.tween_method(_set_eyelid_progress, 1.0, 0.0, maxf(0.05, duration)) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _death_stamp_panel and _death_stamp_panel.visible:
		var fade_tw := create_tween()
		fade_tw.tween_property(_death_stamp_panel, "modulate:a", 0.0, 0.25)
		fade_tw.chain().tween_callback(func() -> void:
			if _death_stamp_panel:
				_death_stamp_panel.visible = false
		)
	if _death_vignette_rect:
		var v_tw := create_tween()
		v_tw.tween_property(_death_vignette_rect, "modulate:a", 0.16, 0.45)
	if _death_dim_rect:
		var d_tw := create_tween()
		d_tw.tween_property(_death_dim_rect, "color:a", 0.0, 0.45)


func play_spectator_blink(on_mid_dark: Callable, close_dur: float = 0.24, hold_dur: float = 0.14, open_dur: float = 0.28) -> void:
	if _eyelid_tween and _eyelid_tween.is_valid():
		_eyelid_tween.kill()
	_eyelid_tween = create_tween()
	_eyelid_tween.tween_method(_set_eyelid_progress, 0.0, 1.0, close_dur) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_eyelid_tween.chain().tween_callback(func() -> void:
		if on_mid_dark.is_valid():
			on_mid_dark.call()
	)
	_eyelid_tween.chain().tween_interval(hold_dur)
	_eyelid_tween.chain().tween_method(_set_eyelid_progress, 1.0, 0.0, open_dur) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func set_tension_vignette(active: bool) -> void:
	if not _vignette_rect:
		return
	if _vignette_tween and _vignette_tween.is_valid():
		_vignette_tween.kill()
	_vignette_tween = create_tween()
	_vignette_tween.tween_property(_vignette_rect, "modulate:a", 0.76 if active else 0.0, 0.35 if active else 0.25)


func play_crimson_hit_flash() -> void:
	if not _hit_flash_rect:
		return
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_hit_flash_rect.color = Color(0.88, 0.05, 0.04, 0.82)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_hit_flash_rect, "color:a", 0.0, 0.65).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)


func play_death_sequence(killer_name: String, is_self_shot: bool) -> void:
	# Immediately strip all active turn & card UI so nothing ever lingers on screen!
	_is_spectating = true
	_target_select_active = false
	_last_cards_cache.clear()
	_turn_panel.visible = false
	_afk_panel.visible = false
	_cards_panel.visible = false
	_action_bar.visible = false
	_target_panel.visible = false
	if _spectator_nav_panel:
		_spectator_nav_panel.visible = false
	_emote_popup.visible = false
	for child in _cards_hbox.get_children():
		_cards_hbox.remove_child(child)
		child.queue_free()

	play_crimson_hit_flash()
	if _death_tween and _death_tween.is_valid():
		_death_tween.kill()
	if _eyelid_tween and _eyelid_tween.is_valid():
		_eyelid_tween.kill()

	_set_eyelid_progress(0.0)
	_eyelid_tween = create_tween()
	_eyelid_tween.tween_interval(0.25)
	_eyelid_tween.chain().tween_method(_set_eyelid_progress, 0.0, 1.0, 0.70) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)

	if _death_stamp_title:
		_death_stamp_title.text = "ELENDİN"
	if _death_stamp_sub:
		_death_stamp_sub.text = "KENDİNİ VURDUN" if is_self_shot else ("%s TARAFINDAN VURULDUN" % killer_name.to_upper())
	if _death_stamp_panel:
		_death_stamp_panel.visible = true
		_death_stamp_panel.modulate.a = 0.0
		_death_stamp_panel.scale = Vector2(1.25, 1.25)
		_death_stamp_panel.pivot_offset = _death_stamp_panel.size * 0.5

	_death_tween = create_tween()
	_death_tween.set_parallel(true)
	if _death_vignette_rect:
		_death_vignette_rect.modulate.a = 0.0
		_death_tween.tween_property(_death_vignette_rect, "modulate:a", 0.94, 0.25)
	if _death_dim_rect:
		_death_dim_rect.color = Color(0.05, 0.04, 0.04, 0.0)
		_death_tween.tween_property(_death_dim_rect, "color:a", 0.42, 0.45)
	if _death_stamp_panel:
		_death_tween.tween_property(_death_stamp_panel, "modulate:a", 1.0, 0.22)
		_death_tween.tween_property(_death_stamp_panel, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func clear_death_overlay() -> void:
	if _death_tween and _death_tween.is_valid():
		_death_tween.kill()
	if _eyelid_tween and _eyelid_tween.is_valid():
		_eyelid_tween.kill()
	_set_eyelid_progress(0.0)
	if _death_vignette_rect:
		_death_vignette_rect.modulate.a = 0.0
	if _death_dim_rect:
		_death_dim_rect.color.a = 0.0
	if _death_stamp_panel:
		_death_stamp_panel.visible = false


func show_toast(text: String, accent: String = "amber", duration: float = 1.4) -> void:
	var border_col := Color(0.92, 0.68, 0.30, 0.88)
	var text_col := Color(1.0, 0.94, 0.82)
	if accent == "green":
		border_col = Color(0.40, 0.92, 0.52, 0.92)
		text_col = Color(0.76, 1.0, 0.80)
	elif accent == "red":
		border_col = Color(0.96, 0.32, 0.28, 0.95)
		text_col = Color(1.0, 0.76, 0.74)

	_toast_panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.055, 0.05, 0.90), border_col, 14, 24, 12, 1, true))
	_toast_label.text = text
	_toast_label.add_theme_color_override("font_color", text_col)
	_toast_panel.visible = true
	_toast_panel.modulate.a = 0.0

	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.14)
	_toast_tween.tween_interval(maxf(0.35, duration - 0.34))
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.22)
	_toast_tween.tween_callback(func() -> void:
		_toast_panel.visible = false
	)


func clear_toast() -> void:
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	if _toast_panel:
		_toast_panel.visible = false


func show_shell_sequence_strip(live_count: int, blank_count: int, duration: float = 2.0) -> void:
	if not _shell_strip_panel or not _shell_strip_hbox:
		return
	for child in _shell_strip_hbox.get_children():
		_shell_strip_hbox.remove_child(child)
		child.queue_free()

	if _shell_strip_label:
		_shell_strip_label.text = "%d DOLU  •  %d BOŞ" % [live_count, blank_count]

	for _i in range(live_count):
		var shell := PanelContainer.new()
		shell.add_theme_stylebox_override("panel", _make_style(Color(0.88, 0.16, 0.12, 0.98), Color(1.0, 0.56, 0.36, 1.0), 6, 6, 4, 2, true))
		shell.custom_minimum_size = Vector2(26, 42)
		var lbl := Label.new()
		lbl.text = "●"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.62))
		shell.add_child(lbl)
		_shell_strip_hbox.add_child(shell)

	for _j in range(blank_count):
		var blank := PanelContainer.new()
		blank.add_theme_stylebox_override("panel", _make_style(Color(0.24, 0.25, 0.28, 0.92), Color(0.56, 0.58, 0.62, 0.88), 6, 6, 4, 2, false))
		blank.custom_minimum_size = Vector2(26, 42)
		var blbl := Label.new()
		blbl.text = "○"
		blbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		blbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		blbl.add_theme_font_size_override("font_size", 14)
		blbl.add_theme_color_override("font_color", Color(0.76, 0.78, 0.82))
		blank.add_child(blbl)
		_shell_strip_hbox.add_child(blank)

	_shell_strip_panel.visible = true
	_shell_strip_panel.modulate.a = 0.0
	if _shell_strip_tween and _shell_strip_tween.is_valid():
		_shell_strip_tween.kill()
	_shell_strip_tween = create_tween()
	_shell_strip_tween.tween_property(_shell_strip_panel, "modulate:a", 1.0, 0.16)
	_shell_strip_tween.tween_interval(maxf(0.5, duration - 0.40))
	_shell_strip_tween.tween_property(_shell_strip_panel, "modulate:a", 0.0, 0.24)
	_shell_strip_tween.tween_callback(func() -> void:
		if _shell_strip_panel:
			_shell_strip_panel.visible = false
	)


func show_player_emote_2d(text: String, duration: float = 2.0, speaker_name: String = "Sen") -> void:
	if not _player_emote_bubble or not _player_emote_label:
		return
	_player_emote_label.text = "%s: \"%s\"" % [speaker_name, text]
	_player_emote_bubble.visible = true
	_player_emote_bubble.modulate.a = 0.0
	if _player_emote_tween and _player_emote_tween.is_valid():
		_player_emote_tween.kill()
	_player_emote_tween = create_tween()
	_player_emote_tween.tween_property(_player_emote_bubble, "modulate:a", 1.0, 0.14)
	_player_emote_tween.tween_interval(maxf(0.5, duration - 0.36))
	_player_emote_tween.tween_property(_player_emote_bubble, "modulate:a", 0.0, 0.22)
	_player_emote_tween.tween_callback(func() -> void:
		_player_emote_bubble.visible = false
	)
