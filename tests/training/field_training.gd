extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const HOLD := 3

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_game = SCENE.instantiate() as GAME
	root.add_child(_game)
	_game._title.training_requested.emit(HOLD)
	var puzzle := _game._field_training
	await _ticks(24)
	_mouse_field(true)
	await _ticks(1)
	_mouse_field(false)
	await _ticks(3)
	if not _expect(_game._field_instruction == 1 and not puzzle.field.holding,
		"Right mouse activates the field without a target"):
		return
	_key(KEY_D, true)
	await _until_x(900.0, 190)
	_key(KEY_D, false)
	await _ticks(20)
	if not _expect(puzzle.block.position.x > _game._player.position.x, "Reach the block from the left"):
		return
	_key(KEY_SPACE, true)
	await _aim_at(puzzle.block.position, 10)
	if not _expect(puzzle.field.target == puzzle.block and not puzzle.field.holding, "Field selects before release"):
		return
	_key(KEY_SPACE, false)
	await _aim_at(puzzle.block.position, 3)
	if not _expect(puzzle.field.holding and puzzle.block.freeze and _game._player.carried_mass == 2.5,
		"Releasing Space picks up the selected block"):
		return

	_key(KEY_A, true)
	await _until_x(632.0, 110, false)
	_key(KEY_A, false)
	await _ticks(26)
	var drop_point := Vector2(565.0, -36.0)
	_key(KEY_SPACE, true)
	await _aim_at(drop_point, 1)
	_key(KEY_SPACE, false)
	await _aim_at(drop_point, 24)
	if not _expect(not puzzle.field.holding and not puzzle.block.freeze, "Brief field press releases the block"):
		return
	if not _expect(puzzle.block_on_button and _game._field_instruction == 3, "Released block presses the red button"):
		return
	await _ticks(65)
	if not _expect(is_equal_approx(puzzle.door.position.y, -265.0), "Button lowers the door's Y by 185"):
		return

	_key(KEY_D, true)
	for _tick in 400:
		if _game._room_index != HOLD:
			break
		await physics_frame
	_key(KEY_D, false)
	if not _expect(_game._room_index == HOLD + 1, "The open door permits reaching Throw"):
		return
	_game._title.training_requested.emit(HOLD)
	puzzle = _game._field_training
	await _ticks(24)
	puzzle.block.position.x = 1700.0
	await _ticks(3)
	if not _expect(puzzle.block.position.distance_to(Vector2(1050.0, -525.0)) < 8.0,
		"A block crossing the exit boundary is replaced above the original spawn"):
		return
	_key(KEY_P, true)
	_key(KEY_P, false)
	var paused_position := puzzle.block.position
	await _ticks(10)
	if not _expect(puzzle.block.position == paused_position, "Pause suspends rigid body gravity"):
		return
	_key(KEY_P, true)
	_key(KEY_P, false)
	await _ticks(2)
	if not await _check_throw():
		return
	print("Hold and Throw passed: pickup, release, elevated button, door, exit, replacement and pause.")
	quit()


func _check_throw() -> bool:
	_game._title.training_requested.emit(HOLD + 1)
	var puzzle := _game._field_training
	await _ticks(24)
	_key(KEY_D, true)
	await _until_x(900.0, 190)
	_key(KEY_D, false)
	await _ticks(20)
	_key(KEY_SPACE, true)
	await _aim_at(puzzle.block.position, 10)
	_key(KEY_SPACE, false)
	await _ticks(3)
	if not _expect(puzzle.field.holding and _game._field_instruction == 1,
		"Throw starts by picking up its block"):
		return false

	var aim := _game._player.look_origin() + Vector2.from_angle(-0.72) * 370.0
	_key(KEY_SPACE, true)
	await _aim_at(aim, 27)
	if not _expect(puzzle.field.charge >= 5.0 and _game._field_instruction == 2,
		"Throw advances when charge passes 2"):
		return false
	_key(KEY_SPACE, false)
	await _aim_at(aim, 3)
	if not _expect(not puzzle.field.holding and puzzle.block.linear_velocity.x > 2000.0,
		"Release propels the block toward the elevated button"):
		return false

	await _ticks(125)
	if not _expect(puzzle.block_on_button and _game._field_instruction == 3,
		"The thrown block remains on the elevated button"):
		return false
	if not _expect(is_equal_approx(puzzle.door.position.y, -265.0), "The elevated button opens the door"):
		return false
	_key(KEY_D, true)
	for _tick in 380:
		if _game._room_index != HOLD + 1:
			break
		await physics_frame
	_key(KEY_D, false)
	return _expect(_game._room_index == HOLD + 2, "The exit advances Throw to ThrowAt")


func _aim_at(world: Vector2, count: int) -> void:
	for _tick in count:
		var event := InputEventMouseMotion.new()
		event.position = root.get_canvas_transform() * world
		root.push_input(event, true)
		await physics_frame


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _mouse_field(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.position = root.get_visible_rect().get_center()
	event.pressed = pressed
	root.push_input(event, true)


func _ticks(count: int) -> void:
	for _tick in count:
		await physics_frame


func _until_x(target: float, limit: int, from_left: bool = true) -> void:
	for _tick in limit:
		if (_game._player.position.x >= target) == from_left:
			return
		await physics_frame


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		var puzzle := _game._field_training
		printerr("%s (player %s, angle %.2f, block %s)." % [message, _game._player.position,
			_game._player.aim_angle, puzzle.block.position if is_instance_valid(puzzle) else Vector2.ZERO])
		quit(1)
	return condition
