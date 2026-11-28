extends SceneTree

const GAME := preload("res://main.gd")
const SCENE := preload("res://main.tscn")
const DEFLECT := 6

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(8035)
	_game = SCENE.instantiate() as GAME
	root.add_child(_game)
	_game._title.training_requested.emit(DEFLECT)
	var lesson := _game._deflect_training
	if not _expect(lesson.projectiles.size() == 32, "The chamber is preloaded with 32 projectiles"):
		return
	for index in 32:
		var projectile := lesson.projectiles[index]
		if not _expect(projectile.position.x >= 660.0 and projectile.position.x <= 1240.0
			and projectile.position.y == -2000.0 + 40.0 * index and projectile.ticks_left == 300,
			"Preloaded projectiles use the original spawn lane and lifetime"):
			return
	await _ticks(5)
	if not _expect(lesson.projectiles.size() == 32, "The emitter waits five ticks before adding a projectile"):
		return
	await _ticks(1)
	if not _expect(lesson.projectiles.size() == 33 and lesson.projectiles[0].linear_velocity == Vector2(0.0, 480.0),
		"The emitter adds one projectile every five ticks, and the rain falls without acceleration"):
		return
	_key(KEY_P)
	var paused_y := lesson.projectiles[0].position.y
	await _ticks(20)
	if not _expect(lesson.projectiles.size() == 33 and lesson.projectiles[0].position.y == paused_y,
		"Pause stops both the emitter and projectile physics"):
		return
	_key(KEY_P)

	# 在非弹幕区生成一发落弹，隔离方向、速度、伤害与冷却的物理回归。
	var origin := _game._player.look_origin()
	lesson._spawn_projectile(origin - Vector2(0.0, 130.0))
	var incoming := lesson.projectiles[-1]
	Input.action_press(&"field")
	for _tick in 3:
		await _aim_at(origin + Vector2(350.0, 0.0))
	if not _expect(not incoming.deflected and lesson.field.energy == 1.0,
		"A field aimed away from a projectile does not intercept it"):
		return
	for _tick in 4:
		await _aim_at(origin - Vector2(0.0, 350.0))
	Input.action_release(&"field")
	if not _expect(incoming.deflected and incoming.linear_velocity.y < -2150.0
		and incoming.ticks_left <= 120 and lesson.field.energy < 1.0 and _game._field_instruction == 0,
		"Aimed field converts an actual projectile to an upward block, spends energy, and preserves the traversal hint"):
		return
	await _ticks(122)
	if not _expect(not is_instance_valid(incoming), "A reflected block expires after 120 ticks"):
		return

	var player := _game._player
	player.respawn(Vector2(300.0, -80.0))
	lesson.field.energy = 0.4
	lesson._spawn_projectile(player.position - Vector2(0.0, 90.0))
	await _ticks(15)
	if not _expect(player.position == Vector2(60.0, -50.0) and lesson.field.energy == 1.0
		and _game._field_instruction == 0, "A hostile hit returns the player to the start and refills the field"):
		return
	await _ticks(30)

	# 实际行走触发出弹幕区的提示和出口。只从判定线左侧开始，排除随机落弹干扰。
	player.respawn(Vector2(1340.0, -80.0))
	await _ticks(22)
	if not _expect(_game._field_instruction == 0, "The traversal hint stays visible before x = 1350"):
		return
	Input.action_press(&"walk_right")
	await _ticks(20)
	if not _expect(_game._field_instruction == 1, "Passing x = 1350 marks the traversal hint complete"):
		return
	for _tick in 220:
		if _game._room_index != DEFLECT:
			break
		await physics_frame
	Input.action_release(&"walk_right")
	if not _expect(_game._room_index == -1 and _game._completed, "The player reaches and charges the Deflect exit"):
		return
	print("Deflect passed: projectile rain, pause, directional reflection, lifetime, retry, hint and exit.")
	quit()


func _aim_at(world_position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_canvas_transform() * world_position
	root.push_input(event, true)
	await physics_frame


func _key(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	root.push_input(event, true)


func _ticks(count: int) -> void:
	for _tick in count:
		await physics_frame


func _expect(condition: bool, description: String) -> bool:
	if not condition:
		push_error(description)
		quit(1)
	return condition
