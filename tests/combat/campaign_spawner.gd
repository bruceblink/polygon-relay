extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const SPAWNER := preload("res://game/combat/enemies/spawner_enemy.gd")

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_game = SCENE.instantiate() as GAME
	_game._settings_path = "user://campaign-spawner-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(_game)
	_game._start_campaign("59")
	seed(0)
	_game._advance_campaign()
	var room := _game._field_training
	var before := room.enemies.size()
	room.spawn_campaign_enemies([{
		"kind": &"spawner", "at": Vector2(500.0, -120.0), "radius": 75.0,
	}], _game._simulation_tick)
	var parent := room.enemies[before] as SPAWNER
	if not _expect(parent != null and parent.position == Vector2(500.0, -120.0)
		and parent.radius == 75.0 and parent._campaign_combat
		and not parent._explodes_on_contact,
		"The campaign dispatcher instantiates a seeded Spawner with campaign rules"):
		quit(1)
		return
	var health_before := parent.health
	parent.hit_by_projectile(sqrt(parent.mass) * 0.25, _game._player.position, false)
	if not _expect(parent.health < health_before, "A campaign Spawner accepts projectile damage"):
		quit(1)
		return
	parent.health = 0.0
	room.advance(_game._player, false, false, _game._simulation_tick)
	var children := room.enemies.filter(func(enemy) -> bool: return enemy._explodes_on_contact)
	if not _expect(parent not in room.enemies and not children.is_empty()
		and children.all(func(enemy: SPAWNER) -> bool:
			return enemy._explodes_on_contact and enemy.radius == 15.0),
		"A campaign Spawner death produces small contact-explosive children"):
		quit(1)
		return
	print("Campaign Spawner passed: seeded dispatch, campaign damage and offspring split.")
	quit()


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
