extends RefCounted

const TERRAIN := [
	Rect2(-6000, 1000, 12000, 3000), Rect2(-6000, -4300, 6020, 1950), Rect2(205, -4300, 15120, 1950),
	Rect2(-525, -1175, 525, 1450), Rect2(225, -1175, 3000, 1850), Rect2(-3000, -1175, 2525, 1850),
	Rect2(-4350, -2500, 600, 3175), Rect2(-6000, -2350, 1775, 3350),
	Rect2(-1500, 840, 300, 20), Rect2(1400, 840, 300, 20), Rect2(3775, -400, 675, 1125),
	Rect2(4300, -400, 11025, 4400), Rect2(13400, -575, 1925, 300), Rect2(14275, -2375, 1050, 2050),
	Rect2(13400, -2375, 900, 1125),
]
const BLOCKS := [
	Rect2(-200, 950, 50, 50), Rect2(-1100, 925, 65, 75), Rect2(-2275, 975, 70, 25),
	Rect2(-3325, 925, 75, 75), Rect2(-2950, -1225, 90, 25), Rect2(-1425, -1275, 45, 75),
	Rect2(600, -1275, 70, 75), Rect2(1900, -1225, 90, 50), Rect2(4250, -2100, 115, 50),
	Rect2(2175, 900, 100, 65), Rect2(4075, -450, 75, 20), Rect2(8350, -1175, 90, 50),
	Rect2(6525, -525, 70, 100), Rect2(12025, -475, 130, 50), Rect2(625, 950, 55, 45),
	Rect2(6250, -450, 55, 25), Rect2(3950, -475, 46, 53),
]
const BACKGROUND := [
	Rect2(-2150, 675, 500, 400), Rect2(-1050, 675, 500, 400), Rect2(750, 675, 500, 400),
	Rect2(1850, 675, 500, 400), Rect2(-2250, -2425, 700, 1325), Rect2(-1150, -2400, 700, 1300),
	Rect2(650, -2375, 700, 1325), Rect2(1750, -2375, 700, 1350), Rect2(8000, -2425, 2000, 2225),
	Rect2(4000, -2375, 2000, 2100), Rect2(11125, -2425, 1000, 2150),
]
const BELTS := [
	[Rect2(-3550, 995, 6875, 150), -15.0], [Rect2(225, -1190, 2450, 50), -15.0],
	[Rect2(-3000, -1190, 3000, 50), 15.0], [Rect2(4000, -2025, 2000, 150), -23.0],
	[Rect2(8000, -1125, 2000, 150), -23.0], [Rect2(3775, -425, 1650, 150), 20.0],
	[Rect2(5425, -425, 1925, 150), 40.0], [Rect2(7350, -425, 6000, 150), 60.0],
]
const FIZZLERS := [
	Vector4(-135, 265, -135, 535), Vector4(-3850, 650, -3850, 1025),
	Vector4(3875, 675, 3875, 1025), Vector4(13425, -1275, 13425, -550),
]
const MOB_SPOTS := [
	Vector3(-1775, -1650, 0), Vector3(950, -1775, 0), Vector3(1550, 775, 0), Vector3(4500, -1250, 0),
	Vector3(11400, -1300, 0), Vector3(-800, -1675, 0), Vector3(-1325, 775, 0), Vector3(2050, -1625, 0),
	Vector3(3100, -1475, 0), Vector3(5400, -900, 0), Vector3(11950, -1025, 0), Vector3(-925, -1700, 0),
	Vector3(2025, -1725, 0), Vector3(1575, 775, 0), Vector3(-1350, 775, 0), Vector3(11925, -1275, 0),
	Vector3(4325, -1425, 0), Vector3(5425, -950, 0), Vector3(3575, 375, 0),
]


# 原版反向路线交换出入口，并改动入口附近的少数地形。世界坐标和弹射方向保持一致。
static func room(reversed: bool) -> Dictionary:
	var terrain := TERRAIN.duplicate()
	var blocks := BLOCKS.duplicate()
	var polygons: Array[PackedVector2Array] = [
		_polygon(Vector2(-250, 602.5), [-200, 0, 235, 0, 400, 50, 400, 150, -200, 150]),
		_polygon(Vector2(-3675, -2275), [0, 0, 500, 0, 0, 500]),
		_polygon(Vector2(13275, -2275), [0, 0, -500, 0, 0, 500]),
		_polygon(Vector2(3001, -1260), [0, 0, 400, -200, 550, -200, 550, 75, 0, 75]),
		_polygon(Vector2(4100, -1100), [-625, 0, -600, -60, 600, -60, 625, 0, 600, 60, -600, 60]),
		_polygon(Vector2(5550, -750), [-625, 0, -600, -60, 600, -60, 625, 0, 600, 60, -600, 60]),
		_polygon(Vector2(11625, -900), [-525, 0, -500, -50, 500, -50, 525, 0, 500, 50, -500, 50]),
		_polygon(Vector2(5000, -1935), [-1050, 0, -1000, -90, 1000, -90, 1050, 0, 1000, 90, -1000, 90]),
		_polygon(Vector2(9000, -1035), [-1050, 0, -1000, -90, 1000, -90, 1050, 0, 1000, 90, -1000, 90]),
		_polygon(Vector2(5000, -2370), [-1200, 0, -1000, 100, 1000, 100, 1200, 0]),
		_polygon(Vector2(9000, -2310), [-1200, 0, -1000, 100, 1000, 100, 1200, 0]),
		_polygon(Vector2(11625, -2310), [-600, 0, -500, 100, 500, 100, 600, 0]),
	]
	var reverse_exit_bottom := polygons[0][0].y - 505.0
	for x in [-1900, -800, 1000, 2100]:
		polygons.append(_polygon(Vector2(x, 675), [-350, 0, -250, 100, 250, 100, 350, 0]))
		polygons.append(_polygon(Vector2(x, -1450), [-400, -40, -350, -90, 350, -90, 400, -40, 400, 40, 350, 90, -350, 90, -400, 40]))
		polygons.append(_polygon(Vector2(x, -2350), [-450, 0, -350, 100, 350, 100, 450, 0]))
	if reversed:
		terrain.append(Rect2(14015, -585, 120, 75))
		polygons.append(_polygon(Vector2(13800, -600), [0, -325, -50, -300, -50, 300, 50, 300, 50, -300]))
		blocks.push_front(Rect2(13525, -675, 50, 100))
	else:
		blocks.push_front(Rect2(-225, 475, 50, 50))
	if randf() < 0.6:
		blocks.append(Rect2(3525, -1300, 100, 125))
	if randf() < 0.4:
		blocks.append(Rect2(11550, -1150, 100, 200))
	var background: Array = []
	for rect in BACKGROUND:
		background.append([rect, Color("#c8cccc")])
	var rooms := [Color(0, 1, 1, 0.1), Color(0, 0.07843, 0.23529, 0.09)]
	var debris_heal: Array[Vector2] = []
	var debris_ammo: Array[Vector2] = []
	for at in [Vector2(5925, -2125), Vector2(75, -4225), Vector2(2950, -1450)]:
		var debris := debris_heal if randf() < 0.5 else debris_ammo
		debris.append(at)
	return {
		"title": "corridor", "terrain": terrain, "terrain_polygons": polygons, "dynamic_blocks": blocks,
		"spawn": Vector2(14075, -625) if reversed else Vector2(-350, 475),
		"exit": Vector2(-350, 505) if reversed else Vector2(14025, -590),
		"exit_bottom": reverse_exit_bottom if reversed else 15.0,
		"zoom": 2400.0, "world_color": Color("#d0d5d5"), "background": background,
		"foreground": [
			[Rect2(13400, -1325, 1000, 825), rooms[int(reversed)]],
			[Rect2(-500, 225, 494, 350), rooms[1 - int(reversed)]],
			[Rect2(-50, -4300, 325, 1950), Color(0.2667, 0.2667, 0.2667, 0.9)],
		],
		"shadows": [
			PackedVector2Array([Vector2(0, -1180), Vector2(225, -1180), Vector2(3220, 669),
				Vector2(3180, 1010), Vector2(-2960, 1010), Vector2(-2995, 674)]),
			PackedVector2Array([Vector2(3780, 720), Vector2(4325, 720), Vector2(4325, 1010), Vector2(3810, 1010)]),
			PackedVector2Array([Vector2(-3755, 675), Vector2(-3785, 1010), Vector2(-4250, 1010), Vector2(-4250, 675)]),
		],
		"direction": 1.0, "fall_mode": &"campaign_default", "block_cleanup_y": INF, "block_fall_height": 6000.0,
		"starting_supply": Vector2(11750, -1000), "early_supply": true, "debris_heal": debris_heal, "debris_ammo": debris_ammo,
		"mob_spots": MOB_SPOTS,
		"boss_spots": [Vector2(-1900, -1825), Vector2(2025, -1825), Vector2(950, -1825), Vector2(-850, -1825)],
		"boss_choices": [[&"shooterBoss", &"shieldingBoss", &"stentorBoss"],
			[&"blockBoss", &"pulsarBoss", &"spawnerBossCulture"],
			[&"historyBoss", &"laserLayerBoss", &"conductorBoss", &"stentorBoss3"]],
		"second_boss": Vector2(3486, -557), "second_boss_choices": [&"trainBoss", &"trainBoss2"],
		"belts": BELTS, "fizzlers": FIZZLERS,
		"boosts": [
			[Vector2(-3600, 1025), 2700.0, PI / 2.0 - 1.45],
			[Vector2(3375, 1025), 1600.0, PI / 2.0 - 1.4],
			[Vector2(8010, -1075), 1650.0, PI / 2.0 - 2.3],
			[Vector2(13395, -425), 2070.0, PI / 2.0 - 2.35],
		],
	}


# Matter.js 将地图多边形的面积质心对齐指定坐标。保留原版轮廓和接触边。
static func _polygon(at: Vector2, coordinates: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(0, coordinates.size(), 2):
		points.append(Vector2(coordinates[index], coordinates[index + 1]))
	var twice_area := 0.0
	var total := Vector2.ZERO
	for index in points.size():
		var start := points[index]
		var end := points[(index + 1) % points.size()]
		var area := start.cross(end)
		twice_area += area
		total += (start + end) * area
	var offset := at - total / (3.0 * twice_area)
	for index in points.size():
		points[index] += offset
	return points
