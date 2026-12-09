extends SceneTree

const EXIT_ROOM := preload("res://game/levels/campaign/labs_exit_room.gd")
const ROTOR := preload("res://game/levels/mechanisms/pinned_rotor.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _check_specs():
		quit(1)
		return
	for template in range(3):
		if not await _check_physics(template):
			quit(1)
			return
	print("Labs exit passed: both source templates, three layouts, fixed/optional blocks, deferred encounter geometry, 12 real spinners, passive collision and driven rotation.")
	quit()


func _data(template: int, at: Vector2 = Vector2.ZERO) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 902 + template
	return EXIT_ROOM.build(at, 0 if template == 0 else 1, rng, 0 if template < 2 else 1)


func _check_specs() -> bool:
	var origin := Vector2(4200, -1400)
	for template in range(3):
		var data := _data(template, origin)
		var first := _data(template)
		var x := 1725 if template == 0 else 1750
		if not _expect(data.exit == origin + Vector2(x, -970) and data.terrain.size() == 2
			and data.terrain_polygons.size() == (1 if template == 0 else 0)
			and data.rotors.size() == 4 and data.mob_spots.size() == 5
			and data.encounter_region == Rect2(origin + Vector2(-100, -1300), Vector2(2800, 1300)),
			"Every concrete source template retains its exit, shelves and deferred encounter region"):
			return false
		for i in range(4):
			var spec: Dictionary = data.rotors[i]
			var original: Rect2 = first.rotors[i].rect
			if not _expect(spec.rect == Rect2(original.position + origin, original.size),
				"Rotor geometry follows the procedural room offset"):
				return false
			if template == 0:
				if not _expect(spec.rect.size == Vector2(30, 400) and spec.density == 0.0015
					and is_equal_approx(spec.angle, PI / 2.0) and spec.angular_velocity == 0.0
					and spec.air_friction == 0.03 and spec.angular_accel == 0.0,
					"Fixed-angle template preserves passive horizontal beams"):
					return false
			elif template == 1:
				if not _expect(spec.rect.size == (Vector2(50, 550) if i == 3 else Vector2(35, 410))
					and spec.density == 0.0012 and absf(spec.angle - PI / 2.0) <= 0.10001
					and spec.angular_accel == (0.000005 if i == 3 else 0.0)
					and spec.air_friction == (0.1 if i == 3 else 0.015),
					"Slender variant has three passive beams and exactly one driven beam"):
					return false
			else:
				if not _expect(spec.rect.size == Vector2(200, 200) and spec.density == 0.001
					and spec.angle >= 0.0 and spec.angle <= PI
					and absf(spec.angular_velocity) <= 0.025 and spec.angular_accel == 0.0,
					"Square variant retains independent random angle and spin bounds"):
					return false
		if template > 0:
			if not _expect(data.dynamic_blocks.has(Rect2(origin + Vector2(875, -50), Vector2(50, 50)))
				and data.dynamic_blocks.has(Rect2(origin + Vector2(1025, -50), Vector2(50, 50))),
				"Second template always includes its two source blocks"):
				return false
	return true


# Each fixture uses the selected source geometry and four actual pinned rigid bodies.
func _check_physics(template: int) -> bool:
	var data := _data(template)
	var world := Node2D.new()
	root.add_child(world)
	var terrain := StaticBody2D.new()
	world.add_child(terrain)
	for rect: Rect2 in data.terrain:
		_add_rect(terrain, rect)
	_add_rect(terrain, Rect2(0, 0, 2100, 100))
	for points: PackedVector2Array in data.terrain_polygons:
		var polygon := CollisionPolygon2D.new()
		polygon.polygon = points
		terrain.add_child(polygon)
	var rotors: Array[ROTOR] = []
	for spec: Dictionary in data.rotors:
		var rotor := ROTOR.new()
		rotor.setup_spec(spec)
		world.add_child(rotor)
		rotors.append(rotor)
		if not _expect(is_equal_approx(rotor.body.mass, spec.rect.size.x * spec.rect.size.y * spec.density)
			and absf(angle_difference(rotor.body.rotation, spec.angle)) < 0.001
			and is_equal_approx(rotor.body.angular_velocity, spec.angular_velocity * 60.0)
			and rotor.body.collision_layer == ROTOR.BODY_LAYER,
			"The actual rigid body matches the source mass, shape angle and initial angular speed"):
			return false
	await physics_frame
	await physics_frame
	var initial_angles := PackedFloat32Array()
	for rotor in rotors:
		initial_angles.append(rotor.body.rotation)
	# Fixed beams have no motor; a falling block is the only applied load.
	if template == 0:
		var first := rotors[0]
		var block := RigidBody2D.new()
		block.position = first.position + Vector2(100, -90)
		block.mass = 3.0
		block.gravity_scale = 2.4
		block.collision_layer = 4
		block.collision_mask = 1 | 4
		block.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
		_add_rect(block, Rect2(-16, -16, 32, 32))
		world.add_child(block)
	var largest_turn := 0.0
	var loaded_turn := 0.0
	for _step in range(100):
		for rotor in rotors:
			rotor.advance()
		await physics_frame
		for i in range(4):
			largest_turn = maxf(largest_turn, absf(rotors[i].body.rotation - initial_angles[i]))
		loaded_turn = maxf(loaded_turn, absf(rotors[0].body.rotation - initial_angles[0]))
	if template == 0:
		if not _expect(loaded_turn > 0.04 and absf(rotors[1].body.rotation - initial_angles[1]) < 0.01,
			"An actual falling block moves the loaded passive beam without driving the other beam"):
			return false
	elif template == 1:
		if not _expect(rotors[3].body.rotation - initial_angles[3] > 0.12
			and rotors[3].body.angular_velocity > 0.01,
			"Source torque rotates the designated beam in the actual physics world"):
			return false
	else:
		if not _expect(largest_turn > 0.04, "Random source angular velocity produces physical rotation"):
			return false
	for rotor in rotors:
		if not _expect(rotor.body.global_position.distance_to(rotor.global_position) < 4.0,
			"Every fixed-axis joint retains its source pivot"):
			return false
	world.queue_free()
	await process_frame
	return true


func _add_rect(parent: PhysicsBody2D, rect: Rect2) -> void:
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var collider := CollisionShape2D.new()
	collider.shape = shape
	collider.position = rect.get_center()
	parent.add_child(collider)


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
