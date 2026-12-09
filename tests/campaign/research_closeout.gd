extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const ROUTE := preload("res://game/campaign/run_route.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for n in 512:
		var route := ROUTE.new(str(n), float(n % 100) / 100.0)
		route.restrict_to_research_levels()
		if not _expect(route.levels.size() == 14 and route.levels[0] == &"initial"
			and route.levels[7] == &"reactor" and route.levels[12] == &"subway"
			and route.levels[13] == &"final", "Research route retains the 14-slot structure"):
			return
		var ordinary: Array[StringName] = []
		for index in range(1, 12):
			if index == 7:
				continue
			var level: StringName = route.levels[index]
			if not _expect(level in ROUTE.RESEARCH_LEVELS and level not in ordinary,
				"Every ordinary slot has a distinct registered destination"):
				return
			ordinary.append(level)
		var snapshot := route.levels.duplicate()
		route.restrict_to_research_levels()
		if not _expect(route.levels == snapshot, "Restricting the route is idempotent"):
			return

	seed(173)
	var game := SCENE.instantiate() as GAME
	game._settings_path = "user://research-closeout-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(game)
	game._start_campaign("research-closeout")
	for index in range(1, game._run_route.levels.size()):
		game._advance_campaign()
		if not _expect(game._room_index == index and StringName(game._room.title) == game._run_route.levels[index]
			and not game._campaign_notice.visible, "Every destination on a generated route loads"):
			return
	# This is a controlled lifecycle test, not a claim of a player-input full playthrough.
	if not _expect(game._final_boss_alive(), "Final has a live boss"):
		return
	game._player.position = game._exit_position + Vector2(50, 0)
	game._player.motion = Vector2.ZERO
	game._exit_ticks = game.EXIT_TICKS - 1
	if not _expect(not game._update_exit() and game._exit_ticks == 0
		and game._campaign_notice.visible, "Living bosses lock the final exit"):
		return
	game._advance_campaign()
	if not _expect(game._campaign_win_age < 0.0 and game._room_index == 13,
		"Direct advance cannot bypass the final boss gate"):
		return
	for enemy in game._field_training.enemies:
		if enemy.is_boss:
			enemy.health = 0.0
	game._exit_ticks = game.EXIT_TICKS - 1
	if not _expect(game._update_exit() and not game._campaign_notice.visible, "Defeated bosses unlock the final exit"):
		return
	game._campaign_exit_reached()
	if not _expect(game._campaign_win_age == 0.0 and paused, "Final exit enters paused victory exactly once"):
		return
	game._process(1.0)
	game._advance_campaign()
	if not _expect(game._campaign_win_age == 1.0 and paused, "Repeated advance does not reset victory"):
		return
	var accept := InputEventAction.new()
	accept.action = &"ui_accept"
	accept.pressed = true
	game._input(accept)
	if not _expect(game._room_index == -1 and game._run_route == null and game._title.visible
		and not paused and game._campaign_win_age < 0.0, "Returning to title clears the finished run"):
		return
	print("Research closeout passed: 512 seeds, available routes, boss gate, victory and title.")
	quit()


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
	return condition
