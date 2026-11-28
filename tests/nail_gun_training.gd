extends SceneTree

const GAME := preload("res://main.gd")
const SCENE := preload("res://main.tscn")
const SPINNER := preload("res://spinner_enemy.gd")
const LESSON := 9

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(8841)
	root.size = Vector2i(960, 540)
	_game = SCENE.instantiate() as GAME
	root.add_child(_game)
	if not await _select_room_in_small_window():
		return
	var lesson := _game._field_training
	var player := _game._player
	if not _expect(lesson.weapons.gun == &"nail gun" and lesson.weapons.ammo == 0
		and lesson.enemies.size() == 2 and lesson.door.position.y == -80.0 and lesson.heal_orbs.size() == 2,
		"Direct entry equips an empty nail gun and supplies two healing orbs at low health"):
		return
	var first := lesson.enemies[0] as SPINNER
	var second := lesson.enemies[1] as SPINNER
	if not _expect(first != null and second != null and first.vertices.size() == 5
		and first.position == Vector2(1300, -3000) and second.position == Vector2(1301, -3200)
		and first.linear_velocity.y == 3720.0, "Two pentagonal Spinners start with the original descent"):
		return
	Input.action_press(&"fire_gun")
	await _ticks(12)
	Input.action_release(&"fire_gun")
	if not _expect(lesson.weapons.projectiles.is_empty() and lesson.ammo_orbs.size() == 7
		and lesson.weapons.ammo == 0 and _game._field_instruction == 0,
		"An empty gun emits no nails while seven ammo orbs fall into the room"):
		return
	Input.action_press(&"walk_right")
	for _tick in 210:
		if player.position.x > 1070.0:
			break
		await physics_frame
	Input.action_release(&"walk_right")
	await _ticks(12)
	if not _expect(player.position.x > 1070.0 and first.position.y > -600.0
		and second.position.y > -600.0 and lesson.weapons.ammo == 0,
		"The player reaches the tunnel and both Spinners enter the arena before ammo is collected"):
		return
	Input.action_press(&"field")
	for _tick in 145:
		if lesson.weapons.ammo > 0:
			break
		await _aim_at(lesson.ammo_orbs[0].position)
	Input.action_release(&"field")
	if not _expect(lesson.weapons.ammo > 0 and _game._field_instruction == 1 and lesson.door.position.y == -80.0,
		"Aiming the field collects ammo and displays the shooting instruction"):
		return

	# 在同一场景内让一只 Spinner 看见近处玩家，测量蓄力与冲出的不同阶段。
	player.respawn(Vector2(1000.0, -23.0))
	await _ticks(3)
	first.position = Vector2(1350, -280)
	first.linear_velocity = Vector2.ZERO
	first.windup_ticks = 0
	first._recovery = 0
	first.notice(player.position)
	await _ticks(2)
	if not _expect(first.windup_ticks > 0 and first.linear_velocity.length() < 30.0,
		"Spinner spins in place before committing to the saved dash direction"):
		return
	for _tick in 50:
		if first.windup_ticks == 0:
			break
		await physics_frame
	if not _expect(first.windup_ticks == 0 and first.linear_velocity.x < -2000.0
		and first.linear_velocity.length() < 3800.0 and first._recovery > 0,
		"Spinner applies a burst toward its target and starts recovering"):
		return
	first.position = Vector2(1120, -220)
	first.linear_velocity = Vector2.ZERO
	second.position = Vector2(1370, -225)
	second.linear_velocity = Vector2.ZERO
	second.windup_ticks = 0
	second._recovery = 163
	var loaded := lesson.weapons.ammo
	Input.action_press(&"fire_gun")
	for _tick in 155:
		if lesson.enemies.is_empty():
			break
		var target := lesson.enemies[0]
		await _aim_at(target.position + target.linear_velocity * 0.06)
	Input.action_release(&"fire_gun")
	if not _expect(lesson.enemies.is_empty() and lesson.weapons.ammo < loaded and _game._field_instruction == 2,
		"Physical nail impacts clear both Spinners and complete the instruction"):
		return
	if not _expect(lesson._blocks.size() == 2 and lesson._blocks.all(func(body: RigidBody2D) -> bool:
		return body.position.is_finite() and body.vertices.size() == 5), "Pentagonal remnants stay intact and have finite positions"):
		return
	await _ticks(65)
	if not _expect(lesson.door.position.y == -265.0, "Clearing the arena raises the door"):
		return
	Input.action_press(&"walk_right")
	for _tick in 90:
		if player.position.x > 1300.0:
			break
		await physics_frame
	Input.action_press(&"jump")
	for _tick in 59:
		if player.position.x > 1610.0:
			break
		await physics_frame
	Input.action_release(&"jump")
	for _tick in 300:
		if _game._room_index != LESSON:
			break
		await physics_frame
	Input.action_release(&"walk_right")
	if not _expect(_game._room_index == 10 and _game._field_training.weapons.gun == &"shotgun",
		"The player walks through the opened door and starts ShotGun"):
		return
	print("NailGun passed: empty loadout, falling supply, field pickup, Spinner windup and dash, two defeats and exit.")
	quit()


func _aim_at(world_position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_canvas_transform() * world_position
	root.push_input(event, true)
	await physics_frame


func _select_room_in_small_window() -> bool:
	var title := _game._title
	await process_frame
	_click(title._training.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	await process_frame
	await process_frame
	var menu_rect := title._room_scroll.get_global_rect()
	if not _expect(root.get_visible_rect().size == Vector2(960.0, 540.0)
		and title._room_scroll.visible and title._training.get_global_rect().position.y >= 0.0,
		"The training launcher remains accessible with ten rooms in a 540-pixel window"):
		return false
	_click(menu_rect.get_center(), MOUSE_BUTTON_WHEEL_DOWN)
	await process_frame
	await process_frame
	var option := title._room_buttons.get_child(LESSON) as Button
	var at := option.get_global_rect().get_center()
	if not _expect(menu_rect.has_point(at), "Scrolling brings the NailGun button into the training list"):
		return false
	_click(at, MOUSE_BUTTON_LEFT)
	return _expect(_game._room_index == LESSON, "Clicking the visible NailGun button opens the room")


func _click(at: Vector2, button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = button
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _ticks(count: int) -> void:
	for _tick in count:
		await physics_frame


func _expect(condition: bool, description: String) -> bool:
	if not condition:
		push_error(description)
		quit(1)
	return condition
