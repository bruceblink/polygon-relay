extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const MAP := preload("res://game/levels/campaign/substructure.gd")
const STARTER := preload("res://game/combat/enemies/starter_enemy.gd")

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_game = SCENE.instantiate() as GAME
	_game._settings_path = "user://substructure-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(_game)
	if not _check_layout() or not await _play_map("266", &"skyscrapers", false) \
		or not await _play_map("77", &"satellite", true):
		quit(1)
		return
	print("Substructure passed: seeded routes, player movement, actual enemy kill, laser, boost, fall recovery and exit.")
	quit()


# 比较用于碰撞的实际点位。镜像需覆盖出口宽度，保留与平台的相对位置。
func _check_layout() -> bool:
	var original := MAP.room(false)
	var reflected := MAP.room(true)
	if not _expect(original.spawn == Vector2(-3800, -750) and reflected.spawn == Vector2(3800, -750)
		and original.exit == Vector2(3750, -615) and reflected.exit == Vector2(-3850, -615)
		and original.terrain.size() == 13 and original.terrain_polygons.size() == 20
		and original.dynamic_blocks.size() == 4 and original.mob_spots.size() == 17,
		"Substructure has the baseline sections and mirrored doors"):
		return false
	var polygon: PackedVector2Array = original.terrain_polygons[1]
	var mirrored: PackedVector2Array = reflected.terrain_polygons[1]
	return _expect(polygon[0] * Vector2(-1, 1) == mirrored[-1]
		and original.boosts[0][0] == Vector2(-2175, 1035) and reflected.boosts[0][0] == Vector2(2175, 1035),
		"The entrance slope and boost pad both face the mirror side")


# 用游戏的正式开局逻辑启动固定种子。角色经过首关出口后保留实际路线和装备。
func _play_map(seed_text: String, next_level: StringName, mirrored: bool) -> bool:
	seed(11)
	_game._start_campaign(seed_text)
	var route := _game._run_route
	if not _expect(route.levels[1] == &"substructure" and route.levels[2] == next_level
		and route.prefers_mirrored_levels == mirrored, "The text seed selects Substructure and a live next map"):
		return false
	var initial := _game._field_training
	initial.weapons.equip(&"nail gun")
	initial.player_health = 0.82
	initial.research_count = 3
	_game._player.respawn(_game._exit_position + Vector2(50, -75))
	for _step in 135:
		await physics_frame
		if _game._room_index == 1:
			break
	var field := _game._field_training
	if not _expect(_game._room_index == 1 and _game._room.title == "substructure"
		and _game._player.position == _game._room.spawn and _game._substructure_lasers != null
		and _game._boost_pads.size() == 2 and not field.heal_orbs.is_empty()
		and field.enemies.any(func(enemy: STARTER) -> bool: return enemy.is_boss)
		and field.weapons.gun == &"nail gun" and field.research_count == 3
		and is_equal_approx(field.player_health, 0.82), "The opening exit spawns the live room with the carried state"):
		return false
	if not await _fight_at_entry():
		return false
	if not mirrored and not await _check_laser_and_recovery():
		return false
	return await _walk_to_exit(next_level)


# 将本关实际生成的敌人移到入口交战位，以真实瞄准和钉弹碰撞完成击杀。
func _fight_at_entry() -> bool:
	var field := _game._field_training
	var player := _game._player
	var direction: float = _game._room.direction
	var walk_in := &"walk_right" if direction > 0 else &"walk_left"
	var enter_x := player.position.x
	Input.action_press(walk_in)
	for _step in 16:
		await physics_frame
	Input.action_release(walk_in)
	for _step in 18:
		await physics_frame
	if not _expect((player.position.x - enter_x) * direction > 45.0 and player.grounded,
		"Direction input moves the player across the real entrance surface"):
		return false
	var enemy: STARTER
	for candidate: STARTER in field.enemies:
		if not (candidate.is_boss or candidate.is_shield or candidate.shielded):
			enemy = candidate
			break
	if not _expect(enemy != null, "The seeded encounter includes a live normal enemy"):
		return false
	# 等物理引擎应用冻结状态，再移动测试目标。碰撞和受击逻辑继续生效。
	enemy.freeze = true
	await physics_frame
	enemy.position = player.look_origin() - Vector2(115 * direction, 0)
	await physics_frame
	await physics_frame
	var ammo_before := field.weapons.ammo
	Input.action_press(&"fire_gun")
	for _step in 120:
		if not is_instance_valid(enemy):
			break
		_game._cursor = root.get_canvas_transform() * enemy.position
		await physics_frame
	Input.action_release(&"fire_gun")
	return _expect(not is_instance_valid(enemy) and field.weapons.ammo < ammo_before,
		"The player's projectiles spend ammo and remove a real encounter enemy (player=%s, ammo=%s, enemy health=%s)" %
		[player.position, field.weapons.ammo, enemy.health if is_instance_valid(enemy) else 0.0])


# 入门激光先检测遮挡，再进入预警时段。掉落后使用常规正式关恢复流程。
func _check_laser_and_recovery() -> bool:
	var player := _game._player
	var field := _game._field_training
	var lasers := _game._substructure_lasers
	player.respawn(Vector2(-3565, -783))
	var cover := field._spawn_block(Vector2(-3565, -868), field._block_rectangle(Vector2(40, 25)))
	cover.freeze = true
	var health_before := field.player_health
	for _step in 5:
		await physics_frame
	if not _expect(lasers._remaining[7] == 0 and lasers._ends[7].y < -870,
		"A movable block shields the player from the entrance scanner"):
		return false
	field._discard_block(cover, player)
	for _step in 25:
		await physics_frame
	if not _expect(lasers._remaining[7] > 630 and field.player_health == health_before,
		"The uncovered scanner warns before causing damage"):
		return false
	for _step in 65:
		await physics_frame
		if field.player_health < health_before:
			break
	if not _expect(is_equal_approx(field.player_health, health_before - 0.06) and field._hurt_cooldown >= 90,
		"The active beam applies depth-scaled damage and grants collision immunity"):
		return false
	player.respawn(Vector2(-2175, 830))
	for _step in 50:
		await physics_frame
		if player.motion.y < -45.0:
			break
	if not _expect(is_equal_approx(player.motion.y, -1.21 * sqrt(1750.0)), "The real pad launches upwards"):
		return false
	player.respawn(Vector2(0, 6100))
	for _step in 2:
		await physics_frame
	return _expect(player.position.distance_to(_game._room.spawn) < 70.0,
		"Falling below the map restores the entrance (player=%s, spawn=%s)" % [player.position, _game._room.spawn])


# 站在原有出口平台外段。最后一段由实际方向输入和出口充能触发路线换关。
func _walk_to_exit(next_level: StringName) -> bool:
	var route := _game._run_route
	var field := _game._field_training
	var lasers := _game._substructure_lasers
	var player := _game._player
	var direction: float = _game._room.direction
	var center := _game._exit_position + Vector2(50, -58)
	var ammo := field.weapons.ammo
	var health := field.player_health
	player.respawn(center - Vector2(120 * direction, 0))
	var move := &"walk_right" if direction > 0 else &"walk_left"
	Input.action_press(move)
	for _step in 90:
		await physics_frame
		if absf(player.position.x - center.x) < 20.0:
			break
	Input.action_release(move)
	if not _expect(absf(player.position.x - center.x) < 20.0 and player.grounded,
		"The player walks into the grounded exit from outside its trigger"):
		return false
	for _step in 140:
		await physics_frame
		if _game._room_index == 2:
			break
	await process_frame
	var following := _game._field_training
	return _expect(_game._room_index == 2 and _game._room.title == next_level and _game._run_route == route
		and not is_instance_valid(lasers) and following.weapons.gun == &"nail gun" and following.weapons.ammo == ammo
		and is_equal_approx(following.player_health, health) and following.research_count == 3,
		"The exit loads the next seeded room, clears lasers and preserves remaining ammo, health and research")


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
