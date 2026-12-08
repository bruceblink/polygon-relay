extends SceneTree

# 首关端到端回归：从标题页出生点到正式路线的下一关，只使用玩家输入。
# 不移动角色、方块或补给到测试点，不直接触发换关。
const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const SEED_TEXT := "59"
const TAKEOFF_X := 2320.0
const SHELF_X := 2630.0
const EXIT_APPROACH_X := 2840.0

var _game: GAME
var _settings_path: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(960, 540)
	_game = SCENE.instantiate() as GAME
	_settings_path = "user://initial-input-traversal-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	_game._settings_path = _settings_path
	root.add_child(_game)
	await process_frame
	await process_frame

	# 仅替换标题入口的随机种子，仍通过真实按钮启动。
	_game._title.start_requested.disconnect(_game._start_campaign)
	_game._title.start_requested.connect(_start_seeded_campaign, CONNECT_ONE_SHOT)
	_click(_game._title._start.get_global_rect().get_center())
	if not _expect(_game._initial_room != null and _game._room_index == 0
		and _game._player.position == Vector2(460, -100)
		and _game._run_route != null and _game._run_route.levels[1] == &"skyscrapers",
		"Start enters initial at its actual spawn with seed 59"):
		return
	var route := _game._run_route
	var player := _game._player

	# 保持正常步行输入，经过开场线缆与补给竖井，抵达出口台阶前。
	Input.action_press(&"walk_right")
	for _tick in 600:
		await physics_frame
		if player.position.x >= TAKEOFF_X:
			break
	if not _expect(player.position.x >= TAKEOFF_X
		and _game._initial_room._detached.count(1) == 5,
		"Walk from spawn through the five cable thresholds to the exit approach"):
		return

	# 在保持向右输入时起跳，利用实际碰撞求解跨上出口台阶。
	Input.action_press(&"jump")
	for _tick in 180:
		await physics_frame
		if player.position.x >= SHELF_X and player.grounded and player.position.y < -300.0:
			break
	Input.action_release(&"jump")
	if not _expect(player.position.x >= SHELF_X and player.grounded and player.position.y < -300.0,
		"Normal jump input reaches the elevated exit shelf"):
		return

	# 接近出口后松开移动键，由共用出口检测和充能逻辑处理。
	for _tick in 180:
		if _game._opening_exit.visible or player.position.x >= EXIT_APPROACH_X:
			break
		await physics_frame
	Input.action_release(&"walk_right")
	for _tick in 180:
		if _game._opening_exit.visible:
			break
		await physics_frame
	if not _expect(_game._opening_exit.visible and paused
		and _game._room_index == 0 and _game._field_training.weapons.gun == &"",
		"An unarmed first run charges the actual exit and presents the training/play choice"):
		return

	var health := _game._field_training.player_health
	await process_frame
	var play := _game._opening_exit_cards.get_child(1) as Button
	if not _expect(play.text.begins_with("play"), "The play card is present"):
		return
	_click(play.get_global_rect().get_center())
	if not _expect(_game._room_index == 1 and _game._room.title == "skyscrapers"
		and _game._run_route == route and _game._initial_room == null and not paused
		and is_equal_approx(_game._field_training.player_health, health),
		"The actual play card advances to Skyscrapers and preserves the route and health"):
		return

	_cleanup()
	print("Initial input traversal passed: title, spawn, cable thresholds, jump, natural exit, play and next map.")
	quit()


func _start_seeded_campaign() -> void:
	seed(SEED_TEXT.to_int())
	_game._start_campaign(SEED_TEXT)


func _click(at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _cleanup() -> void:
	Input.action_release(&"walk_right")
	Input.action_release(&"jump")
	if FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_settings_path))


func _expect(condition: bool, description: String) -> bool:
	if not condition:
		var player := _game._player
		push_error("%s; seed=%s room=%d tick=%d pos=%s motion=%s grounded=%s exit_ticks=%d" % [
			description, SEED_TEXT, _game._room_index, _game._simulation_tick,
			player.position, player.motion, player.grounded, _game._exit_ticks])
		_cleanup()
		quit(1)
	return condition
