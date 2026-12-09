extends Node2D

const PLAYER := preload("res://game/player/player.gd")
const TITLE := preload("res://game/ui/title.gd")
const TUTORIAL := preload("res://game/levels/training/tutorial.gd")
const INITIAL_ROOM := preload("res://game/levels/campaign/initial_room.gd")
const EXIT_RIPPLE := preload("res://game/ui/exit_ripple.gd")
const RUN_ROUTE := preload("res://game/campaign/run_route.gd")
const FIELD_TRAINING := preload("res://game/levels/field_training.gd")
const WEAPONS := preload("res://game/combat/training_weapons.gd")
const DIFFICULTY_OPTIONS := preload("res://game/campaign/difficulty_options.gd")
const DIFFICULTY_MENU := preload("res://game/ui/difficulty_menu.gd")
const HUD_FONT := preload("res://game/ui/monospace.tres")
const WORLD_COLOR := Color("#e1e1e1")
const TERRAIN_COLOR := Color("#444444")
const EXIT_TICKS := 88
const TRAINING_FADE_SECONDS := 3.0
const CAMPAIGN_DEATH_FADE_SECONDS := 3.0
const WALK_HINT := "exit through the blue door"
const HOLD_HINTS := [
	"activate your field with Space or right mouse",
	"release your field on a block to pick it up",
	"drop the block on the red button to open the door",
]
const THROW_HINTS := [
	"pick up the block with your field",
	"hold your field down to charge up then release to throw a block",
	"throw the block onto the button",
]
const THROW_AT_HINTS := ["throw the block at the mobs to open the door"]
const DEFLECT_HINTS := ["use your field to deflect the mobs"]
const HEAL_INTRO := "your health is displayed in the top left corner"
const HEAL_HINTS := ["use your field to pick up heal orbs until your health is full"]
const FIRE_HINTS := ["use your field to pick up the orb", "choose a gun",
	"use the left mouse button to shoot the mobs", "drop a block on the red button to open the door"]
const NAIL_GUN_HINTS := ["use your field to pick up ammo for your nail gun", "use the left mouse button to shoot the mobs"]

# 主场景更新关卡和玩家状态，画布读取这些状态并绘制地形、教学提示及状态栏。
var _player := PLAYER.new()
var _camera := Camera2D.new()
var _title := TITLE.new()
var _hud := Node2D.new()
var _foreground := Node2D.new()
var _gun_draft := CenterContainer.new()
var _gun_cards := VBoxContainer.new()
var _difficulty_menu := DIFFICULTY_MENU.new()
var _opening_exit := CenterContainer.new()
var _opening_exit_cards := VBoxContainer.new()
var _campaign_notice := Label.new()
var _field_training: FIELD_TRAINING
var _initial_room: INITIAL_ROOM
var _run_route: RUN_ROUTE
var _room: Dictionary
var _room_index := -1
var _instruction_done := false
var _field_instruction := 0
var _is_paused := false
var _training_finish_age := -1.0
var _campaign_death_age := -1.0
var _campaign_win_age := -1.0
var _exit_ticks := 0
var _edge_zoom := 1.0
var _zoom_scale := TUTORIAL.ZOOM_SCALE
var _zoom_transition_ticks := 0
var _cursor := Vector2.ZERO
var _clock_text := ""
var _health_bar_target := 0.0
var _health_bar_from := 0.0
var _health_bar_width := 0.0
var _health_bar_age := 1.0
var _entrance_outline: PackedVector2Array
var _exit_ripple: EXIT_RIPPLE
var _exit_position := Vector2.ZERO
var _training_attempted := false


# 标题、面板和画布只负责显示。换关和难度设置由主场景的回调执行。
func _render_setup(load_room: Callable, start_campaign: Callable, advance_campaign: Callable,
	confirm_difficulty: Callable, cancel_difficulty: Callable) -> void:
	add_child(_player)
	add_child(_camera)
	_camera.make_current()
	_foreground.z_index = 1
	add_child(_foreground)
	_foreground.draw.connect(_draw_foreground)
	var ui := CanvasLayer.new()
	add_child(ui)
	ui.add_child(_title)
	ui.add_child(_hud)
	ui.add_child(_gun_draft)
	_gun_draft.add_child(_gun_cards)
	_gun_cards.add_theme_constant_override("separation", 10)
	_gun_draft.hide()
	_gun_draft.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(_difficulty_menu)
	_difficulty_menu.hide()
	_difficulty_menu.confirmed.connect(confirm_difficulty)
	_difficulty_menu.canceled.connect(cancel_difficulty)
	ui.add_child(_opening_exit)
	_opening_exit.mouse_filter = Control.MOUSE_FILTER_STOP
	_opening_exit.add_child(_opening_exit_cards)
	_opening_exit_cards.add_theme_constant_override("separation", 12)
	for entry: Array in [
		["training", "Begin the tutorial where you learn how to use the field and guns.", load_room.bind(0)],
		["play", "Begin the standard game and progress through 13 levels to the final boss.", advance_campaign],
	]:
		var card := Button.new()
		card.text = "%s\n\n%s" % [entry[0], entry[1]]
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_gun_card(card, 18)
		_opening_exit_cards.add_child(card)
		card.pressed.connect(entry[2])
	_opening_exit.hide()
	ui.add_child(_campaign_notice)
	_campaign_notice.add_theme_font_override("font", HUD_FONT)
	_campaign_notice.add_theme_color_override("font_color", Color.WHITE)
	_campaign_notice.add_theme_color_override("font_outline_color", Color.BLACK)
	_campaign_notice.add_theme_constant_override("outline_size", 4)
	_campaign_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_campaign_notice.hide()
	_title.start_requested.connect(start_campaign)
	_title.training_requested.connect(load_room)
	_hud.draw.connect(_draw_hud)
	get_viewport().size_changed.connect(_resize)


func _update_instruction(right: bool) -> void:
	match _room_index:
		0:
			_instruction_done = right
		1:
			_instruction_done = _player.position.x > 525.0
		2:
			_instruction_done = _player.position.x > 300.0
	if _instruction_done:
		_clock_text = "%.0f s" % Time.get_unix_time_from_system()
		queue_redraw()


func _advance_field_instruction(pressed: bool) -> void:
	var next := _field_instruction
	var lesson: String = _room.field_lesson
	match lesson:
		"deflect":
			next = 1 if _player.position.x > 1350.0 else next
		"throw_at":
			next = int(_field_training.enemies.is_empty())
		"heal":
			next = int(_field_training.player_health == 1.0)
		"fire":
			match _field_instruction:
				0:
					if not _field_training.weapon_choices.is_empty():
						next = 1
				1:
					if _field_training.weapon_choices.is_empty():
						next = 2
				2:
					if _field_training.enemies.size() < 2:
						next = 3
				3:
					if _field_training.button_pressed:
						next = 4
		"nail_gun":
			if _field_instruction == 0 and _field_training.weapons.ammo > 0:
				next = 1
			elif _field_instruction == 1 and _field_training.enemies.is_empty():
				next = 2
		"clear_with_gun":
			next = int(_field_training.enemies.is_empty())
		"missile":
			if _field_training.button_pressed:
				next = 1
		"stack":
			if _player.position.x > 1635.0:
				next = 1
		_:
			var field := _field_training.field
			match _field_instruction:
				0:
					if field.holding if lesson == "throw" else pressed:
						next = 1
				1:
					if field.charge > 2.0 if lesson == "throw" else field.holding:
						next = 2
				2:
					if _field_training.block_completes_instruction():
						next = 3
	if next != _field_instruction:
		_field_instruction = next
		_clock_text = "%.0f s" % Time.get_unix_time_from_system()
		queue_redraw()



func _update_camera() -> void:
	var size := get_viewport_rect().size
	var cursor := _cursor
	var bounded_cursor := cursor.clamp(Vector2.ZERO, size)
	var normalized := bounded_cursor / size - Vector2(0.5, 0.5)
	var edge_distance := maxf(normalized.x * normalized.x, normalized.y * normalized.y)
	_edge_zoom = lerpf(_edge_zoom, 1.0 + 4.0 * edge_distance * edge_distance, 0.04)
	if _zoom_transition_ticks > 0:
		_zoom_scale += (float(_room.zoom) - _zoom_scale) / _zoom_transition_ticks
		_zoom_transition_ticks -= 1
	_camera.zoom = Vector2.ONE * (size.y / _zoom_scale / _edge_zoom)
	var aim_origin := _player.look_origin()
	_camera.position = _camera.position.lerp(aim_origin + (bounded_cursor - size / 2.0) * 0.8, 0.07)
	_camera.force_update_scroll()
	var target := get_viewport().get_canvas_transform().affine_inverse() * cursor
	_player.aim_angle = aim_origin.angle_to_point(target)


func _resize() -> void:
	var size := get_viewport_rect().size
	_gun_draft.size = size
	_opening_exit.size = size
	_campaign_notice.position = Vector2(16, maxf(16.0, size.y - 44.0))
	for card: Button in _opening_exit_cards.get_children():
		card.custom_minimum_size = Vector2(minf(350.0, _opening_exit.size.x - 28.0), 114.0)
	if _room_index >= 0:
		_camera.zoom = Vector2.ONE * (get_viewport_rect().size.y / _zoom_scale / _edge_zoom)
	queue_redraw()
	_hud.queue_redraw()
	_foreground.queue_redraw()


func _draw() -> void:
	if _room_index < 0:
		return
	if _initial_room != null:
		_initial_room.draw_background(self)
	for entry: Array in _room.get("background", []):
		draw_rect(entry[0], entry[1])
	if _room.has("room"):
		draw_rect(_room.room, Color("#f2f2f2"))
	if _initial_room == null:
		draw_colored_polygon(_entrance_outline, Color("#cccccc"))
	if _run_route == null:
		draw_rect(TUTORIAL.LEFT_WALL, TERRAIN_COLOR)
		draw_rect(_room.get("right_wall", TUTORIAL.RIGHT_WALL), TERRAIN_COLOR)
		if not _room.get("open_exit_roof", false):
			draw_rect(TUTORIAL.EXIT_ROOF, TERRAIN_COLOR)
	var terrain_color: Color = _room.get("terrain_color", TERRAIN_COLOR)
	for rect: Rect2 in _room.terrain:
		draw_rect(rect, terrain_color)
	for points: PackedVector2Array in _room.get("terrain_polygons", []):
		draw_colored_polygon(points, terrain_color)
	if _room.has("base"):
		draw_colored_polygon(PackedVector2Array(_room.base), terrain_color)
	if _run_route != null:
		return
	var world_hint: String
	if _room.has("field_lesson"):
		var hints := _field_hints()
		world_hint = hints[_field_instruction] if _field_instruction < hints.size() else ""
		if _room.has("heal_orbs") and _field_instruction == 0:
			world_hint = "pick up heal orbs until your health is full"
		elif _room.get("field_lesson") == "nail_gun" and _field_instruction < NAIL_GUN_HINTS.size():
			world_hint = ["use your field to pick up the ammo orbs", "use the left mouse button to shoot at the mobs"][_field_instruction]
	elif _instruction_done:
		world_hint = WALK_HINT if _room_index == 0 else ""
	else:
		world_hint = _room.hint
	var baseline: Vector2 = _room.hint_position
	var width := HUD_FONT.get_string_size(world_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	draw_string(HUD_FONT, baseline - Vector2(width / 2.0, 0.0), world_hint,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color("#c8c8c8"))


func _draw_foreground() -> void:
	if _room_index < 0:
		return
	if _room.has("room"):
		_foreground.draw_rect(_room.room, Color(0.0, 1.0, 1.0, 0.05))
	for entry: Array in _room.get("foreground", []):
		_foreground.draw_rect(entry[0], entry[1])
	for points: PackedVector2Array in _room.get("shadows", []):
		_foreground.draw_colored_polygon(points, Color(0, 0.0196, 0.0392, 0.06))
	if _initial_room != null:
		_initial_room.draw_foreground(_foreground)
	if _room.has("projectile_lane"):
		_foreground.draw_rect(_room.projectile_lane, Color(1.0, 0.0, 1.0, 0.013))
	if _room.has("ammo_tunnel"):
		_foreground.draw_rect(_room.ammo_tunnel, Color(0.0, 0.0, 0.0, 0.4))
	if _room.has("missile_tunnel"):
		_foreground.draw_rect(_room.missile_tunnel, Color(0.0, 0.0, 0.0, 0.4))
	if _room.has("shadow"):
		_foreground.draw_rect(_room.shadow, Color(0.0, 0.0, 0.0, 0.2))
	var progress := float(_exit_ticks) / EXIT_TICKS
	var exit_outline := _exit_ripple.outline()
	_foreground.draw_colored_polygon(exit_outline, Color(0.0, 0.70, 0.70, 0.2 + progress * 0.45))
	_foreground.draw_polyline(exit_outline, Color("#003333"), 2.0, true)


func _arch(origin: Vector2, bottom: float, top_control: float) -> PackedVector2Array:
	var left := origin + Vector2(0.0, -80.0)
	var right := origin + Vector2(100.0, -80.0)
	var points := PackedVector2Array([origin + Vector2(0.0, bottom)])
	for index in range(25):
		points.append(left.bezier_interpolate(origin + Vector2(0.0, -top_control),
			origin + Vector2(100.0, -top_control), right, index / 24.0))
	points.append(origin + Vector2(100.0, bottom))
	return points


func _draw_hud() -> void:
	var size := get_viewport_rect().size
	if _room_index < 0:
		return
	if _campaign_win_age >= 0.0:
		_hud.draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.08, 0.12, 0.88))
		var result := "Campaign complete"
		var hint := "Enter / Esc: return to title"
		var result_size := HUD_FONT.get_string_size(result, HORIZONTAL_ALIGNMENT_LEFT, -1, 28)
		var hint_size := HUD_FONT.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
		_hud.draw_string(HUD_FONT, Vector2((size.x - result_size.x) / 2.0, size.y / 2.0),
			result, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)
		_hud.draw_string(HUD_FONT, Vector2((size.x - hint_size.x) / 2.0, size.y / 2.0 + 40.0),
			hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
		return
	if _campaign_death_age >= 0.0:
		var fade := Color("#e2e9ec")
		fade.a = 0.9 * minf(1.0, _campaign_death_age / CAMPAIGN_DEATH_FADE_SECONDS)
		_hud.draw_rect(Rect2(Vector2.ZERO, size), fade)
		return
	if _training_finish_age >= 0.0:
		var fade := Color("#e2e9ec")
		fade.a = ease(minf(1.0, _training_finish_age / TRAINING_FADE_SECONDS), -2.0)
		_hud.draw_rect(Rect2(Vector2.ZERO, size), fade)
		return
	if _run_route == null:
		_draw_instruction(size)
	if _initial_room != null or _room.has("heal_orbs") or _room.has("medical_supply") or _has_active_weapons():
		_draw_health_bar()
	if _has_active_weapons() and _field_training.weapons.gun != &"":
		_draw_gun_hud()
	if _gun_draft.visible or _opening_exit.visible:
		_hud.draw_rect(Rect2(Vector2.ZERO, size), Color(0.6, 0.6, 0.6, 0.9))
		return
	if _is_paused:
		_hud.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.32))
		var label := "paused  ·  P to resume  ·  Esc for title"
		var width := HUD_FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		_hud.draw_string(HUD_FONT, size / 2.0 - Vector2(width / 2.0, 0.0), label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color.WHITE)
		return
	var cursor := _cursor
	_hud.draw_line(cursor - Vector2(10, 0), cursor + Vector2(10, 0), Color.BLACK, 2.0, true)
	_hud.draw_line(cursor - Vector2(0, 10), cursor + Vector2(0, 10), Color.BLACK, 2.0, true)


func _draw_instruction(size: Vector2) -> void:
	var lines: Array[String]
	var crossed := 0
	if _room.has("field_lesson"):
		var hints := _field_hints()
		crossed = _field_instruction
		if _room.has("heal_orbs") and _field_instruction == 0:
			lines.append(HEAL_INTRO)
		for index in mini(_field_instruction + 1, hints.size()):
			lines.append(hints[index])
	else:
		var prompts := ["move ↔ with A and D", "press S to crouch", "hold down W longer to jump higher"]
		lines.append(prompts[_room_index])
		if _instruction_done:
			crossed = 1
			if _room_index == 0:
				lines.append(WALK_HINT)
	var header := "supervised.learning"
	var prefix_width := HUD_FONT.get_string_size(header, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	var timestamp := "(%s):" % _clock_text
	var header_width := prefix_width + HUD_FONT.get_string_size(timestamp,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var box_width := header_width
	for line in lines:
		box_width = maxf(box_width, HUD_FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x)
	var baseline := Vector2(20, size.y - 20.0 - (lines.size() - 1) * 26.0)
	_hud.draw_rect(Rect2(10.0, baseline.y - 47.0, box_width + 20.0, size.y - baseline.y + 37.0),
		Color(1, 1, 1, 0.5))
	_hud.draw_string(HUD_FONT, baseline - Vector2(0.0, 25.0), header,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color("#5511ff"))
	_hud.draw_string(HUD_FONT, baseline + Vector2(prefix_width, -25.0), timestamp,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#777777"))
	for index in lines.size():
		var line := lines[index]
		var at := baseline + Vector2(0, 26.0 * index)
		_hud.draw_string(HUD_FONT, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color("#555555"))
		if index < crossed:
			var width := HUD_FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
			_hud.draw_line(at - Vector2(0.0, 7.0), at + Vector2(width, -7.0), Color("#555555"))


func _field_hints() -> Array:
	match _room.field_lesson:
		"throw":
			return THROW_HINTS
		"throw_at":
			return THROW_AT_HINTS
		"deflect":
			return DEFLECT_HINTS
		"heal":
			return HEAL_HINTS
		"fire":
			return FIRE_HINTS
		"nail_gun":
			return NAIL_GUN_HINTS
		"clear_with_gun":
			return [_room.get("hint", "use your %s to clear the room of mobs" % _field_training.weapons.gun)]
		"missile", "stack":
			return [_room.hint]
		_:
			return HOLD_HINTS


func _draw_health_bar() -> void:
	var at := Vector2(15.0, 15.0)
	_hud.draw_rect(Rect2(at, Vector2(300.0, 20.0)), Color(0.0, 0.2, 0.133, 0.1))
	var fill := Color("#09f5a6")
	_hud.draw_rect(Rect2(at, Vector2(_health_bar_width, 20.0)), fill)
	var edge := fill if _field_training.player_health == 1.0 else Color("#33a27d")
	_hud.draw_rect(Rect2(at + Vector2(_health_bar_width, 0.0), Vector2(2.0, 20.0)), edge)


func _draw_gun_hud() -> void:
	var weapons := _field_training.weapons
	var label := "%s - %s" % [weapons.gun, "∞" if weapons.ammo == WEAPONS.UNLIMITED_AMMO else str(weapons.ammo)]
	var width := HUD_FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
	_hud.draw_rect(Rect2(15.0, 82.0, width + 10.0, 28.0), Color(1.0, 1.0, 1.0, 0.2))
	_hud.draw_string(HUD_FONT, Vector2(20.0, 104.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color("#222222"))


func _has_active_weapons() -> bool:
	return is_instance_valid(_field_training) and _field_training.weapons != null


# 选枪时暂停场景和物理，保留界面输入。关闭选择后恢复同一关卡。
func _show_gun_draft() -> void:
	for child in _gun_cards.get_children():
		_gun_cards.remove_child(child)
		child.queue_free()
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 10)
	_gun_cards.add_child(actions)
	if _run_route != null:
		var research := Button.new()
		research.text = "research (%d)" % _field_training.research_count
		research.custom_minimum_size = Vector2(150.0, 36.0)
		research.disabled = _field_training.research_count == 0
		_style_gun_card(research, 18)
		research.pressed.connect(_reroll_gun_draft)
		actions.add_child(research)
	# 第一次正式开局且没有武器时，只有尝试过教程的玩家可以放弃选枪。
	if _initial_room == null or _training_attempted or _field_training.weapons.gun != &"":
		var cancel := Button.new()
		cancel.text = "cancel"
		cancel.custom_minimum_size = Vector2(115.0, 36.0)
		_style_gun_card(cancel, 18)
		cancel.pressed.connect(_finish_gun_draft.bind(&""))
		actions.add_child(cancel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_gun_cards.add_child(row)
	for gun in _field_training.weapon_choices:
		var card := Button.new()
		card.text = "%s\n\n%s" % [gun, WEAPONS.GUNS[gun].description]
		card.custom_minimum_size = Vector2(clampf((get_viewport_rect().size.x - 42.0) / 2.0, 155.0, 292.0), 146.0)
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_gun_card(card, 21)
		card.pressed.connect(_finish_gun_draft.bind(gun))
		row.add_child(card)
	_gun_draft.show()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

	# 原版等待 200 毫秒再接受鼠标选择，防止刚进入界面时误点。
	_gun_draft.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	await get_tree().create_timer(0.2, true).timeout
	if is_instance_valid(row) and row.is_inside_tree() and _gun_draft.visible:
		_gun_draft.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _style_gun_card(button: Button, font_size: int) -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", HUD_FONT)
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", Color("#252535"))
	button.add_theme_color_override("font_hover_color", Color("#252535"))
	button.add_theme_color_override("font_pressed_color", Color("#252535"))
	button.add_theme_color_override("font_disabled_color", Color("#747980"))
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#eeeef5")
	style.border_color = Color("#99a0ad")
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	button.add_theme_stylebox_override("normal", style)
	var disabled := style.duplicate() as StyleBoxFlat
	disabled.bg_color = Color("#dfe1e6")
	button.add_theme_stylebox_override("disabled", disabled)
	var hover := style.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#dce7f2")
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)


func _finish_gun_draft(gun: StringName) -> void:
	_field_training.finish_weapon_choice(gun)
	_gun_draft.hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _reroll_gun_draft() -> void:
	_field_training.reroll_weapon_choices()
	_show_gun_draft()
