extends SceneTree

# Final 验收覆盖终局竞技场、路线切换、首领和出口数据。
const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const FINAL := preload("res://game/levels/campaign/final.gd")

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _check_layout():
		quit(1)
		return
	_game = SCENE.instantiate() as GAME
	_game._settings_path = "user://final-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(_game)
	_game._start_campaign("final-test")
	_game._room_index = 12
	_game._advance_campaign()
	var room := _game._room
	if not _expect(room.title == "final" and _game._room_index == 13
		and _game._player.position == room.spawn and _game._terrain.get_child_count() > 10
		and _game._field_training.enemies.any(func(enemy) -> bool: return enemy.is_boss),
		"The formal route loads Final and starts the terminal boss encounter"):
		quit(1)
		return
	if not _expect(room.boss_spots.size() == 1 and room.second_boss_choices.size() == 2
		and _game._exit_position == room.exit, "Final keeps its terminal exit and boss selection data"):
		quit(1)
		return
	print("Final passed: mirrored layout, route transition, arena, boss encounter and exit.")
	quit()


func _check_layout() -> bool:
	var forward := FINAL.room(false)
	var mirrored := FINAL.room(true)
	return _expect(forward.terrain_polygons.size() == 2 and forward.dynamic_blocks.size() == 5
		and forward.spawn == Vector2(-600, 300) and mirrored.spawn == Vector2(600, 300)
		and forward.exit == Vector2(3500, 300) and mirrored.exit == Vector2(-3500, 300),
		"Final keeps its arena core and mirrored endpoints")


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
