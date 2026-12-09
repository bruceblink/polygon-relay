extends SceneTree

# 固定关内观察点验证实际正式路线、下降管、污水和换关；
# 首关至 Sewers 和 Sewers 出口使用原充能逻辑，不是出生点完整通关证据。
const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const ROUTE := preload("res://game/campaign/run_route.gd")
const ROTOR := preload("res://game/levels/mechanisms/pinned_rotor.gd")

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not await _play("62", false, &"satellite") or not await _play("122", true, &"skyscrapers"):
		quit(1)
		return
	print("Sewers campaign passed: seeded forward and mirrored entry, six live rotors, descent, sewage, pause, supply, exit, carryover and teardown.")
	quit()


func _play(seed_text: String, mirrored: bool, next_level: StringName) -> bool:
	seed(seed_text.to_int())
	var expected := ROUTE.new(seed_text, 0.12)
	if not _expect(expected.levels[1] == &"sewers" and expected.levels[2] == next_level
		and expected.prefers_mirrored_levels == mirrored, "The fixed route enters the required Sewers orientation"):
		return false
	_game = SCENE.instantiate() as GAME
	_game._settings_path = "user://sewers-%s-%d-%d.cfg" % [seed_text, OS.get_process_id(), Time.get_ticks_usec()]
	root.size = Vector2i(960, 540)
	root.add_child(_game)
	await process_frame
	seed(seed_text.to_int())
	_game._start_campaign(seed_text)
	var route := _game._run_route
	var field := _game._field_training
	field.player_health = 0.81
	field.field.energy = 0.65
	field.research_count = 3
	field.weapons.equip(&"nail gun")
	field.weapons.ammo = 27
	if not await _use_exit(1):
		return false
	field = _game._field_training
	if not _expect(_game._room.title == "sewers" and _game._run_route == route
		and _game._room.direction == (-1.0 if mirrored else 1.0)
		and _game._player.position == _game._room.spawn
		and _game._pinned_rotors.size() == 6 and is_instance_valid(_game._sewage)
		and _game._sewage.liquid_height == 150.0
		and field.research_orbs.size() == 1 and not field.ammo_orbs.is_empty()
		and _game._room.encounter.size() > 0 and field.weapons.gun == &"nail gun"
		and field.weapons.ammo == 27 and field.research_count == 3
		and is_equal_approx(field.player_health, 0.81),
		"Real initial exit creates Sewers collision, mechanisms, encounter and supplies without changing run state"):
		return false
	var direction := -1.0 if mirrored else 1.0
	var motor: ROTOR = _game._pinned_rotors[0]
	var mechanism := _game._sewage
	var start_angle := motor.body.rotation
	for _tick in 35:
		await physics_frame
	if not _expect((motor.body.rotation - start_angle) * direction > 0.015
		and mechanism._tick == _game._simulation_tick,
		"Main physics loop advances both rotor and sewage"):
		return false

	# 在固定污水观察点检验主循环真实耗能，不调用控制器的 advance。
	_game._player.respawn(Vector2(7350.0 * direction, 2810))
	field.field.energy = 0.8
	for _tick in 12:
		await physics_frame
	if not _expect(field.field.energy < 0.795 and field.player_health > 0.0,
		"Actual campaign liquid consumes energy: %s" % field.field.energy):
		return false
	_game._player.respawn(Vector2(6665.0 * direction, 2545))
	var prior_height := mechanism.liquid_height
	for _tick in 40:
		await physics_frame
		if mechanism.button_pressed:
			break
	if not _expect(mechanism.button_pressed and mechanism.liquid_height < prior_height,
		"The live player falls onto the actual pressure button"):
		return false

	# 真实暂停输入；机关不推进，恢复后继续。
	_pause_key()
	await physics_frame
	await physics_frame
	var paused_tick := _game._simulation_tick
	var paused_height := mechanism.liquid_height
	var paused_angle := motor.body.rotation
	for _tick in 8:
		await physics_frame
	if not _expect(paused and _game._is_paused and _game._simulation_tick == paused_tick
		and mechanism.liquid_height == paused_height and absf(motor.body.rotation - paused_angle) < 0.01,
		"Pause freezes the Sewers mechanism physics and liquid state"):
		return false
	_pause_key()
	await physics_frame
	await physics_frame
	if not _expect(not paused and _game._simulation_tick > paused_tick, "Resume restores the physics clock"):
		return false

	if not await _check_descent(direction):
		return false
	# 出界恢复与正式出口固定点是两个独立断言。
	_game._player.respawn(Vector2(0, 6150))
	for _tick in 3:
		await physics_frame
		if _game._player.position.distance_to(_game._room.spawn) < 20.0:
			break
	if not _expect(_game._player.position.distance_to(_game._room.spawn) < 20.0,
		"Falling outside Sewers recovers to the entrance"):
		return false

	# 在安全出口点保存真实跨关状态，携带一块正式地图生成的物理方块。
	var held := field._blocks[0]
	var held_mass := held.mass
	field.field.restore_held_block(held, _game._player)
	var health := field.player_health
	var ammo := field.weapons.ammo
	var research := field.research_count
	var energy := field.field.energy
	if not await _use_exit(2):
		return false
	var following := _game._field_training
	if not _expect(_game._room.title == next_level and _game._run_route == route
		and _game._pinned_rotors.is_empty() and not is_instance_valid(_game._sewage)
		and is_equal_approx(following.player_health, health) and following.weapons.gun == &"nail gun"
		and following.weapons.ammo == ammo and following.research_count == research
		and absf(following.field.energy - energy) < 0.005 and following.field.holding
		and is_equal_approx(following.field.target.mass, held_mass),
		"Natural exit loads the next map, destroys mechanisms and preserves campaign state"):
		return false
	await process_frame
	if not _expect(not is_instance_valid(mechanism) and not is_instance_valid(motor),
		"No old sewage or rotor node survives the level change"):
		return false
	_game._show_title()
	if not _expect(_game._title.visible and _game._run_route == null and not paused,
		"Returning to title clears the active route"):
		return false
	_game.queue_free()
	await process_frame
	return true


# 从下降管入口观察点开始，只使用真实方向输入与重力，不改变机关角度或中途传送。
func _check_descent(direction: float) -> bool:
	var player := _game._player
	player.respawn(Vector2(2890.0 * direction, 250.0))
	var first: ROTOR = _game._pinned_rotors[2]
	var initial_angle := first.body.rotation
	var max_turn := 0.0
	var forward: StringName = &"walk_right" if direction > 0.0 else &"walk_left"
	var backward: StringName = &"walk_left" if direction > 0.0 else &"walk_right"
	for _tick in 360:
		var x := player.position.x * direction
		Input.action_release(forward)
		Input.action_release(backward)
		if x < 2850.0:
			Input.action_press(forward)
		elif x > 2940.0:
			Input.action_press(backward)
		await physics_frame
		max_turn = maxf(max_turn, absf(first.body.rotation - initial_angle))
		if player.position.y > 2000.0:
			break
	Input.action_release(forward)
	Input.action_release(backward)
	return _expect(player.position.y > 2000.0 and player.position.y < 2350.0
		and player.position.x * direction > 2600.0 and player.position.x * direction < 4000.0
		and max_turn > 0.04,
		"Player descends through the real pinned tube without teleporting: pos=%s first turn=%s"
		% [player.position, max_turn])


func _pause_key() -> void:
	var event := InputEventAction.new()
	event.action = &"pause_game"
	event.pressed = true
	root.push_input(event, true)


func _use_exit(index: int) -> bool:
	_game._player.respawn(_game._exit_position + Vector2(50, -75))
	for _tick in 180:
		await physics_frame
		if _game._room_index == index:
			break
	return _expect(_game._room_index == index and not _game._campaign_notice.visible,
		"The actual exit charge transitions to index %d: room=%s position=%s"
		% [index, _game._room.title, _game._player.position])


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
