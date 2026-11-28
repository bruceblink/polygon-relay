extends SceneTree

const GAME := preload("res://main.gd")
const SCENE := preload("res://main.tscn")
const PLAYER := preload("res://player.gd")

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_game = SCENE.instantiate() as GAME
	root.add_child(_game)
	if not await _check_flow() or not await _check_jump_and_recovery() or not await _check_flat_movement():
		quit(1)
		return
	print("Movement training passed: input, pause, crouch, jump, recovery and progression.")
	quit()


func _check_flow() -> bool:
	_tap(KEY_ENTER)
	await _ticks(20)
	if not _expect(_game._room_index == 0, "Enter opens Walk"):
		return false
	_tap(KEY_P)
	var paused_position := _game._player.position
	_key(KEY_RIGHT, true)
	await _ticks(15)
	if not _expect(_game._is_paused and _game._player.position == paused_position, "P freezes movement"):
		return false
	_tap(KEY_P)
	await _until_room_changes(0, 550)
	if not _expect(_game._room_index == 1, "Walk completes through the exit"):
		return false

	await _ticks(180)
	var wall_x := _game._player.position.x
	if not _expect(wall_x > 450.0 and wall_x < 500.0, "Walking upright stops at the low ceiling"):
		return false
	_key(KEY_S, true)
	await _until_x(530.0, 80)
	_key(KEY_S, false)
	await _ticks(2)
	if not _expect(_game._player.position.x > 525.0 and _game._player.crouched,
		"Releasing S under the low ceiling keeps the player crouched"):
		return false
	_key(KEY_S, true)
	await _until_room_changes(1, 480)
	_key(KEY_S, false)
	_key(KEY_RIGHT, false)
	if not _expect(_game._room_index == 2, "Crouch completes through the exit"):
		return false

	await _ticks(20)
	_key(KEY_D, true)
	await _until_x(155.0, 50)
	_key(KEY_W, true)
	await _ticks(44)
	_key(KEY_W, false)
	await _until_x(930.0, 170)
	if not _expect(_game._player.position.x >= 930.0, "Jump reaches the far side of the high platform"):
		return false
	_key(KEY_W, true)
	await _ticks(69)
	_key(KEY_W, false)
	await _until_room_changes(2, 230)
	_key(KEY_D, false)
	return _expect(_game._room_index == -1 and _game._completed, "Jump completes the movement sequence")


func _check_jump_and_recovery() -> bool:
	_game._title.training_requested.emit(2)
	await _ticks(20)
	var start_y := _game._player.position.y
	_key(KEY_W, true)
	await _ticks(3)
	_key(KEY_W, false)
	var short_height := start_y - await _apex(60)

	_game._title.training_requested.emit(2)
	await _ticks(20)
	_key(KEY_UP, true)
	var held_height := start_y - await _apex(43)
	_key(KEY_UP, false)
	print("Measured short jump %.1f and held jump %.1f world units." % [short_height, held_height])
	# 原版平地测得 138.25 和 392.33。保留 2 个世界单位的碰撞位置误差。
	if not _expect(absf(short_height - 138.25) <= 2.0 and absf(held_height - 392.33) <= 2.0,
		"Short and held jump heights match the baseline range"):
		return false

	_game._title.training_requested.emit(2)
	# 落坑恢复单独从坑中开始，以免受越台操作或角色初速影响。
	_game._player.respawn(Vector2(1200.0, 0.0))
	await _ticks(160)
	if not _expect(is_equal_approx(_game._player.position.x, 60.0), "Falling returns to the level spawn"):
		return false
	_tap(KEY_ESCAPE)
	await _ticks(1)
	return _expect(_game._room_index == -1 and _game._title.visible, "Escape opens the title page")


func _check_flat_movement() -> bool:
	var stage := Node2D.new()
	root.add_child(stage)
	var player := PLAYER.new()
	stage.add_child(player)
	var floor_body := StaticBody2D.new()
	var floor_collision := CollisionShape2D.new()
	var floor_shape := RectangleShape2D.new()
	floor_shape.size = Vector2(5000.0, 50.0)
	floor_collision.shape = floor_shape
	floor_collision.position = Vector2(0.0, 200.0)
	floor_body.add_child(floor_collision)
	stage.add_child(floor_body)
	for _tick in 100:
		await physics_frame
		player.advance(false, false, false, false, false)
	for _tick in 60:
		await physics_frame
		player.advance(false, true, false, false, false)
	var run_distance := player.position.x
	for _tick in 240:
		await physics_frame
		player.advance(false, true, false, false, false)
	var stop_start := player.position.x
	for _tick in 30:
		await physics_frame
		player.advance(false, false, false, false, false)
	var stop_distance := player.position.x - stop_start
	stage.queue_free()
	print("Flat floor: 60-tick walk %.2f, 30-tick braking %.2f world units." % [run_distance, stop_distance])
	# 原版平地测得 421.63 和 56.99。起跑窗口允许碰撞积分顺序产生的小幅差异。
	return _expect(absf(run_distance - 421.63) <= 13.0 and absf(stop_distance - 56.99) <= 2.0,
		"Walking and braking remain within the measured baseline range")


func _tap(key: Key) -> void:
	_key(key, true)
	_key(key, false)


func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		printerr("%s (room %d, player %s)." % [message, _game._room_index, _game._player.position])
	return condition


func _ticks(count: int) -> void:
	for _tick in range(count):
		await physics_frame


func _until_room_changes(from: int, limit: int) -> void:
	for _tick in range(limit):
		if _game._room_index != from:
			return
		await physics_frame


func _until_x(target: float, limit: int) -> void:
	for _tick in range(limit):
		if _game._player.position.x >= target:
			return
		await physics_frame


func _apex(count: int) -> float:
	var y := _game._player.position.y
	for _tick in range(count):
		await physics_frame
		y = minf(y, _game._player.position.y)
	return y
