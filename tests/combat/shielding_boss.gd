extends SceneTree

const SCENE := preload("res://game/main.tscn")
const GAME := preload("res://game/main.gd")
const BOSS := preload("res://game/combat/enemies/bosses/shielding_boss.gd")
const SHIELD := preload("res://game/combat/enemies/mob_shield.gd")
const ORBITAL := preload("res://game/combat/projectiles/orbital_enemy.gd")
const ENEMY := preload("res://game/combat/enemies/starter_enemy.gd")

var _game: GAME
var _boss: BOSS
var _shield: SHIELD
var _mob: ENEMY
var _orbitals: Array[ORBITAL] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_game = SCENE.instantiate()
	_game._settings_path = "user://shielding-boss-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(_game)
	_game._start_campaign("1")
	_game._run_route.random_choice_index(12)
	_game._run_route.random_choice_index(11)
	seed(5)
	_game._advance_campaign()
	for enemy in _game._field_training.enemies:
		if enemy is BOSS:
			_boss = enemy
		elif enemy is SHIELD:
			_shield = enemy
		elif enemy is ORBITAL:
			_orbitals.append(enemy)
		elif _mob == null:
			_mob = enemy
	var spawn_matches := (_boss != null and Rect2(-3000, -2200, 200, 200).has_point(_boss.position)
		and _boss.radius == 200.0 and _boss.vertices.size() == 6 and _boss.shielded
		and _shield != null and _shield.radius == 330.0 and _shield._target == _boss and _orbitals.size() == 4)
	if not _expect(spawn_matches, "Seed 1 loads the boss, its oversized shield and four orbitals in the mirrored room"):
		quit(1)
		return
	_game._add_terrain_rectangle(Rect2(5400, 0, 2400, 60))
	_game._player.respawn(Vector2(5800, -73))
	_game._field_training.player_health = 1.0
	_boss.position = Vector2(6650, -150)
	_shield.position = _boss.position
	if not await _check_pulse() or not await _check_orbitals_and_death():
		quit(1)
		return
	print("Shielding Boss passed: campaign spawn, damage reset, global shield pulse, orbitals and death cleanup.")
	quit()


func _check_pulse() -> bool:
	var room := _game._field_training
	var player := _game._player
	for _step in 20:
		await physics_frame
	var cycle_before := _boss.shield_ticks
	_boss.hit_by_projectile(0.5, player.position)
	if not _expect(_boss.health == 1.0 and cycle_before > 0 and _boss.shield_ticks == cycle_before,
		"The starting shield blocks damage without resetting the boss timer"):
		return false
	_shield.hit_by_projectile(9999.0, player.position)
	var dealt := _boss.hit_by_projectile(sqrt(_boss.mass) * 0.1, player.position)
	if not _expect(dealt and is_equal_approx(_boss.health, 0.961) and _boss.shield_ticks == 0,
		"An unshielded hit uses the source resistance and resets the timer"):
		return false
	# 保持普通敌人位于正式关的原位置，验证脉冲没有距离上限。
	for _step in 168:
		await physics_frame
	if not _expect(_boss.shield_ticks == 168 and not _boss.shielded and not _mob.shielded
		and _boss._anchor.distance_to(_boss.position) < 2.0,
		"No shields appear before the 169th update, and the boss has captured its delayed anchor"):
		return false
	await physics_frame
	var restored: SHIELD
	var strengthened: SHIELD
	for enemy in room.enemies:
		if enemy is SHIELD and enemy._target == _boss:
			restored = enemy
		elif enemy is SHIELD and enemy._target == _mob:
			strengthened = enemy
	var sure := (restored != null and restored.radius == 330.0 and _boss.shielded
		and strengthened != null and _mob.shielded and _boss.shield_ticks == 0
		and is_equal_approx(strengthened._damage_scale, 0.0375 * 0.5 * pow(0.2, 0.25)))
	return _expect(sure and _orbitals.all(func(orbital: ORBITAL) -> bool: return not orbital.shielded),
		"The pulse restores its own shield, shields a distant mob with the stronger multiplier and excludes orbitals")


func _check_orbitals_and_death() -> bool:
	var room := _game._field_training
	var player := _game._player
	var orbital := _orbitals[0]
	var distance := orbital.position.distance_to(_boss.position)
	var previous := orbital.position
	await physics_frame
	if not _expect(distance >= 250.0 and distance <= 450.0 and orbital.position.distance_to(previous) > 0.5
		and is_equal_approx(orbital.position.distance_to(_boss.position), orbital._orbit_radius),
		"Real orbitals move and keep their drawn radius from the boss"):
		return false

	var next_heading := (_game._simulation_tick + 1) * orbital._orbit_speed + orbital._orbit_phase
	player.respawn(_boss.position + orbital._orbit_radius * Vector2.from_angle(next_heading))
	var health_before := room.player_health
	await physics_frame
	await physics_frame
	if not _expect(not is_instance_valid(orbital) and is_equal_approx(room.player_health, health_before - 0.03 * 0.35),
		"Orbital contact uses its own damage and disappears after hitting the player"):
		return false

	var reflected := _orbitals[1]
	player.respawn(reflected.position + Vector2(-105, 45.3))
	player.motion = Vector2.ZERO
	room.field.advance(player.look_origin(), 0.0, true, room._blocks, room.enemies, player)
	if not _expect(reflected.health == 0.0 and room._reflected_blocks.size() == 1,
		"The default field deflects a nearby orbital and converts it to a block"):
		return false
	for index in range(room._blocks.size(), 40):
		var block := room._spawn_block(Vector2(8200.0 + index * 36.0, -60.0), room._block_rectangle(Vector2(20, 20)))
		block.freeze = true
	var capped := _orbitals[2]
	player.respawn(capped.position + Vector2(-105, 45.3))
	room.field._cooldown = 0
	room.field.advance(player.look_origin(), 0.0, true, room._blocks, room.enemies, player)
	if not _expect(capped.health == 0.0 and room._reflected_blocks.size() == 1 and room._blocks.size() == 40,
		"At the source block cap the field still destroys the unstable orbital without creating another block"):
		return false
	var reward_count := room._power_ups.size()
	var block_count := room._blocks.size()
	_boss.hit_by_block(100.0, Vector2(65, 0), Vector2(65, 0), player.position)
	for _step in 3:
		await physics_frame
	return _expect(not is_instance_valid(_boss) and not _mob.shielded and room._power_ups.size() == reward_count + 3
		and room._blocks.size() == block_count and room.enemies.all(func(enemy: ENEMY) -> bool:
			return not enemy.is_shield and not enemy is ORBITAL),
		"Defeating the boss drops the normal rewards, removes every shield and orbital and leaves no large remnant")


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
