extends SceneTree

const MAP := preload("res://game/levels/campaign/sewers.gd")
const ROTOR := preload("res://game/levels/mechanisms/pinned_rotor.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _check_layout():
		quit(1)
		return
	if not await _check_physics(false):
		quit(1)
		return
	if not await _check_physics(true):
		quit(1)
		return
	print("Sewers rotor foundation passed: source geometry, mirrored tube, six real pinned bodies, opposite motor direction and passive contact.")
	quit()


func _check_layout() -> bool:
	seed(710)
	var forward := MAP.room(false)
	seed(710)
	var mirrored := MAP.room(true)
	if not _expect(forward.terrain.size() == 31 and forward.terrain_polygons.size() == 2
		and forward.dynamic_blocks.size() + forward.debris_heal.size() + forward.debris_ammo.size() == 25
		and mirrored.dynamic_blocks.size() == forward.dynamic_blocks.size()
		and forward.rotors.size() == 6
		and forward.mob_spots.size() == 22 and mirrored.rotors.size() == 6,
		"Sewers retains the source static geometry, obstacles and six rotor specifications"):
		return false
	if not _expect(forward.spawn == Vector2(0, -50) and mirrored.spawn == forward.spawn
		and forward.exit == Vector2(9700, 2570) and mirrored.exit == Vector2(-9800, 2570)
		and forward.sewage == Rect2(4550, 2750, 4550, 150)
		and mirrored.sewage == Rect2(-9100, 2750, 4550, 150),
		"The entrance, 100-unit exit and future sewage bounds preserve the source"):
		return false
	for i in forward.terrain.size():
		var source: Rect2 = forward.terrain[i]
		if not _expect(mirrored.terrain[i] == Rect2(-source.end.x, source.position.y, source.size.x, source.size.y),
			"Every static rectangle uses the matching reflected collision"):
			return false
	for i in forward.dynamic_blocks.size():
		var source: Rect2 = forward.dynamic_blocks[i]
		if not _expect(mirrored.dynamic_blocks[i] == Rect2(-source.end.x, source.position.y, source.size.x, source.size.y),
			"Fixed and sampled debris blocks mirror with the same seed"):
			return false
	for kind in ["debris_heal", "debris_ammo"]:
		if not _expect(mirrored[kind].size() == forward[kind].size(), "Debris supply counts reflect"):
			return false
		for i in forward[kind].size():
			var at: Vector2 = forward[kind][i]
			if not _expect(mirrored[kind][i] == Vector2(-at.x, at.y), "Debris supply coordinates reflect"):
				return false
	for i in forward.terrain_polygons.size():
		var source: PackedVector2Array = forward.terrain_polygons[i]
		var reflected: PackedVector2Array = mirrored.terrain_polygons[i]
		for j in source.size():
			if not _expect(reflected[source.size() - 1 - j] == Vector2(-source[j].x, source[j].y),
				"Source tower polygons reflect without changing their winding"):
				return false
	if not _expect(forward.rotors[0].rect == Rect2(4700, 2390, 850, 50)
		and mirrored.rotors[0].rect == Rect2(-5600, 2390, 850, 50)
		and forward.rotors[0].drive_force == -0.001 and mirrored.rotors[0].drive_force == 0.001,
		"The powered rotor preserves the source's explicit mirror offset and opposite drive"):
		return false
	for i in range(1, 6):
		var rect: Rect2 = forward.rotors[i].rect
		if not _expect(mirrored.rotors[i].rect == Rect2(-rect.end.x, rect.position.y, rect.size.x, rect.size.y)
			and forward.rotors[i].drive_force == 0.0 and mirrored.rotors[i].drive_force == 0.0,
			"Passive gate and balance bodies reflect and have no drive torque"):
			return false
	return true


# 独立物理夹具：加载真实地形与全部固定轴机关，不将其视为正式关通关。
func _check_physics(mirrored: bool) -> bool:
	seed(710)
	var room := MAP.room(mirrored)
	var direction := -1.0 if mirrored else 1.0
	var world := Node2D.new()
	root.add_child(world)
	var terrain := StaticBody2D.new()
	world.add_child(terrain)
	for rect: Rect2 in room.terrain:
		var collision := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		collision.shape = shape
		collision.position = rect.get_center()
		terrain.add_child(collision)
	for points: PackedVector2Array in room.terrain_polygons:
		var collision := CollisionPolygon2D.new()
		collision.polygon = points
		terrain.add_child(collision)
	var rotors: Array[ROTOR] = []
	for spec: Dictionary in room.rotors:
		var rotor := ROTOR.new()
		rotor.setup(spec.rect, spec.drive_force, spec.air_friction)
		world.add_child(rotor)
		rotors.append(rotor)
	await physics_frame
	await physics_frame
	# 下降管静态左右边界；检测中央下降通路不被固定墙体填满。
	var space := world.get_world_2d().direct_space_state
	var from := Vector2(2800.0 * direction, 700.0)
	var wall := space.intersect_ray(PhysicsRayQueryParameters2D.create(from,
		Vector2(2400.0 * direction, 700.0), 1))
	var tube := space.intersect_ray(PhysicsRayQueryParameters2D.create(Vector2(2800.0 * direction, 250),
		Vector2(2800.0 * direction, 1800), 1))
	if not _expect(not wall.is_empty() and is_equal_approx(wall.position.x, 2600.0 * direction)
		and tube.is_empty(), "The mirrored descent tube is bounded but open between the passive rotors"):
		return false
	var motor := rotors[0]
	var passive := rotors[2]
	var initial_motor_angle := motor.body.rotation
	var initial_passive_angle := passive.body.rotation
	# 在真实平衡板的一侧落下物理方块，只有碰撞才能推动被动转子。
	var block := RigidBody2D.new()
	block.position = passive.position + Vector2(110.0 * direction, -90.0)
	block.mass = 3.0
	block.gravity_scale = 2.4
	block.collision_layer = 4
	block.collision_mask = 1 | 4
	block.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	var block_collision := CollisionShape2D.new()
	var block_shape := RectangleShape2D.new()
	block_shape.size = Vector2(32, 32)
	block_collision.shape = block_shape
	block.add_child(block_collision)
	world.add_child(block)
	var max_passive_turn := 0.0
	for _tick in 100:
		for rotor in rotors:
			rotor.advance()
		await physics_frame
		max_passive_turn = maxf(max_passive_turn, absf(passive.body.rotation - initial_passive_angle))
	if not _expect((motor.body.rotation - initial_motor_angle) * direction > 0.12
		and motor.body.angular_velocity * direction > 0.01,
		"The powered rotor rotates in the correct direction in the real physics world"):
		return false
	if not _expect(max_passive_turn > 0.04, "A falling rigid block physically turns the undriven balance"):
		return false
	for rotor in rotors:
		if not _expect(rotor.body.global_position.distance_to(rotor.global_position) < 4.0
			and rotor.body.collision_layer == ROTOR.BODY_LAYER,
			"The real pin joint constrains translation while preserving collision"):
			return false
	world.queue_free()
	await process_frame
	return true


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
