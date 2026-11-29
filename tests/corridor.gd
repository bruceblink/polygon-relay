extends SceneTree

const GAME := preload("res://main.gd")
const SCENE := preload("res://main.tscn")
const ORB := preload("res://heal_orb.gd")

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_game = SCENE.instantiate()
	_game._settings_path = "user://corridor-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(_game)
	if not await _check_forward() or not await _check_reverse() or not await _check_machinery():
		quit(1)
		return
	print("Corridor passed: source geometry, forward and reverse route, carryover, conveyor, switches, fizzlers and boost.")
	quit()


func _check_forward() -> bool:
	_game._start_campaign("5")
	_game._field_training.weapons.equip(&"nail gun")
	_game._field_training.weapons.ammo = 16
	await _use_exit(1)
	var room := _game._room
	if not _expect(room.get("title") == "corridor" and room.spawn == Vector2(-350, 475)
		and room.exit == Vector2(14025, -590) and room.exit_bottom == 15.0
		and room.terrain.size() + room.terrain_polygons.size() == 39
		and _game._terrain.get_child_count() == 53 and _game._boost_pads.size() == 4
		and room.terrain_polygons[0][0].distance_to(Vector2(-538.23144, 524.69796)) < 0.001,
		"Seed 5 starts on the forward route and uses the baseline map counts and first polygon centroid"):
		return false
	if not _expect(room.encounter[-1].kind in [&"shooterBoss", &"shieldingBoss", &"stentorBoss"]
		and room.encounter[-1].at in room.boss_spots and _game._field_training.weapons.ammo == 16,
		"The early corridor uses its own boss table and keeps ammunition"):
		return false
	_game._player.respawn(Vector2(20000, 6090))
	await physics_frame
	return _expect(_game._player.position.distance_to(room.spawn) < 2.0 and absf(_game._player.motion.y) < 2.0,
		"Corridor fall recovery differs at %s with motion %s" % [_game._player.position, _game._player.motion])


func _check_reverse() -> bool:
	_game._start_campaign("1")
	_game._field_training.weapons.equip(&"shotgun")
	_game._field_training.weapons.ammo = 7
	await _use_exit(1)
	if not _expect(_game._room.title == "skyscrapers", "Seed 1 first enters skyscrapers"):
		return false
	var original := _game._field_training
	var route := _game._run_route
	original.player_health = 0.72
	original.field.energy = 0.35
	original.research_count = 4
	var carried := original._blocks[0]
	var carried_mass := carried.mass
	original.field.restore_held_block(carried, _game._player)
	await _use_exit(2)
	var room := _game._room
	var field_room := _game._field_training
	if not _expect(room.title == "corridor" and _game._run_route == route and room.spawn == Vector2(14075, -625)
		and room.exit == Vector2(-350, 505) and absf(room.exit_bottom - 19.69796) < 0.001
		and room.terrain.size() + room.terrain_polygons.size() == 41 and _game._terrain.get_child_count() == 55
		and room.terrain.has(Rect2(14015, -585, 120, 75)) and room.direction == 1.0,
		"Seed 1 reverses the entrance and exit with added terrain without mirroring the world"):
		return false
	var tech_count := field_room._power_ups.filter(func(orb: ORB) -> bool: return orb.kind == ORB.Kind.TECH).size()
	if not _expect(not is_instance_valid(original) and is_equal_approx(field_room.player_health, 0.72)
		and field_room.research_count == 4 and field_room.weapons.gun == &"shotgun" and field_room.weapons.ammo == 7
		and field_room.field.holding and is_equal_approx(field_room.field.target.mass, carried_mass) and tech_count == 2,
		"The transition keeps run state and provides the early tech supplies"):
		return false
	await _use_exit(3)
	return _expect(_game._room_index == 2 and _game._run_route == route and _game._campaign_notice.visible
		and route.levels[3] in _game._campaign_notice.text, "An unavailable third map leaves the current corridor intact")


func _check_machinery() -> bool:
	var room := _game._field_training
	var player := _game._player
	var controls := _game._corridor_mechanisms
	player.respawn(Vector2(50, 920))
	for _tick in 20:
		await physics_frame
	if not _expect(player.grounded and player.position.x < -70.0 and controls._lower_speed == -15.0,
		"The lower conveyor moves the player left without input"):
		return false
	var right_block := room._spawn_block(Vector2(4115, 961), room._block_rectangle(Vector2(50, 50)))
	player.respawn(Vector2(-4035, 910))
	for _tick in 15:
		await physics_frame
		if controls._lower_speed == 20.0:
			break
	if not _expect(controls._lower_speed == 20.0 and not controls._raised[0]
		and right_block.linear_velocity.x < -800.0 and right_block.linear_velocity.y < -1000.0,
		"The left button reverses the bottom belt and ejects a block from the opposite button"):
		return false
	player.respawn(Vector2(4115, 910))
	for _tick in 15:
		await physics_frame
		if controls._lower_speed == -15.0:
			break
	if not _expect(controls._lower_speed == -15.0, "The right button restores the original belt direction"):
		return false
	player.respawn(Vector2(-135, 428))
	var carried := room.field.target
	carried.position = Vector2(-135, 390)
	controls.clear_blocks(player, room)
	if not _expect(not room.field.holding and carried not in room._blocks and not controls._bursts.is_empty()
		and player.position == Vector2(-135, 428), "The fizzler removes held blocks and leaves the player untouched"):
		return false
	player.respawn(Vector2(3375, 916))
	for _tick in 20:
		await physics_frame
		if player.motion.y < -40.0:
			break
	return _expect(absf(player.motion.x - cos(1.4) * 48.4) < 0.001
		and absf(player.motion.y + sin(1.4) * 48.4) < 0.001,
		"The second angled boost uses the fixed source velocity on the reversed route")


func _use_exit(index: int) -> void:
	_game._player.respawn(_game._exit_position + Vector2(50, -75))
	for _tick in 140:
		await physics_frame
		if _game._room_index == index or _game._campaign_notice.visible:
			return


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
