extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const SPRINGER := preload("res://game/combat/enemies/springer_enemy.gd")

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_game = SCENE.instantiate() as GAME
	_game._settings_path = "user://campaign-springer-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(_game)
	_game._start_campaign("59")
	seed(0)
	_game._advance_campaign()
	var room := _game._field_training
	var before := room.enemies.size()
	room.spawn_campaign_enemies([{
		"kind": &"springer", "at": Vector2(500.0, -120.0), "radius": 42.0,
	}], _game._simulation_tick)
	var springer := room.enemies[before] as SPRINGER
	if not _expect(springer != null and springer.position == Vector2(500.0, -120.0)
		and springer.radius == 42.0 and springer._campaign_combat
		and springer.anchors.size() == 2 and springer.rest_lengths.size() == 2,
		"The campaign dispatcher instantiates a seeded Springer with both source anchors"):
		quit(1)
		return
	var health_before := springer.health
	springer.hit_by_projectile(sqrt(springer.mass) * 0.25, _game._player.position, false)
	if not _expect(springer.health < health_before, "A campaign Springer accepts projectile damage"):
		quit(1)
		return
	room.advance(_game._player, false, false, _game._simulation_tick)
	await physics_frame
	if not _expect(springer.linear_velocity.length() > 0.0,
		"A campaign Springer applies its anchored spring force"):
		quit(1)
		return
	print("Campaign Springer passed: seeded dispatch, anchors, campaign damage and spring motion.")
	quit()


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
