extends SceneTree

# Warehouse 测试从真实标题开局，并通过真实出口验证跨关状态和返回标题。
const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const ROUTE := preload("res://game/campaign/run_route.gd")
const MAP := preload("res://game/levels/campaign/warehouse.gd")
const ELEVATOR := preload("res://game/levels/mechanisms/campaign_elevator.gd")
const ROOM := preload("res://game/levels/field_training.gd")
const ENEMY := preload("res://game/combat/enemies/starter_enemy.gd")

var _game: GAME
var _settings_path := ""
var _impact_count := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_settings_path = "user://warehouse-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	if not _check_layout():
		quit(1)
		return
	_game = SCENE.instantiate() as GAME
	_game._settings_path = _settings_path
	root.size = Vector2i(960, 540)
	root.add_child(_game)
	await process_frame
	if not await _start_warehouse():
		quit(1)
		return
	if not _check_encounter_and_lifts():
		quit(1)
		return
	if not await _check_fall_recovery():
		quit(1)
		return
	if not await _check_exit_and_state():
		quit(1)
		return
	if not await _check_recovery_and_title():
		quit(1)
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_settings_path))
	print("Warehouse passed: real title start, mirrored geometry, lifts, encounters, supply, carryover, exit and fall recovery.")
	quit()


func _check_layout() -> bool:
	var forward := MAP.room(false)
	var mirrored := MAP.room(true)
	if not _expect(forward.terrain.size() == 21 and forward.terrain_polygons.size() == 1
		and forward.dynamic_blocks.size() >= 13 and forward.elevators.size() == 3,
		"Warehouse exposes the three-floor collision layout, debris and lift variant"):
		return false
	if not _expect(forward.spawn == Vector2(25, -55) and mirrored.spawn == Vector2(-25, -55)
		and forward.exit == Vector2(425, -20) and mirrored.exit == Vector2(-525, -20)
		and forward.direction == 1.0 and mirrored.direction == -1.0,
		"Warehouse mirrors its entrance, exit and directional props"):
		return false
	for index in forward.terrain.size():
		var expected: Rect2 = forward.terrain[index]
		var actual: Rect2 = mirrored.terrain[index]
		if not _expect(actual == Rect2(-expected.end.x, expected.position.y, expected.size.x, expected.size.y),
			"Mirrored collision rectangle %d keeps its dimensions" % index):
			return false
	for index in forward.elevators.size():
		var lift: Array = forward.elevators[index]
		var reflected: Array = mirrored.elevators[index]
		if not _expect(lift.size() == 3 and lift[0] is Vector2 and lift[1] is Vector2 and lift[2] is float
			and reflected[0] == Vector2(-lift[0].x, lift[0].y) and reflected[1] == lift[1]
			and is_equal_approx(reflected[2], lift[2]), "Lift %d keeps its center, size and vertical travel when mirrored" % index):
			return false
	return true


func _start_warehouse() -> bool:
	var route := ROUTE.new("109", 0.12)
	if not _expect(route.levels[1] == &"warehouse" and not route.prefers_mirrored_levels,
		"Text seed 109 starts Warehouse in the forward direction"):
		return false
	if not _expect(_game._title.visible and _game._room_index == -1, "The title is visible before the real campaign starts"):
		return false
	_game._title.start_requested.disconnect(_game._start_campaign)
	_game._title.start_requested.connect(_start_seeded_campaign, CONNECT_ONE_SHOT)
	_game._title.start_requested.emit()
	if not _expect(_game._room_index == 0 and _game._initial_room != null, "The real title action starts the formal entrance room"):
		return false
	if not _expect(_game._run_route.levels[1] == &"warehouse" and _game._run_route.levels[2] == &"satellite"
		and not _game._run_route.prefers_mirrored_levels,
		"The real title start follows text seed 109 into Warehouse and then Satellite"):
		return false
	_game._field_training.weapons.equip(&"nail gun")
	_game._field_training.weapons.ammo = 27
	_game._player.respawn(_game._exit_position + Vector2(50.0, -75.0))
	for _tick in 180:
		await physics_frame
		if _game._room_index == 1:
			break
	return await _wait_room(&"warehouse", 1)


func _start_seeded_campaign() -> void:
	seed(109)
	_game._start_campaign("109")


func _check_encounter_and_lifts() -> bool:
	var room := _game._room
	if not _expect(_game._title.visible == false and room.title == "warehouse"
		and _game._player.position == room.spawn and _game._terrain.get_child_count() >= 22,
		"Starting through the title loads Warehouse spawn and collision shapes"):
		return false
	if not _expect(_game._campaign_elevators.size() == 3 and room.encounter.size() > 0
		and _game._field_training.enemies.any(func(enemy) -> bool: return enemy.is_boss),
		"The room creates three physical elevators and at least one actual boss"):
		return false
	for index in _game._campaign_elevators.size():
		var elevator: ELEVATOR = _game._campaign_elevators[index]
		if not _expect(elevator.position == room.elevators[index][0]
			and elevator.get_child(0).shape.size == room.elevators[index][1],
			"Elevator %d uses its declared world center and collision size" % index):
			return false
	var kinds: Array[int] = [0, 0]
	for orb in _game._field_training._power_ups:
		if orb.kind == 0:
			kinds[0] += 1
		elif orb.kind == 1:
			kinds[1] += 1
	return _expect(kinds[0] + kinds[1] >= 1 and room.starting_supply == Vector2(-2000, 350),
		"The seeded room has real debris supply plus the source starting-supply location")


func _check_exit_and_state() -> bool:
	var field := _game._field_training
	field.player_health = 0.72
	field.field.energy = 0.35
	field.research_count = 4
	field.weapons.equip(&"shotgun")
	field.weapons.ammo = 10
	if not await _kill_encounter_enemy(field):
		return false
	var carried_ammo: int = field.weapons.ammo
	var carried_gun: StringName = field.weapons.gun
	var carried := field._blocks[0]
	var carried_mass := carried.mass
	field.field.restore_held_block(carried, _game._player)
	var direction: float = _game._room.direction
	var start := Vector2(_game._exit_position.x - 150.0 * direction, _game._exit_position.y - 52.0)
	_game._player.respawn(start)
	Input.action_press(&"walk_right" if direction > 0.0 else &"walk_left")
	for _tick in 240:
		await physics_frame
		if absf(_game._player.position.x - (_game._exit_position.x + 50.0)) < 70.0:
			break
	Input.action_release(&"walk_right" if direction > 0.0 else &"walk_left")
	if not _expect(absf(_game._player.position.x - (_game._exit_position.x + 50.0)) < 70.0
		and _game._player.grounded, "Direction input reaches the Warehouse exit floor"):
		return false
	for _tick in 180:
		await physics_frame
		if _game._room_index == 2:
			break
	var next := _game._field_training
	return _expect(_game._room_index == 2 and _game._room.title == "satellite" and _game._player.position == _game._room.spawn
		and is_equal_approx(next.player_health, 0.72) and next.field.energy >= 0.35 and next.field.energy < 0.5
		and next.research_count == 4 and next.weapons.gun == carried_gun and next.weapons.ammo == carried_ammo
		and next.field.holding and is_equal_approx(next.field.target.mass, carried_mass),
		"The player walks through the actual Warehouse exit after a real enemy kill and carries health, energy, research, ammo and held block")


# 把正式遭遇中的敌人移到开阔地面，验证射击、死亡和残骸生成。
func _kill_encounter_enemy(field: ROOM) -> bool:
	var target: ENEMY
	for enemy: ENEMY in field.enemies:
		if not enemy.is_boss and not enemy.is_shield and not enemy.shielded:
			target = enemy
			break
	if target == null:
		for enemy: ENEMY in field.enemies:
			if enemy.is_boss:
				target = enemy
				break
	if not _expect(target != null, "The seeded Warehouse encounter has a hittable enemy"):
		return false
	var player := _game._player
	player.respawn(Vector2(750, -73))
	target.freeze = true
	await physics_frame
	target.position = player.look_origin() + Vector2(maxf(140.0, target.radius + 100.0), 0.0)
	target.linear_velocity = Vector2.ZERO
	await physics_frame
	await physics_frame
	var before: float = target.health
	var blocks_before: int = field._blocks.size()
	var impacts_before := _impact_count
	field.weapons.enemy_impact.connect(_on_enemy_impact)
	Input.action_press(&"fire_gun")
	for _tick in 900:
		await _aim_at(target.position)
		if not is_instance_valid(target):
			break
	Input.action_release(&"fire_gun")
	for _tick in 2:
		await physics_frame
	if not _expect(field.weapons._ticks > 0 and not is_instance_valid(target) and _impact_count > impacts_before,
		"Player fire hits and kills the live encounter enemy from health %s" % before):
		return false
	return _expect(field._blocks.size() > blocks_before,
		"The killed campaign enemy is removed and leaves a physical remnant")


func _on_enemy_impact(_at: Vector2, _damage: float) -> void:
	_impact_count += 1


func _aim_at(world_position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_canvas_transform() * world_position
	root.push_input(event, true)
	await physics_frame


func _check_fall_recovery() -> bool:
	_game._player.respawn(Vector2(0, 6100))
	await physics_frame
	await physics_frame
	var expected: Vector2 = _game._room.spawn + Vector2(-50, -2980)
	if not _expect(_game._player.position.distance_to(expected) < 55.0,
		"Falling below the campaign boundary returns above the Warehouse entrance at %s" % _game._player.position):
		return false
	return true


func _check_recovery_and_title() -> bool:
	root.push_input(_escape_press(), true)
	return _expect(_game._title.visible and _game._room_index == -1 and _game._run_route == null,
		"Escape from Satellite returns to the title and clears the active route")


func _wait_room(title: StringName, index: int) -> bool:
	for _tick in 180:
		if _game._room_index == index and _game._room.get("title") == String(title):
			return true
		await physics_frame
	return _expect(false, "Campaign did not reach %s at index %d" % [title, index])


func _escape_press() -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	return event


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
