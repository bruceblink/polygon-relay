extends SceneTree

const SCENE := preload("res://game/main.tscn")
const GAME := preload("res://game/main.gd")
const BOSS := preload("res://game/combat/enemies/bosses/shooter_boss.gd")
const BULLET := preload("res://game/combat/projectiles/shooter_bullet.gd")
const ORBITAL := preload("res://game/combat/projectiles/orbital_enemy.gd")

var _game: GAME
var _boss: BOSS


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_game = SCENE.instantiate()
	_game._settings_path = "user://shooter-boss-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(_game)
	_game._start_campaign("1")
	seed(0)
	_game._advance_campaign()
	seed(2)
	_game._advance_campaign()
	var rings := {}
	for enemy in _game._field_training.enemies:
		if enemy is BOSS:
			_boss = enemy
		elif enemy is ORBITAL:
			rings[enemy._orbit_radius] = rings.get(enemy._orbit_radius, 0) + 1
	var spawned: bool = (_game._room.title == "corridor" and _boss != null
		and _boss.position == Vector2(-850, -1825) and _boss.radius == 110.0 and not _boss.shielded
		and _boss._memory_ticks == 240 and is_equal_approx(_boss.mass, 1.5 * sqrt(0.75) * 110.0 ** 2 * 0.0106))
	if not _expect(spawned and rings == {150.0: 5, 160.0: 5, 170.0: 5, 180.0: 5},
		"Corridor at depth 2 selects the original boss and guarantees four rings of five orbitals"):
		quit(1)
		return
	_game._add_terrain_rectangle(Rect2(17000, 0, 2300, 60))
	_game._player.respawn(Vector2(18100, -73))
	_boss.position = Vector2(17600, -105)
	_boss._vision_ticks = 2000
	if not await _check_volley() or not await _check_death():
		quit(1)
		return
	print("Shooter Boss passed: source spawn, orbital rings, anchoring, sight memory, volley, damage and cleanup.")
	quit()


func _check_volley() -> bool:
	if not _expect(_boss._anchor == Vector2.INF and _boss._anchor_ticks == 120,
		"The boss is free to move until the delayed anchor"):
		return false
	_boss.linear_velocity = Vector2(180, 0)
	for _step in 120:
		await physics_frame
	if not _expect(_boss._anchor == Vector2.INF and _boss._anchor_ticks == 1 and _boss.position.x > 17620,
		"Before anchor, captured %s, remaining %d, boss position %s" % [_boss._anchor, _boss._anchor_ticks, _boss.position]):
		return false
	await physics_frame
	if not _expect(_boss._anchor.distance_to(_boss.position) < 0.2, "Update 120 records the displaced position"):
		return false
	_boss.rotation = -0.09
	_boss.angular_velocity = 0.0
	_boss._vision_ticks = 1
	var shots: Array[Vector2] = []
	var origins: Array[Vector2] = []
	var sizes: Array[float] = []
	_boss.fired.connect(func(at: Vector2, velocity: Vector2, size: float) -> void:
		origins.append(at)
		shots.append(velocity / 60.0)
		sizes.append(size))
	for _step in 255:
		await physics_frame
		if not shots.is_empty():
			break
	if not _expect(shots.size() == 3 and sizes == [15.0, 15.0, 15.0] and _boss._recall >= 240
		and is_equal_approx(_boss._charge_step, 0.012 / 1.2), "The boss finds the player and fires three large bullets at depth 2"):
		return false
	var launch := _boss._fire_direction * 25.0
	for index in shots.size():
		if not _expect(absf(shots[index].distance_to(launch) - (sqrt(2.28) + 4.0)) < 0.001
			and origins[index] == origins[0] and origins[index].distance_to(_boss.position) >= 2.5 * _boss.radius,
			"All bullets originate at the extended nose and use independent circular spread"):
			return false
	var room := _game._field_training
	var count := room.enemies.filter(func(enemy: RigidBody2D) -> bool: return enemy is BULLET and not enemy is ORBITAL).size()
	return _expect(count == 3 and _boss.linear_velocity.length() < 1.0,
		"The volley creates real hostile bullets without the regular Shooter recoil")


func _check_death() -> bool:
	var room := _game._field_training
	var at := _game._player.position
	_boss.hit_by_projectile(sqrt(_boss.mass), at)
	if not _expect(is_equal_approx(_boss.health, 0.78), "The first-tier shooter boss scales damage by 0.22"):
		return false
	var loot := room._power_ups.size()
	_boss.hit_by_projectile(sqrt(_boss.mass) * 10.0, at)
	for _step in 4:
		await physics_frame
	return _expect(not is_instance_valid(_boss) and room._power_ups.size() == loot + 3
		and room.enemies.all(func(enemy: RigidBody2D) -> bool: return not enemy is ORBITAL),
		"The boss death spawns the campaign rewards and removes every orbital ring")


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
