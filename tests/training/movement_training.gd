extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const PLAYER := preload("res://game/player/player.gd")
const DIFFICULTY := preload("res://game/campaign/difficulty_options.gd")

var _game: GAME
var _settings_path: String
var _retained_difficulty_options: Array[StringName] = [
	&"isHalfDamage", &"isDoubleDamageTaken", &"isMobTier23", &"isSecondBoss",
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_settings_path = "user://movement-training-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	var settings := ConfigFile.new()
	settings.set_value("gameplay", "difficulty_options", _retained_difficulty_options)
	if not _expect(settings.save(_settings_path) == OK, "The isolated gameplay settings can be written"):
		_remove_settings_file()
		quit(1)
		return
	_game = SCENE.instantiate() as GAME
	_game._settings_path = _settings_path
	root.add_child(_game)
	await process_frame
	if not await _check_direct_training_does_not_mark() or not await _check_flow() \
		or not await _check_jump_and_recovery() or not await _check_flat_movement() \
		or not await _check_settings_reload():
		_remove_settings_file()
		quit(1)
		return
	_remove_settings_file()
	print("Movement training passed: input, pause, crouch, jump, recovery and progression.")
	quit()


func _check_direct_training_does_not_mark() -> bool:
	_game._title.training_requested.emit(2)
	await _ticks(5)
	var settings := ConfigFile.new()
	if not _expect(not _game._training_attempted and settings.load(_settings_path) == OK
		and settings.get_value("gameplay", "training_attempted", false) == false,
		"Opening Jump directly does not mark a Crouch training attempt"):
		return false
	_tap(KEY_ESCAPE)
	await _ticks(1)
	return _expect(_game._room_index == -1 and _game._title.visible,
		"Escape returns from directly opened training to the title")


func _check_flow() -> bool:
	_tap(KEY_ENTER)
	await _ticks(20)
	if not _expect(_game._room_index == 0 and not _game._training_attempted,
		"Enter opens Walk without marking a Crouch attempt"):
		return false
	var initial_settings := ConfigFile.new()
	if not _expect(initial_settings.load(_settings_path) == OK
		and initial_settings.get_value("gameplay", "training_attempted", false) == false
		and _stored_difficulty_options(initial_settings) == _retained_difficulty_options,
		"Walk leaves the attempt unset and retains the existing difficulty options"):
		return false
	_tap(KEY_P)
	var paused_position := _game._player.position
	_key(KEY_RIGHT, true)
	await _ticks(15)
	if not _expect(_game._is_paused and _game._player.position == paused_position, "P freezes movement"):
		return false
	_tap(KEY_P)
	await _until_room_changes(0, 550)
	var crouch_settings := ConfigFile.new()
	if not _expect(_game._room_index == 1 and _game._training_attempted
		and crouch_settings.load(_settings_path) == OK
		and crouch_settings.get_value("gameplay", "training_attempted", false) == true
		and _stored_difficulty_options(crouch_settings) == _retained_difficulty_options,
		"Completing Walk into Crouch records the attempt and preserves difficulty options"):
		return false

	await _ticks(180)
	var wall_x := _game._player.position.x
	if not _expect(wall_x > 450.0 and wall_x < 500.0, "Walking upright stops at the low ceiling"):
		return false
	_key(KEY_S, true)
	await _until_x(530.0, 80)
	_key(KEY_S, false)
	await _ticks(2)
	if not _expect(_game._player.position.x > 525.0 and _game._player.crouched,
		"Releasing S under the low ceiling keeps the player crouched"):
		return false
	_key(KEY_S, true)
	await _until_room_changes(1, 480)
	_key(KEY_S, false)
	_key(KEY_RIGHT, false)
	if not _expect(_game._room_index == 2, "Crouch completes through the exit"):
		return false

	await _ticks(20)
	_key(KEY_D, true)
	await _until_x(155.0, 50)
	_key(KEY_W, true)
	await _ticks(44)
	_key(KEY_W, false)
	await _until_x(930.0, 170)
	if not _expect(_game._player.position.x >= 930.0, "Jump reaches the far side of the high platform"):
		return false
	_key(KEY_W, true)
	await _ticks(69)
	_key(KEY_W, false)
	await _until_room_changes(2, 230)
	_key(KEY_D, false)
	return _expect(_game._room_index == 3, "Jump advances to Hold")


func _check_settings_reload() -> bool:
	_game.queue_free()
	await process_frame
	_game = SCENE.instantiate() as GAME
	_game._settings_path = _settings_path
	root.add_child(_game)
	await process_frame
	var settings := ConfigFile.new()
	return _expect(_game._training_attempted and settings.load(_settings_path) == OK
		and settings.get_value("gameplay", "training_attempted", false) == true
		and _game._difficulty_options == _retained_difficulty_options
		and _stored_difficulty_options(settings) == _retained_difficulty_options,
		"A fresh scene on the same settings path loads the Crouch attempt and difficulty options")


func _stored_difficulty_options(settings: ConfigFile) -> Array[StringName]:
	var options: Array[StringName] = []
	for key: Variant in settings.get_value("gameplay", "difficulty_options", DIFFICULTY.defaults()):
		options.append(StringName(key))
	return options


func _remove_settings_file() -> void:
	if not _settings_path.is_empty() and FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_settings_path))


func _check_jump_and_recovery() -> bool:
	_game._title.training_requested.emit(2)
	await _ticks(20)
	var start_y := _game._player.position.y
	_key(KEY_W, true)
	await _ticks(3)
	_key(KEY_W, false)
	var short_height := start_y - await _apex(60)

	_game._title.training_requested.emit(2)
	await _ticks(20)
	_key(KEY_UP, true)
	var held_height := start_y - await _apex(43)
	_key(KEY_UP, false)
	print("Measured short jump %.1f and held jump %.1f world units." % [short_height, held_height])
	# 原版平地测得 138.25 和 392.33。保留 2 个世界单位的碰撞位置误差。
	if not _expect(absf(short_height - 138.25) <= 2.0 and absf(held_height - 392.33) <= 2.0,
		"Short and held jump heights match the baseline range"):
		return false

	_game._title.training_requested.emit(2)
	# 落坑恢复单独从坑中开始，以免受越台操作或角色初速影响。
	_game._player.respawn(Vector2(1200.0, 0.0))
	await _ticks(160)
	if not _expect(is_equal_approx(_game._player.position.x, 60.0), "Falling returns to the level spawn"):
		return false
	_tap(KEY_ESCAPE)
	await _ticks(1)
	return _expect(_game._room_index == -1 and _game._title.visible, "Escape opens the title page")


func _check_flat_movement() -> bool:
	var stage := Node2D.new()
	root.add_child(stage)
	var player := PLAYER.new()
	stage.add_child(player)
	var floor_body := StaticBody2D.new()
	var floor_collision := CollisionShape2D.new()
	var floor_shape := RectangleShape2D.new()
	floor_shape.size = Vector2(5000.0, 50.0)
	floor_collision.shape = floor_shape
	floor_collision.position = Vector2(0.0, 200.0)
	floor_body.add_child(floor_collision)
	stage.add_child(floor_body)
	for _tick in 100:
		await physics_frame
		player.advance(false, false, false, false, false)
	for _tick in 60:
		await physics_frame
		player.advance(false, true, false, false, false)
	var run_distance := player.position.x
	for _tick in 240:
		await physics_frame
		player.advance(false, true, false, false, false)
	var stop_start := player.position.x
	for _tick in 30:
		await physics_frame
		player.advance(false, false, false, false, false)
	var stop_distance := player.position.x - stop_start
	stage.queue_free()
	print("Flat floor: 60-tick walk %.2f, 30-tick braking %.2f world units." % [run_distance, stop_distance])
	# 原版平地测得 421.63 和 56.99。起跑窗口允许碰撞积分顺序产生的小幅差异。
	return _expect(absf(run_distance - 421.63) <= 13.0 and absf(stop_distance - 56.99) <= 2.0,
		"Walking and braking remain within the measured baseline range")


func _tap(key: Key) -> void:
	_key(key, true)
	_key(key, false)


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		printerr("%s (room %d, player %s)." % [message, _game._room_index, _game._player.position])
	return condition


func _ticks(count: int) -> void:
	for _tick in range(count):
		await physics_frame


func _until_room_changes(from: int, limit: int) -> void:
	for _tick in range(limit):
		if _game._room_index != from:
			return
		await physics_frame


func _until_x(target: float, limit: int) -> void:
	for _tick in range(limit):
		if _game._player.position.x >= target:
			return
		await physics_frame


func _apex(count: int) -> float:
	var y := _game._player.position.y
	for _tick in range(count):
		await physics_frame
		y = minf(y, _game._player.position.y)
	return y
