extends SceneTree

const DATA := preload("res://game/levels/campaign/labs_empty_room.gd")
const MECHANISM := preload("res://game/levels/campaign/labs_empty_mechanisms.gd")
const PLAYER := preload("res://game/player/player.gd")
const ROOM := preload("res://game/levels/field_training.gd")
const RULES := preload("res://game/campaign/difficulty_options.gd")
const BLOCK := preload("res://game/levels/objects/field_block.gd")

var _blast_radii: Array[float] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for variant in range(3):
		for flipped: bool in [false, true]:
			if not _check_data(variant, flipped) or not await _check_mechanism(variant, flipped):
				quit(1)
				return
	print("Labs empty rooms passed: all six local layouts, physical buttons, pulse collision and rearm, six-block volley expiry, magazine gate, loaded projectile and player launch.")
	quit()


func _check_data(variant: int, flipped: bool) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 910
	var at := Vector2(2100, -1400)
	var spec := DATA.build(at, variant, flipped, rng)
	var direction := -1.0 if flipped else 1.0
	var supply_x := 350 if flipped and variant != DATA.Kind.VOLLEY else 1650
	var button_x := 280 if variant == DATA.Kind.MAGAZINE else 290
	if flipped:
		button_x = 2000 - button_x - 140
	if not _expect(spec.direction == direction and spec.muzzle == at + Vector2(1440 if flipped else 560, -150)
		and spec.button == at + Vector2(button_x, -200) and spec.starting_supply == at + Vector2(supply_x, -400)
		and spec.mob_spots.size() == 5 and spec.extra_mob == at + Vector2(725 if flipped else 1275, -150)
		and spec.extra_radius >= 90.0 and spec.extra_radius <= 130.0,
		"All local orientations preserve source positions including asymmetric supply and button"):
		return false
	if variant == DATA.Kind.MAGAZINE:
		return _expect(spec.terrain.size() == 9 and spec.dynamic_blocks.size() == 9
			and spec.gate == Rect2(at + Vector2(1365 if flipped else 540, -460), Vector2(95, 15))
			and not spec.terrain.has(spec.gate)
			and spec.launch_region == Rect2(at + Vector2(1420 if flipped else 530, -125), Vector2(50, 15)),
			"The real magazine gate is separate and the clip has six plus three source blocks")
	return _expect(spec.terrain.size() == 5 and spec.dynamic_blocks.is_empty()
		and not spec.has("gate"), "The pulse and temporary volley have no preloaded clip")


func _check_mechanism(variant: int, flipped: bool) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 911
	var spec := DATA.build(Vector2.ZERO, variant, flipped, rng)
	var direction: float = spec.direction
	var world := Node2D.new()
	root.add_child(world)
	var terrain := StaticBody2D.new()
	world.add_child(terrain)
	for rect: Rect2 in spec.terrain:
		_add_rect(terrain, rect)
	_add_rect(terrain, Rect2(-100, 0, 2200, 100))
	var player := PLAYER.new()
	world.add_child(player)
	var room := ROOM.new()
	world.add_child(room)
	room.setup({"dynamic_blocks": spec.dynamic_blocks, "starting_gun": &"nail gun",
		"block_cleanup_y": INF, "block_fall_height": 6000.0}, terrain, player, 2, 0.8)
	room.set_difficulty_options(RULES.defaults())
	room.spawn_campaign_enemies([], 600)
	var control := MECHANISM.new()
	control.setup(terrain, spec, rng)
	world.add_child(control)
	_blast_radii.clear()
	room.weapons.blast.connect(_on_blast)
	var initial_blocks := room._blocks.size()
	var initial_ammo := room.weapons.ammo
	var tick := 600
	var button: Vector2 = control._button_center
	# 实际玩家从按钮上方落下，只有真实碰撞产生按下状态。
	player.respawn(button + Vector2(0, -130))
	for _step in range(45):
		await physics_frame
		player.advance(false, false, false, false, false)
		tick += 1
		control.advance(player, room, tick)
		if control.fire_count == 1:
			break
	if not _expect(control.pressed and not control.ready_to_fire and control.fire_count == 1
		and player.grounded and room.weapons.ammo == initial_ammo,
		"Physical player button fires once without consuming equipped gun ammo: variant=%d flipped=%s player=%s" %
		[variant, flipped, player.position]):
		return false
	var fired_at := tick
	if variant == DATA.Kind.PULSE:
		if not _expect(control.last_pulse.size() == 2 and _blast_radii == [495.0, 495.0, 495.0]
			and absf(control.last_pulse[1].x - (475.0 if flipped else 1525.0)) < 2.0,
			"Pulse ray stops on the actual source wall and creates three 495-unit explosions: %s" % [control.last_pulse]):
			return false
	elif variant == DATA.Kind.VOLLEY:
		if not _expect(control._temporary.size() == 6 and room._blocks.size() == initial_blocks + 6,
			"The temporary cannon spawns exactly six physical blocks"):
			return false
		for block: BLOCK in room._blocks:
			if not _expect(block.linear_velocity == Vector2(7200.0 * direction, -300.0)
				and block.bounds().size.x >= 35 and block.bounds().size.x <= 85,
				"Each temporary block preserves source speed and random size"):
				return false
	else:
		await physics_frame
		await physics_frame
		if not _expect(control.gate.collision_layer == 0 and not _gate_blocks(control),
			"The real magazine gate opens in the physics space"):
			return false
		# 保持按钮按下，将真实方块放在发射区；检验源速度而非直接调用发射函数。
		var probe := room._spawn_block(spec.launch_region.get_center(), room._block_rectangle(Vector2(12, 12)))
		tick += 1
		control.advance(player, room, tick)
		if not _expect(probe.linear_velocity == Vector2(7200.0 * direction, -300.0),
			"A loaded rigid body reaching the active muzzle receives the source launch velocity"):
			return false
		# 使用小方块持续压住按钮，角色进入发射区时同样由机关加速。
		var holder := room._spawn_block(button + Vector2(0, -28.6), room._block_rectangle(Vector2(40, 40)))
		holder.freeze = true
		player.respawn(spec.launch_region.get_center())
		tick += 1
		control.advance(player, room, tick)
		if not _expect(player.motion == Vector2(100.0 * direction, -5.0),
			"The active muzzle launches the actual player as in the source"):
			return false
		room._discard_block(holder, player)
		room._discard_block(probe, player)
		player.respawn(button + Vector2(0, -81.0))
	# 按住不重复触发；临时弹体在第 60 个有效物理步清除。
	for _step in range(10):
		tick += 1
		control.advance(player, room, tick)
	if not _expect(control.fire_count == 1, "A held pressure switch cannot fire twice"):
		return false
	if variant == DATA.Kind.VOLLEY:
		var held: BLOCK = room._blocks[-1]
		room.field.restore_held_block(held, player)
		control.advance(player, room, fired_at + 59)
		if not _expect(control._temporary.size() == 6 and room.field.holding,
			"Temporary blocks and their held state survive until the expiry boundary"):
			return false
		control.advance(player, room, fired_at + 60)
		if not _expect(control._temporary.is_empty() and room._blocks.is_empty() and not room.field.holding,
			"Expiry removes only the six temporary bodies and safely releases a held body"):
			return false
		tick = fired_at + 60
	# 放开按钮会重新装填触发状态，而非凭空补充实体弹匣。
	player.respawn(Vector2(1000, -1000))
	tick += 1
	control.advance(player, room, tick)
	if not _expect(not control.pressed and control.ready_to_fire, "Release rearms the trigger"):
		return false
	if variant == DATA.Kind.MAGAZINE:
		await physics_frame
		await physics_frame
		if not _expect(control.gate.collision_layer == 1 and _gate_blocks(control),
			"The released magazine gate restores actual terrain collision"):
			return false
	# 第二次真实接触触发；此处用已验收的按钮落地起点隔离测试重装逻辑。
	player.respawn(button + Vector2(0, -81.0))
	tick += 1
	control.advance(player, room, tick)
	if not _expect(control.fire_count == 2, "A second press triggers exactly one new action"):
		return false
	world.queue_free()
	await process_frame
	return true


func _gate_blocks(control: MECHANISM) -> bool:
	var center := control.gate.global_position
	var query := PhysicsRayQueryParameters2D.create(center - Vector2(0, 9), center + Vector2(0, 9), 1)
	var hit := control.get_world_2d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.collider == control.gate


func _on_blast(_at: Vector2, radius: float, damaging: bool) -> void:
	if damaging:
		_blast_radii.append(radius)


func _add_rect(parent: PhysicsBody2D, rect: Rect2) -> void:
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var collider := CollisionShape2D.new()
	collider.position = rect.get_center()
	collider.shape = shape
	parent.add_child(collider)


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
