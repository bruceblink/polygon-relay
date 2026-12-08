extends RefCounted

# 保留原版高塔和弹射台，并增加可步行到达出口塔的台阶。
const GEOMETRY := preload("res://game/levels/level_geometry.gd")
const TERRAIN := [
	Rect2(-300, -1000, 600, 100), Rect2(-300, -1300, 450, 50), Rect2(-300, -1300, 50, 350),
	Rect2(-100, -975, 100, 975), Rect2(-500, 100, 1950, 400), Rect2(600, -1000, 750, 100),
	Rect2(900, -500, 550, 100), Rect2(1250, -975, 100, 375), Rect2(1250, -450, 100, 450),
	Rect2(2000, -700, 450, 300), Rect2(2000, -75, 450, 275), Rect2(1550, 300, 4600, 200),
	Rect2(6050, -1060, 450, 1560), Rect2(3700, -3200, 100, 800), Rect2(4700, -2910, 100, 510),
	Rect2(3700, -2600, 300, 50), Rect2(4100, -2900, 900, 50), Rect2(3450, -2300, 750, 100),
	Rect2(4300, -2300, 750, 100), Rect2(4150, -1600, 200, 25), Rect2(4150, -700, 200, 25),
	Rect2(4000, -3700, 600, 50), Rect2(4000, -3700, 50, 500), Rect2(4550, -3700, 50, 300),
	Rect2(3700, -3250, 1100, 100),
]

# 这些踏板连接原版右侧屋顶和出口塔。每一步都在角色正常跳跃高度内。
const BRIDGE := [
	Rect2(4150, -1050, 250, 25), Rect2(4150, -1350, 250, 25),
	Rect2(4150, -1850, 300, 25), Rect2(4250, -2050, 300, 25),
	Rect2(4350, -2550, 300, 25), Rect2(4550, -3150, 300, 25),
]
# 原版两种入口均调用这五个 bodyRect；反向入口不跳过左塔的两块。
const OPTIONAL_BLOCKS := [
	[Rect2(1250, -600, 100, 100), 0.7],
	[Rect2(1250, -1225, 100, 200), 0.7],
	[Rect2(1200, -1025, 350, 35), 1.0],
	[Rect2(2360, -450, 100, 300), 0.6],
	[Rect2(2450, 150, 150, 150), 0.4],
]
const MOB_SPOTS := [
	Vector3(-225, 25, 1), Vector3(2100, -900, 1), Vector3(4000, -250, 1), Vector3(4450, -3000, 1),
	Vector3(5600, 100, 1), Vector3(4275, -2600, 0), Vector3(1050, -700, 0), Vector3(6050, -850, 0),
	Vector3(2150, -300, 0), Vector3(3900, -2700, 0), Vector3(3600, -500, 0), Vector3(3400, -200, 0),
	Vector3(425, 0, 0), Vector3(4100, -50, 0), Vector3(4100, -50, 0), Vector3(1700, -50, 0),
	Vector3(2350, -900, 0), Vector3(4700, -150, 0), Vector3(2175, -925, 0), Vector3(2750, 100, 0),
	Vector3(4250, -1725, 0), Vector3(3575, -2425, 0), Vector3(3975, -3900, 0), Vector3(1725, 125, 0),
]


# backwards 控制原版的反向入口布局；mirrored 再水平翻转整张地图。
static func room(backwards: bool, mirrored: bool) -> Dictionary:
	var terrain: Array[Rect2] = []
	for rect: Rect2 in TERRAIN:
		terrain.append(_mirror_rect(rect, mirrored))
	for rect: Rect2 in BRIDGE:
		terrain.append(_mirror_rect(rect, mirrored))
	var polygons: Array[PackedVector2Array] = []
	polygons.append(_triangle(Vector2(2225, -2100), mirrored))
	polygons.append(_triangle(Vector2(6275, -2100), mirrored))
	var blocks: Array[Rect2] = []
	# 原版只在正向入口生成阻挡方块。中塔横梁根据入口方向选择坐标。
	if not backwards:
		blocks.append(_mirror_rect(Rect2(100, -1250, 200, 240), mirrored))
	for entry: Array in OPTIONAL_BLOCKS:
		if randf() < float(entry[1]):
			blocks.append(_mirror_rect(entry[0], mirrored))
	blocks.append(_mirror_rect(Rect2(2000 if backwards else 1750, -800, 700, 35), mirrored))
	# 保留既有移植补偿横梁；完整通关与原版差异留待批次 F。
	blocks.append(_mirror_rect(Rect2(4000, -800, 700, 35), mirrored))
	var direction := -1.0 if mirrored else 1.0
	var spawn := Vector2(4300, -3300) if backwards else Vector2(-50, -1050)
	var exit := Vector2(-100, -1015) if backwards else Vector2(4250, -3265)
	# setPosToSpawn: enter=(spawn.x-50, spawn.y+20)，mapRect 再下移 20。
	terrain.append(_mirror_rect(Rect2(spawn + Vector2(-50, 40), Vector2(100, 20)), mirrored))
	if mirrored:
		spawn.x = -spawn.x
		exit.x = -exit.x - 100.0
	var debris_heal: Array[Vector2] = []
	var debris_ammo: Array[Vector2] = []
	for _index in 16:
		var at := Vector2(randf_range(-250.0, 5600.0), 250.0)
		if randf() < 0.15:
			(debris_heal if randf() < 0.5 else debris_ammo).append(_mirror_point(at, mirrored))
		else:
			var size := randf_range(18.0, 43.0)
			blocks.append(_mirror_rect(Rect2(at, Vector2(size, size)), mirrored))
	var exit_paint := Rect2(-275, -1275, 425, 300) if backwards else Rect2(4025, -3675, 575, 450)
	var backgrounds: Array = [[_mirror_rect(exit_paint, mirrored), Color("#d4f4f4")]]
	var foregrounds: Array = [
		[_mirror_rect(Rect2(3700, -3150, 1100, 950), mirrored), Color(0.0, 0.0, 0.0, 0.1)],
		[_mirror_rect(Rect2(2000, -1110, 450, 1550), mirrored), Color(0.0, 0.0, 0.0, 0.1)],
	]
	return {
		"title": "aerie", "backwards": backwards, "terrain": terrain, "terrain_polygons": polygons, "dynamic_blocks": blocks,
		"spawn": spawn, "exit": exit, "exit_bottom": 15.0, "zoom": 2100.0,
		"world_color": Color("#dcdcde"), "direction": direction, "fall_mode": &"start",
		"block_cleanup_y": INF, "block_fall_height": 6000.0,
		"starting_supply": _mirror_point(Vector2(5723, 239), mirrored),
		"debris_heal": debris_heal, "debris_ammo": debris_ammo, "mob_spots": MOB_SPOTS,
		"boss_area": Rect2(4250, -250, 200, 200), "second_boss": Vector2(5350, -325),
		"boss_choices": [[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"],
			[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"],
			[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"]],
		"second_boss_choices": [&"shooterBoss", &"shieldingBoss"],
		"boosts": [
			[_mirror_boost_origin(Vector2(-425, 100), mirrored), 1400.0, 0.0],
			[_mirror_boost_origin(Vector2(5350, 275), mirrored), 2850.0, 0.0],
		],
		"background": backgrounds, "foreground": foregrounds,
	}


static func _triangle(center: Vector2, mirrored: bool) -> PackedVector2Array:
	var polygon := GEOMETRY.polygon_at_centroid(center, [0, 0, 450, 0, 300, -2500, 150, -2500])
	if mirrored:
		for index in polygon.size():
			polygon[index].x = -polygon[index].x
		polygon.reverse()
	return polygon


static func _mirror_rect(rect: Rect2, mirrored: bool) -> Rect2:
	return Rect2(-rect.end.x, rect.position.y, rect.size.x, rect.size.y) if mirrored else rect


static func _mirror_point(point: Vector2, mirrored: bool) -> Vector2:
	return Vector2(-point.x, point.y) if mirrored else point


static func _mirror_boost_origin(origin: Vector2, mirrored: bool) -> Vector2:
	return Vector2(-origin.x - 100.0, origin.y) if mirrored else origin
