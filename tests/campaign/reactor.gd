extends SceneTree

# Reactor 验收覆盖地图镜像、路线切换、地形数量和 Boss 生成。
const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const REACTOR := preload("res://game/levels/campaign/reactor.gd")

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _check_layout():
		quit(1)
		return
	_game = SCENE.instantiate() as GAME
	_game._settings_path = "user://reactor-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(_game)
	_game._start_campaign("reactor-test")
	_game._room_index = 6
	_game._advance_campaign()
	var room := _game._room
	if not _expect(room.title == "reactor" and _game._room_index == 7
		and _game._field_training != null and not _game._campaign_notice.visible
		and _game._player.position == room.spawn and _game._terrain.get_child_count() > 10,
		"The formal route loads the Reactor room with terrain and a live field"):
		quit(1)
		return
	if not _expect(room.boss_spots.size() == 2 and _game._field_training.enemies.any(
		func(enemy) -> bool: return enemy.is_boss), "Reactor creates a boss encounter from its own spots"):
		quit(1)
		return
	print("Reactor passed: mirrored layout, route transition, terrain and boss encounter.")
	quit()


func _check_layout() -> bool:
	var forward := REACTOR.room(false)
	var mirrored := REACTOR.room(true)
	return _expect(forward.terrain_polygons.size() == 2 and forward.dynamic_blocks.size() == 5
		and forward.spawn == Vector2(-650, 160) and mirrored.spawn == Vector2(650, 160)
		and forward.exit == Vector2(4400, 160) and mirrored.exit == Vector2(-4400, 160),
		"Reactor keeps two core shapes and mirrors its entrance and exit")


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
