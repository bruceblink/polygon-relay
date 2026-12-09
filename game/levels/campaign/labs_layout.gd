extends RefCounted

# n-gon f6f42e8, js/level.js labs(): 三列双层实验室。
# 短房间四个，双层房间一个；先生成结构和入口，再逐一交付其他房间。
# 原版 Labs 不执行 flipHorizontal()，因此这里不接收路线镜像标记。
const GEOMETRY := preload("res://game/levels/level_geometry.gd")
const EXIT_ROOM := preload("res://game/levels/campaign/labs_exit_room.gd")
const EMPTY_ROOM := preload("res://game/levels/campaign/labs_empty_room.gd")
const LOOT_ROOM := preload("res://game/levels/campaign/labs_loot_room.gd")
const TALL_ROOM := preload("res://game/levels/campaign/labs_tall_room.gd")
const ROLES: Array[StringName] = [&"enter", &"exit", &"loot", &"empty"]
const COLUMN_WIDTH := 2100
const FLOOR_HEIGHT := 1400
const ROOM_WIDTH := 2000
const VARIANTS := {&"enter": 2, &"exit": 2, &"empty": 3, &"loot": 1, &"up_down": 4}
const OUTER_WALLS := [
	Rect2(-1600, -4300, 1600, 5900), Rect2(6200, -4300, 1600, 5900),
	Rect2(-1600, -4300, 9400, 1600), Rect2(-1600, 0, 9400, 1600),
]


# 原版用独立 Math.random() 排列房间，不使用路线文本种子。
# 这里使用显式随机源以便复跑；采用均匀抽样而非 JS 随机比较器，
# 保留所有可达拓扑，不承诺随机调用序列与原版相同。
static func generate(rng: RandomNumberGenerator) -> Dictionary:
	var enter_slot := rng.randi_range(0, 3)
	var exit_slot := 1 - enter_slot % 2 + 2 * rng.randi_range(0, 1)
	var roles: Array[StringName] = [&"", &"", &"", &""]
	roles[enter_slot] = &"enter"
	roles[exit_slot] = &"exit"
	var remaining: Array[int] = []
	for i in range(4):
		if roles[i] == &"":
			remaining.append(i)
	if rng.randi_range(0, 1) == 1:
		remaining.reverse()
	roles[remaining[0]] = &"loot"
	roles[remaining[1]] = &"empty"
	return build(rng.randi_range(0, 2), roles, rng)


# roles 按两列短房间的下层、上层顺序排列。
# entry_variant 只用于固定向量；生产路径使用独立随机抽样。
static func build(tall_column: int, roles: Array[StringName], rng: RandomNumberGenerator,
	entry_variant: int = -1) -> Dictionary:
	assert(tall_column >= 0 and tall_column < 3)
	assert(roles.size() == 4 and ROLES.all(func(role: StringName) -> bool: return roles.count(role) == 1))
	assert(roles.find(&"enter") % 2 != roles.find(&"exit") % 2)
	assert(entry_variant >= -1 and entry_variant < 2)
	var terrain: Array[Rect2] = []
	var blocks: Array[Rect2] = []
	var doors: Array[Rect2] = []
	var rooms: Array[Dictionary] = []
	var entry: Dictionary = {}
	var exit_data: Dictionary = {}
	var empty_data: Dictionary = {}
	var loot_data: Dictionary = {}
	var tall_data: Dictionary = {}
	var slot := 0
	for column in range(3):
		var x := float(column * COLUMN_WIDTH)
		var left_open := column > 0
		var right_open := column < 2
		if column == tall_column:
			_outline_tall(x, left_open, right_open, terrain, blocks, doors, rng)
			var tall_spec := _room_spec(&"up_down", Vector2(x, 0), 2, rng)
			tall_data = TALL_ROOM.build(tall_spec.origin, int(tall_spec.variant), rng)
			rooms.append(tall_spec)
			continue
		for floor_index in range(2):
			var at := Vector2(x, -float(floor_index * FLOOR_HEIGHT))
			var role := roles[slot]
			_outline_short(at, floor_index == 0, left_open, right_open, terrain, blocks, doors, rng)
			var spec := _room_spec(role, at, 1, rng)
			if role == &"enter":
				if entry_variant >= 0:
					spec["variant"] = entry_variant
				entry = entrance(at, int(spec.variant), rng)
				terrain.append_array(entry.terrain)
				blocks.append_array(entry.dynamic_blocks)
			elif role == &"exit":
				exit_data = EXIT_ROOM.build(at, int(spec.variant), rng)
				terrain.append_array(exit_data.terrain)
				blocks.append_array(exit_data.dynamic_blocks)
			elif role == &"empty":
				empty_data = EMPTY_ROOM.build(at, int(spec.variant), not left_open and right_open, rng)
				terrain.append_array(empty_data.terrain)
				blocks.append_array(empty_data.dynamic_blocks)
			elif role == &"loot":
				loot_data = LOOT_ROOM.build(at, rng.randi_range(0, 1) == 1)
				terrain.append_array(loot_data.terrain)
			rooms.append(spec)
			slot += 1
	for rect: Rect2 in OUTER_WALLS:
		terrain.append(rect)
	return {
		"title": "labs", "direction": 1.0, "zoom": 1700.0,
		"world_color": Color("#d9d9de"), "tall_column": tall_column,
		"roles": roles.duplicate(), "rooms": rooms, "doorways": doors,
		"terrain": terrain, "dynamic_blocks": blocks, "entrance": entry,
		"spawn": entry.spawn, "exit": exit_data.exit, "exit_bottom": exit_data.exit_bottom,
		"exit_room": exit_data, "terrain_polygons": exit_data.terrain_polygons + loot_data.terrain_polygons + tall_data.initial_polygons,
		"rotors": exit_data.rotors, "background": exit_data.background + empty_data.background + loot_data.background,
		"empty_room": empty_data, "starting_supply": empty_data.starting_supply, "loot_room": loot_data, "tall_room": tall_data,
	}


static func _room_spec(role: StringName, at: Vector2, floors: int,
	rng: RandomNumberGenerator) -> Dictionary:
	return {"role": role, "origin": at, "floors": floors,
		"variant": rng.randi_range(0, int(VARIANTS[role]) - 1)}


static func _outline_short(at: Vector2, lower: bool, left_open: bool, right_open: bool,
	terrain: Array[Rect2], blocks: Array[Rect2], doors: Array[Rect2], rng: RandomNumberGenerator) -> void:
	terrain.append(Rect2(at + Vector2(-100, -1400), Vector2(2100, 100)))
	if lower:
		terrain.append(Rect2(at + Vector2(-100, 0), Vector2(2200, 100)))
	if not left_open:
		terrain.append(Rect2(at + Vector2(-100, -1400), Vector2(100, 1500)))
	if right_open:
		_door_wall(at, terrain, blocks, doors, rng)
	else:
		terrain.append(Rect2(at + Vector2(2000, -1400), Vector2(100, 1500)))


static func _outline_tall(x: float, left_open: bool, right_open: bool, terrain: Array[Rect2],
	blocks: Array[Rect2], doors: Array[Rect2], rng: RandomNumberGenerator) -> void:
	terrain.append(Rect2(x - 100, 0, 2100, 100))
	terrain.append(Rect2(x - 100, -2800, 2100, 100))
	if not left_open:
		terrain.append(Rect2(x - 100, -2800, 100, 2900))
	if right_open:
		_door_wall(Vector2(x, -1400), terrain, blocks, doors, rng)
		_door_wall(Vector2(x, 0), terrain, blocks, doors, rng)
	else:
		terrain.append(Rect2(x + 2000, -2800, 100, 2900))


static func _door_wall(at: Vector2, terrain: Array[Rect2], blocks: Array[Rect2],
	doors: Array[Rect2], rng: RandomNumberGenerator) -> void:
	terrain.append(Rect2(at + Vector2(2000, -1400), Vector2(100, 1225)))
	terrain.append(Rect2(at + Vector2(2000, -10), Vector2(100, 20)))
	var width := 15.0 + floorf(100.0 * rng.randf() * rng.randf())
	blocks.append(Rect2(at + Vector2(2050.0 - width * 0.5, -175), Vector2(width, 165)))
	doors.append(Rect2(at + Vector2(2000, -175), Vector2(100, 165)))


# 原版入口仅有一个房间模板，其第一束激光和入口踏板有两种互斥变体。
# 激光和开关的运行时分离，真实旋转开关通过 labs_entry_mechanisms.gd 提供 enabled 状态。
static func entrance(at: Vector2, variant: int, rng: RandomNumberGenerator) -> Dictionary:
	var terrain: Array[Rect2] = [
		Rect2(at + Vector2(1700, -760), Vector2(100, 20)),
		Rect2(at + Vector2(1450, -1350), Vector2(50, 450)),
		Rect2(at + Vector2(1600, -350), Vector2(500, 100)),
	]
	var blocks: Array[Rect2] = [Rect2(at + Vector2(1460, -900), Vector2(30, 150))]
	var beams: Array[PackedVector2Array] = []
	if variant == 0:
		terrain.append(Rect2(at + Vector2(550, -750), Vector2(1500, 50)))
		terrain.append(Rect2(at + Vector2(860, -925), Vector2(10, 20)))
		terrain.append(Rect2(at + Vector2(660, -975), Vector2(200, 120)))
		beams.append(PackedVector2Array([at + Vector2(870, -915), at + Vector2(1450, -915)]))
	else:
		terrain.append(Rect2(at + Vector2(1350, -750), Vector2(700, 50)))
		terrain.append(Rect2(at + Vector2(1050, -665), Vector2(10, 20)))
		terrain.append(Rect2(at + Vector2(650, -705), Vector2(400, 100)))
		beams.append(PackedVector2Array([at + Vector2(1060, -655), at + Vector2(2000, -655)]))
	beams.append(PackedVector2Array([at + Vector2(5, -325), at + Vector2(455, -325)]))
	terrain.append(Rect2(at + Vector2(440, -335), Vector2(10, 20)))
	terrain.append(Rect2(at + Vector2(450, -375), Vector2(400, 100)))
	var offset_one := floorf(400.0 * rng.randf())
	var offset_two := 1650.0 + floorf(300.0 * rng.randf())
	beams.append(PackedVector2Array([at + Vector2(offset_one + 5, -1290), at + Vector2(offset_one + 5, 0)]))
	beams.append(PackedVector2Array([at + Vector2(offset_two + 5, -230), at + Vector2(offset_two + 5, 20)]))
	terrain.append(Rect2(at + Vector2(offset_one - 5, -1310), Vector2(20, 20)))
	terrain.append(Rect2(at + Vector2(offset_two - 5, -250), Vector2(20, 20)))
	var spots: Array[Vector3] = []
	for point: Vector2 in [Vector2(150, -1100), Vector2(175, -775), Vector2(150, -350),
		Vector2(150, -75), Vector2(650, -125), Vector2(1200, -75)]:
		spots.append(Vector3(at.x + point.x, at.y + point.y, 0))
	var toggle_at := at + Vector2(1650, -350)
	return {
		"variant": variant, "terrain": terrain, "dynamic_blocks": blocks,
		"spawn": at + Vector2(1750, -800), "beams": beams, "mob_spots": spots,
		"toggle": {"origin": toggle_at, "initial_on": true,
			"base": GEOMETRY.polygon_at_centroid(toggle_at + Vector2(65, 2),
				[70, 10, -70, 10, -40, -10, 40, -10])},
	}
