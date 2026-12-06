extends SceneTree

const SCENE := preload("res://game/main.tscn")
const GAME := preload("res://game/main.gd")
const SHOOTER := preload("res://game/combat/enemies/shooter_enemy.gd")
const BULLET := preload("res://game/combat/projectiles/shooter_bullet.gd")
const BOSS := preload("res://game/combat/enemies/bosses/shielding_boss.gd")

var _game: GAME
var _shooter: SHOOTER


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_game = SCENE.instantiate()
	_game._settings_path = "user://shooter-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(_game)
	_game._start_campaign("1")
	_game._run_route.random_choice_index(12)
	_game._run_route.random_choice_index(11)
	seed(5)
	_game._advance_campaign()
	var room := _game._field_training
	for enemy in room.enemies:
		if enemy is BOSS:
			enemy.shield_period = INF
		elif enemy.is_shield:
			continue
		elif enemy is SHOOTER and _shooter == null:
			_shooter = enemy
		else:
			enemy.health = 0.0
			enemy.leaves_remnant = false
	if not _expect(_shooter != null and _game._room.title == "skyscrapers"
		and _shooter.position == Vector2(-1700, -1300),
		"Seed 1 loads a Shooter at a source spawn point in the mirrored campaign room"):
		quit(1)
		return

	# 用正式关的敌人和力场，移到地图外的测试平台，控制墙、玩家和弹体间的位置。
	_game._add_terrain_rectangle(Rect2(1200, 0, 1600, 60))
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(20, 240)
	shape.shape = rectangle
	wall.add_child(shape)
	wall.position = Vector2(1640, -120)
	_game.add_child(wall)
	_game._player.respawn(Vector2(1500, -74))
	_shooter.position = Vector2(1780, -90)
	_shooter.rotation = PI
	room.player_health = 1.0
	if not await _check_shooter(wall) or not await _check_bullet():
		quit(1)
		return
	print("Shooter passed: campaign spawn, vision, wind-up, recoil, bounce, contact, field and weapon impact.")
	quit()


func _check_shooter(wall: StaticBody2D) -> bool:
	# 挡住第一个视野周期。移走墙后，让真实的角速度和蓄力过程推进到开火。
	for _tick in 60:
		await physics_frame
	if not _expect(_shooter._recall == 0 and _shooter._charge == 0.0, "Terrain blocks Shooter vision"):
		return false
	wall.queue_free()
	_shooter.rotation = PI
	_shooter.angular_velocity = 0.0
	var shot := PackedVector2Array()
	_shooter.fired.connect(func(at: Vector2, velocity: Vector2, size: float) -> void:
		shot.append(at)
		shot.append(velocity)
		shot.append(Vector2(size, _shooter._charge)))
	for _tick in 400:
		await physics_frame
		if not shot.is_empty():
			break
	var room := _game._field_training
	var enemy := room.enemies.back() as BULLET
	if not _expect(shot.size() == 3 and shot[2].y > 1.5 and shot[1].x < -700.0 and shot[1].y < 180.0
		and enemy != null and enemy.radius == 9.0 + ceilf(_shooter.radius / 15.0),
		"Shooter fires a radius-scaled bullet after growing the nose past its charge threshold"):
		return false
	if not _expect(shot[0].distance_to(_shooter.position) > _shooter.radius * 2.4
		and _shooter._charge < 0.02 and _shooter.linear_velocity.x > 0.0,
		"The shot starts at the extended nose, then the body recoils and resets the charge"):
		return false
	enemy.health = 0.0
	_shooter.leaves_remnant = false
	_shooter.health = 0.0
	await physics_frame
	return true


func _check_bullet() -> bool:
	var room := _game._field_training
	var player := _game._player
	room._spawn_shooter_bullet(Vector2(1990, -55), Vector2(80, 600), 12.0)
	var bounce := room.enemies.back() as BULLET
	for _tick in 30:
		await physics_frame
		if bounce.linear_velocity.y < 0.0:
			break
	if not _expect(bounce.linear_velocity.y < 0.0 and bounce.health == 1.0,
		"A hostile bullet bounces on real terrain and stays alive"):
		return false
	for _tick in 230:
		await physics_frame
		if not is_instance_valid(bounce):
			break
	if not _expect(not is_instance_valid(bounce), "A bouncing bullet expires after its fixed lifespan"):
		return false

	room._spawn_shooter_bullet(player.position + Vector2(95, -40), Vector2(-600, 0), 12.0)
	var reflected := room.enemies.back() as BULLET
	var health_before := room.player_health
	var energy_before := room.field.energy
	_game._cursor = root.get_visible_rect().size * Vector2(0.75, 0.5)
	Input.action_press(&"field")
	for _tick in 8:
		await physics_frame
		if not room._reflected_blocks.is_empty():
			break
	Input.action_release(&"field")
	if not _expect(room._reflected_blocks.size() == 1 and room.player_health == health_before
		and room.field.energy < energy_before and reflected.health == 0.0,
		"The default field spends energy and converts the hostile bullet before it hits"):
		return false
	var block := room._reflected_blocks.keys()[0] as RigidBody2D
	if not _expect(block.linear_velocity.x >= 2390.0 and block.collision_layer == 8 and block.collision_mask & 2 == 0,
		"The converted block shoots away and does not hit the player"):
		return false
	for _tick in 123:
		await physics_frame
	if not _expect(not is_instance_valid(block) and room._reflected_blocks.is_empty(),
		"The converted block is removed after its separate lifespan"):
		return false

	room._spawn_shooter_bullet(player.position + Vector2(100, 0), Vector2(-764, 0), 12.0)
	var impact := room.enemies.back() as BULLET
	var contact := clampf(0.025 * sqrt(impact.mass), 0.05, 0.3) * impact.contact_damage_scale
	var blast := clampf(0.03 * sqrt(impact.mass * 15.0), 0.01, 0.4) * impact.contact_damage_scale
	for _tick in 24:
		await physics_frame
		if room.player_health < health_before:
			break
	if not _expect(is_equal_approx(room.player_health, health_before - contact), "RigidBody contact applies the first damage"):
		return false
	for _tick in 4:
		await physics_frame
	if not _expect(not is_instance_valid(impact) and is_equal_approx(room.player_health, health_before - contact - blast),
		"The additional impact damage arrives later, and the hostile bullet disappears"):
		return false

	room.weapons.equip(&"nail gun")
	room._spawn_shooter_bullet(player.look_origin() + Vector2(130.0, 0.0), Vector2.ZERO, 12.0)
	var target := room.enemies.back() as BULLET
	target.freeze = true
	Input.action_press(&"fire_gun")
	for _tick in 40:
		await physics_frame
		if not is_instance_valid(target):
			break
	Input.action_release(&"fire_gun")
	return _expect(not is_instance_valid(target), "Player nails collide with and destroy hostile bullets")


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
