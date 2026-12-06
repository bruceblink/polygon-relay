extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const SPINNER := preload("res://game/combat/enemies/spinner_enemy.gd")

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_game = SCENE.instantiate() as GAME
	_game._settings_path = "user://campaign-spinner-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(_game)
	_game._start_campaign("59")
	seed(0)
	_game._advance_campaign()
	var room := _game._field_training
	var before := room.enemies.size()
	room.spawn_campaign_enemies([{
		"kind": &"spinner", "at": Vector2(500.0, -120.0), "radius": 45.0,
	}], _game._simulation_tick)
	var spinner := room.enemies[before] as SPINNER
	if not _expect(spinner != null and spinner.position == Vector2(500.0, -120.0)
		and spinner.radius == 45.0 and spinner._campaign_combat
		and is_equal_approx(spinner.contact_damage_scale, 0.7),
		"The campaign dispatcher instantiates a seeded Spinner with campaign damage rules"):
		quit(1)
		return
	var health_before := spinner.health
	spinner.hit_by_projectile(sqrt(spinner.mass) * 0.25, _game._player.position, false)
	if not _expect(spinner.health < health_before, "A campaign Spinner accepts projectile damage"):
		quit(1)
		return
	spinner.freeze = false
	spinner.linear_velocity = Vector2.ZERO
	spinner.windup_ticks = 1
	spinner._dash_direction = Vector2.RIGHT
	room.advance(_game._player, false, false, _game._simulation_tick)
	await physics_frame
	if not _expect(spinner._recovery > 0 and spinner.linear_velocity.length() > 0.0,
		"A campaign Spinner keeps its windup and dash behavior"):
		quit(1)
		return
	print("Campaign Spinner passed: seeded dispatch, campaign damage and dash behavior.")
	quit()


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
