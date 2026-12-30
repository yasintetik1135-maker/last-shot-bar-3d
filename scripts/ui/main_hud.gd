extends CanvasLayer
class_name MainHUD

signal start_match_requested(rule_mode: int)
signal spin_pressed
signal pull_trigger_pressed
signal restart_requested

var _safe_margin: MarginContainer
var _fps_label: Label
var _round_alive_label: Label
var _turn_banner_label: Label
var _odds_label: Label
var _spectator_badge: PanelContainer
var _roster_vbox: VBoxContainer
var _roster_rows: Dictionary = {}

var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween

var _action_bar: HBoxContainer
var _spin_btn: Button
var _pull_btn: Button
var _spectator_restart_btn: Button

var _overlay_backdrop: CenterContainer
var _overlay_title: Label
var _overlay_subtitle: Label
var _overlay_stats: Label
var _mode_classic_btn: Button
var _mode_escalating_btn: Button
var _overlay_start_btn: Button

var _selected_mode: int = MatchController.RuleMode.SPIN_EVERY_TURN
var _fps_timer: float = 0.0


func _ready() -> void:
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


func _make_style(bg: Color, border: Color, radius: int = 10, pad_h: int = 14, pad_v: int = 8) -> StyleBoxFlat:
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


func _style_button(btn: Button, bg: Color, border: Color, font_size: int = 18, min_size: Vector2 = Vector2(200, 56)) -> void:
	btn.add_theme_stylebox_override("normal", _make_style(bg, border, 12, 18, 10))
	btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.14), border.lightened(0.12), 12, 18, 10))
	btn.add_theme_stylebox_override("pressed", _make_style(bg.darkened(0.18), border, 12, 18, 10))
	btn.add_theme_stylebox_override("disabled", _make_style(Color(0.12, 0.10, 0.10, 0.55), Color(0.32, 0.28, 0.26, 0.35), 12, 18, 10))
	btn.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.92))
	btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.50, 0.46))
	btn.add_theme_font_size_override("font_size", font_size)
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = min_size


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

	# Top-Left: FPS + Round + Alive count
	var left_panel := PanelContainer.new()
	left_panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.06, 0.055, 0.82), Color(0.76, 0.58, 0.28, 0.45), 10, 12, 7))
	left_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	left_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 2)
	left_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_panel.add_child(left_vbox)

	_fps_label = Label.new()
	_fps_label.text = "FPS: 60"
	_fps_label.add_theme_font_size_override("font_size", 15)
	_fps_label.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42))
	left_vbox.add_child(_fps_label)

	_round_alive_label = Label.new()
	_round_alive_label.text = "TUR 1 • 4 / 4 HAYATTA"
	_round_alive_label.add_theme_font_size_override("font_size", 14)
	_round_alive_label.add_theme_color_override("font_color", Color(0.90, 0.84, 0.74))
	left_vbox.add_child(_round_alive_label)

	var sp_l := Control.new()
	sp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(sp_l)

	# Top-Center: Active Turn + Odds + Spectator badge
	var center_vbox := VBoxContainer.new()
	center_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center_vbox.add_theme_constant_override("separation", 6)
	center_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(center_vbox)

	var turn_panel := PanelContainer.new()
	turn_panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.065, 0.06, 0.86), Color(0.86, 0.64, 0.30, 0.65), 12, 18, 8))
	turn_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_vbox.add_child(turn_panel)

	var turn_hbox := HBoxContainer.new()
	turn_hbox.add_theme_constant_override("separation", 14)
	turn_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turn_panel.add_child(turn_hbox)

	_turn_banner_label = Label.new()
	_turn_banner_label.text = "LAST SHOT BAR"
	_turn_banner_label.add_theme_font_size_override("font_size", 18)
	_turn_banner_label.add_theme_color_override("font_color", Color(0.98, 0.90, 0.74))
	turn_hbox.add_child(_turn_banner_label)

	_odds_label = Label.new()
	_odds_label.text = "OLASILIK: 1 / 6"
	_odds_label.add_theme_font_size_override("font_size", 15)
	_odds_label.add_theme_color_override("font_color", Color(0.92, 0.52, 0.32))
	turn_hbox.add_child(_odds_label)

	_spectator_badge = PanelContainer.new()
	_spectator_badge.add_theme_stylebox_override("panel", _make_style(Color(0.45, 0.10, 0.10, 0.88), Color(0.95, 0.40, 0.35, 0.75), 8, 12, 4))
	_spectator_badge.visible = false
	_spectator_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_vbox.add_child(_spectator_badge)

	var spec_lbl := Label.new()
	spec_lbl.text = "ELENDİN — İZLEYİCİ MODU"
	spec_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	spec_lbl.add_theme_font_size_override("font_size", 13)
	spec_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.84))
	_spectator_badge.add_child(spec_lbl)

	var sp_r := Control.new()
	sp_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(sp_r)

	# Top-Right: Compact 4-Player Status Roster
	var roster_panel := PanelContainer.new()
	roster_panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.06, 0.055, 0.82), Color(0.70, 0.54, 0.30, 0.42), 10, 12, 7))
	roster_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	roster_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(roster_panel)

	_roster_vbox = VBoxContainer.new()
	_roster_vbox.add_theme_constant_override("separation", 3)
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
	_toast_label.add_theme_font_size_override("font_size", 24)
	_toast_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.82))
	_toast_panel.add_child(_toast_label)

	# --- BOTTOM CONTROLS ROW ---
	var bottom_bar := HBoxContainer.new()
	bottom_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(bottom_bar)

	var b_sp_l := Control.new()
	b_sp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_sp_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(b_sp_l)

	# Bottom-Center: Player Action Buttons (SİLİNDİRİ ÇEVİR & TETİĞİ ÇEK)
	_action_bar = HBoxContainer.new()
	_action_bar.add_theme_constant_override("separation", 16)
	_action_bar.visible = false
	_action_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(_action_bar)

	_spin_btn = Button.new()
	_spin_btn.text = "SİLİNDİRİ ÇEVİR"
	_style_button(_spin_btn, Color(0.56, 0.32, 0.09, 0.94), Color(0.95, 0.74, 0.34, 0.92), 19, Vector2(210, 58))
	_spin_btn.pressed.connect(func() -> void: spin_pressed.emit())
	_action_bar.add_child(_spin_btn)

	_pull_btn = Button.new()
	_pull_btn.text = "TETİĞİ ÇEK"
	_style_button(_pull_btn, Color(0.62, 0.12, 0.12, 0.94), Color(0.98, 0.44, 0.38, 0.92), 19, Vector2(210, 58))
	_pull_btn.pressed.connect(func() -> void: pull_trigger_pressed.emit())
	_action_bar.add_child(_pull_btn)

	var b_sp_r := Control.new()
	b_sp_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_sp_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(b_sp_r)

	# Bottom-Right: Spectator Restart Button
	_spectator_restart_btn = Button.new()
	_spectator_restart_btn.text = "YENİDEN OYNA"
	_style_button(_spectator_restart_btn, Color(0.52, 0.28, 0.09, 0.92), Color(0.92, 0.72, 0.34, 0.90), 16, Vector2(175, 50))
	_spectator_restart_btn.visible = false
	_spectator_restart_btn.pressed.connect(func() -> void: restart_requested.emit())
	bottom_bar.add_child(_spectator_restart_btn)

	# --- START / MATCH END OVERLAY ---
	_build_overlay()


func _build_overlay() -> void:
	_overlay_backdrop = CenterContainer.new()
	_overlay_backdrop.name = "MatchOverlay"
	_overlay_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay_backdrop)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.05, 0.045, 0.92), Color(0.86, 0.64, 0.28, 0.75), 16, 28, 22))
	card.custom_minimum_size = Vector2(460, 0)
	_overlay_backdrop.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	_overlay_title = Label.new()
	_overlay_title.text = "LAST SHOT BAR"
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_title.add_theme_font_size_override("font_size", 28)
	_overlay_title.add_theme_color_override("font_color", Color(0.98, 0.80, 0.44))
	vbox.add_child(_overlay_title)

	_overlay_subtitle = Label.new()
	_overlay_subtitle.text = "4 Kişilik 3D Rus Ruleti • 6 Yuva, 1 Gerçek Mermi"
	_overlay_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_subtitle.add_theme_font_size_override("font_size", 15)
	_overlay_subtitle.add_theme_color_override("font_color", Color(0.84, 0.78, 0.70))
	vbox.add_child(_overlay_subtitle)

	_overlay_stats = Label.new()
	_overlay_stats.text = ""
	_overlay_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_stats.add_theme_font_size_override("font_size", 14)
	_overlay_stats.add_theme_color_override("font_color", Color(0.78, 0.72, 0.64))
	_overlay_stats.visible = false
	vbox.add_child(_overlay_stats)

	var mode_title := Label.new()
	mode_title.text = "KURAL SEÇİMİ:"
	mode_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mode_title.add_theme_font_size_override("font_size", 13)
	mode_title.add_theme_color_override("font_color", Color(0.76, 0.68, 0.56))
	vbox.add_child(mode_title)

	var mode_hbox := HBoxContainer.new()
	mode_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	mode_hbox.add_theme_constant_override("separation", 10)
	vbox.add_child(mode_hbox)

	_mode_classic_btn = Button.new()
	_mode_classic_btn.text = "Her Turda Çevir\n(Varsayılan)"
	_mode_classic_btn.pressed.connect(func() -> void: _select_rule_mode(MatchController.RuleMode.SPIN_EVERY_TURN))
	mode_hbox.add_child(_mode_classic_btn)

	_mode_escalating_btn = Button.new()
	_mode_escalating_btn.text = "Çevirmeden Devam\n(1/6 → 1/1)"
	_mode_escalating_btn.pressed.connect(func() -> void: _select_rule_mode(MatchController.RuleMode.NO_RESPIN_ESCALATING))
	mode_hbox.add_child(_mode_escalating_btn)

	_select_rule_mode(_selected_mode)

	_overlay_start_btn = Button.new()
	_overlay_start_btn.text = "MAÇI BAŞLAT"
	_style_button(_overlay_start_btn, Color(0.58, 0.30, 0.08, 0.96), Color(0.98, 0.76, 0.36, 0.95), 20, Vector2(260, 56))
	_overlay_start_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_overlay_start_btn.pressed.connect(func() -> void:
		_overlay_backdrop.visible = false
		start_match_requested.emit(_selected_mode)
	)
	vbox.add_child(_overlay_start_btn)


func _select_rule_mode(mode: int) -> void:
	_selected_mode = mode
	var active_bg := Color(0.46, 0.25, 0.09, 0.95)
	var active_border := Color(0.96, 0.74, 0.34, 0.95)
	var idle_bg := Color(0.12, 0.10, 0.09, 0.85)
	var idle_border := Color(0.45, 0.38, 0.32, 0.50)

	if mode == MatchController.RuleMode.SPIN_EVERY_TURN:
		_style_button(_mode_classic_btn, active_bg, active_border, 14, Vector2(195, 52))
		_style_button(_mode_escalating_btn, idle_bg, idle_border, 14, Vector2(195, 52))
	else:
		_style_button(_mode_classic_btn, idle_bg, idle_border, 14, Vector2(195, 52))
		_style_button(_mode_escalating_btn, active_bg, active_border, 14, Vector2(195, 52))


func _apply_safe_area_margins() -> void:
	if not _safe_margin:
		return
	var base_pad: int = 18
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
	_overlay_subtitle.text = "4 Kişilik 3D Rus Ruleti • 1 Oyuncu + 3 Bot"
	_overlay_stats.visible = false
	_overlay_start_btn.text = "MAÇI BAŞLAT"
	_overlay_backdrop.visible = true
	_action_bar.visible = false
	_spectator_restart_btn.visible = false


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
	_spectator_restart_btn.visible = false


func update_match_snapshot(snapshot: Dictionary) -> void:
	var alive_c: int = int(snapshot.get("alive_count", 4))
	var total_p: int = int(snapshot.get("total_players", 4))
	var round_n: int = int(snapshot.get("round_number", 1))
	var active_name: String = str(snapshot.get("active_name", "-"))
	var active_id: int = int(snapshot.get("active_id", 0))

	_round_alive_label.text = "TUR %d • %d / %d HAYATTA" % [round_n, alive_c, total_p]
	_turn_banner_label.text = "SIRA SENDE" if active_id == 0 else "SIRA: %s" % active_name.to_upper()
	_odds_label.text = "MERMİ: %s" % str(snapshot.get("odds_text", "1 / 6"))

	# Rebuild compact roster rows
	for child in _roster_vbox.get_children():
		child.queue_free()
	_roster_rows.clear()

	var roster: Array = snapshot.get("roster", [])
	for item in roster:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_roster_vbox.add_child(row)

		var name_lbl := Label.new()
		name_lbl.text = str(item["name"])
		name_lbl.custom_minimum_size = Vector2(68, 0)
		name_lbl.add_theme_font_size_override("font_size", 14)

		var status_lbl := Label.new()
		status_lbl.add_theme_font_size_override("font_size", 13)
		status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var is_alive: bool = bool(item["alive"])
		var is_active: bool = bool(item["is_active"])
		var dry_c: int = int(item["dry_fires"])

		if not is_alive:
			name_lbl.add_theme_color_override("font_color", Color(0.55, 0.45, 0.45))
			status_lbl.text = "ELENDİ"
			status_lbl.add_theme_color_override("font_color", Color(0.95, 0.36, 0.32))
		elif is_active:
			name_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.46))
			status_lbl.text = "SIRA ONDA" if dry_c == 0 else "SIRA • BOŞ x%d" % dry_c
			status_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.38))
		else:
			name_lbl.add_theme_color_override("font_color", Color(0.86, 0.82, 0.76))
			status_lbl.text = "BOŞ x%d" % dry_c if dry_c > 0 else "HAZIR"
			status_lbl.add_theme_color_override("font_color", Color(0.68, 0.76, 0.68) if dry_c > 0 else Color(0.62, 0.58, 0.54))

		row.add_child(name_lbl)
		row.add_child(status_lbl)


func set_player_controls(can_spin: bool, can_pull: bool, show_spin: bool) -> void:
	_action_bar.visible = can_spin or can_pull
	_spin_btn.visible = show_spin
	_spin_btn.disabled = not can_spin
	_pull_btn.disabled = not can_pull


func set_spectator_mode(is_spectating: bool) -> void:
	_spectator_badge.visible = is_spectating
	_spectator_restart_btn.visible = is_spectating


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
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.16)
	_toast_tween.tween_interval(maxf(0.4, duration - 0.36))
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.24)
	_toast_tween.tween_callback(func() -> void:
		_toast_panel.visible = false
	)
