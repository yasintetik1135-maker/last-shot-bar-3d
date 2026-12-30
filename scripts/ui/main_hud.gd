extends CanvasLayer
class_name MainHUD

signal start_match_requested(config: Dictionary)
signal spin_pressed
signal pull_trigger_pressed
signal card_used(slot_index: int)
signal emote_selected(text: String)
signal mute_toggled
signal restart_requested

const EMOTE_LINES: Array[String] = [
	"Terledin mi?",
	"Sıra sende",
	"Ucuz yırttım!",
	"Bol şans",
]

var _vignette_rect: TextureRect
var _hit_flash_rect: ColorRect
var _vignette_tween: Tween
var _flash_tween: Tween

var _safe_margin: MarginContainer
var _fps_label: Label
var _round_alive_label: Label
var _mute_btn: Button

var _turn_panel: PanelContainer
var _turn_banner_label: Label
var _odds_label: Label
var _spectator_panel: PanelContainer
var _spectator_sub_label: Label

var _roster_vbox: VBoxContainer

var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween

var _cards_hbox: HBoxContainer
var _action_bar: HBoxContainer
var _spin_btn: Button
var _pull_btn: Button
var _emote_btn: Button
var _emote_popup: PanelContainer
var _player_emote_bubble: PanelContainer
var _player_emote_label: Label
var _player_emote_tween: Tween
var _spectator_restart_btn: Button

var _overlay_backdrop: CenterContainer
var _overlay_title: Label
var _overlay_subtitle: Label
var _overlay_stats: Label
var _mode_classic_btn: Button
var _mode_escalating_btn: Button
var _bullet_btns: Array[Button] = []
var _escalating_toggle_btn: Button
var _cards_toggle_btn: Button
var _overlay_start_btn: Button

var _selected_mode: int = MatchController.RuleMode.SPIN_EVERY_TURN
var _selected_bullets: int = 1
var _escalating_table: bool = true
var _bar_cards_enabled: bool = true
var _is_spectating: bool = false
var _fps_timer: float = 0.0


func _ready() -> void:
	_build_screen_fx()
	_build_ui()
	_apply_safe_area_margins()
	get_viewport().size_changed.connect(_apply_safe_area_margins)
	show_start_overlay()


func _process(delta: float) -> void:
	_fps_timer += delta
	if _fps_timer >= 0.25:
		_fps_timer = 0.0
		if _fps_label:
			_fps_label.text = "FPS: %d" % Engine.get_frames_per_second()


func _make_style(bg: Color, border: Color, radius: int = 10, pad_h: int = 12, pad_v: int = 7) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


func _style_button(btn: Button, bg: Color, border: Color, font_size: int = 16, min_size: Vector2 = Vector2(180, 50)) -> void:
	btn.add_theme_stylebox_override("normal", _make_style(bg, border, 11, 14, 8))
	btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.14), border.lightened(0.12), 11, 14, 8))
	btn.add_theme_stylebox_override("pressed", _make_style(bg.darkened(0.18), border, 11, 14, 8))
	btn.add_theme_stylebox_override("disabled", _make_style(Color(0.12, 0.10, 0.10, 0.50), Color(0.32, 0.28, 0.26, 0.30), 11, 14, 8))
	btn.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.92))
	btn.add_theme_color_override("font_disabled_color", Color(0.54, 0.50, 0.46))
	btn.add_theme_font_size_override("font_size", font_size)
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = min_size


func _build_screen_fx() -> void:
	# Tension edge-darkening radial vignette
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

	# Crimson hit flash when the local player is shot
	_hit_flash_rect = ColorRect.new()
	_hit_flash_rect.name = "CrimsonHitFlash"
	_hit_flash_rect.color = Color(0.84, 0.06, 0.04, 0.0)
	_hit_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hit_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hit_flash_rect)


func _build_ui() -> void:
	_safe_margin = MarginContainer.new()
	_safe_margin.name = "SafeAreaMargin"
	_safe_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_safe_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_safe_margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.name = "RootVBox"
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe_margin.add_child(root_vbox)

	# --- TOP HUD ROW ---
	var top_bar := HBoxContainer.new()
	top_bar.name = "TopBar"
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(top_bar)

	# Top-Left: FPS + Round/Alive + Mute Button
	var left_hbox := HBoxContainer.new()
	left_hbox.add_theme_constant_override("separation", 8)
	left_hbox.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	left_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(left_hbox)

	var left_panel := PanelContainer.new()
	left_panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.06, 0.055, 0.82), Color(0.76, 0.58, 0.28, 0.45), 10, 12, 6))
	left_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_hbox.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 2)
	left_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_panel.add_child(left_vbox)

	_fps_label = Label.new()
	_fps_label.text = "FPS: 60"
	_fps_label.add_theme_font_size_override("font_size", 14)
	_fps_label.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42))
	left_vbox.add_child(_fps_label)

	_round_alive_label = Label.new()
	_round_alive_label.text = "TUR 1 • 4 / 4 HAYATTA"
	_round_alive_label.add_theme_font_size_override("font_size", 13)
	_round_alive_label.add_theme_color_override("font_color", Color(0.90, 0.84, 0.74))
	left_vbox.add_child(_round_alive_label)

	_mute_btn = Button.new()
	_mute_btn.text = "SES: AÇIK"
	_style_button(_mute_btn, Color(0.10, 0.09, 0.08, 0.84), Color(0.72, 0.56, 0.30, 0.55), 13, Vector2(92, 42))
	_mute_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_mute_btn.pressed.connect(func() -> void: mute_toggled.emit())
	left_hbox.add_child(_mute_btn)

	var sp_l := Control.new()
	sp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(sp_l)

	# Top-Center: EITHER Active Turn Panel OR Single Clean Spectator Strip (never both!)
	var center_vbox := VBoxContainer.new()
	center_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center_vbox.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	center_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(center_vbox)

	_turn_panel = PanelContainer.new()
	_turn_panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.065, 0.06, 0.86), Color(0.86, 0.64, 0.30, 0.65), 12, 16, 7))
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
	_odds_label.add_theme_color_override("font_color", Color(0.94, 0.54, 0.32))
	turn_hbox.add_child(_odds_label)

	_spectator_panel = PanelContainer.new()
	_spectator_panel.add_theme_stylebox_override("panel", _make_style(Color(0.42, 0.09, 0.09, 0.90), Color(0.96, 0.42, 0.36, 0.80), 12, 18, 7))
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

	var sp_r := Control.new()
	sp_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(sp_r)

	# Top-Right: Clean 3-Column Non-Overlapping Roster
	var roster_panel := PanelContainer.new()
	roster_panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.06, 0.055, 0.84), Color(0.70, 0.54, 0.30, 0.44), 10, 12, 7))
	roster_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	roster_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(roster_panel)

	_roster_vbox = VBoxContainer.new()
	_roster_vbox.add_theme_constant_override("separation", 4)
	_roster_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	roster_panel.add_child(_roster_vbox)

	# --- MIDDLE AREA: DRAMATIC TOAST ---
	var mid_center := CenterContainer.new()
	mid_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(mid_center)

	_toast_panel = PanelContainer.new()
	_toast_panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.06, 0.05, 0.88), Color(0.92, 0.68, 0.30, 0.85), 14, 24, 12))
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_center.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.text = ""
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 22)
	_toast_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.82))
	_toast_panel.add_child(_toast_label)

	# --- BOTTOM CONTROLS ROW ---
	var bottom_bar := HBoxContainer.new()
	bottom_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_bar.alignment = BoxContainer.ALIGNMENT_END
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(bottom_bar)

	# Bottom-Left: Player Bar Cards (up to 2 compact cards)
	_cards_hbox = HBoxContainer.new()
	_cards_hbox.add_theme_constant_override("separation", 8)
	_cards_hbox.size_flags_vertical = Control.SIZE_SHRINK_END
	_cards_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(_cards_hbox)

	var b_sp_l := Control.new()
	b_sp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_sp_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(b_sp_l)

	# Bottom-Center: Player Action Buttons
	_action_bar = HBoxContainer.new()
	_action_bar.add_theme_constant_override("separation", 14)
	_action_bar.visible = false
	_action_bar.size_flags_vertical = Control.SIZE_SHRINK_END
	_action_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(_action_bar)

	_spin_btn = Button.new()
	_spin_btn.text = "SİLİNDİRİ ÇEVİR"
	_style_button(_spin_btn, Color(0.56, 0.32, 0.09, 0.94), Color(0.95, 0.74, 0.34, 0.92), 18, Vector2(200, 56))
	_spin_btn.pressed.connect(func() -> void: spin_pressed.emit())
	_action_bar.add_child(_spin_btn)

	_pull_btn = Button.new()
	_pull_btn.text = "TETİĞİ ÇEK"
	_style_button(_pull_btn, Color(0.62, 0.12, 0.12, 0.94), Color(0.98, 0.44, 0.38, 0.92), 18, Vector2(200, 56))
	_pull_btn.pressed.connect(func() -> void: pull_trigger_pressed.emit())
	_action_bar.add_child(_pull_btn)

	var b_sp_r := Control.new()
	b_sp_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_sp_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(b_sp_r)

	# Bottom-Right: Emote Menu + Spectator Restart Button
	var right_bottom_vbox := VBoxContainer.new()
	right_bottom_vbox.add_theme_constant_override("separation", 8)
	right_bottom_vbox.size_flags_vertical = Control.SIZE_SHRINK_END
	right_bottom_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(right_bottom_vbox)

	# Compact 2D HUD speech bubble for the local player's emotes (never blocks 3D center view!)
	_player_emote_bubble = PanelContainer.new()
	_player_emote_bubble.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.065, 0.055, 0.88), Color(0.92, 0.72, 0.34, 0.78), 12, 14, 7))
	_player_emote_bubble.visible = false
	_player_emote_bubble.size_flags_horizontal = Control.SIZE_SHRINK_END
	_player_emote_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_bottom_vbox.add_child(_player_emote_bubble)

	_player_emote_label = Label.new()
	_player_emote_label.text = ""
	_player_emote_label.add_theme_font_size_override("font_size", 15)
	_player_emote_label.add_theme_color_override("font_color", Color(1.0, 0.93, 0.78))
	_player_emote_bubble.add_child(_player_emote_label)

	_emote_popup = PanelContainer.new()
	_emote_popup.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.065, 0.06, 0.94), Color(0.84, 0.64, 0.30, 0.70), 12, 8, 8))
	_emote_popup.visible = false
	right_bottom_vbox.add_child(_emote_popup)

	var emote_list := VBoxContainer.new()
	emote_list.add_theme_constant_override("separation", 6)
	_emote_popup.add_child(emote_list)
	for line in EMOTE_LINES:
		var eb := Button.new()
		eb.text = line
		_style_button(eb, Color(0.16, 0.13, 0.11, 0.92), Color(0.65, 0.50, 0.30, 0.50), 14, Vector2(150, 38))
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
	_style_button(_emote_btn, Color(0.14, 0.12, 0.10, 0.88), Color(0.76, 0.58, 0.32, 0.65), 15, Vector2(96, 48))
	_emote_btn.pressed.connect(func() -> void:
		_emote_popup.visible = not _emote_popup.visible
	)
	right_btn_hbox.add_child(_emote_btn)

	_spectator_restart_btn = Button.new()
	_spectator_restart_btn.text = "YENİDEN OYNA"
	_style_button(_spectator_restart_btn, Color(0.54, 0.28, 0.09, 0.94), Color(0.94, 0.72, 0.34, 0.90), 15, Vector2(160, 48))
	_spectator_restart_btn.visible = false
	_spectator_restart_btn.pressed.connect(func() -> void: restart_requested.emit())
	right_btn_hbox.add_child(_spectator_restart_btn)

	_build_overlay()


func _build_overlay() -> void:
	_overlay_backdrop = CenterContainer.new()
	_overlay_backdrop.name = "MatchOverlay"
	_overlay_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay_backdrop)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.05, 0.045, 0.94), Color(0.86, 0.64, 0.28, 0.78), 16, 26, 18))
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

	# Row 1: Rule Mode
	var mode_hbox := HBoxContainer.new()
	mode_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	mode_hbox.add_theme_constant_override("separation", 10)
	vbox.add_child(mode_hbox)

	_mode_classic_btn = Button.new()
	_mode_classic_btn.text = "Her Turda Çevir (Varsayılan)"
	_mode_classic_btn.pressed.connect(func() -> void:
		_selected_mode = MatchController.RuleMode.SPIN_EVERY_TURN
		_refresh_overlay_selectors()
	)
	mode_hbox.add_child(_mode_classic_btn)

	_mode_escalating_btn = Button.new()
	_mode_escalating_btn.text = "Çevirmeden Devam (1/6 → 1/1)"
	_mode_escalating_btn.pressed.connect(func() -> void:
		_selected_mode = MatchController.RuleMode.NO_RESPIN_ESCALATING
		_refresh_overlay_selectors()
	)
	mode_hbox.add_child(_mode_escalating_btn)

	# Row 2: Bullet Count (1 / 2 / 3)
	var bullet_hbox := HBoxContainer.new()
	bullet_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bullet_hbox.add_theme_constant_override("separation", 8)
	vbox.add_child(bullet_hbox)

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

	# Row 3: Escalating Table & Bar Cards toggles
	var toggles_hbox := HBoxContainer.new()
	toggles_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	toggles_hbox.add_theme_constant_override("separation", 10)
	vbox.add_child(toggles_hbox)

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

	_overlay_start_btn = Button.new()
	_overlay_start_btn.text = "MAÇI BAŞLAT"
	_style_button(_overlay_start_btn, Color(0.58, 0.30, 0.08, 0.96), Color(0.98, 0.76, 0.36, 0.95), 19, Vector2(260, 52))
	_overlay_start_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_overlay_start_btn.pressed.connect(func() -> void:
		_overlay_backdrop.visible = false
		_emote_popup.visible = false
		start_match_requested.emit({
			"rule_mode": _selected_mode,
			"initial_bullets": _selected_bullets,
			"escalating_table": _escalating_table,
			"bar_cards_enabled": _bar_cards_enabled,
		})
	)
	vbox.add_child(_overlay_start_btn)


func _refresh_overlay_selectors() -> void:
	var on_bg := Color(0.46, 0.25, 0.09, 0.95)
	var on_bd := Color(0.96, 0.74, 0.34, 0.95)
	var off_bg := Color(0.12, 0.10, 0.09, 0.85)
	var off_bd := Color(0.45, 0.38, 0.32, 0.50)

	_style_button(_mode_classic_btn, on_bg if _selected_mode == 0 else off_bg, on_bd if _selected_mode == 0 else off_bd, 13, Vector2(235, 42))
	_style_button(_mode_escalating_btn, on_bg if _selected_mode == 1 else off_bg, on_bd if _selected_mode == 1 else off_bd, 13, Vector2(235, 42))

	for i in range(_bullet_btns.size()):
		var active: bool = (_selected_bullets == i + 1)
		_style_button(_bullet_btns[i], on_bg if active else off_bg, on_bd if active else off_bd, 13, Vector2(154, 40))

	_escalating_toggle_btn.text = "Kızışan Masa (+1/6 Boş): %s" % ("AÇIK" if _escalating_table else "KAPALI")
	_style_button(_escalating_toggle_btn, on_bg if _escalating_table else off_bg, on_bd if _escalating_table else off_bd, 13, Vector2(240, 40))

	_cards_toggle_btn.text = "Bar Kartları: %s" % ("AÇIK" if _bar_cards_enabled else "KAPALI")
	_style_button(_cards_toggle_btn, on_bg if _bar_cards_enabled else off_bg, on_bd if _bar_cards_enabled else off_bd, 13, Vector2(220, 40))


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


func show_start_overlay() -> void:
	_overlay_title.text = "LAST SHOT BAR"
	_overlay_title.add_theme_color_override("font_color", Color(0.98, 0.80, 0.44))
	_overlay_subtitle.text = "4 Kişilik 3D Rus Ruleti • 1 Oyuncu + 3 Bot"
	_overlay_stats.visible = false
	_overlay_start_btn.text = "MAÇI BAŞLAT"
	_overlay_backdrop.visible = true
	_action_bar.visible = false
	_emote_popup.visible = false
	_spectator_restart_btn.visible = false
	_turn_panel.visible = true
	_spectator_panel.visible = false


func show_match_end_overlay(winner_name: String, player_won: bool, summary: Dictionary) -> void:
	_overlay_title.text = "KAZANDIN!" if player_won else "KAZANAN: %s" % winner_name.to_upper()
	_overlay_title.add_theme_color_override("font_color", Color(0.55, 0.94, 0.56) if player_won else Color(0.98, 0.72, 0.36))
	_overlay_subtitle.text = "Masada hayatta kalan son kişi sen oldun!" if player_won else "Masada hayatta kalan tek kişi %s oldu." % winner_name
	_overlay_stats.text = "Toplam Tur: %d  •  Toplam Tetik: %d  •  Senin Boş Tetiklerin: %d" % [
		int(summary.get("rounds", 1)),
		int(summary.get("turns", 0)),
		int(summary.get("player_dry_fires", 0)),
	]
	_overlay_stats.visible = true
	_overlay_start_btn.text = "YENİDEN OYNA"
	_overlay_backdrop.visible = true
	_action_bar.visible = false
	_emote_popup.visible = false
	_spectator_restart_btn.visible = false


func set_muted_state(muted: bool) -> void:
	if _mute_btn:
		_mute_btn.text = "SES: KAPALI" if muted else "SES: AÇIK"


func update_match_snapshot(snapshot: Dictionary) -> void:
	var alive_c: int = int(snapshot.get("alive_count", 4))
	var total_p: int = int(snapshot.get("total_players", 4))
	var round_n: int = int(snapshot.get("round_number", 1))
	var active_name: String = str(snapshot.get("active_name", "-"))
	var active_id: int = int(snapshot.get("active_id", 0))
	var dir_arrow: String = "↻" if int(snapshot.get("direction", 1)) > 0 else "↺"

	_round_alive_label.text = "TUR %d • %d / %d HAYATTA %s" % [round_n, alive_c, total_p, dir_arrow]
	_odds_label.text = "MERMİ: %s" % str(snapshot.get("odds_text", "1 / 6"))

	if _is_spectating:
		_turn_panel.visible = false
		_spectator_panel.visible = true
		_spectator_sub_label.text = "(Sıra: %s)" % active_name
	else:
		_turn_panel.visible = true
		_spectator_panel.visible = false
		_turn_banner_label.text = "SIRA SENDE" if active_id == 0 else "SIRA: %s" % active_name.to_upper()

	# Clean 3-column non-overlapping roster rows (Name | Boş: N | Status)
	for child in _roster_vbox.get_children():
		child.queue_free()

	var roster: Array = snapshot.get("roster", [])
	for item in roster:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_roster_vbox.add_child(row)

		var is_alive: bool = bool(item["alive"])
		var is_active: bool = bool(item["is_active"])
		var dry_c: int = int(item["dry_fires"])

		var name_lbl := Label.new()
		name_lbl.text = str(item["name"])
		name_lbl.custom_minimum_size = Vector2(64, 0)
		name_lbl.add_theme_font_size_override("font_size", 14)

		var dry_lbl := Label.new()
		dry_lbl.text = "Boş: %d" % dry_c
		dry_lbl.custom_minimum_size = Vector2(56, 0)
		dry_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		dry_lbl.add_theme_font_size_override("font_size", 13)
		dry_lbl.add_theme_color_override("font_color", Color(0.68, 0.72, 0.66) if is_alive else Color(0.45, 0.40, 0.40))

		var status_lbl := Label.new()
		status_lbl.custom_minimum_size = Vector2(60, 0)
		status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		status_lbl.add_theme_font_size_override("font_size", 13)

		if not is_alive:
			name_lbl.add_theme_color_override("font_color", Color(0.52, 0.44, 0.44))
			status_lbl.text = "ELENDİ"
			status_lbl.add_theme_color_override("font_color", Color(0.96, 0.36, 0.32))
		elif is_active:
			name_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.46))
			status_lbl.text = "SIRA"
			status_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.38))
		else:
			name_lbl.add_theme_color_override("font_color", Color(0.86, 0.82, 0.76))
			status_lbl.text = "—"
			status_lbl.add_theme_color_override("font_color", Color(0.52, 0.48, 0.45))

		row.add_child(name_lbl)
		row.add_child(dry_lbl)
		row.add_child(status_lbl)


func update_player_cards(cards: Array, can_use: bool) -> void:
	for child in _cards_hbox.get_children():
		child.queue_free()

	for i in range(cards.size()):
		var ctype: int = int(cards[i])
		var title: String = "VİSKİ\nPas Geç"
		var bg := Color(0.32, 0.18, 0.08, 0.90)
		var bd := Color(0.92, 0.68, 0.30, 0.85)
		if ctype == MatchController.CardType.REVERSE:
			title = "TERS YÖN\nYön Çevir"
			bg = Color(0.14, 0.24, 0.36, 0.90)
			bd = Color(0.48, 0.76, 0.96, 0.85)
		elif ctype == MatchController.CardType.MAGNIFIER:
			title = "BÜYÜTEÇ\nYuvaya Bak"
			bg = Color(0.14, 0.30, 0.20, 0.90)
			bd = Color(0.48, 0.90, 0.60, 0.85)

		var btn := Button.new()
		btn.text = title
		_style_button(btn, bg, bd, 13, Vector2(106, 56))
		btn.disabled = not can_use
		var slot_idx: int = i
		btn.pressed.connect(func() -> void: card_used.emit(slot_idx))
		_cards_hbox.add_child(btn)


func set_player_controls(can_spin: bool, can_pull: bool, show_spin: bool) -> void:
	_action_bar.visible = can_spin or can_pull
	_spin_btn.visible = show_spin
	_spin_btn.disabled = not can_spin
	_pull_btn.disabled = not can_pull


func set_spectator_mode(is_spectating: bool) -> void:
	_is_spectating = is_spectating
	_turn_panel.visible = not is_spectating
	_spectator_panel.visible = is_spectating
	_spectator_restart_btn.visible = is_spectating
	if is_spectating:
		_action_bar.visible = false
		_emote_popup.visible = false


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
	_hit_flash_rect.color = Color(0.84, 0.06, 0.04, 0.65)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_hit_flash_rect, "color:a", 0.0, 0.55).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)


func show_toast(text: String, accent: String = "amber", duration: float = 1.4) -> void:
	var border_col := Color(0.92, 0.68, 0.30, 0.85)
	var text_col := Color(1.0, 0.94, 0.82)
	if accent == "green":
		border_col = Color(0.40, 0.86, 0.48, 0.90)
		text_col = Color(0.76, 1.0, 0.80)
	elif accent == "red":
		border_col = Color(0.96, 0.32, 0.28, 0.95)
		text_col = Color(1.0, 0.76, 0.74)

	_toast_panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.055, 0.05, 0.90), border_col, 14, 24, 12))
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


func show_player_emote_2d(text: String, duration: float = 2.0) -> void:
	if not _player_emote_bubble or not _player_emote_label:
		return
	_player_emote_label.text = "Sen: \"%s\"" % text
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
