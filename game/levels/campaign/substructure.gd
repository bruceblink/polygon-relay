extends RefCounted

const GEOMETRY := preload("res://game/levels/level_geometry.gd")

# 碰撞区域与原版地下通道的坐标一致。进入镜像路线时反转横向坐标。
const TERRAIN := [
	Rect2(4000, -2000, 2000, 4000), Rect2(-6000, -2000, 2000, 4000),
	Rect2(-6000, -4000, 12000, 3000), Rect2(-6000, 1000, 12000, 3000),
	Rect2(-4000, -710, 450, 1800), Rect2(-600, 200, 400, 50), Rect2(-600, -300, 400, 50),
	Rect2(175, 450, 850, 100), Rect2(1600, 990, 450, 100), Rect2(2200, 990, 1175, 100),
	Rect2(1550, -300, 500, 200), Rect2(2350, -600, 1025, 200), Rect2(3525, -600, 550, 1675),
]
const POLYGONS := [
	[Vector2(-3565, -1013), [-140, 0, -8, 150, 8, 150, 140, 0]],
	[Vector2(-3975, -975), [0, 0, 100, 0, 0, 100]],
	[Vector2(-2900, 272), [-650, 0, 0, -40, 650, 0, 650, 2000, -650, 2000]],
	[Vector2(-2900, -990), [-600, 0, 0, 40, 600, 0]],
	[Vector2(-1500, -350), [-550, 0, 0, -40, 550, 0, 550, 350, 0, 390, -550, 350]],
	[Vector2(-1500, 535), [-550, 0, 0, -40, 550, 0, 550, 500, 0, 540, -550, 500]],
	[Vector2(-1500, -990), [-600, 0, 0, 40, 600, 0]],
	[Vector2(-1500, 990), [-550, 0, 0, -40, 550, 0, 550, 20, -550, 20]],
	[Vector2(-400, -875), [225, 0, -225, 0, -350, -300, 350, -300]],
	[Vector2(-400, 900), [350, 0, -350, 0, -225, -300, 225, -300]],
	[Vector2(600, 1000), [575, 0, -575, 0, -450, -100, 450, -100]],
	[Vector2(600, 500), [325, 0, 250, 80, -250, 80, -325, 0, -250, -80, 250, -80]],
	[Vector2(600, 0), [425, -20, 425, 20, 390, 50, -390, 50, -425, 20, -425, -20, -390, -50, 390, -50]],
	[Vector2(1500, 1015), [200, 0, -200, 0, -100, -100, 100, -100]],
	[Vector2(1500, 203), [-100, 100, 0, 0, 100, 0, 100, 1000, -100, 1000]],
	[Vector2(2303.5, -347), [-100, 100, 0, 0, 100, 0, 100, 500, -100, 500]],
	[Vector2(2375, -975), [-140, 0, -8, 150, 8, 150, 140, 0]],
	[Vector2(3535, -1013), [-140, 0, -8, 150, 8, 150, 140, 0]],
	[Vector2(3975, -990), [0, 0, 100, 0, 100, 100]],
]
const BLOCKS := [
	Rect2(-1875, -550, 80, 55), Rect2(-925, -515, 65, 90),
	Rect2(720, 335, 100, 60), Rect2(2520, 880, 80, 70),
]
const MOB_SPOTS := [
	Vector3(-1150, 900, 0), Vector3(675, 750, 0), Vector3(3100, 875, 0), Vector3(2975, -775, 0),
	Vector3(1675, -550, 0), Vector3(700, -300, 0), Vector3(-325, -425, 0), Vector3(-1375, -675, 0),
	Vector3(-1425, 100, 0), Vector3(-500, 75, 0), Vector3(625, 250, 0), Vector3(2125, 375, 0),
	Vector3(-500, 600, 0), Vector3(-1950, 875, 0), Vector3(800, -400, 0), Vector3(1675, -600, 0),
	Vector3(2825, 75, 0),
]
const BOSS_CHOICES := [&"shooterBoss", &"shieldingBoss", &"revolutionBoss"]
const SHADOWS := [
	Rect2(-4025, -1050, 1750, 2275), Rect2(-2025, -1050, 1050, 2175),
	Rect2(200, 0, 800, 975), Rect2(1400, -150, 650, 1175), Rect2(2200, -425, 1175, 1475),
]


# 背景、出口和弹射台使用同一个镜像方向。敌群坐标由正式遭遇生成器镜像。
static func room(mirrored: bool) -> Dictionary:
	var direction := -1.0 if mirrored else 1.0
	var polygons: Array[PackedVector2Array] = []
	for entry: Array in POLYGONS:
		var points := GEOMETRY.polygon_at_centroid(entry[0], entry[1])
		if mirrored:
			points = Transform2D(Vector2(-1.0, 0.0), Vector2.DOWN, Vector2.ZERO) * points
			points.reverse()
		polygons.append(points)
	var core := PackedVector2Array()
	for index in 20:
		core.append(Vector2(2800.0 * direction, 200.0) + Vector2.from_angle(TAU * index / 20.0) * 100.0)
	polygons.append(core)

	var terrain: Array[Rect2] = []
	for rect: Rect2 in TERRAIN:
		terrain.append(_mirror_rect(rect, mirrored))
	var blocks: Array[Rect2] = []
	for rect: Rect2 in BLOCKS:
		blocks.append(_mirror_rect(rect, mirrored))
	var foreground: Array = [[_mirror_rect(Rect2(3535, -1050, 500, 475), mirrored), Color(0, 1, 1, 0.1)]]
	for rect: Rect2 in SHADOWS:
		foreground.append([_mirror_rect(rect, mirrored), Color(0, 0.078, 0.235, 0.09)])
	return {
		"title": "substructure", "terrain": terrain, "terrain_polygons": polygons, "dynamic_blocks": blocks,
		"spawn": Vector2(-3800 * direction, -750), "exit": Vector2(-3850.0 if mirrored else 3750.0, -615),
		"exit_bottom": 15.0, "zoom": 2000.0, "world_color": Color("#d0d5d5"), "direction": direction,
		"background": [
			[_mirror_rect(Rect2(2787, -425, 25, 650), mirrored), Color("#cacfcf")],
			[_mirror_rect(Rect2(-600, -1050, 400, 1800), mirrored), Color("#cacfcf")],
		],
		"foreground": foreground, "fall_mode": &"campaign_default", "block_cleanup_y": INF,
		"block_fall_height": 6000.0, "starting_supply": Vector2(1750 * direction, -325),
		"debris_heal": [Vector2(600 * direction, 375), Vector2(2475 * direction, -650)],
		"debris_ammo": [Vector2(600 * direction, 875), Vector2(2100 * direction, 925)],
		"mob_spots": MOB_SPOTS, "boss_spots": [Vector2(2400, 600)],
		"boss_choices": [BOSS_CHOICES, BOSS_CHOICES, BOSS_CHOICES],
		"second_boss": Vector2(800, -300), "second_boss_choices": BOSS_CHOICES,
		"boosts": [[Vector2(-2175 * direction, 1035), 1750.0, 0.0],
			[Vector2(3450 * direction, 1035), 1750.0, 0.0]],
	}


static func _mirror_rect(rect: Rect2, mirrored: bool) -> Rect2:
	return Rect2(-rect.end.x, rect.position.y, rect.size.x, rect.size.y) if mirrored else rect
