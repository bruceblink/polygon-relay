extends SceneTree

const GAME := preload("res://main.gd")
const SCENE := preload("res://main.tscn")

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(59)
	root.size = Vector2i(960, 540)
	_game = SCENE.instantiate() as GAME
	_game._settings_path = "user://skyscrapers-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(_game)
	if not await _check_opening_choice() or not await _check_mirrored_transition():
		quit(1)
		return
	print("Skyscrapers passed: opening choice, seeded transition, mirrored geometry, carryover, boost and fall recovery.")
	quit()


func _check_opening_choice() -> bool:
	_game._start_campaign("59")
	await _charge_initial_exit()
	if not _expect(_game._opening_exit.visible and paused, "The first unarmed exit pauses for a choice"):
		return false
	await process_frame
	_click_choice(0)
	if not _expect(_game._run_route == null and _game._room.title == "Walk" and not paused,
		"The training card starts the first tutorial"):
		return false
	_game._start_campaign("59")
	await _charge_initial_exit()
	if not _expect(_game._opening_exit.visible and paused, "A player who has only entered Walk still sees the choice"):
		return false
	await process_frame
	_click_choice(1)
	if not _expect(_game._room_index == 1 and _game._room.title == "skyscrapers" and not paused
		and _game._initial_room == null and _game._room.spawn == Vector2(-50, -60)
		and _game._exit_position == Vector2(1500, -1865) and _game._terrain.get_child_count() == 22
		and _game._field_training.weapon_orb.position == Vector2(2625, -1525),
		"Play loads the regular level and gives an unarmed player a weapon orb"):
		return false
	await physics_frame
	if not await _check_launch(Vector2(525, -110), Vector2(0, -43.62717)):
		return false
	_game._player.respawn(Vector2(525, -110))
	Input.action_press(&"crouch")
	for _tick in 30:
		await physics_frame
	Input.action_release(&"crouch")
	if not _expect(_game._player.grounded and _game._player.position.y > -110.0,
		"Holding down allows standing on the vertical pad without launching"):
		return false
	if not await _check_launch(Vector2(525, -163), Vector2(0, -15), 34.0):
		return false
	return await _check_launch(Vector2(4700, -120), Vector2(-6.76567, -44.76568))


func _check_mirrored_transition() -> bool:
	_game._start_campaign("1")
	var route := _game._run_route
	var old_room := _game._field_training
	old_room.player_health = 0.68
	old_room.field.energy = 0.25
	old_room.research_count = 4
	old_room.weapons.equip(&"shotgun")
	old_room.weapons.ammo = 7
	var block := old_room._blocks[0]
	var block_mass := block.mass
	old_room.field.restore_held_block(block, _game._player)
	await _charge_initial_exit()
	var room := _game._field_training
	if not _expect(_game._room_index == 1 and _game._room.title == "skyscrapers" and not paused
		and not _game._opening_exit.visible and _game._run_route == route
		and _game._room.spawn == Vector2(50, -60) and _game._exit_position == Vector2(-1600, -1865)
		and _game._terrain.get_child_count() == 22 and _game._room.terrain[0] == Rect2(0, -20, 100, 20)
		and _game._boost_pads[0].position == Vector2(-525, 35)
		and _game._boost_pads[1].position == Vector2(-4700, 23),
		"An armed player advances directly to the mirrored map on the same route"):
		return false
	if not _expect(room != old_room and not is_instance_valid(old_room)
		and is_equal_approx(room.player_health, 0.68) and is_equal_approx(room.field.energy, 0.25)
		and room.research_count == 4 and room.weapons.gun == &"shotgun" and room.weapons.ammo == 7
		and room.field.holding and is_equal_approx(room.field.target.mass, block_mass)
		and room.weapon_orb == null and room.ammo_orbs.any(func(orb: RigidBody2D) -> bool:
			return orb.position.distance_to(Vector2(-2603, -1575)) < 10.0),
		"The next map keeps the loadout, carried block and resources, and supplies ammo to an armed player"):
		return false
	if not await _check_launch(Vector2(-4700, -120), Vector2(6.76567, -44.76568)):
		return false
	_game._player.respawn(Vector2(150, 6060))
	await physics_frame
	await physics_frame
	if not _expect(_game._player.position.distance_to(Vector2(0, -3040)) < 55.0,
		"Falling past the map returns the player to the sky above the entrance"):
		return false
	_game._player.respawn(_game._exit_position + Vector2(50, -75))
	for _tick in 125:
		await physics_frame
		if _game._campaign_notice.visible:
			break
	return _expect(_game._room_index == 1 and _game._run_route == route and _game._campaign_notice.visible
		and route.levels[2] in _game._campaign_notice.text,
		"An unavailable destination is identified without changing the current room or route")


func _charge_initial_exit() -> void:
	_game._player.respawn(_game._exit_position + Vector2(50, -75))
	for _tick in 125:
		await physics_frame
		if _game._opening_exit.visible or _game._room_index != 0:
			return


func _check_launch(at: Vector2, expected: Vector2, falling_speed := 0.0) -> bool:
	_game._player.respawn(at)
	_game._player.motion.y = falling_speed
	for _tick in 45:
		await physics_frame
		var motion := _game._player.motion
		if absf(motion.y - expected.y) < 0.001:
			var tolerance := 1.25 if is_zero_approx(expected.x) else 0.001
			if absf(motion.x - expected.x) <= tolerance:
				return true
	return _expect(false, "The boost at %s launches with velocity %s" % [at, expected])


func _click_choice(index: int) -> void:
	var button := _game._opening_exit_cards.get_child(index) as Button
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = button.get_global_rect().get_center()
		root.push_input(event)


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
