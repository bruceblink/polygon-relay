extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const LESSON := 13

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(4351)
	_game = SCENE.instantiate() as GAME
	root.add_child(_game)
	_game._title.training_requested.emit(LESSON)
	var lesson := _game._field_training
	if not _expect(lesson.weapons.gun == &"missiles" and lesson.weapons.ammo == 51 and lesson.enemies.size() == 10,
		"Missile starts with 51 rounds and ten Springers behind the exit room"):
		return
	var player := _game._player
	player.respawn(Vector2(1250, -25))
	await _ticks(14)
	await _aim_at(player.look_origin() + Vector2.RIGHT * 400.0)
	Input.action_press(&"fire_gun")
	await _ticks(2)
	Input.action_release(&"fire_gun")
	if not _expect(lesson.weapons.missiles.size() == 1 and lesson.weapons.missiles[0].linear_velocity.x < 0.0,
		"Standing launch starts in reverse before the missile accelerates forward"):
		return
	var first := lesson.weapons.missiles[0]
	await _ticks(20)
	if not _expect(is_instance_valid(first) and first.linear_velocity.x > 0.0 and first.target == null,
		"The missile accelerates and cannot lock through the exit wall"):
		return

	# 从矮通道左侧下蹲射击，利用视角和原来的地形把导弹送进右侧隔间。
	var entered_chamber := false
	Input.action_press(&"crouch")
	await _ticks(260)
	for angle in [0.16, 0.21, 0.25, 0.29, 0.36, 0.40, 0.47, 0.58, 0.7]:
		await _aim_at(player.look_origin() + Vector2.from_angle(angle) * 400.0)
		Input.action_press(&"fire_gun")
		await _ticks(2)
		Input.action_release(&"fire_gun")
		for _tick in 275:
			if lesson.weapons.missiles.any(func(missile: RigidBody2D) -> bool: return missile.position.x > 2025):
				entered_chamber = true
			await physics_frame
		if lesson.button_pressed:
			break
	Input.action_release(&"crouch")
	if not _expect(entered_chamber and lesson.enemies.size() < 10 and lesson.block_on_button,
		"Missile travels through the real tunnel and a Springer remnant triggers the remote button"):
		return
	await _ticks(68)
	if not _expect(lesson.door.position.y == -265.0 and _game._field_instruction == 1,
		"The remote button opens the door and completes the hint"):
		return
	Input.action_press(&"walk_right")
	for _tick in 100:
		if player.position.x >= 1500.0:
			break
		await physics_frame
	Input.action_press(&"jump")
	await _ticks(9)
	Input.action_release(&"jump")
	for _tick in 100:
		if player.position.x >= 1780.0:
			break
		await physics_frame
	Input.action_release(&"walk_right")
	for _tick in 280:
		if _game._room_index != LESSON:
			break
		await physics_frame
	if not _expect(_game._room_index == LESSON + 1 and _game._room.title == "Stack",
		"The player charges the open exit and enters Stack"):
		return
	_game._title.training_requested.emit(LESSON)
	lesson = _game._field_training
	lesson.weapons.ammo = 0
	await _ticks(2)
	if not _expect(lesson.ammo_orbs.size() == 2, "An empty magazine calls in two ammo orbs through the supply tunnel"):
		return
	print("Missile passed: initial ammo, thrust, obstructed lock, tunnel, remote button, refill and exit.")
	quit()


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
