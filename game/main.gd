extends "res://game/ui/game_view.gd"

const SKYSCRAPERS := preload("res://game/levels/campaign/skyscrapers.gd")
const CORRIDOR := preload("res://game/levels/campaign/corridor.gd")
const SATELLITE := preload("res://game/levels/campaign/satellite.gd")
const ROOFTOPS := preload("res://game/levels/campaign/rooftops.gd")
const OFFICE := preload("res://game/levels/campaign/office.gd")
const AERIE := preload("res://game/levels/campaign/aerie.gd")
const PAVILION := preload("res://game/levels/campaign/pavilion.gd")
const SEWERS := preload("res://game/levels/campaign/sewers.gd")
const SEWAGE := preload("res://game/levels/campaign/sewers_sewage.gd")
const PINNED_ROTOR := preload("res://game/levels/mechanisms/pinned_rotor.gd")
const WAREHOUSE := preload("res://game/levels/campaign/warehouse.gd")
const HIGHRISE := preload("res://game/levels/campaign/highrise.gd")
const SUBSTRUCTURE := preload("res://game/levels/campaign/substructure.gd")
const SUBSTRUCTURE_LASERS := preload("res://game/levels/campaign/substructure_lasers.gd")
const REACTOR := preload("res://game/levels/campaign/reactor.gd")
const SUBWAY := preload("res://game/levels/campaign/subway.gd")
const FINAL := preload("res://game/levels/campaign/final.gd")
const CAMPAIGN_ELEVATOR := preload("res://game/levels/mechanisms/campaign_elevator.gd")
const VANISH_PLATFORM := preload("res://game/levels/mechanisms/vanish_platform.gd")
const CORRIDOR_MECHANISMS := preload("res://game/levels/campaign/corridor_mechanisms.gd")
const CAMPAIGN_ENEMIES := preload("res://game/campaign/campaign_enemies.gd")
const BOOST_PAD := preload("res://game/levels/mechanisms/boost_pad.gd")
const DEFLECT_TRAINING := preload("res://game/levels/training/deflect_training.gd")
const TRAINING_RETURN_SECONDS := 6.0
const CAMPAIGN_DEATH_RETURN_SECONDS := 5.0
const CAMPAIGN_WIN_RETURN_SECONDS := 6.0
const FINAL_LOCK_NOTICE := "Defeat the remaining bosses to finish."

var _boost_pads: Array[BOOST_PAD] = []
var _terrain: StaticBody2D
var _deflect_training: DEFLECT_TRAINING
var _campaign_enemies := CAMPAIGN_ENEMIES.new()
var _corridor_mechanisms: CORRIDOR_MECHANISMS
var _campaign_elevators: Array[CAMPAIGN_ELEVATOR] = []
var _vanish_platforms: Array[VANISH_PLATFORM] = []
var _pinned_rotors: Array[PINNED_ROTOR] = []
var _sewage: SEWAGE
var _substructure_lasers: SUBSTRUCTURE_LASERS
var _simulation_tick := 600
var _jump_queued := false
var _field_queued := false
var _fire_queued := false
var _fall_slow_ticks := 0
var _settings_path := "user://settings.cfg"
var _difficulty_options: Array[StringName] = DIFFICULTY_OPTIONS.defaults()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_gameplay_settings()
	_cursor = get_viewport().get_mouse_position()
	_render_setup(_load_room, _start_campaign, _advance_campaign, _confirm_difficulty, _cancel_difficulty)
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
	if _campaign_win_age >= 0.0:
		if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel"):
			_show_title()
			get_viewport().set_input_as_handled()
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
	_campaign_win_age = -1.0
	_title.show()
	_player.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_resize()


func _start_campaign(seed_text: String = "") -> void:
	if seed_text.is_empty():
		seed_text = str(floori(Time.get_unix_time_from_system() * 1000.0) % 100000)
	_run_route = RUN_ROUTE.new(seed_text, randf())
	_run_route.restrict_to_research_levels()
	_campaign_enemies.reset_spawn_order(_run_route, _difficulty_options)
	_set_up_room(0, INITIAL_ROOM.ROOM, false, true)


# 仅加载已注册地图。终局结算不再访问路线数组之外的索引。
func _advance_campaign() -> void:
	if _run_route == null or _campaign_win_age >= 0.0 or _campaign_death_age >= 0.0:
		return
	var next_index := _room_index + 1
	if next_index >= _run_route.levels.size():
		if _room.get("title") == "final" and not _final_boss_alive():
			_finish_campaign()
		return
	var next_level := _run_route.levels[next_index]
	var room: Dictionary
	match next_level:
		&"skyscrapers":
			room = SKYSCRAPERS.room(_run_route.prefers_mirrored_levels)
		&"corridor":
			room = CORRIDOR.room(_run_route.prefers_mirrored_levels)
		&"satellite":
			room = SATELLITE.room(_run_route.prefers_mirrored_levels)
		&"rooftops":
			room = ROOFTOPS.room(_run_route.prefers_mirrored_levels)
		&"office":
			# 入口朝向使用独立随机数，镜像仍由正式路线的种子决定。
			room = OFFICE.room(randf() >= 0.8, _run_route.prefers_mirrored_levels)
		&"aerie":
			# Aerie 的反向入口与路线的水平镜像独立抽取。
			room = AERIE.room(randf() < 0.25, _run_route.prefers_mirrored_levels)
		&"pavilion":
			room = PAVILION.room(_run_route.prefers_mirrored_levels)
		&"sewers":
			room = SEWERS.room(_run_route.prefers_mirrored_levels)
		&"warehouse":
			room = WAREHOUSE.room(_run_route.prefers_mirrored_levels)
		&"highrise":
			room = HIGHRISE.room(_run_route.prefers_mirrored_levels)
		&"substructure":
			room = SUBSTRUCTURE.room(_run_route.prefers_mirrored_levels)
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


func _final_boss_alive() -> bool:
	return is_instance_valid(_field_training) and _field_training.enemies.any(
		func(enemy) -> bool: return enemy.is_boss and enemy.health >= 0.01)


func _finish_campaign() -> void:
	if _campaign_win_age >= 0.0:
		return
	_campaign_notice.hide()
	_exit_ticks = 0
	_campaign_win_age = 0.0
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hud.queue_redraw()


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
	_campaign_win_age = -1.0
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
	for rect: Rect2 in _room.get("vanish_platforms", []):
		var platform := VANISH_PLATFORM.new()
		platform.setup(rect)
		_terrain.add_child(platform)
		_vanish_platforms.append(platform)
	for points: PackedVector2Array in _room.get("terrain_polygons", []):
		var polygon := CollisionPolygon2D.new()
		polygon.polygon = points
		_terrain.add_child(polygon)
	# 关卡局部机关随地形销毁；污水按钮的碰撞在战斗空间初始化前安装。
	for spec: Dictionary in _room.get("rotors", []):
		var rotor := PINNED_ROTOR.new()
		rotor.setup(spec.rect, spec.drive_force, spec.air_friction)
		_terrain.add_child(rotor)
		_pinned_rotors.append(rotor)
	if _room.has("sewage"):
		_sewage = SEWAGE.new()
		_sewage.setup(_terrain, _room)
		_terrain.add_child(_sewage)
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
	# 单个电梯和多个电梯使用相同的底端、尺寸和上端坐标。
	var elevator_specs: Array = [_room.elevator] if _room.has("elevator") else _room.get("elevators", [])
	for entry: Array in elevator_specs:
		var elevator := CAMPAIGN_ELEVATOR.new()
		elevator.setup(entry[0], entry[1], entry[2])
		add_child(elevator)
		_campaign_elevators.append(elevator)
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
			if room.title == "substructure":
				# 激光随地形销毁，并复用正式战斗的伤害保护时间。
				_substructure_lasers = SUBSTRUCTURE_LASERS.new()
				_substructure_lasers.setup(room.direction, index)
				_substructure_lasers.player_hit.connect(_field_training._hurt_by_beam.bind(91))
				_terrain.add_child(_substructure_lasers)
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
	_substructure_lasers = null
	if _corridor_mechanisms != null:
		remove_child(_corridor_mechanisms)
		_corridor_mechanisms.queue_free()
		_corridor_mechanisms = null
	for elevator in _campaign_elevators:
		remove_child(elevator)
		elevator.queue_free()
	_campaign_elevators.clear()
	# 平台是本关地形的子节点，随旧关卡一并释放。
	_vanish_platforms.clear()
	_pinned_rotors.clear()
	_sewage = null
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
	if _room_index < 0 or _is_paused or _gun_draft.visible or _opening_exit.visible \
		or _campaign_death_age >= 0.0 or _campaign_win_age >= 0.0:
		return
	_simulation_tick += 1
	for elevator in _campaign_elevators:
		elevator.advance(delta)
	for rotor in _pinned_rotors:
		rotor.advance()
	var right := Input.is_action_pressed(&"walk_right")
	var left := Input.is_action_pressed(&"walk_left")
	var down := Input.is_action_pressed(&"crouch")
	var falling_speed := _player.motion.y
	_player.advance(left, right,
		down, Input.is_action_pressed(&"jump"),
		_jump_queued or Input.is_action_just_pressed(&"jump"))
	_jump_queued = false
	for rotor in _pinned_rotors:
		rotor.apply_player_load(_player, float(int(right) - int(left)))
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
			# 波动枪使用地图轮廓而非射线，补入仍存在的动态平台轮廓。
			if (not _vanish_platforms.is_empty() or not _pinned_rotors.is_empty()) and _field_training.weapons != null:
				if _field_training.weapons.gun == &"wave" or not _field_training.weapons.waves.is_empty():
					var wave_terrain := _field_training._terrain_polygons(_terrain)
					for platform in _vanish_platforms:
						if platform.is_present:
							wave_terrain.append(platform.world_polygon())
					for rotor in _pinned_rotors:
						wave_terrain.append(rotor.world_polygon())
					_field_training.weapons.wave_terrain = wave_terrain
			_field_training.advance(_player, field_pressed, fire_pressed, _simulation_tick)
			for platform in _vanish_platforms:
				platform.advance(_player, _field_training)
			if _corridor_mechanisms != null:
				_corridor_mechanisms.clear_blocks(_player, _field_training)
			if _substructure_lasers != null:
				_substructure_lasers.advance(_simulation_tick)
			if _sewage != null:
				_sewage.advance(_player, _field_training, _simulation_tick)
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
	if _campaign_win_age >= 0.0:
		_campaign_win_age += delta
		if _campaign_win_age >= CAMPAIGN_WIN_RETURN_SECONDS:
			_show_title()
		else:
			_hud.queue_redraw()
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


# 出口只在玩家进入范围且竖直速度低于阈值时充能。
func _update_exit() -> bool:
	var offset := _player.position - _exit_position
	var inside := offset.x > 0.0 and offset.x < 100.0 and offset.y > -250.0 and offset.y < 35.0
	if _run_route != null and _room.get("title") == "final":
		if _final_boss_alive():
			_exit_ticks = 0
			if inside:
				_campaign_notice.text = FINAL_LOCK_NOTICE
				_campaign_notice.show()
			elif _campaign_notice.text == FINAL_LOCK_NOTICE:
				_campaign_notice.hide()
			return false
		if _campaign_notice.text == FINAL_LOCK_NOTICE:
			_campaign_notice.hide()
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
