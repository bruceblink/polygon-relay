extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const SATELLITE := preload("res://game/levels/campaign/satellite.gd")
const BOSS := preload("res://game/combat/enemies/bosses/laser_boss.gd")
const SPAWNS := preload("res://game/campaign/campaign_enemies.gd")
const ROUTE := preload("res://game/campaign/run_route.gd")
const RULES := preload("res://game/campaign/difficulty_options.gd")

var _game: GAME
var _boss: BOSS


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _check_baseline_layout_and_sampling():
		quit(1)
		return
	_game = SCENE.instantiate()
	_game._settings_path = "user://satellite-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(_game)
	_game._start_campaign("1")
	_game._field_training.weapons.equip(&"shotgun")
	_game._field_training.weapons.ammo = 7
	await _use_exit(1)
	await _use_exit(2)
	if not _expect(_game._room.title == "corridor", "Seed 1 passes through skyscrapers to corridor"):
		quit(1)
		return
	_game._field_training.research_count = 3
	_game._field_training.player_health = 1.0
	seed(0)
	_game._campaign_exit_reached()
	if not _expect(_game._room.title == "satellite" and _game._room_index == 3
		and _game._field_training.weapons.ammo == 7 and _game._field_training.research_count == 3
		and _game._terrain.get_child_count() == 32, "The real exit handler loads the mirrored satellite and carries the run state"):
		quit(1)
		return
	for enemy in _game._field_training.enemies:
		if enemy is BOSS:
			_boss = enemy
	if not _expect(_boss != null and _boss._rotation_step > 0.0 and _boss.radius == 30.0,
		"A fixed independent random roll loads Laser Boss, with reversed rotation"):
		quit(1)
		return
	_boss.position = Vector2(9300.0, -140.0)
	if not await _check_elevator_and_boost() or not await _check_laser():
		quit(1)
		return
	print("Satellite passed: route, baseline geometry, mirror, elevator rider, boost and laser obstruction.")
	quit()


func _check_baseline_layout_and_sampling() -> bool:
	var forward := SATELLITE.room(false)
	var mirror := SATELLITE.room(true)
	var ramp: PackedVector2Array = forward.terrain_polygons[0]
	var mirrored_ramp: PackedVector2Array = mirror.terrain_polygons[0]
	if not _expect(forward.spawn == Vector2(-100, 210) and mirror.spawn == Vector2(100, 210)
		and forward.exit == Vector2(-100, -415) and mirror.exit == Vector2(0, -415)
		and mirror.terrain.size() == 24 and mirror.terrain_polygons.size() == 7
		and mirror.terrain[0] == Rect2(50, 240, 100, 30) and mirror.elevator[0] == Vector2(-4400, -1240)
		and mirrored_ramp[0].distance_to(ramp[0] - Vector2(350, 0)) < 0.001,
		"Source vertices, spawn, exit and elevator preserve the reference mirror convention"):
		return false
	var spawns := SPAWNS.new()
	var route := ROUTE.new("1", 0.12)
	spawns.reset_spawn_order(route, RULES.defaults())
	var areas_seen := {}
	for index in 85:
		seed(index)
		var entry: Dictionary = spawns.encounter(forward, 3).back()
		if entry.kind != &"laserBoss":
			if not _expect(entry.at == Vector2(2800, -1400), "The tier boss is sampled at the map's fixed point"):
				return false
			areas_seen[4] = true
		else:
			for area in forward.laser_boss_areas:
				if area.has_point(entry.at):
					areas_seen[area] = true
	return _expect(areas_seen.size() == 5, "The director uses all four laser regions and the regular boss branch")


func _check_elevator_and_boost() -> bool:
	# 单电梯地图仍应只实例化一部电梯。
	if not _expect(_game._campaign_elevators.size() == 1, "Satellite creates one elevator"):
		return false
	var lift := _game._campaign_elevators[0]
	var player := _game._player
	player.respawn(lift.position - Vector2(0, 100))
	var highest := lift.position.y
	for _step in 770:
		await physics_frame
		highest = minf(highest, lift.position.y)
		if lift.position.y < -2980.0:
			break
	if not _expect(highest < -2980.0 and absf(lift.position.x + 4400.0) < 0.01
		and player.grounded and absf(lift._draw_y - player.position.y - 97.57) < 2.0,
		"The elevator climbs with the player: lift %s, player %s" % [lift.position, player.position]):
		return false
	player.respawn(Vector2(100, 210))
	for _step in 100:
		await physics_frame
		if not lift._rising:
			break
	if not _expect(not lift._rising and absf(lift.position.y + 3425.0) < 4.0, "The cabin stops at the baseline upper endpoint"):
		return false
	for _step in 850:
		await physics_frame
		if lift._rising:
			break
	if not _expect(lift._rising and absf(lift.position.y + 1240.0) < 4.0, "The cabin returns to the lower endpoint and restarts"):
		return false
	player.respawn(Vector2(-5875, 126))
	for _step in 42:
		await physics_frame
		if player.motion.y < -44.0:
			break
	return _expect(absf(player.motion.y + 1.21 * sqrt(1400.0)) < 0.001, "The mirror boost launches at the source speed")


func _check_laser() -> bool:
	var room := _game._field_training
	var player := _game._player
	_game._add_terrain_rectangle(Rect2(8600, 0, 1900, 60))
	_boss.freeze = true
	_boss.position = Vector2(9600, -120)
	_boss._rotation_step = 0.0
	player.respawn(Vector2(9200, -73))
	var block := room._spawn_block(Vector2(9400, -120), room._block_rectangle(Vector2(50, 100)))
	block.freeze = true
	room.player_health = 1.0
	room._hurt_cooldown = 0
	for _step in 4:
		await physics_frame
	var stop := _boss.to_global(_boss._segments[3])
	if not _expect(is_equal_approx(stop.x, 9425.0) and room.player_health == 1.0, "A physics block absorbs the laser"):
		return false
	room._discard_block(block, player)
	for _step in 4:
		await physics_frame
	if not _expect(is_equal_approx(room.player_health, 1.0 - 0.13 * 1.5) and room._hurt_cooldown > 55,
		"A clear beam damages the player once and uses the reference longer immunity"):
		return false
	_boss.stun_ticks = 3
	await physics_frame
	return _expect(_boss._segments.is_empty(), "A stunned Laser Boss stops all beams")


func _use_exit(index: int) -> void:
	_game._player.respawn(_game._exit_position + Vector2(50, -75))
	for _tick in 140:
		await physics_frame
		if _game._room_index == index:
			return


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
