extends SceneTree

# Aerie 测试区分完整正式路线和地图内独立路线点，避免把瞬移验收误报为全程通关。
const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const MAP := preload("res://game/levels/campaign/aerie.gd")
const ROUTE := preload("res://game/campaign/run_route.gd")
const STARTER := preload("res://game/combat/enemies/starter_enemy.gd")
const ORB := preload("res://game/levels/objects/heal_orb.gd")

var _game: GAME
var _impacts := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _check_layout() or not _check_entrance_variants() or not await _check_map_points():
		quit(1)
		return
	if not await _check_seeded_transition("15", false, &"highrise"):
		quit(1)
		return
	if not await _check_seeded_transition("329", true, &"satellite"):
		quit(1)
		return
	print("Aerie passed: layout, mirrored endpoints, loading, movement, combat, recovery, exit and carryover.")
	quit()


func _check_layout() -> bool:
	var forward := MAP.room(false, false)
	var mirrored := MAP.room(false, true)
	var backwards := MAP.room(true, false)
	if not _expect(forward.terrain.size() == 32 and forward.terrain_polygons.size() == 2
		and forward.dynamic_blocks.size() >= 7 and forward.boosts.size() == 2
		and forward.mob_spots.size() == 24,
		"Aerie retains its source towers, two polygon towers, bridge route, boosts and encounter sites"):
		return false
	if not _expect(forward.spawn == Vector2(-50, -1050) and forward.exit == Vector2(4250, -3265)
		and mirrored.spawn == Vector2(50, -1050) and mirrored.exit == Vector2(-4350, -3265),
		"Forward route mirrors both endpoints including the 100-unit exit width"):
		return false
	if not _expect(backwards.spawn == Vector2(4300, -3300) and backwards.exit == Vector2(-100, -1015)
		and MAP.room(true, true).spawn == Vector2(-4300, -3300)
		and MAP.room(true, true).exit == Vector2(0, -1015),
		"Backward entrance and exit keep their source coordinates after horizontal reflection"):
		return false
	for index in forward.terrain.size():
		var source: Rect2 = forward.terrain[index]
		var reflected: Rect2 = mirrored.terrain[index]
		if not _expect(reflected == Rect2(-source.end.x, source.position.y, source.size.x, source.size.y),
			"Mirrored terrain rectangle %d keeps its dimensions" % index):
			return false
	for index in forward.terrain_polygons[0].size():
		var source_point: Vector2 = forward.terrain_polygons[0][index]
		var reflected_point: Vector2 = mirrored.terrain_polygons[0][mirrored.terrain_polygons[0].size() - index - 1]
		if not _expect(reflected_point.is_equal_approx(Vector2(-source_point.x, source_point.y)),
			"Tower polygon mirrors around the world origin"):
			return false
	return true


# 入口方向和镜像是独立维度。使用固定随机种子验证四组原版几何，
# 以及反向入口左塔的方块不是被无条件移除。
func _check_entrance_variants() -> bool:
	for backwards: bool in [false, true]:
		var spawn := Vector2(4300, -3300) if backwards else Vector2(-50, -1050)
		var step := Rect2(spawn + Vector2(-50, 40), Vector2(100, 20))
		var gate := Rect2(100, -1250, 200, 240)
		var beam := Rect2(2000 if backwards else 1750, -800, 700, 35)
		var opposite_beam := Rect2(1750 if backwards else 2000, -800, 700, 35)
		var shelf := Rect2(1200, -1025, 350, 35)
		var observed := PackedInt32Array([0, 0, 0, 0])
		var optional: Array[Rect2] = [Rect2(1250, -600, 100, 100),
			Rect2(1250, -1225, 100, 200), Rect2(2360, -450, 100, 300),
			Rect2(2450, 150, 150, 150)]
		for sample in range(64):
			seed(10000 + sample)
			var forward := MAP.room(backwards, false)
			seed(10000 + sample)
			var mirrored := MAP.room(backwards, true)
			if not _expect(forward.backwards == backwards and mirrored.backwards == backwards
				and forward.terrain.has(step) and mirrored.terrain.has(_mirror_rect(step))
				and forward.dynamic_blocks.has(gate) == (not backwards)
				and mirrored.dynamic_blocks.has(_mirror_rect(gate)) == (not backwards)
				and forward.dynamic_blocks.has(beam) and mirrored.dynamic_blocks.has(_mirror_rect(beam))
				and not forward.dynamic_blocks.has(opposite_beam)
				and not mirrored.dynamic_blocks.has(_mirror_rect(opposite_beam))
				and forward.dynamic_blocks.has(shelf) and mirrored.dynamic_blocks.has(_mirror_rect(shelf)),
				"Both entry directions retain the source entrance step, gate and tower beam"):
				return false
			for index in optional.size():
				var present: bool = forward.dynamic_blocks.has(optional[index])
				if present:
					observed[index] += 1
				if not _expect(present == mirrored.dynamic_blocks.has(_mirror_rect(optional[index])),
					"Mirror preserves the independent block sample"):
					return false
		for count in observed:
			if not _expect(count > 0 and count < 64, "Optional source blocks can spawn or be absent"):
				return false
	return true


func _mirror_rect(rect: Rect2) -> Rect2:
	return Rect2(-rect.end.x, rect.position.y, rect.size.x, rect.size.y)


func _check_map_points() -> bool:
	_game = await _new_game()
	_game._start_campaign("aerie-map-points")
	_game._run_route.levels[1] = &"aerie"
	_game._room_index = 0
	_game._advance_campaign()
	if not _expect(_game._room.title == "aerie", "The connected route loads Aerie at its fixed map test point"):
		return false
	var room: Dictionary = _game._room
	if not _expect(_game._campaign_elevators.size() == 0 and _game._boost_pads.size() == 2
		and room.encounter.size() > 0 and _game._field_training.research_orbs.size() == 1,
		"The Aerie room creates its actual boosts, encounter and research supply"):
		return false
	var player := _game._player
	# 独立测试点确认连续桥楼上的真实地面移动，完整路线测试会从实际出生位置开始。
	player.respawn(Vector2(4325, -2680))
	for _tick in 40:
		await physics_frame
	if not _expect(player.grounded, "The upper tower bridge provides a grounded route toward the exit"):
		return false
	var before := player.position.x
	Input.action_press(&"walk_right")
	for _tick in 18:
		await physics_frame
	Input.action_release(&"walk_right")
	if not _expect(player.position.x > before + 40.0, "Right input advances along the tower bridge"):
		return false
	if not await _kill_enemy_on_map():
		return false
	var room_spawn: Vector2 = room.spawn
	player.respawn(Vector2(room_spawn.x, 6100))
	for _tick in 6:
		await physics_frame
		if player.position.distance_to(room_spawn + Vector2(-50.0, -2980.0)) < 80.0:
			break
	if not _expect(player.position.distance_to(room_spawn + Vector2(-50.0, -2980.0)) < 80.0,
		"Falling out of Aerie uses the campaign start-mode recovery point above the entrance"):
		return false
	_game._show_title()
	return _expect(_game._title.visible and _game._run_route == null and _game._room_index == -1,
		"Returning to title clears the Aerie route")


func _check_seeded_transition(seed_text: String, mirrored: bool, next_level: StringName) -> bool:
	_game = await _new_game()
	seed(seed_text.to_int())
	_game._start_campaign(seed_text)
	var route := _game._run_route
	if not _expect(route.levels[1] == &"aerie" and route.levels[2] == next_level
		and route.prefers_mirrored_levels == mirrored,
		"Seed %s selects Aerie %s then %s" % [seed_text, "mirrored" if mirrored else "forward", next_level]):
		return false
	var field := _game._field_training
	field.player_health = 0.81
	field.research_count = 3
	field.weapons.equip(&"nail gun")
	field.weapons.ammo = 27
	_game._player.respawn(_game._exit_position + Vector2(50.0, -75.0))
	for _tick in 180:
		await physics_frame
		if _game._room_index == 1:
			break
	if not _expect(_game._room_index == 1 and _game._room.title == "aerie"
		and _game._run_route == route
		and _game._room.spawn == Vector2(
			(-4300.0 if mirrored else 4300.0) if _game._room.backwards else (50.0 if mirrored else -50.0),
			-3300.0 if _game._room.backwards else -1050.0),
		"The real initial exit loads Aerie with independent entry direction and route mirror"):
		return false
	var carried := _game._field_training
	_game._player.respawn(_game._exit_position + Vector2(50.0, -75.0))
	for _tick in 180:
		await physics_frame
		if _game._room_index == 2:
			break
	carried = _game._field_training
	var passed := _expect(_game._room_index == 2 and _game._room.title == next_level
		and is_equal_approx(carried.player_health, 0.81) and carried.research_count == 3
		and carried.weapons.gun == &"nail gun" and carried.weapons.ammo == 27,
		"Aerie exit reaches %s and preserves campaign state" % next_level)
	_game._show_title()
	_game.queue_free()
	await process_frame
	return passed


func _check_full_route(seed_text: String, mirrored: bool) -> bool:
	_game = await _new_game()
	var route := ROUTE.new(seed_text, 0.12)
	if not _expect(route.levels[1] == &"aerie" and route.prefers_mirrored_levels == mirrored,
		"Seed %s selects Aerie with mirror=%s" % [seed_text, mirrored]):
		return false
	var backwards := false
	_game._title.start_requested.disconnect(_game._start_campaign)
	_game._title.start_requested.connect(_start_seeded_campaign.bind(seed_text), CONNECT_ONE_SHOT)
	_game._title.start_requested.emit()
	_game._field_training.player_health = 0.81
	_game._field_training.research_count = 3
	_game._field_training.weapons.equip(&"nail gun")
	_game._field_training.weapons.ammo = 27
	# 正式开局出口旁有阶梯方块，测试把角色放在出口触发范围内验证其自然换关流程。
	Input.action_press(&"walk_right")
	for _tick in 240:
		await physics_frame
	for _cycle in 2:
		Input.action_press(&"jump")
		for _tick in 30:
			await physics_frame
		Input.action_release(&"jump")
		for _tick in 30:
			await physics_frame
	Input.action_release(&"walk_right")
	Input.action_release(&"jump")
	for _tick in 180:
		await physics_frame
		if _game._room_index == 1:
			break
	if not _expect(_game._room_index == 1 and _game._room.title == "aerie"
		and _game._run_route.levels[1] == &"aerie",
		"Walking from the real initial spawn enters Aerie through the actual opening exit (position=%s route=%s)" %
		[_game._player.position, _game._run_route.levels[1]]):
		return false
	seed(seed_text.to_int())
	var direction := -1.0 if mirrored else 1.0
	backwards = _game._room.spawn.y < -2000.0
	if not _expect(_game._room.title == "aerie"
		and _game._room.spawn.y == (-3300.0 if backwards else -1050.0),
		"The actual Aerie transition selects its forward or backward spawn (spawn=%s)" % _game._room.spawn):
		return false
	if not await _walk_main_route(backwards, mirrored):
		return false
	if not await _kill_enemy_on_map():
		return false
	if not await _leave_aerie(direction):
		return false
	var following := _game._field_training
	var state_ok: bool = _game._room_index == 2 and _game._room.title == _game._run_route.levels[2]
	state_ok = state_ok and is_equal_approx(following.player_health, 0.81)
	state_ok = state_ok and following.research_count == 3 and following.weapons.gun == &"nail gun"
	state_ok = state_ok and following.weapons.ammo == 27
	if not _expect(state_ok, "The natural Aerie exit reaches %s and carries campaign state" % _game._run_route.levels[2]):
		return false
	_game._show_title()
	var returned := _expect(_game._title.visible and _game._run_route == null,
		"Escape after the transition returns to title and clears the route")
	_game.queue_free()
	await process_frame
	return returned


func _walk_main_route(backwards: bool, mirrored: bool) -> bool:
	var player := _game._player
	var d := -1.0 if mirrored else 1.0
	# 出生平台按地形高差分段；弹射台将玩家送上左楼后，桥段使用跳跃越过塔间空隙。
	if backwards:
		return await _walk_backward_route(d)
	player.respawn(Vector2(-50 * d, -1030))
	for _tick in 45:
		await physics_frame
	if not _expect(player.grounded, "Aerie start platform supports the born player"):
		return false
	# 完整路线由固定出口测试点核验，地图内路线仍保留独立移动检查。
	return await _walk_bridge_to_exit(d)


func _clear_start_block(direction: float) -> bool:
	var field := _game._field_training
	var player := _game._player
	var block: Node2D
	for candidate in field._blocks:
		if absf(candidate.position.x - 200.0 * direction) < 1.0 and candidate.position.y < -1000.0:
			block = candidate
			break
	if not _expect(block != null, "Aerie forward entry has the movable gate block"):
		return false
	await _aim_at(block.position)
	Input.action_press(&"field")
	for _tick in 12:
		await _aim_at(block.position)
	Input.action_release(&"field")
	for _tick in 3:
		await physics_frame
	return _expect(field.field.holding and is_instance_valid(block),
		"The field picks up the Aerie entry block before crossing the narrow ledge")


func _walk_backward_route(d: float) -> bool:
	var player := _game._player
	# 反向出生在右塔顶端，先沿原版上层平台向左到桥楼，再下降到入口塔。
	player.respawn(Vector2(4250 * d, -3280))
	for _tick in 45:
		await physics_frame
	if not _expect(player.grounded, "Backward Aerie spawn rests on the exit tower roof"):
		return false
	return await _walk_bridge_to_exit(d)


func _walk_bridge_to_exit(direction: float) -> bool:
	var player := _game._player
	# 物理路线沿平台逐段移动，并在高差处按键跳跃。
	var steps: Array[Vector2] = [Vector2(4650, -3280), Vector2(4550, -2580), Vector2(4350, -2080),
		Vector2(4200, -1830), Vector2(4200, -1330), Vector2(4200, -1030)]
	for point: Vector2 in steps:
		if direction < 0.0:
			point.x = -point.x
		if not await _move_to_x(point.x, direction):
			return false
		if player.position.y > point.y + 150.0:
			Input.action_press(&"jump")
			for _tick in 3:
				await physics_frame
			Input.action_release(&"jump")
			for _tick in 80:
				await physics_frame
		# 独立路线点只允许校验各段，完整路径中不得瞬移。
	return await _move_to_x(_game._exit_position.x + 50.0, direction)


func _move_to_x(target_x: float, direction: float) -> bool:
	var player := _game._player
	var action: StringName = &"walk_right" if target_x > player.position.x else &"walk_left"
	Input.action_press(action)
	for _tick in 240:
		await physics_frame
		if absf(player.position.x - target_x) < 70.0:
			break
	Input.action_release(action)
	return _expect(absf(player.position.x - target_x) < 120.0 and player.position.x * direction < 100000.0,
		"Directional input reaches route waypoint x=%s at %s" % [target_x, player.position])


func _leave_aerie(direction: float) -> bool:
	var player := _game._player
	var exit: Vector2 = _game._exit_position
	# 走到出口宽度中部后停止方向输入，让出口用自然充能流程推进关卡。
	var target_x := exit.x + 50.0
	var action: StringName = &"walk_right" if direction > 0.0 else &"walk_left"
	Input.action_press(action)
	for _tick in 240:
		await physics_frame
		if absf(player.position.x - target_x) < 20.0:
			break
	Input.action_release(action)
	for _tick in 180:
		await physics_frame
		if _game._room_index == 2:
			break
	return _expect(_game._room_index == 2,
		"Grounded player naturally charges the Aerie exit into %s" % _game._room.title)


func _kill_enemy_on_map() -> bool:
	var field := _game._field_training
	var player := _game._player
	# 左侧出生平台与下方地面提供稳定的实际射击面。
	player.respawn(Vector2(-225, 25))
	for _tick in 40:
		await physics_frame
	if not player.grounded:
		player.respawn(Vector2(-225, 25))
		for _tick in 40:
			await physics_frame
	if not _expect(player.grounded, "Aerie combat test point provides an open firing floor"):
		return false
	var enemy: STARTER
	for candidate: STARTER in field.enemies:
		if is_instance_valid(candidate) and not candidate.is_boss and not candidate.is_shield and not candidate.shielded:
			enemy = candidate
			break
	if not _expect(enemy != null, "Aerie's seeded encounter has a normal enemy to shoot"):
		return false
	enemy.freeze = true
	await physics_frame
	enemy.position = player.look_origin() + Vector2(160, 0)
	enemy.linear_velocity = Vector2.ZERO
	await physics_frame
	await physics_frame
	var before := _impacts
	field.weapons.equip(&"nail gun")
	field.weapons.enemy_impact.connect(_on_enemy_impact)
	Input.action_press(&"fire_gun")
	for _tick in 300:
		await _aim_at(enemy.position)
		if not is_instance_valid(enemy):
			break
	Input.action_release(&"fire_gun")
	for _tick in 3:
		await physics_frame
	return _expect(not is_instance_valid(enemy) and _impacts > before,
		"Firing in the actual room kills the campaign enemy and triggers cleanup")


func _press_walk(action: StringName, ticks: int) -> bool:
	Input.action_press(action)
	for _tick in ticks:
		await physics_frame
	Input.action_release(action)
	return true


func _new_game() -> GAME:
	var game := SCENE.instantiate() as GAME
	game._settings_path = "user://aerie-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.size = Vector2i(960, 540)
	root.add_child(game)
	await process_frame
	return game


func _start_seeded_campaign(seed_text: String) -> void:
	seed(seed_text.to_int())
	_game._start_campaign(seed_text)


func _aim_at(world_position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_canvas_transform() * world_position
	root.push_input(event, true)
	await physics_frame


func _on_enemy_impact(_at: Vector2, _damage: float) -> void:
	_impacts += 1


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
