extends SceneTree

# Subway 验收覆盖长路线、阶梯平台、弹射台和 Boss 生成。
const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const SUBWAY := preload("res://game/levels/campaign/subway.gd")

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _check_layout():
		quit(1)
		return
	_game = SCENE.instantiate() as GAME
	_game._settings_path = "user://subway-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(_game)
	_game._start_campaign("subway-test")
	_game._room_index = 11
	_game._advance_campaign()
	var room := _game._room
	if not _expect(room.title == "subway" and _game._room_index == 12
		and _game._player.position == room.spawn and _game._terrain.get_child_count() > 12
		and _game._boost_pads.size() == 1,
		"The formal route loads the Subway room with its long route and boost"):
		quit(1)
		return
	if not _expect(room.boss_spots.size() == 1
		and _game._field_training.enemies.any(func(enemy) -> bool: return enemy.is_boss),
		"Subway creates a seeded boss encounter in its terminal platform"):
		quit(1)
		return
	print("Subway passed: mirrored layout, route transition, terrain, boost and boss encounter.")
	quit()


func _check_layout() -> bool:
	var forward := SUBWAY.room(false)
	var mirrored := SUBWAY.room(true)
	return _expect(forward.terrain.size() == 11 and forward.terrain_polygons.size() == 2
		and forward.spawn == Vector2(-600, 280) and mirrored.spawn == Vector2(600, 280)
		and forward.exit == Vector2(6400, -220) and mirrored.exit == Vector2(-6400, -220),
		"Subway keeps its stepped platforms and mirrored endpoints")


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
