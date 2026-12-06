extends SceneTree

# 固定正式路线种子。测试推进真实开局、地图、敌人、移动、出口充能和下一关。
const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const HIGHRISE := preload("res://game/levels/campaign/highrise.gd")
const BLOCK := preload("res://game/levels/objects/field_block.gd")
const ENEMY := preload("res://game/combat/enemies/starter_enemy.gd")
const HIGHRISE_INDEX := 1

var _game: GAME
var _impact_count := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _check_layout():
		quit(1)
		return
	if not await _play_seed("188", false) or not await _play_seed("652", true):
		quit(1)
		return
	print("Highrise passed: seeded entry, two moving elevators, real enemy kill, fall recovery and natural exit transitions.")
	quit()


func _check_layout() -> bool:
	var forward := HIGHRISE.room(false)
	var mirrored := HIGHRISE.room(true)
	return _expect(forward.spawn == Vector2(-300, -700) and mirrored.spawn == Vector2(300, -700)
		and forward.exit == Vector2(-4275, -2795) and mirrored.exit == Vector2(4175, -2795)
		and forward.terrain.size() == mirrored.terrain.size()
		and forward.terrain.has(Rect2(-2515, -2000, 180, 50))
		and mirrored.terrain.has(Rect2(2335, -2000, 180, 50))
		and forward.elevators.size() == 2 and mirrored.elevators.size() == 2
		and forward.boss_spots == [Vector2(-2400, -2650)]
		and forward.starting_supply == Vector2(-3906, -2467),
		"Highrise has mirrored entrance and exit, two lift routes, a boss point and starting supply")


# 固定全局随机数，使遭遇抽样和子弹散布可复验。
func _play_seed(seed_text: String, mirrored: bool) -> bool:
	seed(0)
	_game = SCENE.instantiate() as GAME
	_game._settings_path = "user://highrise-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(_game)
	_game._start_campaign(seed_text)
	if not await _enter_highrise(seed_text, mirrored) or not await _check_room_state():
		return false
	if not await _check_encounter_kill() or not await _check_fall_recovery():
		return false
	if not await _leave_highrise(mirrored):
		return false
	_game._show_title()
	var passed := _expect(_game._title.visible and _game._run_route == null and not paused,
		"Returning to title clears the completed segment and unpauses the game")
	_game.queue_free()
	await process_frame
	return passed


func _enter_highrise(seed_text: String, mirrored: bool) -> bool:
	var route := _game._run_route
	if not _expect(route.levels[HIGHRISE_INDEX] == &"highrise" and route.levels[2] == &"corridor"
		and route.prefers_mirrored_levels == mirrored,
		"The fixed seed %s selects %s Highrise as the first campaign map" %
		[seed_text, "mirrored" if mirrored else "forward"]):
		return false
	# 入口补给路段不用等待移动：以正式出口条件推进首关。
	_game._player.respawn(_game._exit_position + Vector2(50, -75))
	for _tick in 125:
		await physics_frame
		if _game._opening_exit.visible:
			(_game._opening_exit_cards.get_child(1) as Button).pressed.emit()
		if _game._room_index == HIGHRISE_INDEX:
			break
	return _expect(_game._room_index == HIGHRISE_INDEX and _game._room.title == "highrise"
		and not paused and _game._run_route == route, "The formal opening exit loads Highrise on the same route")


func _check_room_state() -> bool:
	var room := _game._room
	var field := _game._field_training
	if not _expect(_game._player.position == room.spawn and _game._terrain.get_child_count() == room.terrain.size()
		and _game._campaign_elevators.size() == 2 and field.weapons.gun == &""
		and is_equal_approx(field.player_health, 0.25) and field.research_orbs.size() == 1,
		"The loaded room creates its terrain, player, two lifts and campaign supply systems"):
		return false
	var first := _game._campaign_elevators[0]
	var second := _game._campaign_elevators[1]
	var first_spec: Array = room.elevators[0]
	var second_spec: Array = room.elevators[1]
	if not _expect(first.position == first_spec[0] and second.position == second_spec[0]
		and first._top_y == -1150.0 and second._top_y == -1740.0,
		"The two periodic lifts use the original lower and upper shaft coordinates"):
		return false
	for _tick in 180:
		await physics_frame
	if not _expect(first.position.y < -190 and second.position.y < -970,
		"Both lifts advance upward under the real room physics loop"):
		return false
	# 在首栋高楼的真实地面落地，再用方向输入沿地面行走。
	var start_x: float = -1000.0 * room.direction
	var move_left: bool = room.direction > 0.0
	_game._player.respawn(Vector2(start_x, -75.0))
	for _tick in 45:
		await physics_frame
	if not _expect(_game._player.grounded and absf(_game._player.position.y + 72.57) < 2.0,
		"The player lands on the Highrise ground floor before movement"):
		return false
	Input.action_press(&"walk_left" if move_left else &"walk_right")
	for _tick in 20:
		await physics_frame
	Input.action_release(&"walk_left" if move_left else &"walk_right")
	var moved: bool = _game._player.position.x < start_x if move_left else _game._player.position.x > start_x
	return _expect(moved and _game._field_training != null,
		"The player walks along the real Highrise ground floor")


func _check_encounter_kill() -> bool:
	var field := _game._field_training
	var enemy: ENEMY
	for candidate: ENEMY in field.enemies:
		if candidate.get_script() == ENEMY and not candidate.shielded:
			enemy = candidate
			break
	if not _expect(enemy != null, "The seeded Highrise encounter spawns an unshielded Starter"):
		return false
	_impact_count = 0
	var direction: float = _game._room.direction
	var player := _game._player
	player.respawn(Vector2(-1000.0 * direction, -75.0))
	for _tick in 45:
		await physics_frame
	if not _expect(player.grounded, "The player can aim from the ground floor"):
		return false
	# 在真实地面布置固定交战点。敌人保持原有碰撞、生命和死亡逻辑。
	enemy.freeze = true
	await physics_frame
	var enemy_at := player.look_origin() - Vector2(135.0 * direction, 0.0)
	enemy.position = enemy_at
	enemy.linear_velocity = Vector2.ZERO
	await physics_frame
	await physics_frame
	field.weapons.equip(&"nail gun")
	field.weapons.enemy_impact.connect(_on_enemy_impact)
	Input.action_press(&"fire_gun")
	for _tick in 240:
		if not is_instance_valid(enemy):
			break
		await _aim_at(enemy.position)
	Input.action_release(&"fire_gun")
	return _expect(_impact_count > 0 and not is_instance_valid(enemy) and field._blocks.any(
		func(block: BLOCK) -> bool: return block.position.distance_to(enemy_at) < 100.0),
		"Player-fired nails defeat the real encounter enemy and leave a movable remnant")


# 掉出地图边界后检查正式路线的高空返回点。
func _check_fall_recovery() -> bool:
	_game._player.respawn(Vector2(0, 6100))
	await physics_frame
	await physics_frame
	var expected: Vector2 = _game._room.spawn + Vector2(-50, -2980)
	return _expect(_game._player.position.distance_to(expected) < 5.0,
		"Falling out of Highrise returns the player above the entrance")


func _on_enemy_impact(_at: Vector2, _damage: float) -> void:
	_impact_count += 1


func _aim_at(world_position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_canvas_transform() * world_position
	get_root().push_input(event, true)
	await physics_frame


# 从真实出口平台外段走进出口，并检查装备、生命和搬运状态。
func _leave_highrise(mirrored: bool) -> bool:
	var old_route := _game._run_route
	var old_room := _game._field_training
	var held := old_room._blocks[0]
	var held_mass := held.mass
	old_room.field.restore_held_block(held, _game._player)
	old_room.player_health = 0.71
	old_room.field.energy = 0.42
	old_room.research_count = 3
	old_room.weapons.equip(&"shotgun")
	old_room.weapons.ammo = 5
	var exit_position := _game._exit_position
	var travel_direction := 1.0 if mirrored else -1.0
	var start := Vector2(exit_position.x - 150.0 * travel_direction, exit_position.y - 52.0)
	_game._player.respawn(start)
	Input.action_press(&"walk_right" if mirrored else &"walk_left")
	for _tick in 180:
		await physics_frame
		if absf(_game._player.position.x - (exit_position.x + 50.0)) < 70.0:
			break
	Input.action_release(&"walk_right" if mirrored else &"walk_left")
	if not _expect(absf(_game._player.position.x - (exit_position.x + 50.0)) < 70.0
		and _game._player.grounded, "Direction input reaches the %s exit platform" % ("mirrored" if mirrored else "forward")):
		return false
	for _tick in 180:
		await physics_frame
		if _game._room_index != HIGHRISE_INDEX:
			break
	return _expect(_game._room_index == 2 and _game._room.title == "corridor"
		and _game._run_route == old_route and not paused
		and is_equal_approx(_game._field_training.player_health, 0.71)
		and _game._field_training.field.energy >= 0.42
		and _game._field_training.research_count == 3
		and _game._field_training.weapons.gun == &"shotgun" and _game._field_training.weapons.ammo == 5
		and _game._field_training.field.holding
		and is_equal_approx(_game._field_training.field.target.mass, held_mass)
		and not is_instance_valid(old_room), "The exit charges naturally, loads Corridor and carries state")


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
