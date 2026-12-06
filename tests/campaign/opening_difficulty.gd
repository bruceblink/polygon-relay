extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const DIFFICULTY := preload("res://game/campaign/difficulty_options.gd")
const HIGHER_DIFFICULTY: Array[StringName] = [
	&"isHalfDamage", &"isDoubleDamageTaken", &"isMobTier23", &"isSecondBoss", &"isFewerResearch",
]

var _game: GAME
var _test_settings_path: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(893)
	root.size = Vector2i(960, 540)
	_test_settings_path = "user://difficulty-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	_game = SCENE.instantiate() as GAME
	_game._settings_path = _test_settings_path
	root.add_child(_game)
	_game._start_campaign("1")
	var room := _game._field_training
	if not _expect(room.difficulty_orb.position == Vector2(-60, -950)
		and is_equal_approx(room.difficulty_orb.radius, 80.0 / 2.0 ** 1.5),
		"The difficulty orb spawns at the original location with its mode-scaled radius"):
		return
	if not await _collect_difficulty():
		return
	var existing := room._power_ups.duplicate()
	var menu := _game._difficulty_menu
	var confirm := _find_button(menu, "confirm difficulty parameters")
	if not _expect(root.get_visible_rect().encloses(menu._panel.get_global_rect()),
		"The panel fits the 960x540 window"):
		return
	_click(confirm)
	if not _expect(not paused and not menu.visible and room.difficulty_orb == null
		and room._power_ups == existing and not FileAccess.file_exists(_test_settings_path),
		"Confirming unchanged options consumes the orb and preserves the live supplies"):
		return

	_game._start_campaign("1")
	room = _game._field_training
	if not await _collect_difficulty():
		return
	_click(_find_button(menu, "cancel"))
	if not _expect(not paused and room.difficulty_orb != null,
		"Cancel returns to the game and restores the difficulty orb"):
		return
	if not await _collect_difficulty():
		return
	var second_boss: Button = menu._buttons[&"isSecondBoss"]
	var fewer_research: Button = menu._buttons[&"isFewerResearch"]
	if not _expect(fewer_research.disabled, "Optional choices start locked"):
		return
	_click(second_boss)
	if not _expect(second_boss.button_pressed and not fewer_research.disabled,
		"Clicking the fourth starting choice unlocks the optional choices"):
		return
	_click(fewer_research)
	if not _expect(fewer_research.button_pressed, "The optional choice becomes selected"):
		return
	if not await _check_scroll():
		return

	# 模拟已取得的装备与补给。重发只能更换房间里的球。
	room.player_health = 0.61
	room.weapons.equip(&"nail gun")
	room.weapons.ammo = 27
	room.research_count = 2
	existing = room._power_ups.duplicate()
	_game._settings_path = _test_settings_path.path_join("settings.cfg")
	_click(confirm)
	if not _expect(paused and menu.visible and _game._difficulty_options == DIFFICULTY.defaults()
		and room._power_ups == existing,
		"Save failure keeps the draft open and leaves the active run untouched"):
		return
	_game._settings_path = _test_settings_path
	_click(confirm)
	if not _expect(not paused and _game._difficulty_options == HIGHER_DIFFICULTY
		and room._power_ups.is_empty(), "Confirm saves the new options and clears live supplies"):
		return
	for _tick in 13:
		await physics_frame
	if not _expect(room.heal_orbs.size() == 2 and room.ammo_orbs.is_empty()
		and room.research_orbs.is_empty() and room.weapon_orb == null
		and room.player_health == 0.61 and room.weapons.gun == &"nail gun"
		and room.weapons.ammo == 27 and room.research_count == 2,
		"The new supply follows the saved difficulty and the existing loadout is retained"):
		return

	_game.free()
	_game = SCENE.instantiate() as GAME
	_game._settings_path = _test_settings_path
	root.add_child(_game)
	_game._start_campaign("1")
	if not _expect(_game._difficulty_options == HIGHER_DIFFICULTY
		and is_equal_approx(_game._field_training.difficulty_orb.radius, 80.0 / 3.0 ** 1.5),
		"A fresh main scene restores the choices before spawning the orb"):
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_test_settings_path))
	print("Opening difficulty passed: natural field pickup, pointer input, cancel, save failure, supply reset and restart.")
	quit()


func _collect_difficulty() -> bool:
	var player := _game._player
	# 用真实输入接近自然落下的球。避免移动过左让角色卡在边墙与球之间。
	Input.action_press(&"walk_left")
	Input.action_press(&"field")
	for _tick in 260:
		await physics_frame
		if player.position.x < 45.0:
			Input.action_release(&"walk_left")
		var orb := _game._field_training.difficulty_orb
		if orb == null:
			break
		var aim := InputEventMouseMotion.new()
		aim.position = root.get_canvas_transform() * orb.position
		root.push_input(aim, true)
	Input.action_release(&"walk_left")
	Input.action_release(&"field")
	await process_frame
	await process_frame
	return _expect(paused and _game._difficulty_menu.visible, "Natural field pickup opens the difficulty panel")


func _find_button(node: Node, label: String) -> Button:
	if node is Button and node.text == label:
		return node
	for child in node.get_children():
		var found := _find_button(child, label)
		if found != null:
			return found
	return null


func _check_scroll() -> bool:
	root.size = Vector2i(720, 450)
	await process_frame
	await process_frame
	var menu := _game._difficulty_menu
	var list := menu._scroll.get_global_rect()
	var last: Button = menu._buttons[&"isExtraDoubleDamageTaken"]
	if not _expect(root.get_visible_rect().encloses(menu._panel.get_global_rect())
		and menu._scroll.get_v_scroll_bar().visible and not list.encloses(last.get_global_rect()),
		"The smaller window keeps the confirmation and scrollbar in view"):
		return false
	for _step in 14:
		_mouse_button(list.get_center(), MOUSE_BUTTON_WHEEL_DOWN)
		await process_frame
	if not _expect(list.encloses(last.get_global_rect()), "Wheel input reaches the last option"):
		return false
	_click(last)
	if not _expect(last.button_pressed, "The last scrolled option can be selected"):
		return false
	_click(last)
	return _expect(not last.button_pressed, "The last scrolled option can be deselected")


func _click(button: Button) -> void:
	_mouse_button(button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)


func _mouse_button(at: Vector2, mouse_button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = mouse_button
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _expect(condition: bool, description: String) -> bool:
	if not condition:
		push_error(description)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_test_settings_path))
		quit(1)
	return condition
