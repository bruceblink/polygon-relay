extends Node2D

const PLAYER := preload("res://player.gd")
const TITLE := preload("res://title.gd")
const TUTORIAL := preload("res://tutorial.gd")
const INITIAL_ROOM := preload("res://initial_room.gd")
const EXIT_RIPPLE := preload("res://exit_ripple.gd")
const RUN_ROUTE := preload("res://run_route.gd")
const SKYSCRAPERS := preload("res://skyscrapers.gd")
const CORRIDOR := preload("res://corridor.gd")
const SATELLITE := preload("res://satellite.gd")
const REACTOR := preload("res://reactor.gd")
const SUBWAY := preload("res://subway.gd")
const FINAL := preload("res://final.gd")
const CAMPAIGN_ELEVATOR := preload("res://campaign_elevator.gd")
const CORRIDOR_MECHANISMS := preload("res://corridor_mechanisms.gd")
const CAMPAIGN_ENEMIES := preload("res://campaign_enemies.gd")
const BOOST_PAD := preload("res://boost_pad.gd")
const FIELD_TRAINING := preload("res://field_training.gd")
const DEFLECT_TRAINING := preload("res://deflect_training.gd")
const WEAPONS := preload("res://training_weapons.gd")
const DIFFICULTY_OPTIONS := preload("res://difficulty_options.gd")
const DIFFICULTY_MENU := preload("res://difficulty_menu.gd")
const HUD_FONT := preload("res://ui/monospace.tres")
const WORLD_COLOR := Color("#e1e1e1")
const TERRAIN_COLOR := Color("#444444")
const EXIT_TICKS := 88
const TRAINING_FADE_SECONDS := 3.0
const TRAINING_RETURN_SECONDS := 6.0
const CAMPAIGN_DEATH_FADE_SECONDS := 3.0
const CAMPAIGN_DEATH_RETURN_SECONDS := 5.0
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
var _boost_pads: Array[BOOST_PAD] = []
var _terrain: StaticBody2D
var _field_training: FIELD_TRAINING
var _deflect_training: DEFLECT_TRAINING
var _initial_room: INITIAL_ROOM
var _run_route: RUN_ROUTE
var _campaign_enemies := CAMPAIGN_ENEMIES.new()
var _corridor_mechanisms: CORRIDOR_MECHANISMS
var _campaign_elevator: CAMPAIGN_ELEVATOR
var _room: Dictionary
var _room_index := -1
var _instruction_done := false
var _field_instruction := 0
var _is_paused := false
var _training_finish_age := -1.0
var _campaign_death_age := -1.0
var _exit_ticks := 0
var _simulation_tick := 600
var _edge_zoom := 1.0
var _zoom_scale := TUTORIAL.ZOOM_SCALE
var _zoom_transition_ticks := 0
var _jump_queued := false
var _field_queued := false
var _fire_queued := false
var _cursor := Vector2.ZERO
var _clock_text := ""
var _health_bar_target := 0.0
var _health_bar_from := 0.0
var _health_bar_width := 0.0
var _health_bar_age := 1.0
var _entrance_outline: PackedVector2Array
var _exit_ripple: EXIT_RIPPLE
var _exit_position := Vector2.ZERO
var _fall_slow_ticks := 0
var _settings_path := "user://settings.cfg"
var _difficulty_options: Array[StringName] = DIFFICULTY_OPTIONS.defaults()
var _training_attempted := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_gameplay_settings()
	_cursor = get_viewport().get_mouse_position()
	_render_setup()
	_bind_keys(&"walk_left", [KEY_A, KEY_LEFT])
	_bind_keys(&"walk_right", [KEY_D, KEY_RIGHT])
	_bind_keys(&"jump", [KEY_W, KEY_UP])
	_bind_keys(&"crouch", [KEY_S, KEY_DOWN])
	_bind_keys(&"pause_game", [KEY_P])
	_bind_keys(&"fullscreen", [KEY_O])
	_bind_keys(&"field", [KEY_SPACE])
	var field_mouse := InputEventMouseButton.new()
	field_mouse.button_index = MOUSE_BUTTON_RIGHT
	if not InputMap.action_get_events(&"field").any(
		func(event: InputEvent) -> bool:
			return event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT):
		InputMap.action_add_event(&"field", field_mouse)
	if not InputMap.has_action(&"fire_gun"):
		InputMap.add_action(&"fire_gun")
	var fire_mouse := InputEventMouseButton.new()
	fire_mouse.button_index = MOUSE_BUTTON_LEFT
	if not InputMap.action_get_events(&"fire_gun").any(
		func(event: InputEvent) -> bool:
			return event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		InputMap.action_add_event(&"fire_gun", fire_mouse)
	_show_title()


func _render_setup() -> void:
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
	_difficulty_menu.confirmed.connect(_confirm_difficulty)
	_difficulty_menu.canceled.connect(_cancel_difficulty)
	ui.add_child(_opening_exit)
	_opening_exit.mouse_filter = Control.MOUSE_FILTER_STOP
	_opening_exit.add_child(_opening_exit_cards)
	_opening_exit_cards.add_theme_constant_override("separation", 12)
	for entry: Array in [
		["training", "Begin the tutorial where you learn how to use the field and guns.", _load_room.bind(0)],
		["play", "Begin the standard game and progress through 13 levels to the final boss.", _advance_campaign],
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
	_campaign_notice.add_theme_color_override("font_color", Color("#222222"))
	_campaign_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_campaign_notice.hide()
	_title.start_requested.connect(_start_campaign)
	_title.training_requested.connect(_load_room)
	_hud.draw.connect(_draw_hud)
	get_viewport().size_changed.connect(_resize)


func _bind_keys(action: StringName, keys: Array[Key]) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for key in keys:
		var events := InputMap.action_get_events(action)
		if not events.any(func(event: InputEvent) -> bool:
			return event is InputEventKey and event.physical_keycode == key):
			var physical_event := InputEventKey.new()
			physical_event.physical_keycode = key
			InputMap.action_add_event(action, physical_event)
		if not events.any(func(event: InputEvent) -> bool:
			return event is InputEventKey and event.keycode == key):
			var logical_event := InputEventKey.new()
			logical_event.keycode = key
			InputMap.action_add_event(action, logical_event)


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_cursor = event.position
	if event.is_echo():
		return
	if _training_finish_age >= 0.0 or _campaign_death_age >= 0.0:
		return
	if _opening_exit.visible:
		return
	if _difficulty_menu.visible:
		if event.is_action_pressed(&"ui_cancel"):
			_cancel_difficulty()
			get_viewport().set_input_as_handled()
		return
	if _gun_draft.visible:
		if _initial_room == null and event.is_action_pressed(&"ui_cancel"):
			_finish_gun_draft(&"")
			get_viewport().set_input_as_handled()
		return
	if _room_index >= 0 and not _is_paused:
		if event.is_action_pressed(&"jump"):
			# 短按可能在一次物理更新前完成，保留按下事件供跳跃缓冲使用。
			_jump_queued = true
		elif not _instruction_done and event.is_action_pressed(&"walk_right"):
			_update_instruction(true)
		if (_run_route != null or _room.has("field_lesson")) and event.is_action_pressed(&"field"):
			_field_queued = true
		if _has_active_weapons() and event.is_action_pressed(&"fire_gun"):
			_fire_queued = true
	if event.is_action_pressed(&"fullscreen"):
		var is_fullscreen := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if is_fullscreen
			else DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif _room_index >= 0 and event.is_action_pressed(&"pause_game"):
		_is_paused = not _is_paused
		get_tree().paused = _is_paused
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _is_paused else Input.MOUSE_MODE_HIDDEN
	elif _room_index >= 0 and event.is_action_pressed(&"ui_cancel"):
		_show_title()
	elif _room_index < 0 and event is InputEventKey and event.keycode == KEY_ENTER \
		and event.pressed and not _title.has_menu_focus():
		_load_room(0)


func _show_title() -> void:
	get_tree().paused = false
	_close_terrain()
	_run_route = null
	_room_index = -1
	_training_finish_age = -1.0
	_campaign_death_age = -1.0
	_title.show()
	_player.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_resize()


func _start_campaign(seed_text: String = "") -> void:
	if seed_text.is_empty():
		seed_text = str(floori(Time.get_unix_time_from_system() * 1000.0) % 100000)
	_run_route = RUN_ROUTE.new(seed_text, randf())
	_campaign_enemies.reset_spawn_order(_run_route, _difficulty_options)
	_set_up_room(0, INITIAL_ROOM.ROOM, false, true)


# 只有已实现的路线目的地可以加载。缺少地图时保留当前关和路线位置。
func _advance_campaign() -> void:
	var next_index := _room_index + 1
	var next_level := _run_route.levels[next_index]
	var room: Dictionary
	match next_level:
		&"skyscrapers":
			room = SKYSCRAPERS.room(_run_route.prefers_mirrored_levels)
		&"corridor":
			room = CORRIDOR.room(_run_route.prefers_mirrored_levels)
		&"satellite":
			room = SATELLITE.room(_run_route.prefers_mirrored_levels)
		&"reactor":
			room = REACTOR.room(_run_route.prefers_mirrored_levels)
		&"subway":
			room = SUBWAY.room(_run_route.prefers_mirrored_levels)
		&"final":
			room = FINAL.room(_run_route.prefers_mirrored_levels)
	if room.is_empty():
		_campaign_notice.text = "Level unavailable: %s" % next_level
		_campaign_notice.show()
		_exit_ticks = 0
		_opening_exit.hide()
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		return
	_campaign_enemies.advance_pool()
	room.encounter = _campaign_enemies.encounter(room, next_index)
	_set_up_room(next_index, room, true)


func _campaign_exit_reached() -> void:
	if _initial_room != null and not _training_attempted and _field_training.player_health > 0.0 \
		and _field_training.weapons.gun == &"":
		_exit_ticks = 0
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_opening_exit.show()
		_hud.queue_redraw()
	else:
		_advance_campaign()


func _load_gameplay_settings() -> void:
	var settings := ConfigFile.new()
	var error := settings.load(_settings_path)
	if error == ERR_FILE_NOT_FOUND:
		return
	if error != OK:
		push_warning("Could not load gameplay settings: %s" % error_string(error))
		return
	var attempted: Variant = settings.get_value("gameplay", "training_attempted", false)
	_training_attempted = attempted is bool and attempted
	var stored: Variant = settings.get_value("gameplay", "difficulty_options", DIFFICULTY_OPTIONS.defaults())
	if not stored is Array:
		push_warning("Difficulty settings are invalid. Using default options.")
		return
	var selected: Array[StringName] = []
	for key: Variant in stored:
		if not key is String and not key is StringName:
			push_warning("Difficulty settings contain an invalid option. Using default options.")
			return
		selected.append(StringName(key))
	_difficulty_options = DIFFICULTY_OPTIONS.normalize(selected)


func _save_gameplay_setting(key: String, value: Variant) -> bool:
	var settings := ConfigFile.new()
	var error := settings.load(_settings_path)
	if error != OK and error != ERR_FILE_NOT_FOUND:
		push_warning("Could not update gameplay setting %s: %s" % [key, error_string(error)])
		return false
	settings.set_value("gameplay", key, value)
	error = settings.save(_settings_path)
	if error != OK:
		push_warning("Could not save gameplay setting %s: %s" % [key, error_string(error)])
		return false
	return true


func _open_difficulty_menu() -> void:
	if _initial_room == null or _difficulty_menu.visible:
		return
	_difficulty_menu.set_options(_difficulty_options)
	_difficulty_menu.show()
	_is_paused = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _cancel_difficulty() -> void:
	_field_training.restore_difficulty_orb()
	_close_difficulty_menu()


func _close_difficulty_menu() -> void:
	_difficulty_menu.hide()
	_is_paused = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _confirm_difficulty(selected: Array[StringName]) -> void:
	var normalized := DIFFICULTY_OPTIONS.normalize(selected)
	if normalized == _difficulty_options:
		_close_difficulty_menu()
		return
	if not _save_gameplay_setting("difficulty_options", normalized):
		_difficulty_menu.show_save_error()
		return
	var tier_changed := (&"isMobTier23" in _difficulty_options) != (&"isMobTier23" in normalized) \
		or (&"isMobTier4" in _difficulty_options) != (&"isMobTier4" in normalized)
	if tier_changed:
		_campaign_enemies.reset_spawn_order(_run_route, normalized)
	else:
		_campaign_enemies.set_options(normalized)
	_difficulty_options = normalized
	_field_training.set_difficulty_options(_difficulty_options)
	_field_training.replace_opening_supply()
	_close_difficulty_menu()


func _load_room(index: int, advancing: bool = false) -> void:
	_run_route = null
	_set_up_room(index, TUTORIAL.ROOMS[index], advancing)
	# 进入 Crouch 时记录教程尝试。从标题直接选 Crouch 也算。
	if index == TUTORIAL.CROUCH_INDEX and not _training_attempted:
		_training_attempted = true
		_save_gameplay_setting("training_attempted", true)


# 训练和正式关复用场景生命周期。教程额外组装共用侧墙、出口顶棚和提示。
func _set_up_room(index: int, room: Dictionary, advancing: bool, initial: bool = false) -> void:
	get_tree().paused = false
	var incoming_health := _field_training.player_health if advancing and is_instance_valid(_field_training) else 0.25
	var campaign := _run_route != null
	var campaign_state := _field_training.campaign_state() if campaign and advancing else {}
	_close_terrain()
	_room_index = index
	_room = room
	_instruction_done = false
	_field_instruction = 0
	_is_paused = false
	_jump_queued = false
	_field_queued = false
	_fire_queued = false
	_exit_ticks = 0
	_fall_slow_ticks = 0
	_edge_zoom = 1.0
	if initial:
		_zoom_scale = 1000.0
	elif not campaign:
		_zoom_scale = TUTORIAL.ZOOM_SCALE
	_zoom_transition_ticks = 120 if campaign else 0
	_health_bar_target = 0.0
	_health_bar_from = 0.0
	_health_bar_width = 0.0
	_health_bar_age = 1.0
	_clock_text = "%.0f s" % Time.get_unix_time_from_system()

	_terrain = StaticBody2D.new()
	add_child(_terrain)
	if not campaign:
		_add_terrain_rectangle(TUTORIAL.LEFT_WALL)
		_add_terrain_rectangle(_room.get("right_wall", TUTORIAL.RIGHT_WALL))
		if not _room.get("open_exit_roof", false):
			_add_terrain_rectangle(TUTORIAL.EXIT_ROOF)
	for rect: Rect2 in _room.terrain:
		_add_terrain_rectangle(rect)
	for points: PackedVector2Array in _room.get("terrain_polygons", []):
		var polygon := CollisionPolygon2D.new()
		polygon.polygon = points
		_terrain.add_child(polygon)
	for entry: Array in _room.get("boosts", []):
		var pad := BOOST_PAD.new()
		pad.setup(_terrain, entry[0], entry[1], entry[2])
		add_child(pad)
		_boost_pads.append(pad)
	if _room.has("base"):
		var base := CollisionPolygon2D.new()
		base.polygon = PackedVector2Array(_room.base)
		_terrain.add_child(base)
	if _room.has("belts"):
		_corridor_mechanisms = CORRIDOR_MECHANISMS.new()
		_corridor_mechanisms.setup(_terrain, _room)
		add_child(_corridor_mechanisms)
	if _room.has("elevator"):
		var elevator: Array = _room.elevator
		_campaign_elevator = CAMPAIGN_ELEVATOR.new()
		_campaign_elevator.setup(elevator[0], elevator[1], elevator[2])
		add_child(_campaign_elevator)
	var spawn: Vector2 = _room.spawn
	_player.respawn(spawn)
	if campaign:
		_player.reset_position_history()
	if campaign or (_room.has("field_lesson") and not _room.has("projectile_lane")):
		_field_training = FIELD_TRAINING.new()
		add_child(_field_training)
		_field_training.setup(_room, _terrain, _player, index if campaign else int(advancing), incoming_health, _run_route)
		if campaign:
			_field_training.set_difficulty_options(_difficulty_options)
		if initial:
			_field_training.difficulty_requested.connect(_open_difficulty_menu)
			_field_training.restore_difficulty_orb()
		elif campaign:
			_field_training.restore_campaign_state(campaign_state)
			_field_training.spawn_campaign_enemies(_room.encounter, _simulation_tick, _room.get("mob_shields", false), _room.direction)
			_field_training.spawn_campaign_supply(_room)
	elif _room.has("projectile_lane"):
		_deflect_training = DEFLECT_TRAINING.new()
		add_child(_deflect_training)
		_deflect_training.setup(spawn, _player)
	_entrance_outline = _arch(spawn + Vector2(-50.0, 20.0), 30.0, 170.0)
	_exit_position = _room.get("exit", TUTORIAL.EXIT)
	_exit_ripple = EXIT_RIPPLE.new(_exit_position, _room.get("exit_bottom", 20.0))
	if initial:
		_initial_room = INITIAL_ROOM.new()
		_initial_room.player = _player
		add_child(_initial_room)
	_player.show()
	_camera.position = spawn
	_camera.force_update_scroll()
	if is_instance_valid(_field_training):
		_field_training.field.position_meter(_player.look_origin())
	elif is_instance_valid(_deflect_training):
		_deflect_training.field.position_meter(_player.look_origin())
	_title.hide()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	RenderingServer.set_default_clear_color(_room.get("world_color", WORLD_COLOR))
	_resize()


func _close_terrain() -> void:
	_gun_draft.hide()
	_difficulty_menu.hide()
	_opening_exit.hide()
	_campaign_notice.hide()
	if _corridor_mechanisms != null:
		remove_child(_corridor_mechanisms)
		_corridor_mechanisms.queue_free()
		_corridor_mechanisms = null
	if _campaign_elevator != null:
		remove_child(_campaign_elevator)
		_campaign_elevator.queue_free()
		_campaign_elevator = null
	for pad: BOOST_PAD in _boost_pads:
		remove_child(pad)
		pad.queue_free()
	_boost_pads.clear()
	if _initial_room != null:
		remove_child(_initial_room)
		_initial_room.queue_free()
		_initial_room = null
	if is_instance_valid(_field_training):
		_field_training.field.reset(_player)
		remove_child(_field_training)
		_field_training.queue_free()
		_field_training = null
	if is_instance_valid(_deflect_training):
		_deflect_training.field.reset(_player)
		remove_child(_deflect_training)
		_deflect_training.queue_free()
		_deflect_training = null
	if is_instance_valid(_terrain):
		remove_child(_terrain)
		_terrain.queue_free()
		_terrain = null


func _add_terrain_rectangle(rect: Rect2) -> void:
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	collision.position = rect.get_center()
	collision.shape = shape
	_terrain.add_child(collision)


func _physics_process(delta: float) -> void:
	if _room_index < 0 or _is_paused or _gun_draft.visible or _opening_exit.visible or _campaign_death_age >= 0.0:
		return
	_simulation_tick += 1
	if _campaign_elevator != null:
		_campaign_elevator.advance(delta)
	var right := Input.is_action_pressed(&"walk_right")
	var down := Input.is_action_pressed(&"crouch")
	var falling_speed := _player.motion.y
	_player.advance(Input.is_action_pressed(&"walk_left"), right,
		down, Input.is_action_pressed(&"jump"),
		_jump_queued or Input.is_action_just_pressed(&"jump"))
	_jump_queued = false
	if _corridor_mechanisms != null:
		_corridor_mechanisms.move_riders(_player, _field_training, _simulation_tick)
	for pad: BOOST_PAD in _boost_pads:
		pad.advance(_player, down, falling_speed)
	if _room.get("fall_mode") == &"start":
		_recover_campaign_fall()
	elif _player.look_origin().y > (6000.0 if _room.get("fall_mode") == &"campaign_default" else TUTORIAL.FALL_HEIGHT):
		_player.respawn(_room.spawn)
		_camera.position = _room.spawn
	if _run_route == null and not _instruction_done:
		_update_instruction(right)
	_update_camera()
	if _run_route != null or _room.has("field_lesson"):
		var field_pressed := Input.is_action_pressed(&"field") or _field_queued
		_field_queued = false
		if is_instance_valid(_field_training):
			var fire_pressed := Input.is_action_pressed(&"fire_gun") or _fire_queued
			_fire_queued = false
			_field_training.advance(_player, field_pressed, fire_pressed, _simulation_tick)
			if _corridor_mechanisms != null:
				_corridor_mechanisms.clear_blocks(_player, _field_training)
			if _run_route != null and _field_training.player_health < 0.0:
				_field_training.player_health = 0.0
				_campaign_notice.hide()
				_campaign_death_age = 0.0
				get_tree().paused = true
				return
		else:
			_deflect_training.advance(_player, field_pressed)
		if _initial_room != null:
			_initial_room.advance()
		elif _run_route == null:
			_advance_field_instruction(field_pressed)
		if _has_active_weapons() and not _field_training.weapon_choices.is_empty():
			_show_gun_draft()
			return
		if _difficulty_menu.visible:
			return
	_exit_ripple.advance(_player.position, _player.look_origin(), _player.motion)
	if _training_finish_age < 0.0 and _update_exit():
		if _run_route != null:
			_campaign_exit_reached()
			return
		if _room_index + 1 == TUTORIAL.ROOMS.size():
			_training_finish_age = 0.0
		else:
			_load_room(_room_index + 1, true)
		return


# skyscrapers 的 start 落出模式将玩家移到入口上空，并按位移同步移动镜头。
func _recover_campaign_fall() -> void:
	if _player.look_origin().y > 6000.0:
		var sky: Vector2 = _room.spawn + Vector2(-50.0, -2980.0)
		_camera.position += sky - _player.position
		_player.position = sky
		_fall_slow_ticks = 160
	if _fall_slow_ticks > 0:
		_fall_slow_ticks = 0 if _player.grounded else _fall_slow_ticks - 1
		if _player.motion.y > 70.0:
			_player.motion *= 0.99
		if _player.motion.y > 90.0:
			_player.motion *= 0.99


func _process(delta: float) -> void:
	if _room_index < 0:
		return
	if _campaign_death_age >= 0.0:
		_campaign_death_age += delta
		if _campaign_death_age >= CAMPAIGN_DEATH_RETURN_SECONDS:
			_show_title()
		else:
			_hud.queue_redraw()
		return
	# 最后一关通关后淡出，等待原版的结束时间再销毁关卡和显示标题。
	if _training_finish_age >= 0.0:
		_training_finish_age += delta
		if _training_finish_age >= TRAINING_RETURN_SECONDS:
			_show_title()
			return
	if _initial_room != null or _room.has("heal_orbs") or _room.has("medical_supply") or _has_active_weapons():
		var width := floorf(300.0 * _field_training.player_health ** 1.4)
		if width != _health_bar_target:
			_health_bar_from = _health_bar_width
			_health_bar_target = width
			_health_bar_age = 0.0
		_health_bar_age = minf(1.0, _health_bar_age + delta)
		_health_bar_width = lerpf(_health_bar_from, _health_bar_target, ease(_health_bar_age, 0.45))
	_player.queue_redraw()
	_foreground.queue_redraw()
	_hud.queue_redraw()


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


# 出口只在玩家进入范围且竖直速度低于阈值时充能。
func _update_exit() -> bool:
	var offset := _player.position - _exit_position
	var inside := offset.x > 0.0 and offset.x < 100.0 and offset.y > -250.0 and offset.y < 35.0
	if _campaign_notice.visible:
		if inside:
			return false
		_campaign_notice.hide()
	if inside and _player.motion.y < 0.15:
		_exit_ticks = mini(EXIT_TICKS, _exit_ticks + 1)
	else:
		_exit_ticks = maxi(0, _exit_ticks - 1)
	if inside and _player.grounded:
		var slow := maxf(0.0, (absf(offset.x - 50.0) - 25.0) / 25.0)
		_player.motion *= slow
		_player.motion.x += (50.0 - offset.x) * 0.0005 * (1000.0 / 60.0) ** 2
	return _exit_ticks >= EXIT_TICKS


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
	for rect: Rect2 in _room.terrain:
		draw_rect(rect, TERRAIN_COLOR)
	for points: PackedVector2Array in _room.get("terrain_polygons", []):
		draw_colored_polygon(points, TERRAIN_COLOR)
	if _room.has("base"):
		draw_colored_polygon(PackedVector2Array(_room.base), TERRAIN_COLOR)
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
