extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const BLOCK := preload("res://game/levels/objects/field_block.gd")
const LESSON := 14

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(27701)
	_game = SCENE.instantiate() as GAME
	root.add_child(_game)
	_game._title.training_requested.emit(LESSON)
	var lesson := _game._field_training
	var player := _game._player
	if not _expect(lesson._blocks.size() == 15 and lesson.heal_orbs.size() == 2
		and lesson.weapons == null and lesson.door == null and _game._exit_position == Vector2(1775, -670),
		"Stack starts with 15 falling crates, two healing orbs and an elevated exit"):
		return
	for index in lesson._blocks.size():
		var crate := lesson._blocks[index].bounds()
		if not _expect(crate.position.is_equal_approx(Vector2(280.0, -2000.0 - 500.0 * index))
			and crate.size.x >= 30.0 and crate.size.x <= 110.0 and crate.size.y >= 30.0 and crate.size.y <= 110.0,
			"Stack uses the reference crate positions and dimension ranges"):
			return
	var first := lesson._blocks[0]
	for _tick in 160:
		if first.position.y > -180.0:
			break
		await physics_frame
	player.respawn(Vector2(180, -80))
	await _ticks(10)
	Input.action_press(&"field")
	await _aim_at(first.position)
	await _ticks(2)
	Input.action_release(&"field")
	await _ticks(4)
	if not _expect(lesson.field.holding, "The default field can pick up a crate from the landing area"):
		return
	var carried := lesson.field.target
	var before := carried.position.x
	Input.action_press(&"walk_right")
	await _ticks(15)
	Input.action_release(&"walk_right")
	if not _expect(carried.position.x > before + 10.0, "The carried crate follows the player"):
		return
	Input.action_press(&"field")
	await _ticks(2)
	Input.action_release(&"field")
	await _ticks(26)
	if not _expect(not lesson.field.holding and not carried.freeze, "Releasing the field returns the crate to physics"):
		return

	player.respawn(Vector2(1450, -138))
	await _ticks(6)
	await _jump_right(68)
	if not _expect(player.position.x < 1600.0 and _game._field_instruction == 0,
		"A full jump from the empty base cannot reach the exit ledge"):
		return

	# 使用实际生成的方块布置可重复的叠放起点。方块碰撞和之后的跳跃仍交给物理引擎。
	var crates: Array[BLOCK] = lesson._blocks.duplicate()
	crates.sort_custom(func(a: BLOCK, b: BLOCK) -> bool: return a.vertices[2].y > b.vertices[2].y)
	var surface := -65.104167
	for index in 4:
		var crate := crates[index]
		crate.rotation = 0.0
		var height := crate.vertices[2].y * 2.0
		crate.position = Vector2(1510.0, surface - height * 0.5 - 0.5)
		crate.launch(Vector2.ZERO)
		crate.angular_velocity = 0.0
		crate.sleeping = false
		surface -= height
	player.respawn(Vector2(1510, surface - 80.0))
	for _tick in 26:
		if player.grounded:
			break
		await physics_frame
	if not _expect(player.grounded and player.position.y < -350.0, "The stacked crates support the player above the original base"):
		return
	Input.action_press(&"jump")
	await _ticks(10)
	Input.action_press(&"walk_right")
	await _ticks(50)
	Input.action_release(&"jump")
	for _tick in 80:
		if player.position.x >= 1785.0:
			break
		await physics_frame
	Input.action_release(&"walk_right")
	if not _expect(player.position.x > 1635.0 and _game._field_instruction == 1,
		"Jumping from the stack crosses the ledge and completes the hint"):
		return
	await _ticks(110)
	if not _expect(_game._training_finish_age >= 0.0 and _game._room_index == LESSON,
		"The charged exit starts fading before returning to the title"):
		return
	await _ticks(380)
	if not _expect(_game._room_index == -1 and _game._title.visible, "The completed tutorial returns to the title"):
		return
	print("Stack passed: falling crates, field carry and release, high ledge, exit charge, fade and title.")
	quit()


func _jump_right(count: int) -> void:
	Input.action_press(&"walk_right")
	Input.action_press(&"jump")
	await _ticks(count)
	Input.action_release(&"walk_right")
	Input.action_release(&"jump")


func _aim_at(world_position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_canvas_transform() * world_position
	root.push_input(event, true)
	await physics_frame


func _ticks(count: int) -> void:
	for _tick in count:
		await physics_frame


func _expect(condition: bool, description: String) -> bool:
	if not condition:
		push_error(description)
		quit(1)
	return condition
