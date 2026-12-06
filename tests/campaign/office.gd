extends SceneTree

# Office 验收覆盖原版几何、真实开局与出口、镜像、敌人击杀、压力板门和跨关状态。
const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const MAP := preload("res://game/levels/campaign/office.gd")
const ROUTE := preload("res://game/campaign/run_route.gd")
const SKYSCRAPERS := preload("res://game/levels/campaign/skyscrapers.gd")
const ENEMY := preload("res://game/combat/enemies/starter_enemy.gd")

var _game: GAME
var _settings_path := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_settings_path = "user://office-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	if not _check_layout():
		quit(1)
		return
	if not await _play_seed("46", false) or not await _play_seed("1134", true):
		_remove_settings_file()
		quit(1)
		return
	_remove_settings_file()
	print("Office passed: source geometry, forward and seed 1134 mirror entry, real enemy kill, button door, exit and carryover.")
	quit()


func _check_layout() -> bool:
	var forward := MAP.room(false, false)
	var reverse := MAP.room(true, false)
	var mirrored := MAP.room(false, true)
	var mirrored_reverse := MAP.room(true, true)
	if not _expect(forward.terrain.size() == 44 and forward.dynamic_blocks.size() == 9
		and forward.spawn == Vector2(1200, -1550) and forward.exit == Vector2(3088, -620)
		and reverse.spawn == Vector2(3137, -650) and reverse.exit == Vector2(1375, -1520)
		and mirrored.spawn == Vector2(-1200, -1550) and mirrored.exit == Vector2(-3188, -620)
		and mirrored_reverse.spawn == Vector2(-3137, -650) and mirrored_reverse.exit == Vector2(-1475, -1520),
		"Office keeps its endpoints in forward, reverse and mirrored layouts"):
		return false
	if not _expect(forward.button == Vector2(525, 0) and reverse.button == Vector2(3800, 0)
		and mirrored.button == Vector2(-651, 0) and mirrored_reverse.button == Vector2(-3926, 0)
		and forward.field_puzzle.door == Rect2(1362, -400, 25, 400)
		and forward.field_puzzle.door_travel == 355.0 and forward.field_puzzle.door_step == 1.5,
		"The button and source sliding-door parameters are declared"):
		return false
	# 补给点使用地图坐标，进入镜像关时也需随地形翻转。
	if not _expect(forward.starting_supply == Vector2(-525, -700)
		and mirrored.starting_supply == Vector2(525, -700),
		"Office places the starting supply on the corresponding side of the mirrored terrain"):
		return false
	for index in forward.terrain.size():
		var rect: Rect2 = forward.terrain[index]
		if not _expect(mirrored.terrain[index] == Rect2(-rect.end.x, rect.position.y, rect.size.x, rect.size.y),
			"Office collision rectangle %d mirrors with unchanged dimensions" % index):
			return false
	return true


func _play_seed(seed_text: String, mirrored: bool) -> bool:
	seed(11)
	_game = SCENE.instantiate() as GAME
	_game._settings_path = _settings_path
	root.add_child(_game)
	await process_frame
	if not _expect(_game._title.visible and _game._room_index == -1,
		"The title is visible before the seeded run starts"):
		return false
	_game._start_campaign(seed_text)
	var route := _game._run_route
	if not _expect(route.prefers_mirrored_levels == mirrored and route.levels[1] == &"office"
		and route.levels[2] == &"skyscrapers", "Seed %s selects Office then Skyscrapers" % seed_text):
		return false
	_game._field_training.player_health = 0.72
	_game._field_training.weapons.equip(&"shotgun")
	_game._field_training.weapons.ammo = 7
	if not await _reach_index(1):
		return false
	if not _expect(_game._room.title == "office"
		and _game._run_route == route and _game._player.position == _game._room.spawn
		and _game._field_training.weapons.gun == &"shotgun" and _game._field_training.weapons.ammo == 7,
		"The formal opening exit loads Office and carries the starting kit"):
		return false
	if not await _move_and_kill(mirrored) or not await _press_button_and_exit():
		return false
	if not _expect(_game._room.title == "skyscrapers" and _game._run_route == route
		and _game._room.spawn == SKYSCRAPERS.room(mirrored).spawn
		and _game._field_training.weapons.gun == &"shotgun" and _game._field_training.weapons.ammo == 6
		and is_equal_approx(_game._field_training.player_health, 0.72)
		and _game._field_training.research_count == 4,
		"Walking through Office exit loads Skyscrapers and preserves run state"):
		return false
	_game._show_title()
	if not _expect(_game._title.visible and _game._run_route == null and _game._room_index == -1,
		"Returning to title closes the active campaign"):
		return false
	_game.queue_free()
	await process_frame
	return true


func _move_and_kill(mirrored: bool) -> bool:
	var field := _game._field_training
	var player := _game._player
	var direction := -1.0 if mirrored else 1.0
	player.respawn(Vector2(1000.0 * direction, -75.0))
	await _ticks(3)
	var start := player.position
	var move := &"walk_right" if direction > 0.0 else &"walk_left"
	Input.action_press(move)
	for _tick in 16:
		await physics_frame
	Input.action_release(move)
	for _tick in 18:
		await physics_frame
	if not _expect((player.position.x - start.x) * direction > 45.0 and player.grounded,
		"Direction input moves the player on the real Office ground floor"):
		return false
	var enemy: ENEMY
	for candidate: ENEMY in field.enemies:
		if not candidate.is_boss and not candidate.is_shield and not candidate.shielded:
			enemy = candidate
			break
	if not _expect(enemy != null, "The Office encounter contains a live standard enemy"):
		return false
	enemy.freeze = true
	await physics_frame
	enemy.position = player.look_origin() + Vector2(115.0 * direction, -5.0)
	enemy.linear_velocity = Vector2.ZERO
	await physics_frame
	await physics_frame
	_game._player.respawn(player.position)
	_game._camera.position = player.position
	_game._camera.force_update_scroll()
	_game._cursor = root.get_canvas_transform() * enemy.position
	var ammo_before: int = field.weapons.ammo
	Input.action_press(&"fire_gun")
	for _tick in 180:
		if not is_instance_valid(enemy):
			break
		_game._cursor = root.get_canvas_transform() * enemy.position
		await physics_frame
	Input.action_release(&"fire_gun")
	if not _expect(not is_instance_valid(enemy) and field.weapons.ammo < ammo_before,
		"Aimed shots spend ammunition and remove an enemy through real physics"):
		return false
	field.player_health = 0.72
	field.field.energy = 0.35
	field.research_count = 4
	return true


func _press_button_and_exit() -> bool:
	var field := _game._field_training
	var player := _game._player
	var room: Dictionary = _game._room
	var block := field._blocks[0]
	block.freeze = false
	block.position = Vector2(room.button.x + 65.0, -90.0)
	block.linear_velocity = Vector2.ZERO
	player.respawn(Vector2(room.button.x + 65.0, -330.0))
	var door_target: float = room.field_puzzle.door.get_center().y - room.field_puzzle.door_travel
	for _tick in 300:
		if not field.block_on_button:
			await physics_frame
			continue
		if is_equal_approx(field.door.position.y, door_target):
			break
		await physics_frame
	if not _expect(field.block_on_button and is_equal_approx(field.door.position.y, door_target),
		"A falling block presses the real button and opens the door to its configured position"):
		return false
	var staging: Vector2 = room.exit + Vector2(140.0, -75.0)
	player.respawn(staging)
	Input.action_press(&"walk_left")
	for _tick in 350:
		if _game._room_index == 2:
			break
		await physics_frame
	Input.action_release(&"walk_left")
	return _expect(_game._room_index == 2,
		"Movement and natural exit charging load the next campaign map")


func _reach_index(index: int) -> bool:
	_game._player.respawn(_game._exit_position + Vector2(50.0, -75.0))
	for _tick in 150:
		if _game._room_index == index:
			return true
		await physics_frame
	return _expect(false, "A real exit reaches campaign map index %d" % index)


func _ticks(count: int) -> void:
	for _tick in count:
		await physics_frame


func _remove_settings_file() -> void:
	var absolute := ProjectSettings.globalize_path(_settings_path)
	if FileAccess.file_exists(absolute):
		DirAccess.remove_absolute(absolute)


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
