extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const PLAYER := preload("res://game/player/player.gd")
const WEAPONS := preload("res://game/combat/training_weapons.gd")
const PROJECTILE := preload("res://game/combat/projectiles/weapon_projectile.gd")
const STARTER := preload("res://game/combat/enemies/starter_enemy.gd")
const GRENADE_BLAST_RADIUS := 279.0

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(960, 540)
	seed(2)
	_game = SCENE.instantiate() as GAME
	_game._settings_path = "user://grenades-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(_game)
	if not await _check_real_pickup_and_draft():
		quit(1)
		return
	_game.queue_free()
	await process_frame
	if not await _check_launch(false) or not await _check_launch(true) \
		or not await _check_contact_blast() or not await _check_lifetime_blast():
		quit(1)
		return
	print("Grenades passed: seeded draft, real pickup, standing and crouched launches, bounce, contact and fuse blasts.")
	quit()


func _check_real_pickup_and_draft() -> bool:
	_game._start_campaign("3")
	var room := _game._field_training
	var player := _game._player
	await _ticks(15)
	room.ammo_orbs[0].relocate(Vector2(1000.0, -2840.0))
	Input.action_press(&"walk_right")
	for _tick in 400:
		if player.position.x >= 2000.0:
			break
		await physics_frame
	Input.action_release(&"walk_right")
	if not _expect(player.position.x >= 2000.0 and room.weapon_orb != null,
		"The seeded initial route reaches its falling weapon orb"):
		return false
	Input.action_press(&"field")
	for _tick in 180:
		if _game._gun_draft.visible:
			break
		await _aim_at(room.weapon_orb.position)
	Input.action_release(&"field")
	if not _expect(_game._gun_draft.visible and room.weapon_choices.has(&"nail gun")
		and room.weapon_choices.has(&"grenades"),
		"Seed 3 offers grenades and nail gun after real field pickup"):
		return false
	for _tick in 15:
		await process_frame
	var row := _game._gun_cards.get_child(1) as HBoxContainer
	var grenade_card := row.get_child(room.weapon_choices.find(&"grenades")) as Button
	_click(grenade_card.get_global_rect().get_center())
	return _expect(not _game._gun_draft.visible and room.weapons.gun == &"grenades"
		and room.weapons.ammo == 71,
		"Clicking the real grenade card equips 71 rounds")


func _check_launch(crouch: bool) -> bool:
	var stage := await _make_stage()
	var player := stage.player as PLAYER
	var weapons := stage.weapons as WEAPONS
	weapons.equip(&"grenades")
	for _tick in 20:
		await _stage_tick(player, weapons)
		if player.grounded:
			break
	if not _expect(player.grounded, "The isolated launch stage has a real floor"):
		stage.node.queue_free()
		await process_frame
		return false
	if crouch:
		Input.action_press(&"crouch")
		for _tick in 2:
			await _stage_tick(player, weapons)
	else:
		Input.action_release(&"crouch")
	player.aim_angle = 0.0
	player.motion = Vector2(5.0, 0.0)
	player.velocity = player.motion * PLAYER.TICK_RATE
	for _tick in 8:
		await _stage_tick(player, weapons)
	if not _expect(player.crouched == crouch, "The launch stage reaches the requested stance"):
		stage.node.queue_free()
		await process_frame
		return false
	var direction := Vector2.from_angle(player.aim_angle)
	Input.action_press(&"fire_gun")
	player.advance(false, false, Input.is_action_pressed(&"crouch"), false, false)
	var inherited_motion := player.motion
	weapons.advance(player, Input.is_action_pressed(&"fire_gun"), false, [])
	Input.action_release(&"fire_gun")
	if not _expect(weapons.projectiles.size() == 1 and weapons.ammo == 70,
		"One tap launches exactly one grenade and spends one round"):
		stage.node.queue_free()
		await process_frame
		return false
	var grenade := weapons.projectiles[0] as PROJECTILE
	var speed := 43.0 if crouch else 32.0
	var lifetime := 120 if crouch else 80
	var cooldown := 37 if crouch else 29
	var expected := (inherited_motion * 0.5 + direction * speed) * PLAYER.TICK_RATE
	if not _expect(grenade.lifetime == lifetime and is_equal_approx(grenade.explosion_radius, GRENADE_BLAST_RADIUS)
		and is_equal_approx(grenade.physics_material_override.bounce, 0.4)
		and weapons._ready_tick - weapons._ticks == cooldown
		and grenade.position.is_equal_approx(player.look_origin() + direction * 30.0)
		and grenade.linear_velocity.is_equal_approx(expected),
		"The launch matches the stance's origin, speed, fuse and cooldown, with the original blast radius and bounce"):
		stage.node.queue_free()
		await process_frame
		return false
	if not crouch:
		var bounced := false
		for _tick in 40:
			await _stage_tick(player, weapons)
			if not is_instance_valid(grenade):
				break
			if grenade.linear_velocity.y < -30.0:
				bounced = true
				break
		if not _expect(bounced and weapons.projectiles.size() == 1 and weapons.ammo == 70,
			"The standing grenade physically rebounds from the floor without repeat fire"):
			stage.node.queue_free()
			await process_frame
			return false
	else:
		for _tick in 40:
			await _stage_tick(player, weapons)
		if not _expect(weapons.projectiles.size() == 1 and weapons.ammo == 70,
			"Releasing fire prevents another crouched grenade during its cooldown"):
			stage.node.queue_free()
			await process_frame
			return false
	Input.action_release(&"crouch")
	stage.node.queue_free()
	await process_frame
	return true


func _check_contact_blast() -> bool:
	var stage := await _make_stage(false)
	var player := stage.player as PLAYER
	var weapons := stage.weapons as WEAPONS
	weapons.equip(&"grenades")
	for _tick in 12:
		await _stage_tick(player, weapons)
	var enemy := STARTER.new()
	enemy.setup(player.look_origin() + Vector2(90.0, 0.0), 35.0, 0)
	enemy.freeze = true
	stage.node.add_child(enemy)
	var nearby := STARTER.new()
	nearby.setup(enemy.position + Vector2(0.0, -110.0), 35.0, 0)
	nearby.freeze = true
	stage.node.add_child(nearby)
	await process_frame
	var enemies: Array[STARTER] = [enemy, nearby]
	var blasts: Array[Dictionary] = []
	weapons.blast.connect(func(at: Vector2, radius: float, damaging: bool) -> void:
		blasts.append({"at": at, "radius": radius, "damaging": damaging}))
	Input.action_press(&"fire_gun")
	player.advance(false, false, false, false, false)
	weapons.advance(player, Input.is_action_pressed(&"fire_gun"), false, enemies)
	Input.action_release(&"fire_gun")
	for _tick in 12:
		if not blasts.is_empty():
			break
		await _stage_tick(player, weapons, enemies)
	if not _expect(blasts.size() == 1 and blasts[0].at is Vector2
		and (blasts[0].at as Vector2).is_finite() and blasts[0].radius == GRENADE_BLAST_RADIUS
		and blasts[0].damaging and weapons.projectiles.is_empty() and nearby.health < 1.0,
		"Real enemy contact emits one 279-unit blast that damages a second enemy outside the projectile path"):
		stage.node.queue_free()
		await process_frame
		return false
	for _tick in 3:
		await _stage_tick(player, weapons, enemies)
	var unique := _expect(blasts.size() == 1, "Contact cannot emit a duplicate blast")
	stage.node.queue_free()
	await process_frame
	return unique


func _check_lifetime_blast() -> bool:
	var stage := await _make_stage(false)
	var player := stage.player as PLAYER
	var weapons := stage.weapons as WEAPONS
	weapons.equip(&"grenades")
	player.respawn(Vector2(1000.0, -1000.0))
	player.aim_angle = -PI * 0.5
	for _tick in 8:
		await _stage_tick(player, weapons)
	var blasts: Array[Dictionary] = []
	weapons.blast.connect(func(at: Vector2, radius: float, damaging: bool) -> void:
		blasts.append({"at": at, "radius": radius, "damaging": damaging}))
	Input.action_press(&"fire_gun")
	player.advance(false, false, false, false, false)
	weapons.advance(player, Input.is_action_pressed(&"fire_gun"), false, [])
	Input.action_release(&"fire_gun")
	if not _expect(weapons.projectiles.size() == 1 and weapons.projectiles[0].lifetime == 80,
		"A standing grenade starts its 80-tick fuse"):
		stage.node.queue_free()
		await process_frame
		return false
	for _tick in 80:
		await _stage_tick(player, weapons)
	var grenade := weapons.projectiles[0]
	var expected_position := grenade.position
	var no_early_blast := _expect(grenade.lifetime == 0 and blasts.is_empty(),
		"The grenade remains until its 80-tick fuse ends")
	await _stage_tick(player, weapons)
	var emitted: bool = blasts.size() == 1 and blasts[0].at is Vector2 \
		and (blasts[0].at as Vector2).is_finite() and blasts[0].radius == GRENADE_BLAST_RADIUS and blasts[0].damaging \
		and (blasts[0].at as Vector2).distance_to(expected_position) < 0.01
	for _tick in 3:
		await _stage_tick(player, weapons)
	var unique := blasts.size() == 1 and weapons.projectiles.is_empty()
	stage.node.queue_free()
	await process_frame
	return _expect(no_early_blast and emitted and unique,
		"Fuse expiry emits one damaging 279-unit blast at the grenade position")


func _make_stage(with_floor := true) -> Dictionary:
	var node := Node2D.new()
	root.add_child(node)
	if with_floor:
		var floor := StaticBody2D.new()
		floor.collision_layer = 1
		var collision := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(6000.0, 40.0)
		collision.position = Vector2(1000.0, 200.0)
		collision.shape = shape
		floor.add_child(collision)
		node.add_child(floor)
	var player := PLAYER.new()
	node.add_child(player)
	var weapons := WEAPONS.new()
	node.add_child(weapons)
	await process_frame
	player.respawn(Vector2(1000.0, 125.0 if with_floor else -1000.0))
	return {"node": node, "player": player, "weapons": weapons}


func _stage_tick(player: PLAYER, weapons: WEAPONS, enemies: Array[STARTER] = []) -> void:
	player.advance(Input.is_action_pressed(&"walk_left"), Input.is_action_pressed(&"walk_right"),
		Input.is_action_pressed(&"crouch"), Input.is_action_pressed(&"jump"),
		Input.is_action_just_pressed(&"jump"))
	weapons.advance(player, Input.is_action_pressed(&"fire_gun"), false, enemies)
	await physics_frame


func _aim_at(world_position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_canvas_transform() * world_position
	root.push_input(event, true)
	await physics_frame


func _click(at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _ticks(count: int) -> void:
	for _tick in count:
		await physics_frame


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
