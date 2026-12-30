extends CanvasLayer
class_name MainHUD

signal test_cylinder_pressed
signal closeup_toggled

var _safe_margin: MarginContainer
var _fps_label: Label
var _chamber_label: Label
var _hint_label: Label
var _spin_button: Button
var _closeup_button: Button
var _fps_timer: float = 0.0


func _ready() -> void:
	_build_ui()
	_apply_safe_area_margins()
	get_viewport().size_changed.connect(_apply_safe_area_margins)


func _process(delta: float) -> void:
	_fps_timer += delta
	if _fps_timer >= 0.25:
		_fps_timer = 0.0
		if _fps_label:
			_fps_label.text = "FPS: %d" % Engine.get_frames_per_second()


func _make_panel_style(bg_color: Color, border_color: Color, radius: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _style_button(btn: Button, primary: bool) -> void:
	var normal_bg: Color = Color(0.54, 0.28, 0.09, 0.92) if primary else Color(0.11, 0.09, 0.08, 0.84)
	var hover_bg: Color = Color(0.66, 0.36, 0.12, 0.96) if primary else Color(0.18, 0.14, 0.12, 0.90)
	var pressed_bg: Color = Color(0.40, 0.20, 0.06, 0.98) if primary else Color(0.08, 0.07, 0.06, 0.95)
	var border: Color = Color(0.92, 0.70, 0.32, 0.90) if primary else Color(0.52, 0.42, 0.32, 0.55)

	btn.add_theme_stylebox_override("normal", _make_panel_style(normal_bg, border, 12))
	btn.add_theme_stylebox_override("hover", _make_panel_style(hover_bg, border, 12))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(pressed_bg, border, 12))
	btn.add_theme_stylebox_override("disabled", _make_panel_style(Color(0.14, 0.12, 0.11, 0.65), Color(0.32, 0.28, 0.25, 0.40), 12))
	btn.add_theme_color_override("font_color", Color(0.98, 0.93, 0.84))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.97, 0.90))
	btn.add_theme_color_override("font_disabled_color", Color(0.60, 0.55, 0.50))
	btn.add_theme_font_size_override("font_size", 18 if primary else 16)
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(210 if primary else 165, 52)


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

	# Top bar (FPS on left, Chamber status on right)
	var top_bar := HBoxContainer.new()
	top_bar.name = "TopBar"
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(top_bar)

	var fps_panel := PanelContainer.new()
	fps_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.07, 0.06, 0.78), Color(0.75, 0.56, 0.28, 0.45), 10))
	fps_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(fps_panel)

	var fps_hbox := HBoxContainer.new()
	fps_hbox.add_theme_constant_override("separation", 12)
	fps_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_panel.add_child(fps_hbox)

	_fps_label = Label.new()
	_fps_label.name = "FpsLabel"
	_fps_label.text = "FPS: 60"
	_fps_label.add_theme_font_size_override("font_size", 18)
	_fps_label.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42))
	fps_hbox.add_child(_fps_label)

	var tag_label := Label.new()
	tag_label.text = "LAST SHOT BAR • FAZ 0"
	tag_label.add_theme_font_size_override("font_size", 14)
	tag_label.add_theme_color_override("font_color", Color(0.76, 0.68, 0.58, 0.85))
	fps_hbox.add_child(tag_label)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(top_spacer)

	var chamber_panel := PanelContainer.new()
	chamber_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.07, 0.06, 0.78), Color(0.75, 0.56, 0.28, 0.45), 10))
	chamber_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(chamber_panel)

	_chamber_label = Label.new()
	_chamber_label.name = "ChamberStatusLabel"
	_chamber_label.text = "YUVA 1 / 6 • DOLU"
	_chamber_label.add_theme_font_size_override("font_size", 16)
	_chamber_label.add_theme_color_override("font_color", Color(0.94, 0.86, 0.74))
	chamber_panel.add_child(_chamber_label)

	# Middle empty spacer so touches pass directly to the 3D TableCamera
	var mid_spacer := Control.new()
	mid_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(mid_spacer)

	# Bottom bar (drag hint on left, action buttons on right)
	var bottom_bar := HBoxContainer.new()
	bottom_bar.name = "BottomBar"
	bottom_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_bar.alignment = BoxContainer.ALIGNMENT_END
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(bottom_bar)

	var hint_panel := PanelContainer.new()
	hint_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.06, 0.05, 0.62), Color(0.50, 0.42, 0.34, 0.30), 10))
	hint_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(hint_panel)

	_hint_label = Label.new()
	_hint_label.name = "DragHintLabel"
	_hint_label.text = "Etrafa bakmak için ekranı sürükle"
	_hint_label.add_theme_font_size_override("font_size", 15)
	_hint_label.add_theme_color_override("font_color", Color(0.84, 0.78, 0.70, 0.90))
	hint_panel.add_child(_hint_label)

	var bottom_spacer := Control.new()
	bottom_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(bottom_spacer)

	var btn_hbox := HBoxContainer.new()
	btn_hbox.add_theme_constant_override("separation", 12)
	btn_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(btn_hbox)

	_closeup_button = Button.new()
	_closeup_button.name = "CloseupButton"
	_closeup_button.text = "YAKIN ÇEKİM"
	_style_button(_closeup_button, false)
	_closeup_button.pressed.connect(func() -> void: closeup_toggled.emit())
	btn_hbox.add_child(_closeup_button)

	_spin_button = Button.new()
	_spin_button.name = "TestCylinderButton"
	_spin_button.text = "SİLİNDİRİ TEST ET"
	_style_button(_spin_button, true)
	_spin_button.pressed.connect(func() -> void: test_cylinder_pressed.emit())
	btn_hbox.add_child(_spin_button)


func _apply_safe_area_margins() -> void:
	if not _safe_margin:
		return
	var base_pad: int = 20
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
		pad_left = maxi(base_pad, int(ceil(float(safe_rect.position.x) * sx)) + 12)
		pad_top = maxi(base_pad, int(ceil(float(safe_rect.position.y) * sy)) + 10)
		var right_inset: int = screen_size.x - (safe_rect.position.x + safe_rect.size.x)
		var bottom_inset: int = screen_size.y - (safe_rect.position.y + safe_rect.size.y)
		pad_right = maxi(base_pad, int(ceil(float(right_inset) * sx)) + 12)
		pad_bottom = maxi(base_pad, int(ceil(float(bottom_inset) * sy)) + 10)

	_safe_margin.add_theme_constant_override("margin_left", pad_left)
	_safe_margin.add_theme_constant_override("margin_right", pad_right)
	_safe_margin.add_theme_constant_override("margin_top", pad_top)
	_safe_margin.add_theme_constant_override("margin_bottom", pad_bottom)


func set_spinning_state(spinning: bool) -> void:
	if _spin_button:
		_spin_button.disabled = spinning
		_spin_button.text = "DÖNÜYOR..." if spinning else "SİLİNDİRİ TEST ET"
	if spinning and _chamber_label:
		_chamber_label.text = "SİLİNDİR DÖNÜYOR..."


func set_chamber_result(chamber_index: int, is_loaded: bool) -> void:
	if _chamber_label:
		var state_txt: String = "DOLU (PİRİNÇ)" if is_loaded else "BOŞ"
		_chamber_label.text = "YUVA %d / 6 • %s" % [chamber_index + 1, state_txt]


func set_closeup_active(active: bool) -> void:
	if _closeup_button:
		_closeup_button.text = "MASA GÖRÜNÜMÜ" if active else "YAKIN ÇEKİM"


func soften_drag_hint() -> void:
	if _hint_label:
		var tw := create_tween()
		tw.tween_property(_hint_label, "modulate:a", 0.35, 0.8)
