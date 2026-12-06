extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const BOSS := preload("res://game/combat/enemies/bosses/revolution_boss.gd")
const ORB := preload("res://game/levels/objects/heal_orb.gd")

var _game: GAME
var _boss: BOSS


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_game = SCENE.instantiate()
	_game._settings_path = "user://revolution-boss-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(_game)
	_game._start_campaign("59")
	seed(0)
	_game._advance_campaign()
	var room := _game._field_training
	for enemy in room.enemies:
		if enemy is BOSS:
			_boss = enemy
		else:
			enemy.leaves_remnant = false
			enemy.health = 0.0
	if not _expect(_boss != null and Rect2(2800, -2200, 200, 200).has_point(_boss.position)
		and _boss.radius == 70.0 and _boss.vertices.size() == 9 and _boss._max_laser_length == 420.0,
		"Seed 59 instantiates the source Revolution Boss on the original map"):
		quit(1)
		return
	_game._add_terrain_rectangle(Rect2(5600, 0, 1800, 60))
	_boss.position = Vector2(6000, -98)
	_boss.freeze = true
	_boss.rotation = -PI / 9.0
	_boss._bend = 0.0
	_game._player.respawn(Vector2(6250, -73))
	_game._player.reset_position_history()
	room.player_health = 1.0
	if not await _check_beams_and_history() or not await _check_phases_and_reward():
		quit(1)
		return
	print("Revolution Boss passed: campaign spawn, terrain and player beams, historical pursuit, phases and rewards.")
	quit()


func _check_beams_and_history() -> bool:
	var room := _game._field_training
	var barrier := StaticBody2D.new()
	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(20, 210)
	collision.shape = rectangle
	barrier.add_child(collision)
	barrier.position = Vector2(6140, -105)
	_game.add_child(barrier)
	for _tick in 3:
		_boss._laser_phase = PI / 2.0
		await physics_frame
	var beam_end := _boss.to_global(_boss._beams[1])
	if not _expect(absf(beam_end.x - 6130.0) < 0.01 and room.player_health == 1.0,
		"The foreground terrain cuts the beam off before the player"):
		return false
	barrier.queue_free()
	for _tick in 3:
		_boss._laser_phase = PI / 2.0
		await physics_frame
	if not _expect(is_equal_approx(room.player_health, 1.0 - 0.025 * 0.7) and room._beam_impacts.size() == 1,
		"Several sweeps can hit the player, but the shared contact immunity allows only one damage"):
		return false
	_boss._vision_ticks = 1
	_game._player.respawn(Vector2(5750, -73))
	await physics_frame
	await physics_frame
	if not _expect(_boss._recall > 0 and _boss._last_seen.x == 5750.0, "A visible player location attracts the boss"):
		return false
	var hidden_wall := StaticBody2D.new()
	var hidden_collider := CollisionShape2D.new()
	hidden_collider.shape = rectangle
	hidden_wall.position = Vector2(6150, -105)
	hidden_wall.add_child(hidden_collider)
	_game.add_child(hidden_wall)
	for _tick in 14:
		await physics_frame
	_game._player.respawn(Vector2(6250, -73))
	await physics_frame
	_boss._vision_ticks = 1
	await physics_frame
	await physics_frame
	return _expect(_boss._last_seen.x == 5750.0 and _boss._recall >= 120,
		"A blocked player makes the boss recover a visible location from history")


func _check_phases_and_reward() -> bool:
	var room := _game._field_training
	var player := _game._player
	var one_health := sqrt(_boss.mass) / 0.13
	for threshold in [0.75, 0.5, 0.25]:
		var target: float = threshold - 0.02
		_boss.hit_by_projectile((_boss.health - target) * one_health, player.position)
		if not _expect(is_equal_approx(_boss.health, target) and not _boss.phase_invulnerable,
			"Projectile damage uses the source resistance before the next boss update"):
			return false
		var previous_angle := _boss._laser_phase
		await physics_frame
		await physics_frame
		if not _expect(_boss.phase_invulnerable and _boss._phase_ticks >= 104
			and (_boss._laser_phase - previous_angle) >= 0.025 / 1.2
			and not _boss.hit_by_projectile(one_health, player.position)
			and _boss.hit_by_block(5.0, Vector2(45, 0), Vector2(45, 0), player.position) == 0.0
			and is_equal_approx(_boss.health, target),
			"Each threshold starts invulnerability and speeds up the beams while rejecting damage"):
			return false
		for _tick in _boss._phase_ticks:
			await physics_frame
		if not _expect(_boss.phase_invulnerable, "The boss remains immune for all 106 programmed updates"):
			return false
		for _tick in 3:
			await physics_frame
			if not _boss.phase_invulnerable:
				break
		if not _expect(not _boss.phase_invulnerable, "Damage resumes after the invulnerability timer"):
			return false
	var at := _boss.position
	var orb_count := room._power_ups.size()
	var reward_positions: Array[Vector2] = []
	var record_reward := func(node: Node) -> void:
		if node is ORB:
			reward_positions.append(node.position)
	node_added.connect(record_reward)
	_boss.hit_by_projectile(one_health, player.position)
	await physics_frame
	await physics_frame
	node_added.disconnect(record_reward)
	if not _expect(not is_instance_valid(_boss) and room._power_ups.size() == orb_count + 3
		and room._boss_field_spawned, "Defeating the boss creates two choices and ammo and clears its entity"):
		return false
	var field_orb := room._power_ups[orb_count]
	var choice := room._power_ups[orb_count + 1]
	var ammo := room._power_ups[orb_count + 2]
	if not _expect(field_orb.kind == ORB.Kind.FIELD and field_orb.radius == 45.0
		and choice.kind in [ORB.Kind.TECH, ORB.Kind.WEAPON] and ammo.kind == ORB.Kind.AMMO
		and reward_positions == [at, at, at + Vector2(25, -25)],
		"Default boss reward types and pre-collision spawn positions match the source"):
		return false
	room.restore_campaign_state(room.campaign_state())
	orb_count = room._power_ups.size()
	room._spawn_boss_rewards(at, true)
	return _expect(room._power_ups.size() == orb_count + 2
		and room._power_ups[orb_count].kind in [ORB.Kind.TECH, ORB.Kind.WEAPON],
		"The second-boss rule gives one choice and the first field is unique across rooms")


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
