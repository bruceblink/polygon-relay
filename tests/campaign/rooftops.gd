extends SceneTree

# Rooftops 用正向和镜像固定路线验证真实移动、击杀、电梯、补给和出口换关。
const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const MAP := preload("res://game/levels/campaign/rooftops.gd")
const ROUTE := preload("res://game/campaign/run_route.gd")
const ELEVATOR := preload("res://game/levels/mechanisms/campaign_elevator.gd")
const STARTER := preload("res://game/combat/enemies/starter_enemy.gd")

var _game: GAME
var _impact_count := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _check_layout():
		quit(1)
		return
	if not await _play_route("52", false, &"highrise"):
		quit(1)
		return
	if not await _play_route("386", true, &"warehouse"):
		quit(1)
		return
	print("Rooftops passed: seeded routes, movement, kill, elevator, fall recovery, exit and state carryover.")
	quit()


func _check_layout() -> bool:
	var forward := MAP.room(false)
	var mirrored := MAP.room(true)
	if not _expect(forward.terrain.size() == 26 and forward.elevator.size() == 3
		and forward.boosts.size() == 1 and forward.mob_spots.size() == 18,
		"Rooftops preserves its collision route, elevator, boost and enemy sites"):
		return false
	if not _expect(forward.spawn == Vector2(-450, -2060) and forward.exit == Vector2(4225, -20)
		and mirrored.spawn == Vector2(450, -2060) and mirrored.exit == Vector2(-4325, -20),
		"Rooftops mirrors both endpoints including the 100-unit exit width"):
		return false
	if not _expect(forward.elevator[0] == Vector2(1567.5, -967.5)
		and forward.elevator[1] == Vector2(235, 45) and forward.elevator[2] == -1977.5
		and mirrored.elevator[0] == Vector2(-1567.5, -967.5)
		and mirrored.elevator[1] == forward.elevator[1] and mirrored.elevator[2] == forward.elevator[2],
		"The lift shaft mirrors horizontally and keeps the source lower and upper stops"):
		return false
	for index in forward.terrain.size():
		var source: Rect2 = forward.terrain[index]
		var reflected: Rect2 = mirrored.terrain[index]
		if not _expect(reflected == Rect2(-source.end.x, source.position.y, source.size.x, source.size.y),
			"Mirrored terrain rectangle %d keeps its width and height" % index):
			return false
	return _expect(mirrored.second_boss == forward.second_boss
		and mirrored.boss_spots == forward.boss_spots and mirrored.mob_spots == forward.mob_spots,
		"CampaignEnemies mirrors encounter sites once from their source coordinates")


func _play_route(seed_text: String, mirrored: bool, next_level: StringName) -> bool:
	_game = SCENE.instantiate() as GAME
	_game._settings_path = "user://rooftops-%s-%d-%d.cfg" % [seed_text, OS.get_process_id(), Time.get_ticks_usec()]
	root.size = Vector2i(960, 540)
	root.add_child(_game)
	await process_frame
	var route := ROUTE.new(seed_text, 0.12)
	if not _expect(route.levels[1] == &"rooftops" and route.levels[2] == next_level
		and route.prefers_mirrored_levels == mirrored,
		"Seed %s selects Rooftops %s then %s" % [seed_text, "mirrored" if mirrored else "forward", next_level]):
		return false
	if not await _enter_rooftops(seed_text, route):
		return false
	if not await _check_room_and_movement(mirrored):
		return false
	if not await _kill_encounter_enemy():
		return false
	# 超出边界时应回到当前关出生点，保留正式路线。
	var spawn: Vector2 = _game._room.spawn
	_game._player.respawn(Vector2(0, 6100))
	for _tick in 6:
		await physics_frame
		if _game._player.position.distance_to(spawn) < 30.0:
			break
	if not _expect(_game._player.position.distance_to(spawn) < 30.0,
		"Falling below Rooftops restores the entrance: player %s, spawn %s" % [_game._player.position, spawn]):
		return false
	if not await _leave_rooftops(next_level):
		return false
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape, true)
	var returned := _expect(_game._title.visible and _game._run_route == null,
		"Escape clears the active campaign and returns to title")
	_game.queue_free()
	await process_frame
	return returned


func _enter_rooftops(seed_text: String, route: ROUTE) -> bool:
	if not _expect(_game._title.visible and _game._room_index == -1, "Title is active before route start"):
		return false
	_game._title.start_requested.disconnect(_game._start_campaign)
	_game._title.start_requested.connect(_start_seeded_campaign.bind(seed_text), CONNECT_ONE_SHOT)
	_game._title.start_requested.emit()
	if not _expect(_game._run_route.levels[1] == &"rooftops"
		and _game._run_route.prefers_mirrored_levels == route.prefers_mirrored_levels,
		"The actual title action starts the requested Rooftops route"):
		return false
	_game._field_training.player_health = 0.81
	_game._field_training.research_count = 3
	_game._field_training.weapons.equip(&"nail gun")
	_game._field_training.weapons.ammo = 27
	_game._player.respawn(_game._exit_position + Vector2(50, -75))
	for _tick in 180:
		await physics_frame
		if _game._room_index == 1:
			break
	return _expect(_game._room_index == 1 and _game._room.title == "rooftops"
		and _game._run_route.levels[1] == route.levels[1] and _game._run_route.levels[2] == route.levels[2]
		and _game._run_route.prefers_mirrored_levels == route.prefers_mirrored_levels
		and _game._player.position == _game._room.spawn,
		"The real opening exit enters Rooftops on the same seeded route (actual %s/%s mirror %s)" %
		[_game._run_route.levels[1], _game._run_route.levels[2], _game._run_route.prefers_mirrored_levels])


func _start_seeded_campaign(seed_text: String) -> void:
	seed(seed_text.to_int())
	_game._start_campaign(seed_text)


func _check_room_and_movement(mirrored: bool) -> bool:
	var room := _game._room
	if not _expect(_game._campaign_elevators.size() == 1 and room.encounter.size() > 0
		and _game._field_training.enemies.any(func(enemy: STARTER) -> bool: return enemy.is_boss)
		and _game._field_training.research_orbs.size() == 1,
		"The room creates its real lift, enemy encounter, boss and research pickup"):
		return false
	var lift: ELEVATOR = _game._campaign_elevators[0]
	if not _expect(lift.position == room.elevator[0] and lift.get_child(0).shape.size == room.elevator[1],
		"The physical elevator matches the declared center and collision size"):
		return false
	for _tick in 180:
		await physics_frame
	if not _expect(lift.position.y < room.elevator[0].y and lift.position.y > room.elevator[2],
		"The elevator moves upward under the real physics loop"):
		return false
	var player := _game._player
	var direction := -1.0 if mirrored else 1.0
	player.respawn(Vector2(900.0 * direction, -2100.0))
	for _tick in 45:
		await physics_frame
	if not _expect(player.grounded, "The player lands on the continuous upper roof"):
		return false
	var start_x := player.position.x
	Input.action_press(&"walk_right" if direction > 0.0 else &"walk_left")
	for _tick in 24:
		await physics_frame
	Input.action_release(&"walk_right" if direction > 0.0 else &"walk_left")
	return _expect((player.position.x - start_x) * direction > 60.0 and player.grounded,
		"Directional input moves the player along the roof in the route direction")


func _kill_encounter_enemy() -> bool:
	var field := _game._field_training
	var enemy: STARTER
	for candidate: STARTER in field.enemies:
		if not candidate.is_boss and not candidate.is_shield and not candidate.shielded:
			enemy = candidate
			break
	if not _expect(enemy != null, "The seeded Rooftops encounter has a normal enemy to hit"):
		return false
	var direction: float = _game._room.direction
	var player := _game._player
	player.respawn(Vector2(900.0 * direction, -2073.0))
	for _tick in 45:
		await physics_frame
	if not _expect(player.grounded, "Player can aim from the upper roof"):
		return false
	# 取正式遭遇中的一个敌人，在开阔屋面验证真实碰撞和残骸生成。
	enemy.freeze = true
	await physics_frame
	enemy.position = player.look_origin() + Vector2(160.0 * direction, 0.0)
	enemy.linear_velocity = Vector2.ZERO
	await physics_frame
	await physics_frame
	var before: float = enemy.health
	var blocks_before := field._blocks.size()
	var impacts_before := _impact_count
	field.weapons.equip(&"nail gun")
	field.weapons.enemy_impact.connect(_on_enemy_impact)
	Input.action_press(&"fire_gun")
	for _tick in 300:
		await _aim_at(enemy.position)
		if not is_instance_valid(enemy):
			break
	Input.action_release(&"fire_gun")
	for _tick in 2:
		await physics_frame
	if not _expect(not is_instance_valid(enemy) and _impact_count > impacts_before,
		"Player fire physically kills a live campaign enemy from health %s" % before):
		return false
	return _expect(field._blocks.size() > blocks_before, "The real enemy death produces a movable remnant")


func _leave_rooftops(next_level: StringName) -> bool:
	var old_route := _game._run_route
	var old_field := _game._field_training
	var health := old_field.player_health
	var research := old_field.research_count
	var ammo := old_field.weapons.ammo
	var held := old_field._blocks[0]
	var mass := held.mass
	old_field.field.restore_held_block(held, _game._player)
	var direction: float = _game._room.direction
	var exit := _game._exit_position
	var start := Vector2(exit.x - 180.0 * direction, -73.0)
	_game._player.respawn(start)
	Input.action_press(&"walk_right" if direction > 0.0 else &"walk_left")
	for _tick in 180:
		await physics_frame
		if absf(_game._player.position.x - (exit.x + 50.0)) < 70.0:
			break
	Input.action_release(&"walk_right" if direction > 0.0 else &"walk_left")
	if not _expect(absf(_game._player.position.x - (exit.x + 50.0)) < 70.0 and _game._player.grounded,
		"Movement input reaches the grounded Rooftops exit"):
		return false
	for _tick in 180:
		await physics_frame
		if _game._room_index == 2:
			break
	var following := _game._field_training
	return _expect(_game._room_index == 2 and _game._room.title == next_level and _game._run_route == old_route
		and is_equal_approx(following.player_health, health) and following.research_count == research
		and following.weapons.gun == &"nail gun" and following.weapons.ammo == ammo
		and following.field.holding and is_equal_approx(following.field.target.mass, mass),
		"The real exit loads %s and carries health, research, ammunition, gun and held block" % next_level)


func _aim_at(world_position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_canvas_transform() * world_position
	root.push_input(event, true)
	await physics_frame


func _on_enemy_impact(_at: Vector2, _damage: float) -> void:
	_impact_count += 1


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
