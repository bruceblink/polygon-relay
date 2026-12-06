extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const SPAWNER := preload("res://game/combat/enemies/spawner_enemy.gd")
const LESSON := 11

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(9472)
	_game = SCENE.instantiate() as GAME
	root.add_child(_game)
	_game._title.training_requested.emit(LESSON)
	var lesson := _game._field_training
	var player := _game._player
	if not _expect(lesson.weapons.gun == &"super balls" and lesson.weapons.ammo == 90
		and lesson.enemies.size() == 6 and lesson.door.position.y == -80.0,
		"SuperBall starts with 90 shots, six Spawners and a closed exit"):
		return
	for index in 6:
		var enemy := lesson.enemies[index]
		if not _expect(enemy is SPAWNER and enemy.position == Vector2(230.0 * index, -800.0)
			and enemy.radius >= 55.0 and enemy.radius <= 105.0, "Spawners occupy the upper room at 230-unit spacing"):
			return
	await _ticks(81)
	if not _expect(lesson.enemies.all(func(enemy: SPAWNER) -> bool: return enemy.position.y < -500.0),
		"The upper platform supports the Spawners above the player"):
		return
	# 在原关卡下层向地面开火，观察真实物理反弹和弹体寿命。
	await _aim_at(player.position + Vector2(20.0, 300.0))
	Input.action_press(&"fire_gun")
	await _ticks(2)
	Input.action_release(&"fire_gun")
	if not _expect(lesson.weapons.ammo == 89 and lesson.weapons.projectiles.size() == 3,
		"One trigger consumes one round and launches three balls"):
		return
	var ball := lesson.weapons.projectiles[1]
	var bounced := false
	for _tick in 30:
		if ball.linear_velocity.y < -1100.0:
			bounced = true
			break
		await physics_frame
	if not _expect(bounced and ball.lifetime > 230, "The super ball reflects off the floor and stays alive"):
		return
	await _ticks(360)
	if not _expect(lesson.weapons.projectiles.is_empty(), "The original lifetime range removes old super balls"):
		return

	# 固定首个近距离命中，隔离弹体伤害和母体死亡。接下来的小怪仍在原关卡运行。
	var parent := lesson.enemies[0] as SPAWNER
	parent.position = player.look_origin() + Vector2(154.0, 0.0)
	parent.linear_velocity = Vector2.ZERO
	parent.health = 0.05
	Input.action_press(&"fire_gun")
	for _tick in 45:
		if not is_instance_valid(parent):
			break
		await _aim_at(parent.position)
	Input.action_release(&"fire_gun")
	if not _expect(not is_instance_valid(parent) and lesson.enemies.size() >= 6 and lesson._blocks.is_empty()
		and lesson.door.position.y == -80.0 and _game._field_instruction == 0,
		"A physical ball hit kills the parent, leaves offspring and keeps the exit closed without corpse blocks"):
		return
	if not _expect(lesson.enemies.any(func(enemy: SPAWNER) -> bool: return enemy._explodes_on_contact and enemy.radius == 15.0),
		"The spawned enemies are small red contact explosives"):
		return
	# 清除其他目标后保留最后一只小怪，验证其真实接触与最终门锁。
	var last: SPAWNER
	for enemy in lesson.enemies:
		if last == null and enemy._explodes_on_contact:
			last = enemy
		else:
			enemy.health = 0.0
	await _ticks(4)
	for enemy in lesson.enemies:
		if enemy != last:
			enemy.health = 0.0
	await _ticks(4)
	if not _expect(lesson.enemies.size() == 1 and lesson.door.position.y == -80.0,
		"A single surviving offspring still locks the door"):
		return
	# 使用同一只小怪的实际刚体位置，避免重定位时读取上一步的接触信息。
	player.respawn(last.position - Vector2(53.0, 0.0))
	last.freeze = true
	lesson._hurt_cooldown = 0
	Input.action_press(&"walk_right")
	await _ticks(24)
	Input.action_release(&"walk_right")
	if not _expect(lesson.enemies.is_empty() and _game._field_instruction == 1,
		"The last offspring explodes on contact and completes the room instruction"):
		return
	player.respawn(Vector2(1480.0, -90.0))
	await _ticks(63)
	if not _expect(lesson.door.position.y == -265.0, "The door opens only after all parents and offspring are gone"):
		return
	Input.action_press(&"walk_right")
	for _tick in 205:
		if _game._room_index != LESSON:
			break
		await physics_frame
	Input.action_release(&"walk_right")
	if not _expect(_game._room_index == 12 and _game._field_training.weapons.gun == &"wave",
		"The player reaches the SuperBall exit and enters MatterWave"):
		return
	print("SuperBall passed: upper arena, three bouncing balls, expiry, spawned enemies, contact explosion, door and exit.")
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
