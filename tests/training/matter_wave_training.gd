extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const SPRINGER := preload("res://game/combat/enemies/springer_enemy.gd")
const WAVE := preload("res://game/combat/projectiles/phonon_wave.gd")
const LESSON := 12

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(4196)
	_game = SCENE.instantiate() as GAME
	root.add_child(_game)
	_game._title.training_requested.emit(LESSON)
	var room := _game._field_training
	var player := _game._player
	var gun := room.weapons
	if not _expect(gun.gun == &"wave" and gun.ammo == gun.UNLIMITED_AMMO and room.enemies.size() == 7,
		"MatterWave starts with the unlimited wave gun, six upper enemies and an exit guard"):
		return
	for index in 7:
		var enemy := room.enemies[index] as SPRINGER
		if not _expect(enemy != null and enemy.vertices.size() == 10 and enemy.anchors[0] == enemy.position
			and enemy.anchors[1] == enemy.position, "Each Springer starts with two anchors at its spawn"):
			return
	if not _expect(room.enemies[6].position == Vector2(1825, -330) and room.enemies[6].radius == 20.0
		and room.door.position.y == -80.0, "The small exit guard and closed door use their original positions"):
		return

	Input.action_press(&"fire_gun")
	await _ticks(22)
	if not _expect(gun.waves.is_empty() and room.ammo_orbs.is_empty(), "Holding the trigger suppresses auto-emission without using ammo"):
		return
	Input.action_release(&"fire_gun")
	var upper := room.enemies[0] as SPRINGER
	var air_speed := 0.0
	var slowed := false
	var tracked: WAVE
	var original_angle := 0.0
	var first_emitted := -1
	var interval := -1
	for _tick in 160:
		await _aim_at(upper.position)
		if tracked == null and not gun.waves.is_empty():
			tracked = gun.waves[0]
			original_angle = tracked.rotation
			first_emitted = gun._ticks
		if interval == -1 and gun.waves.size() > 1:
			interval = gun._ticks - first_emitted
		if not is_instance_valid(tracked):
			continue
		var edge_speed := tracked._edge_speeds
		air_speed = maxf(air_speed, edge_speed.x)
		if tracked.radius > 250.0 and tracked.radius < 650.0 and minf(edge_speed.x, edge_speed.y) < 0.65:
			slowed = true
		if upper.health < 1.0:
			break
	if not _expect(air_speed > 0.99 and slowed and upper.health < 1.0 and room.door.position.y == -80.0,
		"An automatically emitted wave slows inside the real ceiling, passes through and damages a Springer above it"):
		return
	if not _expect(is_instance_valid(tracked) and absf(angle_difference(original_angle, tracked.rotation)) > 0.0001,
		"Unequal material coverage changes the direction of the arc"):
		return
	if not _expect(interval == 16, "Standing auto-emission uses the original strict 15-tick cooldown"):
		return
	Input.action_press(&"fire_gun")
	await _ticks(160)
	if not _expect(gun.waves.is_empty() and gun.ammo == gun.UNLIMITED_AMMO and room.ammo_orbs.is_empty(),
		"Existing waves expire while the trigger is held and never consume ammo"):
		return
	Input.action_release(&"fire_gun")

	# 逐个从隔层下方瞄准真实的上层目标，最后处理出口上方的小 Springer。
	for _target in 7:
		if room.enemies.is_empty():
			break
		var enemy := room.enemies[0] as SPRINGER
		var is_guard := room.enemies.size() == 1 and enemy.radius == 20.0
		var start_x := 1530.0 if is_guard else clampf(enemy.position.x, 120.0, 1110.0)
		player.respawn(Vector2(start_x, -80.0))
		for _tick in 640:
			if not is_instance_valid(enemy):
				break
			await _aim_at(enemy.position + enemy.linear_velocity * 0.18)
		if not _expect(not is_instance_valid(enemy), "Sustained wave fire clears the next Springer"):
			return
	if not _expect(room.enemies.is_empty() and _game._field_instruction == 1 and room._blocks.size() >= 1,
		"Clearing both layers completes the instruction and opens the gate"):
		return
	await _ticks(65)
	if not _expect(room.door.position.y == -265.0, "The exit door completes its full travel"):
		return
	player.respawn(Vector2(1740, -90))
	Input.action_press(&"walk_right")
	for _tick in 180:
		if _game._room_index != LESSON:
			break
		await physics_frame
	Input.action_release(&"walk_right")
	if not _expect(_game._room_index == LESSON + 1 and _game._field_training.weapons.gun == &"missiles",
		"The player reaches the MatterWave exit and enters Missile"):
		return
	print("MatterWave passed: seven Springers, automatic fire, material slowdown, bending, wall penetration, unlimited ammo, door and exit.")
	quit()


func _aim_at(world_position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_canvas_transform() * world_position
	root.push_input(event, true)
	await physics_frame


func _ticks(count: int) -> void:
	for _tick in count:
		await physics_frame


func _expect(condition: bool, description: String) -> bool:
	if not condition:
		push_error(description)
		quit(1)
	return condition
