extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const ORB := preload("res://game/levels/objects/heal_orb.gd")

var _game: GAME
var _settings_path: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(59321)
	root.size = Vector2i(960, 540)
	_game = SCENE.instantiate() as GAME
	_settings_path = "user://initial-room-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	_game._settings_path = _settings_path
	root.add_child(_game)
	await process_frame
	await process_frame
	_click(_game._title._start.get_global_rect().get_center())
	var player := _game._player
	if not _expect(_game._initial_room != null and not _game._title.visible and player.position == Vector2(460, -100)
		and _game._run_route.levels.front() == &"initial" and _game._run_route.levels.size() == 14,
		"The real title button starts a fresh regular route in initial"):
		return
	if not _expect(_game._exit_position == Vector2(2800, -325) and _game._exit_ripple.rest_outline[0].y == -300.0
		and _game._terrain.get_child_count() == 23 and _game._field_training.player_health == 0.25,
		"The original terrain, exit shelf and starting health are present"):
		return
	var blocks := _game._field_training._blocks
	if not _expect(blocks.size() == 3 and blocks[0].bounds().is_equal_approx(Rect2(2425, -120, 70, 50))
		and blocks[1].bounds().is_equal_approx(Rect2(2400, -100, 100, 60))
		and blocks[2].bounds().is_equal_approx(Rect2(2500, -150, 100, 130)),
		"The three exit step blocks use the original coordinates and dimensions"):
		return
	if not _expect(_game._zoom_scale == 1000.0 and _game._initial_room._detached.count(1) == 0,
		"The camera starts zoomed in and all five cables are attached"):
		return
	Input.action_press(&"walk_right")
	var previous := 0
	for _tick in 330:
		await physics_frame
		var detached := _game._initial_room._detached.count(1)
		if detached > previous:
			if not _expect(player.position.x > _game.INITIAL_ROOM.CABLE_BREAK_X[detached - 1],
				"The cable detaches only after crossing its original threshold"):
				return
			previous = detached
		if detached == 5:
			break
	Input.action_release(&"walk_right")
	if not _expect(previous == 5 and is_equal_approx(_game._zoom_scale, 1600.0),
		"Normal movement releases all five cables and the camera reaches the original target scale"):
		return
	if not _expect(_game._field_training.difficulty_orb == null,
		"Breaking the head cable removes the unused difficulty orb"):
		return
	root.push_input(_escape_press(), true)
	if not _expect(_game._title.visible and _game._run_route == null and _game._initial_room == null,
		"Returning to the title discards the opening room and route"):
		return
	_click(root.get_visible_rect().get_center())
	if not _expect(_game._initial_room != null and _game._initial_room._detached.count(1) == 0,
		"The central splash also starts a fresh regular run"):
		return
	if not await _check_supply():
		return
	if not await _walk_to_supply():
		return
	if not await _check_cancel_after_training():
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_settings_path))
	print("Initial room passed: title entries, route, terrain, cables, zoom, falling supply, draft, research and cancel.")
	quit()


func _check_supply() -> bool:
	var room := _game._field_training
	var player := _game._player
	var spawned: Array[Vector2] = []
	room.child_entered_tree.connect(func(child: Node) -> void:
		if child is ORB:
			spawned.append(child.position))
	for _tick in 10:
		await physics_frame
	if not _expect(spawned.is_empty(), "Starting supply waits for the opening ticks"):
		return false
	for _tick in 3:
		if room.weapon_orb != null:
			break
		await physics_frame
	if not _expect(room._opening_ticks == 11 and spawned.size() == 7
		and spawned[0].x >= 2085.0 and spawned[0].x <= 2105.0 and spawned[0].y == -2200.0
		and spawned.slice(1) == [Vector2(2095, -2300), Vector2(2095, -2100), Vector2(2095, -2400),
			Vector2(2095, -2550), Vector2(2095, -2120), Vector2(2095, -2060)]
		and room.heal_orbs.size() == 3 and room.ammo_orbs.size() == 1
		and room.research_orbs.size() == 2 and is_equal_approx(room.heal_orbs[0].radius, sqrt(0.35) * 40.0),
		"The default starting supply spawns on step 11 in the original order and positions"):
		return false
	player.respawn(Vector2(2095.0, -80.0))
	for _tick in 27:
		await physics_frame
	# 将不同类型的真实补给放到力场可达处，逐项验证拾取效果。
	var ammo := room.ammo_orbs[0]
	_place_in_reach(ammo, 35.0)
	var heal := room.heal_orbs[0]
	_place_in_reach(heal, -35.0)
	await _aim_at(heal.position)
	Input.action_press(&"field")
	await physics_frame
	if not _expect(is_equal_approx(room.player_health, 0.60) and room.ammo_orbs.size() == 1,
		"The first eligible orb is collected on its own, restoring 0.35 health"):
		return false
	for _tick in 4:
		if room.ammo_orbs.is_empty():
			break
		await physics_frame
	Input.action_release(&"field")
	if not _expect(room.ammo_orbs.is_empty() and room.weapons.ammo == 0, "Ammo without a gun is consumed without granting rounds"):
		return false
	var research := room.research_orbs[0]
	_place_in_reach(research, 35.0)
	await _collect(research.position)
	if not _expect(room.research_count == 1, "A research orb grants one reroll"):
		return false
	_place_in_reach(room.weapon_orb, 35.0)
	await _collect(room.weapon_orb.position)
	if not _expect(paused and _game._gun_draft.visible and room.weapon_choices.size() == 2,
		"The weapon orb pauses the opening room and offers two choices"):
		return false
	var first_offer := room.weapon_choices.duplicate()
	var actions := _game._gun_cards.get_child(0) as HBoxContainer
	var reroll := actions.get_child(0) as Button
	root.push_input(_escape_press(), true)
	if not _expect(actions.get_child_count() == 1 and paused and room.weapon_choices == first_offer,
		"The first unarmed run hides cancel and Escape leaves the draft open"):
		return false
	for _tick in 15:
		await process_frame
	_click(reroll.get_global_rect().get_center())
	if not _expect(paused and room.research_count == 0 and room.weapon_choices.size() == 2
		and not room.weapon_choices.any(func(gun: StringName) -> bool: return gun in first_offer),
		"Research replaces both offers and consumes one reroll"):
		return false
	var selected: StringName = room.weapon_choices[0]
	var cards := _game._gun_cards.get_child(1) as HBoxContainer
	for _tick in 15:
		await process_frame
	_click((cards.get_child(0) as Button).get_global_rect().get_center())
	if not _expect(not paused and room.weapon_orb == null and room.weapons.gun == selected and room.weapons.ammo != 0,
		"Selecting a card equips and loads the first weapon"):
		return false
	room.weapons.ammo = 0
	await physics_frame
	await physics_frame
	return _expect(room.ammo_orbs.is_empty(), "The opening room does not generate tutorial refill ammo")


func _place_in_reach(orb: ORB, offset: float) -> void:
	orb.freeze = true
	orb.position = _game._player.look_origin() + Vector2(offset, 0)


func _walk_to_supply() -> bool:
	_game._start_campaign("4")
	var room := _game._field_training
	var player := _game._player
	var first_recovery_tick := 300 + (30 - (_game._simulation_tick + 300) % 30)
	for _tick in 15:
		await physics_frame
	var ammo := room.ammo_orbs[0]
	# 模拟一颗球在屋顶上卡住。武器球保留其实际下落轨迹。
	ammo.relocate(Vector2(1000, -2840))
	Input.action_press(&"walk_right")
	for _tick in 400:
		if player.position.x >= 2000.0:
			break
		await physics_frame
	Input.action_release(&"walk_right")
	if not _expect(player.position.x >= 2000.0 and room.weapon_orb != null, "Walk from the starting platform to the intact supply"):
		return false
	for _tick in range(room._opening_ticks, first_recovery_tick - 1):
		await physics_frame
	if not _expect(ammo.position.y < -1000.0,
		"Stalled supply stays above the roof until the recovery check, step %d at %s" % [room._opening_ticks, ammo.position]):
		return false
	for _tick in range(room._opening_ticks, first_recovery_tick + 2):
		await physics_frame
	if not _expect(ammo.position.x >= 2075.0 and ammo.position.x <= 2125.0 and ammo.position.y >= -900.0
		and ammo.position.y <= -790.0,
		"The next tube check moves stalled supply below the roof"):
		return false
	Input.action_press(&"field")
	for _tick in 180:
		if _game._gun_draft.visible:
			break
		await _aim_at(room.weapon_orb.position)
	Input.action_release(&"field")
	if not _expect(paused and _game._gun_draft.visible and room.weapon_orb == null,
		"Normal movement and field input collect a gun that fell through the opening tube"):
		return false
	# 对照原版种子流，将抽取范围限制为当前已实现的武器。
	if not _expect(room.weapon_choices == [&"shotgun", &"super balls"],
		"The first draw uses the source random stream with the available weapon pool"):
		return false
	for _tick in 15:
		await process_frame
	var cards := _game._gun_cards.get_child(1) as HBoxContainer
	_click((cards.get_child(1) as Button).get_global_rect().get_center())
	if not _expect(room.weapons.gun == &"super balls" and room.weapons.ammo == 90 and not paused,
		"The first weapon is equipped with 22 ammo packs"):
		return false
	_place_in_reach(ammo, -30.0)
	await _collect(ammo.position)
	return _expect(room.ammo_orbs.is_empty() and room.weapons.ammo > 90 and room.weapons.ammo <= 99,
		"An equipped gun receives rounds from the original ammo supply")


func _check_cancel_after_training() -> bool:
	_game._load_room(_game.TUTORIAL.CROUCH_INDEX)
	_game._start_campaign("1")
	var room := _game._field_training
	for _tick in 25:
		await physics_frame
	_place_in_reach(room.weapon_orb, 35.0)
	await _collect(room.weapon_orb.position)
	for _tick in 15:
		await process_frame
	var actions := _game._gun_cards.get_child(0) as HBoxContainer
	if not _expect(paused and actions.get_child_count() == 2,
		"After entering Crouch, the unarmed opening draft offers cancel beside research"):
		return false
	var research := actions.get_child(0) as Button
	var cancel := actions.get_child(1) as Button
	if not _expect(research.disabled and cancel.text == "cancel", "The two draft actions have independent availability"):
		return false
	_click(research.get_global_rect().get_center())
	if not _expect(paused and room.research_count == 0, "Exhausted research cannot reroll"):
		return false
	_click(cancel.get_global_rect().get_center())
	for _tick in 3:
		await physics_frame
	return _expect(not paused and not _game._gun_draft.visible and room.weapon_choices.is_empty()
		and room.weapons.gun == &"" and room.weapon_orb == null,
		"Cancel resumes the opening room without a weapon or a replacement orb")


func _collect(at: Vector2) -> void:
	Input.action_press(&"field")
	await _aim_at(at)
	for _tick in 3:
		await physics_frame
	Input.action_release(&"field")
	await physics_frame


func _aim_at(at: Vector2) -> void:
	var aim := InputEventMouseMotion.new()
	aim.position = root.get_canvas_transform() * at
	root.push_input(aim, true)
	await physics_frame


func _click(at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _escape_press() -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	return event


func _expect(condition: bool, description: String) -> bool:
	if not condition:
		if FileAccess.file_exists(_settings_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(_settings_path))
		push_error(description)
		quit(1)
	return condition
