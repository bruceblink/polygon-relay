extends SceneTree

const LAYOUT := preload("res://game/levels/campaign/labs_layout.gd")
const CONTROLS := preload("res://game/levels/campaign/labs_entry_mechanisms.gd")
const TOGGLE := preload("res://game/levels/mechanisms/physical_toggle.gd")
const PLAYER := preload("res://game/player/player.gd")
const ROOM := preload("res://game/levels/field_training.gd")
const RULES := preload("res://game/campaign/difficulty_options.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for variant in range(2):
		if not await _check_entry(variant):
			quit(1)
			return
	print("Labs toggle passed: source pinned lever, real player contact, both angular limits, retained middle state, laser off/on and actual damage.")
	quit()


func _check_entry(variant: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1200 + variant
	var roles: Array[StringName] = [&"enter", &"loot", &"empty", &"exit"]
	var data := LAYOUT.build(1, roles, rng, variant)
	var world := Node2D.new()
	root.add_child(world)
	var terrain := StaticBody2D.new()
	world.add_child(terrain)
	for rect: Rect2 in data.terrain:
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		var collision := CollisionShape2D.new()
		collision.position = rect.get_center()
		collision.shape = shape
		terrain.add_child(collision)
	var player := PLAYER.new()
	world.add_child(player)
	var room := ROOM.new()
	world.add_child(room)
	room.setup({}, terrain, player, 2)
	room.set_difficulty_options(RULES.defaults())
	room.spawn_campaign_enemies([], 600)
	room.player_health = 0.8
	var controls := CONTROLS.new()
	controls.setup(terrain, data.entrance, room, 2)
	world.add_child(controls)
	var toggle := controls.toggle
	var pivot := Vector2(1715.0, -355.0)
	await physics_frame
	await physics_frame
	if not _expect(toggle.is_on and absf(toggle.body.rotation - TOGGLE.ON_ANGLE) < 0.001
		and toggle.body.global_position.distance_to(pivot) < 1.0
		and is_equal_approx(toggle.body.mass, 5.4) and toggle.body.collision_mask == 6
		and toggle.body not in room._blocks and is_instance_valid(toggle._pin),
		"Source lever initializes at its fixed axis and is not holdable"):
		return false

	# 在入口真实踏板右侧落地，只用玩家移动与碰撞载荷推动开关。
	player.respawn(Vector2(1865, -423))
	var touched := false
	var middle := false
	for step in range(240):
		await physics_frame
		player.advance(true, false, false, false, false)
		for index in player.get_slide_collision_count():
			if player.get_slide_collision(index).get_collider() == toggle.body:
				touched = true
		controls.advance(player, -1.0, 61 + step)
		var angle := toggle.body.rotation
		if angle > TOGGLE.OFF_ANGLE + 0.05 and angle < TOGGLE.ON_ANGLE - 0.05 and toggle.is_on:
			middle = true
		if not toggle.is_on:
			break
	if not _expect(touched and middle and not toggle.is_on
		and absf(toggle.body.rotation - TOGGLE.OFF_ANGLE) < 0.001,
		"Player contact turns the lever off only at the far limit: pos=%s angle=%s touched=%s middle=%s" %
		[player.position, toggle.body.rotation, touched, middle]):
		return false
	if not _expect(controls.lasers._segments.is_empty(), "The physical off state disables all laser traces"):
		return false

	# 独立激光观察点验证物理关断后的实际伤害门禁。
	player.respawn(Vector2(250, -325))
	await physics_frame
	await physics_frame
	var health := room.player_health
	room._hurt_cooldown = 0
	controls.advance(player, 0.0, 61)
	if not _expect(controls.lasers._segments.is_empty() and room.player_health == health,
		"A player intersecting the disabled laser receives no damage"):
		return false

	# 从踏板左侧反向移动，不直接修改开关角度或状态。
	player.respawn(Vector2(1625, -423))
	touched = false
	middle = false
	for step in range(240):
		await physics_frame
		player.advance(false, true, false, false, false)
		for index in player.get_slide_collision_count():
			if player.get_slide_collision(index).get_collider() == toggle.body:
				touched = true
		controls.advance(player, 1.0, 61 + step)
		var angle := toggle.body.rotation
		if angle > TOGGLE.OFF_ANGLE + 0.05 and angle < TOGGLE.ON_ANGLE - 0.05 and not toggle.is_on:
			middle = true
		if toggle.is_on:
			break
	if not _expect(touched and middle and toggle.is_on
		and absf(toggle.body.rotation - TOGGLE.ON_ANGLE) < 0.001
		and toggle.body.global_position.distance_to(pivot) < 4.0,
		"Opposite physical contact restores the enabled limit: pos=%s angle=%s touched=%s middle=%s" %
		[player.position, toggle.body.rotation, touched, middle]):
		return false
	player.respawn(Vector2(250, -325))
	await physics_frame
	await physics_frame
	room.player_health = 0.8
	room._hurt_cooldown = 0
	controls.advance(player, 0.0, 61)
	if not _expect(controls.lasers._segments.size() == 2
		and is_equal_approx(room.player_health, 0.68) and room._hurt_cooldown == 91,
		"Re-enabled physical switch restores real ray collision and depth-two damage"):
		return false
	world.queue_free()
	await process_frame
	return true


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
