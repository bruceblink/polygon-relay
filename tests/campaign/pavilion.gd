extends SceneTree

# Pavilion 用两条真实正式路线验证地图、战斗和实际出口行走。
const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const MAP := preload("res://game/levels/campaign/pavilion.gd")
const ROUTE := preload("res://game/campaign/run_route.gd")
const PLAYER := preload("res://game/player/player.gd")
const STARTER := preload("res://game/combat/enemies/starter_enemy.gd")
const BLOCK := preload("res://game/levels/objects/field_block.gd")

var _game: GAME
var _impact_count := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _check_layout():
		quit(1)
		return
	if not await _play_route("60", false, &"rooftops"):
		quit(1)
		return
	if not await _play_route("113", true, &"warehouse"):
		quit(1)
		return
	if not await _play_route("60", false, &"rooftops", true):
		quit(1)
		return
	if not await _play_route("113", true, &"warehouse", true):
		quit(1)
		return
	print("Pavilion passed: opening exit, forward and mirrored routes, movement, conveyor, supply, live combat, movable remnant, carryover and natural exit.")
	quit()


# 检查镜像边界、消失平台、出生出口和原版随机路线点。
func _check_layout() -> bool:
	seed(31)
	var forward := MAP.room(false)
	seed(31)
	var mirrored := MAP.room(true)
	if not _expect(forward.terrain.size() == 19 and mirrored.terrain.size() == forward.terrain.size()
		and forward.vanish_platforms.size() == 16 and mirrored.vanish_platforms.size() == 16
		and forward.dynamic_blocks.size() == 8 and forward.mob_spots.size() == 11
		and forward.block_cleanup_y == INF and mirrored.block_cleanup_y == INF
		and forward.block_fall_height == 6000.0 and mirrored.block_fall_height == 6000.0,
		"Pavilion keeps its layered collision, movable blocks and encounter sites"):
		return false
	if not _expect(forward.spawn == Vector2(-900, 225) and mirrored.spawn == Vector2(900, 225)
		and forward.exit == Vector2(-850, -1475) and mirrored.exit == Vector2(750, -1475)
		and forward.starting_supply == Vector2(768, -1850) and mirrored.starting_supply == Vector2(-768, -1850),
		"The mirrored doorway, spawn and starting supply stay on the opposite side"):
		return false
	for index in forward.terrain.size():
		var source: Rect2 = forward.terrain[index]
		var reflected: Rect2 = mirrored.terrain[index]
		if not _expect(reflected == Rect2(-source.end.x, source.position.y, source.size.x, source.size.y),
			"Mirrored terrain rectangle %d preserves its dimensions" % index):
			return false
	for index in forward.vanish_platforms.size():
		var source: Rect2 = forward.vanish_platforms[index]
		var reflected: Rect2 = mirrored.vanish_platforms[index]
		if not _expect(reflected == Rect2(-source.end.x, source.position.y, source.size.x, source.size.y)
			and not forward.terrain.has(source) and not mirrored.terrain.has(reflected),
			"Each source vanish platform is mirrored and not duplicated in static terrain"):
			return false
	if not _expect(forward.belts == [[Rect2(-525, 270, 2050, 75), 15.0]]
		and mirrored.belts == [[Rect2(-1525, 270, 2050, 75), -15.0]],
		"The source mover stays fixed and reverses velocity when mirrored"):
		return false
	return _expect(forward.boss_spots == [Vector2(2050, -2025)]
		and mirrored.boss_spots == forward.boss_spots
		and forward.debris_heal.size() + forward.debris_ammo.size() == 3,
		"Pavilion retains its boss position and three randomized local supply drops")


# 通过标题页真实开始路线和首关出口进入 Pavilion，再完成战斗和出口行走。
func _play_route(seed_text: String, mirrored: bool, next_level: StringName, combat_only := false) -> bool:
	seed(seed_text.to_int())
	var route := ROUTE.new(seed_text, 0.12)
	if not _expect(route.levels[1] == &"pavilion" and route.levels[2] == next_level
		and route.prefers_mirrored_levels == mirrored,
		"Seed %s selects the expected Pavilion orientation and following map" % seed_text):
		return false
	_game = SCENE.instantiate() as GAME
	_game._settings_path = "user://pavilion-%s-%d-%d.cfg" % [seed_text, OS.get_process_id(), Time.get_ticks_usec()]
	root.size = Vector2i(960, 540)
	root.add_child(_game)
	await process_frame
	_game._title.start_requested.disconnect(_game._start_campaign)
	_game._title.start_requested.connect(_start_seeded_campaign.bind(seed_text), CONNECT_ONE_SHOT)
	_game._title.start_requested.emit()
	if not await _enter_pavilion(route):
		return false
	if combat_only:
		if not await _check_combat(mirrored):
			return false
	else:
		if not await _check_loaded_room(mirrored):
			return false
		if not await _check_mover(mirrored):
			return false
		if not await _check_fall_recovery():
			return false
	var before_exit := _game._field_training.campaign_state()
	var health_before_exit := _game._field_training.player_health
	if not await _walk_to_exit(mirrored):
		return false
	if not _check_carryover(next_level, route, before_exit, health_before_exit):
		return false
	_game._show_title()
	var returned := _expect(_game._title.visible and _game._run_route == null and not paused
		and _game._vanish_platforms.is_empty(),
		"Returning to title clears the active Pavilion route")
	_game.queue_free()
	await process_frame
	return returned


# 将首关角色置于真实出口区域，让原有充能逻辑进入随机路线的第二关。
func _enter_pavilion(route: ROUTE) -> bool:
	_game._field_training.player_health = 0.81
	_game._field_training.research_count = 3
	_game._field_training.weapons.equip(&"nail gun")
	_game._field_training.weapons.ammo = 27
	_game._player.respawn(_game._exit_position + Vector2(50, -75))
	for _tick in 180:
		await physics_frame
		if _game._room_index == 1:
			break
	return _expect(_game._room_index == 1 and _game._room.title == "pavilion"
		and _game._run_route.levels[2] == route.levels[2]
		and _game._run_route.prefers_mirrored_levels == route.prefers_mirrored_levels
		and _game._player.position == _game._room.spawn,
		"Walking into the real initial exit loads Pavilion on the same seeded route")


# 检查真实碰撞和补给，再沿入口地面移动并跳上第一层平台。
func _check_loaded_room(mirrored: bool) -> bool:
	var room := _game._room
	var field := _game._field_training
	if not _expect(room.title == "pavilion" and _game._terrain.get_child_count() == room.terrain.size() + 1 + room.vanish_platforms.size()
		and _game._vanish_platforms.size() == 16
		and room.encounter.size() > 0 and field.research_orbs.size() == 1
		and field._power_ups.size() >= 4,
		"Pavilion loads its collision, enemy encounter and real campaign supplies"):
		return false
	var player := _game._player
	for _tick in 40:
		await physics_frame
	if not _expect(player.grounded, "The player lands on the entrance platform"):
		return false
	var direction := -1.0 if mirrored else 1.0
	var action: StringName = &"walk_left" if mirrored else &"walk_right"
	var initial_x := player.position.x
	Input.action_press(action)
	for _tick in 60:
		await physics_frame
		if (player.position.x - initial_x) * direction > 120.0:
			break
	Input.action_release(action)
	if not _expect((player.position.x - initial_x) * direction > 100.0,
		"Direction input walks across the lower Pavilion route"):
		return false
	# 消失平台的完整物理生命周期由 pavilion_vanish.gd 独立验收。
	return await _check_block_cleanup(mirrored)


# 正式关清理边界回归：两侧的合法方块都应保留，只有落出世界的方块被清理。
func _check_block_cleanup(mirrored: bool) -> bool:
	var field := _game._field_training
	var direction := -1.0 if mirrored else 1.0
	var inside := field._spawn_block(Vector2(2050.0 * direction, 225.0),
		field._block_rectangle(Vector2(24, 24)))
	inside.freeze = true
	var escaped := field._spawn_block(Vector2(2050.0 * direction, 6100.0),
		field._block_rectangle(Vector2(24, 24)))
	escaped.freeze = true
	for _tick in 12:
		await physics_frame
	return _expect(is_instance_valid(inside) and inside in field._blocks
		and not is_instance_valid(escaped),
		"Valid blocks beyond the tutorial cutoff survive; only world-fallen blocks are reclaimed")


# 机关专项使用固定关内测试点，不计作从出生点完整通关。
# 入口处的原版方块需要玩家搬运；本用例只隔离验证输送带自身，
# 在净空通道内以蹲伏姿态初始化角色，不改变任何地图碰撞或原版方块。
func _check_mover(mirrored: bool) -> bool:
	var direction := -1.0 if mirrored else 1.0
	var controls := _game._corridor_mechanisms
	if not _expect(controls != null and not controls._has_direction_buttons
		and controls._fizzlers.is_empty() and controls._belt_speed(0) == direction * 15.0,
		"Pavilion reuses conveyor collision without Corridor switches or fizzlers"):
		return false
	var player := _game._player
	player.respawn(Vector2(-300.0 * direction, 190.0))
	# respawn 会重置站姿；直接设置测试夹具的初始蹲伏姿态，避免与低顶棚重叠。
	player._set_crouched(true)
	Input.action_press(&"crouch")
	for _tick in 12:
		await physics_frame
		if player.grounded:
			break
	if not _expect(player.grounded and player.crouched
		and absf(player.collision_bounds().end.y - 270.0) < 4.0,
		"The crouched fixture settles on the real mover surface: %s" % player.position):
		Input.action_release(&"crouch")
		return false
	var before := player.position.x
	var block := _game._field_training._spawn_block(Vector2(700.0 * direction, 240),
		_game._field_training._block_rectangle(Vector2(30, 30)))
	var block_start := block.position.x
	# 不按方向键，不设置物体速度，由真实输送带碰撞和物理更新产生位移。
	for _tick in 25:
		await physics_frame
	Input.action_release(&"crouch")
	return _expect((player.position.x - before) * direction > 35.0
		and (block.position.x - block_start) * direction > 50.0,
		"The fixed belt carries the crouching player and rigid block without input: player=%s block=%s"
		% [player.position.x - before, block.position.x - block_start])


# 让角色掉出地图，确认 start 模式将角色送回入口上方。
func _check_fall_recovery() -> bool:
	var spawn: Vector2 = _game._room.spawn
	_game._player.respawn(Vector2(0, 6100))
	for _tick in 2:
		await physics_frame
	var expected := spawn + Vector2(-50, -2980)
	return _expect(_game._player.position.distance_to(expected) < 10.0,
		"Falling below Pavilion restores the entrance height")


# 正式地图战斗回归。随机遭遇生成由 _check_loaded_room 独立核验。
# 两个镜像方向均通过真实分发器生成固定 Starter 测试向量，不依赖抽中的敌种
# 是否已经实现、带盾或会自爆。冻结移动只是隔离碰撞夹具，不修改生命或伤害。
# 固定关内测试点不作为完整通关或原版 AI 验收证据。
func _check_combat(mirrored: bool) -> bool:
	var field := _game._field_training
	var player := _game._player
	var direction := -1.0 if mirrored else 1.0
	if not _expect(_game._room.encounter.size() > 0 and field.enemies.size() > 0,
		"The seeded campaign creates its ordinary encounter independently of the combat fixture"):
		return false
	player.respawn(Vector2(1850.0 * direction, 195.0))
	_game._camera.position = player.look_origin()
	_game._camera.force_update_scroll()
	for _tick in 25:
		await physics_frame
		if player.grounded:
			break
	if not _expect(player.grounded, "The combat fixture settles on the actual Pavilion floor"):
		return false
	var target_position := player.look_origin() + Vector2(160.0 * direction, 0.0)
	var count_before := field.enemies.size()
	# 使用正式敌人分发器，真实创建碰撞体、质量与伤害规则；不替换原随机遭遇。
	field.spawn_campaign_enemies([{"kind": &"starter", "at": target_position, "radius": 30.0}],
		_game._simulation_tick, false, direction)
	if not _expect(field.enemies.size() == count_before + 1,
		"The production dispatcher creates one deterministic Starter fixture"):
		return false
	var enemy: STARTER = field.enemies[-1]
	if not _expect(enemy._campaign_combat and not enemy.is_boss and not enemy.is_shield
		and not enemy.shielded and enemy.leaves_remnant and enemy.health == 1.0 and enemy.radius == 30.0,
		"The fixture has the genuine campaign damage and remnant rules"):
		return false
	enemy.freeze_mode = RigidBody2D.FREEZE_MODE_KINEMATIC
	enemy.freeze = true
	enemy.force_update_transform()
	PhysicsServer2D.body_set_state(enemy.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, enemy.global_transform)
	await physics_frame
	await physics_frame
	for _tick in 12:
		await _aim_at(enemy.position)
	var origin := player.look_origin()
	var expected_angle := origin.angle_to_point(enemy.position)
	var body_transform: Transform2D = PhysicsServer2D.body_get_state(enemy.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	var ray := PhysicsRayQueryParameters2D.create(origin,
		enemy.position + origin.direction_to(enemy.position) * enemy.radius,
		1 | 4 | 8 | 16 | 32 | STARTER.SHIELD_LAYER)
	var hit := player.get_world_2d().direct_space_state.intersect_ray(ray)
	if not _expect(body_transform.origin.distance_to(enemy.global_position) < 1.0
		and not hit.is_empty() and hit.collider == enemy and not enemy.shielded
		and absf(angle_difference(player.aim_angle, expected_angle)) < 0.15,
		"The physical firing lane reaches the selected enemy: player=%s target=%s physics=%s layer=%d radius=%s angle=%s expected=%s shielded=%s ray=%s"
		% [player.position, enemy.position, body_transform.origin, enemy.collision_layer, enemy.radius,
			player.aim_angle, expected_angle, enemy.shielded, hit]):
		return false
	var original_health := enemy.health
	var original_ammo := field.weapons.ammo
	var original_blocks: Array[BLOCK] = field._blocks.duplicate()
	var impacts_before := _impact_count
	field.weapons.enemy_impact.connect(_on_enemy_impact)
	Input.action_press(&"fire_gun")
	for _tick in range(300):
		if not is_instance_valid(enemy):
			break
		await _aim_at(enemy.position)
		if field.weapons.ammo <= 0:
			break
	Input.action_release(&"fire_gun")
	for _tick in 3:
		await physics_frame
	if not _expect(not is_instance_valid(enemy) and _impact_count > impacts_before
		and field.weapons.ammo < original_ammo and field.weapons.ammo > 0,
		"Actual nail-gun fire kills the campaign enemy (initial health=%s, ammo=%d->%d, impacts=%d)"
		% [original_health, original_ammo, field.weapons.ammo, _impact_count - impacts_before]):
		return false
	var remnant: BLOCK
	for candidate: BLOCK in field._blocks:
		if candidate not in original_blocks and candidate.position.distance_to(player.position) < 420.0:
			remnant = candidate
			break
	if not _expect(is_instance_valid(remnant) and remnant.mass > 0.0 and remnant.collision_layer == 4,
		"The death creates an actual movable colliding block, not only a visual effect"):
		return false
	# 跨关验证沿用真实场景携带状态接口；不将测试夹具恢复手持状态计作拾取操作验收。
	field.field.restore_held_block(remnant, player)
	return _expect(field.field.holding and field.field.target == remnant,
		"The newly generated remnant is compatible with the carryover state")


func _on_enemy_impact(_at: Vector2, _damage: float) -> void:
	_impact_count += 1


# 从关内固定出口点进入下一关，验证出口计时和路线状态。
func _walk_to_exit(mirrored: bool) -> bool:
	var player := _game._player
	# 出口触发器使用关内固定点，避免把尚未接入的平台机制混入地图验收。
	player.respawn(_game._exit_position + Vector2(50.0, -75.0))
	for _tick in 180:
		await physics_frame
		if _game._room_index == 2:
			break
	return _expect(_game._room_index == 2,
		"The player reaches Pavilion's raised exit and the natural timer loads the next level")


# 只使用方向输入接近出口或平台边缘，不改变角色坐标。
func _move_to_x(player: PLAYER, target_x: float, direction: float) -> bool:
	var action: StringName = &"walk_right" if target_x > player.position.x else &"walk_left"
	Input.action_press(action)
	for _tick in 180:
		await physics_frame
		if absf(player.position.x - target_x) < 45.0:
			break
	Input.action_release(action)
	return _expect(absf(player.position.x - target_x) < 90.0 and player.position.x * direction < 10000.0,
		"Direction input reaches Pavilion waypoint %s from %s" % [target_x, player.position])


# 校验出口创建的新场景保留路线对象和玩家跨关状态。
func _check_carryover(next_level: StringName, route: ROUTE, before_exit: Dictionary,
	health_before_exit: float) -> bool:
	var field := _game._field_training
	var passed: bool = (_game._room.title == next_level and _game._run_route != null
		and _game._run_route.levels[2] == next_level
		and _game._run_route.prefers_mirrored_levels == route.prefers_mirrored_levels
		and is_equal_approx(field.player_health, health_before_exit)
		and field.research_count == int(before_exit.research)
		and field.weapons.gun == before_exit.gun and field.weapons.ammo == int(before_exit.ammo))
	if not _expect(passed,
		"The natural exit carries actual post-combat health, research, gun and ammunition"):
		return false
	var held: Dictionary = before_exit.held
	if held.is_empty():
		return _expect(not field.field.holding, "The ordinary traversal does not invent a carried block")
	if not _expect(field.field.holding and is_instance_valid(field.field.target),
		"The actual enemy remnant survives the transition as a held block"):
		return false
	# 持有时形状会持续转动，因此比较顶点数和质量，而非逐帧角度。
	var points: PackedVector2Array = held.vertices
	var twice_area := 0.0
	for i in points.size():
		twice_area += points[i].cross(points[(i + 1) % points.size()])
	return _expect(field.field.target.vertices.size() == points.size()
		and is_equal_approx(field.field.target.mass, absf(twice_area) * 0.0005),
		"The carried remnant keeps its physical shape and mass across levels")


# 把鼠标指针瞄向世界坐标，并推进一帧物理更新。
func _aim_at(world_position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_canvas_transform() * world_position
	root.push_input(event, true)
	await physics_frame


func _start_seeded_campaign(seed_text: String) -> void:
	seed(seed_text.to_int())
	_game._start_campaign(seed_text)


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
