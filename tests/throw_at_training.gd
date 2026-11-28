extends SceneTree

const GAME := preload("res://main.gd")
const SCENE := preload("res://main.tscn")
const THROW_AT := 5

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(4321)
	_game = SCENE.instantiate() as GAME
	root.add_child(_game)
	_game._load_room(THROW_AT, true)
	var puzzle := _game._field_training
	if not _expect(puzzle.enemies.size() == 2 and puzzle.door.position.y == -80.0 and puzzle.block.mass > 3.59,
		"ThrowAt starts with two enemies, a closed door, and the 60-unit block"):
		return
	await _ticks(24)
	var walk := await _walk_until(&"walk_right", 905.0, 195)
	if not _expect(walk, "Player approaches the first block"):
		return
	await _ticks(20)
	await _pick_up(puzzle.block, 8)
	if not _expect(puzzle.field.holding, "Player picks up the 60-unit block"):
		return
	if not await _throw_at_enemy(0.0, 0.0):
		return
	await _ticks(22)
	if not _expect(puzzle.enemies.size() == 1 and puzzle._blocks.size() > 1 and puzzle.door.position.y == -80.0,
		"First impact defeats one enemy, leaves a block and keeps the door closed"):
		return

	# 借助落到地面的残骸再次投掷。第二个敌人会移动，瞄准时留出提前量。
	await _walk_until(&"walk_left", 470.0, 130)
	await _ticks(19)
	var remnant := puzzle._blocks[1]
	await _pick_up(remnant, 8)
	if not _expect(puzzle.field.holding and puzzle.field.target == remnant, "Player can pick up the enemy remnant"):
		return
	if not await _throw_at_enemy(0.22, 50.0):
		return
	await _ticks(30)
	if not _expect(puzzle.enemies.is_empty() and _game._field_instruction == 1,
		"Second impact clears the remaining enemy and finishes the instruction"):
		return
	await _ticks(65)
	if not _expect(puzzle.door.position.y == -265.0, "The door rises after both enemies are defeated"):
		return
	Input.action_press(&"walk_right")
	for _tick in 470:
		if _game._room_index != THROW_AT:
			break
		await physics_frame
	Input.action_release(&"walk_right")
	if not _expect(_game._room_index == -1 and _game._completed, "The player walks through the door and completes ThrowAt"):
		return
	if not await _check_slow_contact():
		return
	print("ThrowAt passed: slow contact, two physical impacts, remnant pickup, door and exit.")
	quit()


func _check_slow_contact() -> bool:
	_game._title.training_requested.emit(THROW_AT)
	var puzzle := _game._field_training
	var enemy := puzzle.enemies[0]
	# 单独构造低速接触场景，方块与敌人仍由同一个物理求解器处理。
	puzzle.block.gravity_scale = 0.0
	puzzle.block.position = enemy.position - Vector2(70.0, 0.0)
	puzzle.block.launch(Vector2(300.0, 0.0))
	await _ticks(8)
	return _expect(enemy.position.x > 425.0 and enemy.health == 1.0 and puzzle.door.position.y == -80.0,
		"An actual low-speed block collision pushes the enemy without damaging it")


func _walk_until(action: StringName, x: float, limit: int) -> bool:
	var right := action == &"walk_right"
	Input.action_press(action)
	for _tick in limit:
		if (_game._player.position.x > x) == right:
			Input.action_release(action)
			return true
		await physics_frame
	Input.action_release(action)
	return false


func _pick_up(block: RigidBody2D, ticks: int) -> void:
	Input.action_press(&"field")
	for _tick in ticks:
		await _aim_at(block.position)
	Input.action_release(&"field")
	await _ticks(3)


func _throw_at_enemy(lead: float, rise: float) -> bool:
	var puzzle := _game._field_training
	Input.action_press(&"field")
	for _tick in 37:
		var enemy := puzzle.enemies[0]
		await _aim_at(enemy.position + enemy.linear_velocity * lead - Vector2(0, rise))
	var charged := _expect(puzzle.field.charge >= 5.0, "The field reaches full throw speed")
	Input.action_release(&"field")
	return charged


func _aim_at(world: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_canvas_transform() * world
	root.push_input(event, true)
	await physics_frame


func _ticks(count: int) -> void:
	for _tick in count:
		await physics_frame


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		printerr("%s (room %d, player %s)." % [message, _game._room_index, _game._player.position])
		quit(1)
	return condition
