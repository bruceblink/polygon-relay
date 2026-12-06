extends Node2D

signal training_requested(index: int)
signal start_requested

const TUTORIAL := preload("res://game/levels/training/tutorial.gd")
const INK := Color("#333333")
const ACTIVE := Color("#00c8ff")
const FONT := preload("res://game/ui/arial.tres")
const BUTTON_SIZE := Vector2(142.0, 46.0)
const MENU_GAP := 6
const MENU_MARGIN := 8.0
const SCROLL_HINT_HEIGHT := 20.0
const TWO_COLUMN_MIN_WIDTH := 900.0

var _picker := false
var _menu: VBoxContainer
var _training: Button
var _start: Button
var _room_scroll: ScrollContainer
var _room_buttons: GridContainer
var _scroll_hint: Label
var _preview: Texture2D = preload("res://game/ui/mouse.svg")


func _ready() -> void:
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", MENU_GAP)
	add_child(_menu)
	_start = _add_button("start")
	_start.custom_minimum_size = Vector2(86.0, 46.0)
	_start.size_flags_horizontal = Control.SIZE_SHRINK_END
	_menu.add_child(_start)
	_start.pressed.connect(_start_campaign)
	_training = _add_button("training")
	_training.size_flags_horizontal = Control.SIZE_SHRINK_END
	_menu.add_child(_training)
	_training.pressed.connect(_toggle_picker)
	_room_scroll = ScrollContainer.new()
	_room_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_room_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_room_scroll.follow_focus = true
	_menu.add_child(_room_scroll)
	_room_buttons = GridContainer.new()
	_room_buttons.add_theme_constant_override("h_separation", MENU_GAP)
	_room_buttons.add_theme_constant_override("v_separation", MENU_GAP)
	_room_scroll.add_child(_room_buttons)
	for index in range(TUTORIAL.ROOMS.size()):
		var button := _add_button(TUTORIAL.ROOMS[index].title)
		button.pressed.connect(_select.bind(index))
		_room_buttons.add_child(button)
	_scroll_hint = Label.new()
	_scroll_hint.text = "Scroll for more"
	_scroll_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_scroll_hint.custom_minimum_size.y = SCROLL_HINT_HEIGHT
	_scroll_hint.add_theme_font_override("font", FONT)
	_scroll_hint.add_theme_font_size_override("font_size", 15)
	_scroll_hint.add_theme_color_override("font_color", INK)
	_menu.add_child(_scroll_hint)
	_scroll_hint.hide()
	_room_scroll.hide()
	get_viewport().size_changed.connect(_position_menu)
	_position_menu()


func _add_button(title: String) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = BUTTON_SIZE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 25)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_pressed_color", INK)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color.WHITE
	normal.border_color = INK
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(8)
	button.add_theme_stylebox_override("normal", normal)
	var highlighted := normal.duplicate() as StyleBoxFlat
	highlighted.bg_color = Color("#eeeeee")
	button.add_theme_stylebox_override("hover", highlighted)
	button.add_theme_stylebox_override("pressed", highlighted)
	return button


func _toggle_picker() -> void:
	_picker = not _picker
	_room_scroll.visible = _picker
	if _picker:
		_room_scroll.set_deferred("scroll_vertical", 0)
	_position_menu()


func _select(index: int) -> void:
	if _picker:
		_toggle_picker()
	_training.release_focus()
	training_requested.emit(index)


func _start_campaign() -> void:
	if _picker:
		_toggle_picker()
	_start.release_focus()
	start_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	var size := get_viewport_rect().size
	var side := minf(size.x, size.y)
	if Rect2((size - Vector2.ONE * side) / 2.0, Vector2.ONE * side).has_point(event.position):
		get_viewport().set_input_as_handled()
		_start_campaign()


func _position_menu() -> void:
	var viewport_size := get_viewport_rect().size
	var row_height := BUTTON_SIZE.y + MENU_GAP
	var button_height := BUTTON_SIZE.y + row_height
	var list_available := maxf(0.0, viewport_size.y - button_height - MENU_GAP - MENU_MARGIN * 2.0)
	var single_column_height := TUTORIAL.ROOMS.size() * row_height - MENU_GAP
	var columns := 2 if viewport_size.x >= TWO_COLUMN_MIN_WIDTH and single_column_height > list_available else 1
	_room_buttons.columns = columns
	var list_height := ceilf(float(TUTORIAL.ROOMS.size()) / columns) * row_height - MENU_GAP
	var overflow := list_height > list_available
	var show_hint := _picker and overflow and list_available >= BUTTON_SIZE.y + SCROLL_HINT_HEIGHT + MENU_GAP
	var hint_space := SCROLL_HINT_HEIGHT + MENU_GAP if show_hint else 0.0
	var room_height := minf(list_height, list_available - hint_space)
	var room_width := columns * (BUTTON_SIZE.x + MENU_GAP) - MENU_GAP
	if overflow:
		room_width += _room_scroll.get_v_scroll_bar().get_combined_minimum_size().x + 4.0
	_room_scroll.custom_minimum_size = Vector2(room_width, room_height)
	_scroll_hint.visible = show_hint
	var menu_size := Vector2(BUTTON_SIZE.x, button_height)
	if _picker:
		menu_size = Vector2(room_width, button_height + MENU_GAP + room_height + hint_space)
	_menu.reset_size()
	_menu.size = menu_size
	_menu.position = (viewport_size - menu_size - Vector2.ONE * MENU_MARGIN).max(Vector2.ZERO)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var viewport_size := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, viewport_size), Color("#e2e9ec"))
	var scale_factor := minf(viewport_size.x, viewport_size.y) / 800.0
	var origin := (viewport_size - Vector2.ONE * 800.0 * scale_factor) / 2.0
	draw_set_transform(origin, 0.0, Vector2.ONE * scale_factor)
	var name_font_size := 72
	var name_width := FONT.get_string_size("Polygon Relay", HORIZONTAL_ALIGNMENT_LEFT,
		-1, name_font_size).x
	draw_string(FONT, Vector2(400.0 - name_width / 2.0, 301.0), "Polygon Relay",
		HORIZONTAL_ALIGNMENT_LEFT, -1, name_font_size, INK)

	draw_texture_rect(_preview, Rect2(450, 430, 190, 195), false)
	_draw_key(Vector2(105, 480), "Q", KEY_Q, false)
	_draw_key(Vector2(161, 480), "W", KEY_W, true)
	_draw_key(Vector2(217, 480), "E", KEY_E, false)
	_draw_key(Vector2(297, 480), "O", KEY_O, false)
	_draw_key(Vector2(353, 480), "P", KEY_P, false)
	_draw_key(Vector2(105, 536), "A", KEY_A, true)
	_draw_key(Vector2(161, 536), "S", KEY_S, true)
	_draw_key(Vector2(217, 536), "D", KEY_D, true)
	_draw_legend("guns", Vector2(169, 438), [Vector2(164, 433), Vector2(128, 433), Vector2(128, 474)])
	_draw_legend("", Vector2.ZERO, [Vector2(205, 433), Vector2(242, 433), Vector2(242, 474)])
	_draw_legend("fullscreen", Vector2(292, 596), [Vector2(321, 533), Vector2(321, 583)])
	_draw_legend("pause", Vector2(356, 566), [Vector2(374, 533), Vector2(374, 553)])
	_draw_legend("move", Vector2(165, 638), [Vector2(184, 625), Vector2(184, 590)])
	_draw_legend("fire", Vector2(450, 438), [Vector2(461, 442), Vector2(461, 492), Vector2(499, 492)])
	_draw_legend("field", Vector2(629, 438), [Vector2(643, 442), Vector2(643, 492), Vector2(605, 492)])


func has_menu_focus() -> bool:
	var focused := get_viewport().gui_get_focus_owner()
	return focused != null and _menu.is_ancestor_of(focused)


func _draw_key(origin: Vector2, letter: String, key: Key, movement: bool) -> void:
	var box := Rect2(origin, Vector2(48, 48))
	var stroke := INK if movement else Color("#777777")
	draw_rect(box, ACTIVE if Input.is_physical_key_pressed(key) else Color.WHITE)
	draw_rect(box, stroke, false, 2.0 if movement else 1.2)
	var font_size := 30
	var width := FONT.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var baseline := origin + Vector2((48.0 - width) / 2.0, 35)
	draw_string_outline(FONT, baseline, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 2, stroke)
	draw_string(FONT, baseline, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)


func _draw_legend(label: String, baseline: Vector2, points: Array) -> void:
	draw_polyline(PackedVector2Array(points), Color("#aaaaaa"), 1.0, true)
	draw_string(FONT, baseline, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#999999"))
