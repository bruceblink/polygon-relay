extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const HOPPER := preload("res://game/combat/enemies/hopper_enemy.gd")
const LESSON := 10

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(4503)
	_game = SCENE.instantiate() as GAME
	root.add_child(_game)
	_game._title.training_requested.emit(LESSON)
	var lesson := _game._field_training
	var player := _game._player
	if not _expect(lesson.weapons.gun == &"shotgun" and lesson.weapons.ammo == 36
		and lesson.enemies.size() == 3 and lesson.ammo_orbs.is_empty() and lesson.door.position.y == -80.0,
		"ShotGun begins with 36 shells, three enemies, no ammo pickups, and a closed exit"):
		return
	for index in 3:
		var hopper := lesson.enemies[index] as HOPPER
		if not _expect(hopper != null and hopper.position == Vector2(1300.0 + index, -3000.0 - 2000.0 * index)
			and hopper.radius == 25.0 + 5.0 * index and hopper.linear_velocity == Vector2.ZERO,
			"Hoppers spawn at distinct heights, with no initial launch velocity"):
			return
	await _ticks(185)
	if not _expect(lesson.enemies.all(func(hopper: HOPPER) -> bool: return hopper.position.y > -600.0),
		"All three enemies fall into the room through the tunnel"):
		return

	# 分别验证目标跳跃和霰弹碰撞。固定场景起点，仍由游戏处理重力、接触和伤害。
	var first := lesson.enemies[0] as HOPPER
	player.respawn(Vector2(910, -25))
	first.position = Vector2(1090, 8)
	first.linear_velocity = Vector2.ZERO
	first._target_delay = 0
	first.notice(player.position)
	var hopped := false
	for _tick in 36:
		await physics_frame
		if first.linear_velocity.y < -700.0 and first.linear_velocity.x < -150.0:
			hopped = true
			break
	if not _expect(hopped and first._target_delay > 0, "Ground contact lets a Hopper leap toward the player and start its cooldown"):
		return
	for index in 3:
		var hopper := lesson.enemies[index] as HOPPER
		hopper.position = Vector2(1050.0 + 138.0 * index, -78.0 - 22.0 * index)
		hopper.linear_velocity = Vector2.ZERO
		hopper._target_delay = 125
		hopper._wander_delay = 250
	await _aim_at(first.position)
	Input.action_press(&"fire_gun")
	await _ticks(2)
	Input.action_release(&"fire_gun")
	if not _expect(lesson.weapons.ammo == 35 and lesson.weapons.projectiles.size() == 16 and player.motion.x < 0.0,
		"One standing shot spends one shell, launches 16 physical pellets and applies recoil"):
		return
	var pellet := lesson.weapons.projectiles[0]
	var initial_size: Vector2 = pellet._shape.size
	await _ticks(13)
	if not _expect(pellet._shape.size.x < initial_size.x and lesson.enemies.size() < 3 and lesson.door.position.y == -80.0,
		"Pellets shrink and hit the first Hopper without opening the gate early"):
		return
	Input.action_press(&"fire_gun")
	await _ticks(9)
	Input.action_release(&"fire_gun")
	if not _expect(lesson.weapons.ammo == 35, "The standing shot cooldown suppresses a repeated trigger"):
		return

	# 弹药耗尽时，霰弹枪课从顶部补两颗球，已有补给期间不重复生成。
	lesson.weapons.ammo = 0
	await _ticks(2)
	if not _expect(lesson.ammo_orbs.size() == 2 and lesson.ammo_orbs[0].position.y < -1900.0
		and lesson.ammo_orbs[1].position.y < -2100.0, "The empty shotgun triggers the two original refill spawns"):
		return
	player.respawn(Vector2(1295.0, -27.0))
	await _ticks(20)
	Input.action_press(&"field")
	for _tick in 260:
		if lesson.weapons.ammo > 0:
			break
		await _aim_at(lesson.ammo_orbs[0].position)
	Input.action_release(&"field")
	if not _expect(lesson.weapons.ammo > 0 and lesson.ammo_orbs.size() < 2, "The field replenishes the shotgun from a falling ammo orb"):
		return
	for _attempt in 8:
		if lesson.enemies.is_empty():
			break
		var hopper := lesson.enemies[0] as HOPPER
		hopper.position = player.position + Vector2(115, -63)
		hopper.linear_velocity = Vector2.ZERO
		hopper._target_delay = 125
		await _aim_at(hopper.position)
		Input.action_press(&"fire_gun")
		await _ticks(2)
		Input.action_release(&"fire_gun")
		await _ticks(58)
	if not _expect(lesson.enemies.is_empty() and _game._field_instruction == 1,
		"Aimed blasts clear the remaining Hoppers and complete the room instruction"):
		return
	await _ticks(64)
	if not _expect(lesson.door.position.y == -265.0, "The exit opens after the final enemy dies"):
		return
	# 从遗留物体上方跳过去，用普通移动进入出口。
	player.respawn(Vector2(1520.0, -110.0))
	Input.action_press(&"walk_right")
	for _tick in 230:
		if _game._room_index != LESSON:
			break
		await physics_frame
	Input.action_release(&"walk_right")
	if not _expect(_game._room_index == 11 and _game._field_training.weapons.gun == &"super balls",
		"The player walks through the opened exit and starts SuperBall"):
		return
	print("ShotGun passed: loadout, Hopper descent and leap, 16-pellet blasts, recoil, cooldown, resupply and clear-room exit.")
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
