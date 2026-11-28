extends SceneTree

const GAME := preload("res://main.gd")
const SCENE := preload("res://main.tscn")

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(960, 540)
	_game = SCENE.instantiate() as GAME
	root.add_child(_game)
	await process_frame
	await process_frame
	_click(_game._title._start.get_global_rect().get_center())
	var player := _game._player
	if not _expect(_game._initial_room != null and not _game._title.visible and player.position == Vector2(460, -100)
		and _game._run_route.levels.front() == &"initial" and _game._run_route.levels.size() == 14,
		"The real title button starts a fresh regular route in initial"):
		return
	if not _expect(_game._exit_position == Vector2(2800, -325) and _game._exit_outline[0].y == -300.0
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
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape, true)
	if not _expect(_game._title.visible and _game._run_route == null and _game._initial_room == null,
		"Returning to the title discards the opening room and route"):
		return
	_click(root.get_visible_rect().get_center())
	if not _expect(_game._initial_room != null and _game._initial_room._detached.count(1) == 0,
		"The central splash also starts a fresh regular run"):
		return
	print("Initial room passed: title entries, fresh route, terrain, blocks, cable thresholds and zoom.")
	quit()


func _click(at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _expect(condition: bool, description: String) -> bool:
	if not condition:
		push_error(description)
		quit(1)
	return condition
