extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const HEAL := 7
const START_HEALTH := 0.239693192713327
const FIRST_HEALTH := 0.377388893678309
const SECOND_HEALTH := 0.759876951914370
const REMAINDER_RADIUS := 20.1687388417026

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(3901)
	_game = SCENE.instantiate() as GAME
	root.add_child(_game)
	_game._title.training_requested.emit(HEAL)
	var lesson := _game._field_training
	if not _expect(is_equal_approx(lesson.player_health, START_HEALTH) and lesson.door.position.y == -80.0
		and lesson.heal_orbs.size() == 3, "Heal starts at the original scaled health with a closed door and three orbs"):
		return
	for index in 3:
		var orb := lesson.heal_orbs[index]
		if not _expect(orb.position == Vector2(875.0 + 200.0 * index, [-40.0, -50.0, -65.0][index])
			and orb.radius == 15.0 + 10.0 * index, "The three orbs match the original positions and sizes"):
			return
	await _ticks(48)
	Input.action_press(&"walk_right")
	for _tick in 180:
		if _game._player.position.x >= 870.0:
			break
		await physics_frame
	Input.action_release(&"walk_right")
	await _ticks(20)
	if not _expect(_game._player.position.x >= 870.0 and is_equal_approx(lesson.player_health, START_HEALTH) and lesson.heal_orbs.size() == 3,
		"Walking into a heal orb with inactive field does not collect it"):
		return

	Input.action_press(&"field")
	for _tick in 24:
		await _aim_at(_game._player.look_origin() + Vector2(300.0, -10.0))
		if lesson.heal_orbs.size() < 3:
			break
	Input.action_release(&"field")
	if not _expect(is_equal_approx(lesson.player_health, FIRST_HEALTH)
		and lesson.door.position.y == -80.0 and _game._field_instruction == 0,
		"The nearby first orb heals by its squared radius ratio and leaves the door closed"):
		return
	await _ticks(36)
	# 第二颗球受第一次吸取影响。后退到近距离自动吸取范围之外，再检查瞄准方向。
	Input.action_press(&"walk_left")
	for _tick in 50:
		if _game._player.position.x < lesson.heal_orbs[0].position.x - 145.0:
			break
		await physics_frame
	Input.action_release(&"walk_left")
	await _ticks(24)
	var second_x := lesson.heal_orbs[0].position.x
	Input.action_press(&"field")
	var aimed_left := _game._player.look_origin() - Vector2(300.0, 0.0)
	for _tick in 42:
		await _aim_at(aimed_left)
	if not _expect(lesson.heal_orbs.size() == 2 and absf(lesson.heal_orbs[0].position.x - second_x) < 25.0,
		"A distant orb outside of the aiming cone stays in place"):
		return
	for _tick in 180:
		if lesson.heal_orbs.size() < 2:
			break
		await _aim_at(lesson.heal_orbs[0].position)
	if not _expect(lesson.heal_orbs.size() == 1 and is_equal_approx(lesson.player_health, SECOND_HEALTH)
		and lesson.door.position.y == -80.0, "The field attracts and collects a distant orb, but partial health cannot open the door"):
		return
	Input.action_press(&"walk_right")
	for _tick in 200:
		if lesson.player_health == 1.0:
			break
		await _aim_at(lesson.heal_orbs[0].position)
	Input.action_release(&"walk_right")
	Input.action_release(&"field")
	if not _expect(lesson.player_health == 1.0 and _game._field_instruction == 1
		and lesson.heal_orbs.size() == 1 and is_equal_approx(lesson.heal_orbs[0].radius, REMAINDER_RADIUS),
		"Full health completes the hint and the original excess-healing rule spawns a remaining orb"):
		return
	await _ticks(65)
	if not _expect(lesson.door.position.y == -265.0 and is_equal_approx(_game._health_bar_width, 300.0),
		"The health bar fills and the exit door rises exactly 185 units"):
		return
	Input.action_press(&"walk_right")
	for _tick in 350:
		if _game._room_index != HEAL:
			break
		await physics_frame
	Input.action_release(&"walk_right")
	if not _expect(_game._room_index == 8 and _game._field_training.player_health == 1.0,
		"The player charges the Heal exit and starts Fire with full health"):
		return
	print("Heal passed: initial HUD state, field-only pickup, direction, healing amounts, excess healing, door and exit.")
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
