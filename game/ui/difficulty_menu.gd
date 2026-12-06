extends Control

signal confirmed(options: Array[StringName])
signal canceled

const RULES := preload("res://game/campaign/difficulty_options.gd")
const FONT := preload("res://game/ui/monospace.tres")
const INK := Color("#222222")
const MUTED := Color("#666666")
const ACCENT := Color("#00c8ff")
const OPTIONS_PER_ROW := 2

var _selected: Array[StringName] = RULES.defaults()
var _count: Label
var _status: Label
var _panel: PanelContainer
var _scroll: ScrollContainer
var _grid: GridContainer
var _first_option: Button
var _buttons: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visibility_changed.connect(_on_visibility_changed)
	get_viewport().size_changed.connect(_fit_to_viewport)
	var shade := ColorRect.new()
	shade.color = Color(0.25, 0.25, 0.25, 0.82)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_STOP
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(520.0, 0.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#e2e9ec")
	panel_style.border_color = INK
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(6)
	panel_style.content_margin_left = 8.0
	panel_style.content_margin_right = 8.0
	panel_style.content_margin_top = 8.0
	panel_style.content_margin_bottom = 8.0
	_panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(_panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	_panel.add_child(content)
	_count = Label.new()
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.add_theme_font_override("font", FONT)
	_count.add_theme_font_size_override("font_size", 20)
	_count.add_theme_color_override("font_color", INK)
	content.add_child(_count)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.custom_minimum_size.y = 20.0
	_status.add_theme_font_override("font", FONT)
	_status.add_theme_font_size_override("font_size", 13)
	_status.add_theme_color_override("font_color", Color("#8d2424"))
	content.add_child(_status)
	_scroll = ScrollContainer.new()
	_scroll.follow_focus = true
	_scroll.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	content.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = OPTIONS_PER_ROW
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_scroll.add_child(_grid)
	for option: Dictionary in RULES.OPTIONS:
		var button := Button.new()
		button.text = "[ ] %s" % option.label
		button.custom_minimum_size = Vector2(230.0, 54.0)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.toggle_mode = true
		button.add_theme_font_override("font", FONT)
		button.add_theme_font_size_override("font_size", 15)
		button.add_theme_color_override("font_color", INK)
		button.add_theme_color_override("font_hover_color", INK)
		button.add_theme_color_override("font_pressed_color", INK)
		button.add_theme_color_override("font_disabled_color", MUTED)
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color.WHITE
		normal.border_color = INK
		normal.set_border_width_all(2)
		normal.set_corner_radius_all(5)
		normal.content_margin_left = 6.0
		normal.content_margin_right = 6.0
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("disabled", normal.duplicate())
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color("#eef4f5")
		button.add_theme_stylebox_override("hover", hover)
		var selected := normal.duplicate() as StyleBoxFlat
		selected.bg_color = ACCENT
		selected.border_color = Color("#006b88")
		selected.set_border_width_all(3)
		button.add_theme_stylebox_override("pressed", selected)
		button.add_theme_stylebox_override("hover_pressed", selected.duplicate())
		button.pressed.connect(_toggle.bind(option.key))
		_buttons[option.key] = button
		if _first_option == null:
			_first_option = button
		_grid.add_child(button)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 10)
	content.add_child(actions)
	var cancel_button := Button.new()
	cancel_button.text = "cancel"
	cancel_button.custom_minimum_size = Vector2(140.0, 42.0)
	_style_action(cancel_button)
	cancel_button.pressed.connect(func() -> void: canceled.emit())
	actions.add_child(cancel_button)
	var confirm_button := Button.new()
	confirm_button.text = "confirm difficulty parameters"
	confirm_button.custom_minimum_size = Vector2(300.0, 42.0)
	_style_action(confirm_button)
	confirm_button.pressed.connect(func() -> void: confirmed.emit(_selected.duplicate()))
	actions.add_child(confirm_button)
	_refresh()
	_fit_to_viewport()
	hide()


func set_options(options: Array[StringName]) -> void:
	_selected = RULES.normalize(options)
	_status.text = ""
	_refresh()


func show_save_error() -> void:
	_status.text = "Could not save difficulty settings"


func _style_action(button: Button) -> void:
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_pressed_color", INK)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color.WHITE
	normal.border_color = INK
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(5)
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#eef4f5")
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)


func _toggle(key: StringName) -> void:
	if key in _selected:
		_selected.erase(key)
	else:
		_selected.append(key)
	_selected = RULES.normalize(_selected)
	_refresh()


func _refresh() -> void:
	if _count == null:
		return
	_count.text = "Difficulty  %d / %d" % [_selected.size(), RULES.OPTIONS.size()]
	for option: Dictionary in RULES.OPTIONS:
		var button := _buttons[option.key] as Button
		button.set_pressed_no_signal(option.key in _selected)
		button.text = "[x] %s" % option.label if option.key in _selected else "[ ] %s" % option.label
		button.disabled = not RULES.is_allowed(option.key, _selected)


func _fit_to_viewport() -> void:
	if _panel == null or _scroll == null or _grid == null:
		return
	var viewport_size := get_viewport_rect().size
	var panel_width := minf(520.0, maxf(300.0, viewport_size.x - 24.0))
	_panel.custom_minimum_size.x = panel_width
	var scroll_width := maxf(276.0, panel_width - 20.0)
	_scroll.custom_minimum_size = Vector2(scroll_width, minf(360.0, maxf(160.0, viewport_size.y - 180.0)))
	_grid.columns = OPTIONS_PER_ROW if scroll_width >= 420.0 else 1
	var button_width := (scroll_width - 36.0) / 2.0 if _grid.columns == OPTIONS_PER_ROW else scroll_width - 20.0
	for button in _buttons.values():
		(button as Button).custom_minimum_size.x = button_width


func _on_visibility_changed() -> void:
	if not is_node_ready() or _scroll == null:
		return
	if visible:
		_scroll.scroll_vertical = 0
		if _first_option != null:
			_first_option.grab_focus()
	else:
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null and is_ancestor_of(focused):
			focused.release_focus()
