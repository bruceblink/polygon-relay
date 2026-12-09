extends SceneTree

const LAYOUT := preload("res://game/levels/campaign/labs_layout.gd")
const LASERS := preload("res://game/levels/campaign/labs_entry_lasers.gd")
const PLAYER := preload("res://game/player/player.gd")
const FIELD_ROOM := preload("res://game/levels/field_training.gd")
const RULES := preload("res://game/campaign/difficulty_options.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _check_topologies():
		quit(1)
		return
	for variant in range(2):
		if not await _check_entry_lasers(variant):
			quit(1)
			return
	print("Labs foundation passed: 48 source topologies, 96 entrance variants, four physical door gaps, independent random source, real alternating ray collisions and immunity.")
	quit()


func _check_topologies() -> bool:
	var count := 0
	# 3 个双层列 * 4 个入口位置 * 2 个异层出口位置 * 2 种剩余房间排列。
	for tall in range(3):
		for enter_slot in range(4):
			for exit_column in range(2):
				var exit_slot := 1 - enter_slot % 2 + 2 * exit_column
				for swap in range(2):
					var roles: Array[StringName] = [&"", &"", &"", &""]
					roles[enter_slot] = &"enter"
					roles[exit_slot] = &"exit"
					var remaining: Array[int] = []
					for i in range(4):
						if roles[i] == &"":
							remaining.append(i)
					roles[remaining[swap]] = &"loot"
					roles[remaining[1 - swap]] = &"empty"
					for variant in range(2):
						var rng := RandomNumberGenerator.new()
						rng.seed = 1000 + count
						var data := LAYOUT.build(tall, roles, rng, variant)
						if not _check_layout(data, variant):
							return false
						count += 1
	if not _expect(count == 96, "All 48 topologies and both entrance variants are covered"):
		return false
	var first_rng := RandomNumberGenerator.new()
	var second_rng := RandomNumberGenerator.new()
	first_rng.seed = 710
	second_rng.seed = 710
	var seen: Dictionary = {}
	for _sample in range(512):
		var first := LAYOUT.generate(first_rng)
		var second := LAYOUT.generate(second_rng)
		if not _expect(first == second, "Injected random source reproduces complete generated data"):
			return false
		var key := "%s:%s" % [first.tall_column, ",".join(first.roles)]
		seen[key] = true
	return _expect(seen.size() == 48, "Random generation reaches all valid source topologies")


func _check_layout(data: Dictionary, variant: int) -> bool:
	if not _expect(data.rooms.size() == 5 and data.doorways.size() == 4
		and data.dynamic_blocks.size() == 5 + data.exit_room.dynamic_blocks.size() + data.empty_room.dynamic_blocks.size()
		and data.direction == 1.0,
		"Four door blocks, one entrance block, exit debris and five independent rooms"):
		return false
	var enter: Dictionary = {}
	var exit: Dictionary = {}
	var tall: Dictionary = {}
	for spec: Dictionary in data.rooms:
		if spec.role == &"enter":
			enter = spec
		elif spec.role == &"exit":
			exit = spec
		elif spec.role == &"up_down":
			tall = spec
			if not _expect(data.tall_room.origin == spec.origin and data.tall_room.variant == spec.variant,
				"The tall room uses the selected source variant and procedural offset"):
				return false
		elif spec.role == &"loot":
			if not _expect(data.loot_room.origin == spec.origin and data.loot_room.reward_at.x == spec.origin.x + 998.0,
				"The chosen reward chamber and pickup follow the procedural room offset"):
				return false
		elif spec.role == &"empty":
			if not _expect(data.empty_room.origin == spec.origin and data.empty_room.variant == spec.variant
				and data.empty_room.direction == (-1.0 if spec.origin.x == 0.0 else 1.0),
				"The empty room follows its selected variant and source left-column rule"):
				return false
		if not _expect(spec.variant >= 0 and spec.variant < int(LAYOUT.VARIANTS[spec.role]),
			"All selected room variants are from the source option counts"):
			return false
	if not _expect(not enter.is_empty() and not exit.is_empty() and not tall.is_empty()
		and enter.origin.y != exit.origin.y and tall.floors == 2
		and tall.origin.x == data.tall_column * LAYOUT.COLUMN_WIDTH,
		"Entry and exit are on different floors and one room spans both levels"):
		return false
	if not _expect(data.exit_room.origin == exit.origin and data.exit_room.variant == exit.variant
		and data.exit == data.exit_room.exit and data.rotors.size() == 4,
		"Generated layout includes the actual selected exit geometry and four mechanisms"):
		return false
	var at: Vector2 = enter.origin
	var entry: Dictionary = data.entrance
	if not _expect(entry.variant == variant and data.spawn == at + Vector2(1750, -800)
		and entry.beams.size() == 4 and entry.mob_spots.size() == 6 and entry.toggle.initial_on,
		"Entry retains the exact local spawn, four rays, six mob spots and enabled toggle"):
		return false
	var expected_first := at + (Vector2(870, -915) if variant == 0 else Vector2(1060, -655))
	var expected_shelf := Rect2(at + (Vector2(550, -750) if variant == 0 else Vector2(1350, -750)),
		Vector2(1500 if variant == 0 else 700, 50))
	if not _expect(entry.beams[0][0] == expected_first and data.terrain.has(expected_shelf)
		and entry.beams[2][0].x >= at.x + 5 and entry.beams[2][0].x < at.x + 405
		and entry.beams[3][0].x >= at.x + 1655 and entry.beams[3][0].x < at.x + 1955,
		"Each entrance variant preserves its shelf and laser offsets"):
		return false
	for door: Rect2 in data.doorways:
		for rect: Rect2 in data.terrain:
			if not _expect(not door.intersects(rect), "No static outline or entrance geometry seals a doorway"):
				return false
		var matching := 0
		# 原版门板以门洞中心为轴，宽度可达 114，允许横向伸出 100 单位门洞。
		# 不能用 encloses 判断：门板下缘也正好与门洞下缘重合。
		for block: Rect2 in data.dynamic_blocks:
			if is_equal_approx(block.get_center().x, door.get_center().x) \
				and is_equal_approx(block.position.y, door.position.y):
				matching += 1
				if not _expect(block.size.x >= 15 and block.size.x <= 114
					and block.size.y == 165 and block.end.y == door.end.y,
					"Source door width, height and alignment stay within bounds: %s" % block):
					return false
		if not _expect(matching == 1, "Each doorway has exactly one centered movable door: %s count=%d" % [door, matching]):
			return false
	# 双层中线不能存在贯通整列的静态隔层。
	var center := Vector2(tall.origin.x + 1000, -1400)
	for rect: Rect2 in data.terrain:
		if not _expect(not rect.has_point(center), "The double-height column has no intermediate floor"):
			return false
	return true


# 真实关卡入口地形、玩家及可搬运方块。仅隔离激光，不代表物理开关验收。
func _check_entry_lasers(variant: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777 + variant
	var roles: Array[StringName] = [&"enter", &"loot", &"empty", &"exit"]
	var data := LAYOUT.build(1, roles, rng, variant)
	var world := Node2D.new()
	root.add_child(world)
	var terrain := StaticBody2D.new()
	world.add_child(terrain)
	for rect: Rect2 in data.terrain:
		var collider := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		collider.position = rect.get_center()
		collider.shape = shape
		terrain.add_child(collider)
	var player := PLAYER.new()
	world.add_child(player)
	var room := FIELD_ROOM.new()
	world.add_child(room)
	room.setup({}, terrain, player, 2)
	room.set_difficulty_options(RULES.defaults())
	room.spawn_campaign_enemies([], 600)
	room.player_health = 0.8
	var lasers := LASERS.new()
	lasers.setup(data.entrance.beams, 2)
	lasers.player_hit.connect(room._hurt_by_beam.bind(LASERS.IMMUNITY_TICKS))
	world.add_child(lasers)
	player.respawn(Vector2(250, -325))
	await physics_frame
	await physics_frame
	if not _expect(LASERS.active_indices(0, true) == [2, 3]
		and LASERS.active_indices(60, true) == [2, 3]
		and LASERS.active_indices(61, true) == [0, 1]
		and LASERS.active_indices(119, true) == [0, 1]
		and LASERS.active_indices(120, true) == [2, 3]
		and LASERS.active_indices(61, false).is_empty(),
		"The source's strict cycle boundary is preserved"):
		return false
	lasers.advance(61, false)
	if not _expect(lasers._segments.is_empty() and room.player_health == 0.8,
		"A disabled switch generates no rays or damage"):
		return false

	var block := room._spawn_block(Vector2(130, -325), room._block_rectangle(Vector2(45, 45)))
	block.freeze = true
	await physics_frame
	await physics_frame
	lasers.advance(61, true)
	if not _expect(lasers._segments.size() == 2 and lasers._segments[1][1].x < player.position.x - 25
		and room.player_health == 0.8 and room._hurt_cooldown == 0,
		"A real movable block occludes the horizontal laser before it reaches the player"):
		return false
	room._discard_block(block, player)
	await physics_frame
	await physics_frame
	lasers.advance(62, true)
	if not _expect(is_equal_approx(room.player_health, 0.68) and room._hurt_cooldown == 91,
		"Unblocked laser hits the actual player for source depth-two damage, with immunity: health=%s cooldown=%s"
		% [room.player_health, room._hurt_cooldown]):
		return false
	lasers.advance(63, true)
	if not _expect(is_equal_approx(room.player_health, 0.68),
		"Existing combat immunity prevents duplicate damage"):
		return false
	world.queue_free()
	await process_frame
	return true


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
