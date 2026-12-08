extends SceneTree

# Documentation-only screenshot fixture. Render the actual project, never synthesize images.
const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const OUTPUT := "res://docs/screenshots/"
const SIZE := Vector2i(1920, 1080)

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = SIZE
	var err := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	if err != OK:
		push_error("Cannot create screenshot directory: %s" % error_string(err))
		quit(1)
		return
	if not await _training(3, "Hold", "01-training-hold.png", 35, 35):
		return
	if not await _training(5, "ThrowAt", "02-training-throw-at.png", 30, 50):
		return
	if not await _training(14, "Stack", "03-training-stack.png", 45, 110):
		return
	await _fresh_game()
	seed(4)
	_game._start_campaign("4")
	await _walk_until(1970.0)
	await _settle(95)
	if not await _save("04-campaign-initial.png", "initial"):
		return
	if not await _campaign("59", "skyscrapers", "05-campaign-skyscrapers.png", Vector2.INF, 55, 65):
		return
	if not await _campaign("5", "corridor", "06-campaign-corridor.png", Vector2(50, 920), 0, 35):
		return
	if not await _campaign("15", "aerie", "07-campaign-aerie.png", Vector2(4325, -2680), 0, 55):
		return
	if not await _campaign("60", "pavilion", "08-campaign-pavilion.png", Vector2(2050, -1575), 0, 50):
		return
	print("Screenshot capture complete: 8 rendered PNG images.")
	quit(0)


func _fresh_game() -> void:
	if is_instance_valid(_game):
		_game._show_title()
		_game.queue_free()
		await process_frame
	_game = SCENE.instantiate() as GAME
	_game._settings_path = "user://docs-screenshot-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(_game)
	await process_frame
	await process_frame
	_game._cursor = Vector2(1344, 500)


func _training(index: int, expected: String, filename: String, walk: int, wait: int) -> bool:
	await _fresh_game()
	seed(1234 + index)
	_game._load_room(index)
	await _walk(walk)
	await _settle(wait)
	return await _save(filename, expected)


func _campaign(seed_text: String, expected: String, filename: String,
	checkpoint: Vector2, walk: int, wait: int) -> bool:
	await _fresh_game()
	seed(seed_text.to_int())
	_game._start_campaign(seed_text)
	if _game._run_route.levels[1] != StringName(expected):
		push_error("Unexpected seeded campaign level: %s" % _game._run_route.levels[1])
		quit(1)
		return false
	# Select the actual level through the real dispatcher, not an artificial scene.
	_game._advance_campaign()
	if checkpoint != Vector2.INF:
		# Controlled in-level viewing location, not evidence of a successful playthrough.
		_game._player.respawn(checkpoint)
		_game._camera.position = checkpoint
		_game._camera.force_update_scroll()
	await _walk(walk)
	await _settle(wait)
	return await _save(filename, expected)


func _walk(ticks: int) -> void:
	if ticks <= 0:
		return
	Input.action_press(&"walk_right")
	for _tick in range(ticks):
		await physics_frame
	Input.action_release(&"walk_right")


func _walk_until(target_x: float) -> void:
	Input.action_press(&"walk_right")
	for _tick in range(400):
		await physics_frame
		if _game._player.position.x >= target_x:
			break
	Input.action_release(&"walk_right")


func _settle(ticks: int) -> void:
	for _tick in range(ticks):
		await physics_frame
	# Finish the ordinary zoom transition without changing the intended camera target.
	_game._zoom_scale = float(_game._room.get("zoom", _game._zoom_scale))
	_game._zoom_transition_ticks = 0
	_game._resize()
	await process_frame
	await RenderingServer.frame_post_draw


func _save(filename: String, expected: String) -> bool:
	if _game._room.title != expected or _game._title.visible or _game._gun_draft.visible \
		or _game._opening_exit.visible or _game._difficulty_menu.visible:
		push_error("Screenshot does not show the intended active level: %s" % expected)
		quit(1)
		return false
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != SIZE:
		push_error("Rendered image has an unexpected size: %s" % filename)
		quit(1)
		return false
	# Reject blank/uninitialized framebuffers. Sample across the entire rendered image.
	var colors: Dictionary = {}
	for y in range(0, SIZE.y, 12):
		for x in range(0, SIZE.x, 12):
			colors[image.get_pixel(x, y).to_rgba32()] = true
	if colors.size() < 12:
		push_error("Framebuffer has too little color variation: %s" % filename)
		quit(1)
		return false
	var err := image.save_png(OUTPUT + filename)
	if err != OK:
		push_error("PNG save failed: %s (%s)" % [filename, error_string(err)])
		quit(1)
		return false
	print("Captured %s | %s | %s | sample colors=%d | player=%s" %
		[filename, expected, image.get_size(), colors.size(), _game._player.position])
	return true
