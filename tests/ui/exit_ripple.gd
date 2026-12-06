extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const EXIT_RIPPLE := preload("res://game/ui/exit_ripple.gd")
const ORIGIN := Vector2(240.0, -170.0)
const BOTTOM := 18.0

var _game: GAME
var _settings_path: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_settings_path = "user://exit-ripple-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	var passed := _check_rest_outline() and _check_fast_crossing_and_decay()
	if passed:
		passed = await _check_walk_and_room_reset()
	_remove_settings_file()
	if not passed:
		quit(1)
		return
	print("Exit ripple passed: rest outline, fixed base, rapid crossing, decay, Walk trigger and room reset.")
	quit()


func _check_rest_outline() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 70631
	var ripple := EXIT_RIPPLE.new(ORIGIN, BOTTOM, rng)
	var points := ripple.rest_outline
	if not _expect(points.size() > 4, "The resting exit outline has enough curve points"):
		return false
	var min_x := INF
	var max_x := -INF
	var min_y := INF
	for point in points:
		min_x = minf(min_x, point.x)
		max_x = maxf(max_x, point.x)
		min_y = minf(min_y, point.y)
	if not _expect(is_equal_approx(min_x, ORIGIN.x) and is_equal_approx(max_x, ORIGIN.x + 100.0)
		and is_equal_approx(min_y, ORIGIN.y - 148.0),
		"The resting arch is 100 units wide and its top is 148 units above the origin"):
		return false
	return _expect(points[0].is_equal_approx(ORIGIN + Vector2(0.0, BOTTOM))
		and points[-1].is_equal_approx(ORIGIN + Vector2(100.0, BOTTOM))
		and points.has(ORIGIN + Vector2(25.0, -139.5))
		and points.has(ORIGIN + Vector2(75.0, -139.5))
		and ripple.outline() == points,
		"The resting contour follows the two source curves and keeps fixed bottom endpoints")


func _check_fast_crossing_and_decay() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9917
	var ripple := EXIT_RIPPLE.new(ORIGIN, BOTTOM, rng)
	var rest := ripple.rest_outline
	ripple.advance(ORIGIN + Vector2(50.0, -175.0), ORIGIN + Vector2(50.0, -190.0), Vector2.ZERO)
	if not _expect(ripple.outline() == rest, "Staying outside the arch does not trigger a wave"):
		return false
	# 快速穿过边界：一帧进入弧内，下一帧从底部离开。
	ripple.advance(ORIGIN + Vector2(50.0, -105.0), ORIGIN + Vector2(50.0, -135.0), Vector2(0.0, 48.0))
	var entered := ripple.outline()
	if not _expect(entered != rest and _bottom_is_fixed(ripple),
		"Crossing into the arch triggers a wave while both bottom endpoints stay fixed"):
		return false
	ripple.advance(ORIGIN + Vector2(50.0, BOTTOM + 2.0), ORIGIN + Vector2(50.0, BOTTOM - 20.0), Vector2(0.0, 48.0))
	var crossed := ripple.outline()
	var triangles := Geometry2D.triangulate_polygon(crossed)
	if not _expect(crossed != rest and _bottom_is_fixed(ripple) and not triangles.is_empty(),
		"The rapid entry and exit produce a fillable dynamic polygon without moving the base"):
		return false
	for _tick in 900:
		ripple.advance(ORIGIN + Vector2(50.0, BOTTOM + 2.0),
			ORIGIN + Vector2(50.0, BOTTOM - 20.0), Vector2.ZERO)
	return _expect(ripple.outline() == rest and _bottom_is_fixed(ripple),
		"After leaving the arch, the wave decays to the resting outline")


func _check_walk_and_room_reset() -> bool:
	_game = SCENE.instantiate() as GAME
	_game._settings_path = _settings_path
	root.add_child(_game)
	await process_frame
	_game._load_room(0)
	await physics_frame
	var first_ripple := _game._exit_ripple
	Input.action_press(&"walk_right")
	var observed_wave := false
	for _tick in 520:
		await physics_frame
		if _game._exit_ripple != first_ripple or _game._room_index != 0:
			break
		if first_ripple.outline() != first_ripple.rest_outline:
			observed_wave = true
			break
	Input.action_release(&"walk_right")
	if not _expect(observed_wave and _game._room_index == 0,
		"Walking through the real Walk exit triggers its ripple before changing rooms"):
		return false
	var dynamic_triangles := Geometry2D.triangulate_polygon(first_ripple.outline())
	if not _expect(not dynamic_triangles.is_empty(),
		"The Walk exit ripple remains a valid fill polygon while moving"):
		return false
	Input.action_press(&"walk_right")
	for _tick in 180:
		await physics_frame
		if _game._room_index != 0:
			break
	Input.action_release(&"walk_right")
	var next_ripple := _game._exit_ripple
	return _expect(_game._room_index == 1 and next_ripple != first_ripple
		and next_ripple.outline() == next_ripple.rest_outline,
		"The Walk exit advances to Crouch and initializes a fresh resting outline")


func _bottom_is_fixed(ripple: EXIT_RIPPLE) -> bool:
	var points := ripple.outline()
	return points.size() >= 2 and points[0].is_equal_approx(ripple.rest_outline[0]) \
		and points[-1].is_equal_approx(ripple.rest_outline[-1])


func _remove_settings_file() -> void:
	if not _settings_path.is_empty() and FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_settings_path))


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
