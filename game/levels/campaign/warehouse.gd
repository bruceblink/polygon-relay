extends RefCounted

# Warehouse 复刻原版仓库的三层通道，并固定采用三部自动往返电梯变体。
# 原版也会随机抽到绳索和配重方案；该方案使用刚体约束，本项目暂不实现。
const GEOMETRY := preload("res://game/levels/level_geometry.gd")

const TERRAIN := [
	Rect2(-1500, 0, 2750, 100), Rect2(175, -270, 125, 300), Rect2(-1900, -600, 1775, 100),
	Rect2(-1900, -550, 100, 1250), Rect2(-225, -550, 100, 400), Rect2(-225, -10, 400, 50),
	Rect2(-25, -20, 100, 50), Rect2(300, -10, 350, 50), Rect2(-150, -350, 800, 100),
	Rect2(600, -275, 50, 75), Rect2(1100, 0, 150, 1500), Rect2(-3150, 1400, 4400, 100),
	Rect2(-2375, 875, 1775, 75), Rect2(-1450, 865, 75, 435), Rect2(-1450, 662, 75, 100),
	Rect2(-3150, 50, 125, 1450), Rect2(-2350, 600, 3150, 100), Rect2(-2125, 400, 250, 275),
	Rect2(-3150, 50, 775, 100), Rect2(-2600, -250, 775, 100), Rect2(-3050, 1175, 175, 300),
]
const BLOCKS := [
	Rect2(-212, -150, 30, 35), Rect2(-212, -115, 30, 35), Rect2(-212, -80, 30, 35),
	Rect2(-212, -45, 30, 35), Rect2(-750, 400, 150, 150), Rect2(-400, 1175, 100, 250),
	Rect2(-2525, -50, 145, 100), Rect2(-2325, -300, 150, 100), Rect2(-1275, -750, 200, 150),
	Rect2(-525, -700, 125, 100), Rect2(-2375, 1300, 100, 100), Rect2(-2300, 1250, 50, 50),
	Rect2(-2275, 1350, 125, 50),
]
const MOB_SPOTS := [
	Vector3(-1125, 550, 1), Vector3(-2950, -50, 1), Vector3(-2025, 175, 0), Vector3(-2325, 450, 0),
	Vector3(-2925, 675, 0), Vector3(-2700, 300, 0), Vector3(-2500, 300, 0), Vector3(-2075, -425, 0),
	Vector3(-1550, -725, 0), Vector3(375, 1100, 0), Vector3(-1575, 1100, 0), Vector3(825, 300, 1),
	Vector3(-800, -1750, 0), Vector3(400, -750, 0), Vector3(650, 1300, 0), Vector3(-2450, 1050, 0),
	Vector3(500, 400, 0), Vector3(-75, -1700, 0), Vector3(900, -800, 0),
]
const LIGHTS := [
	Rect2(-920, -505, 40, 10), Rect2(-920, 95, 40, 10), Rect2(180, 95, 40, 10),
	Rect2(-20, 695, 40, 10), Rect2(-2320, 945, 40, 10),
]
const LIGHT_PATH := [
	-1800, -500, -910, -500, -1300, 0, -500, 0, -890, -500, -175, -500, -175, -250,
	175, -250, 175, 0, -910, 100, -1300, 600, -500, 600, -890, 100, 190, 100,
	-200, 600, 600, 600, 210, 100, 1100, 100, 1100, 1400, 600, 1400, 10, 700,
	-10, 700, -600, 1400, -1950, 1400, -2290, 950, -2310, 950, -2650, 1400,
	-3025, 1400, -3025, 150, -2590, 150, -2600, -150, -1800, -150, -1800, -500,
]
const DEBRIS_AREAS := [[Vector2(-2250.0, 1330.0), 3000.0, 6],
	[Vector2(-3000.0, -800.0), 3280.0, 6], [Vector2(-1400.0, 410.0), 2300.0, 5]]


static func room(mirrored: bool) -> Dictionary:
	var direction := -1.0 if mirrored else 1.0
	var terrain: Array[Rect2] = []
	for rect: Rect2 in TERRAIN:
		terrain.append(_mirror_rect(rect, mirrored))
	var blocks: Array[Rect2] = []
	var debris_heal: Array[Vector2] = []
	var debris_ammo: Array[Vector2] = []
	for rect: Rect2 in BLOCKS:
		blocks.append(_mirror_rect(rect, mirrored))
	for area: Array in DEBRIS_AREAS:
		for _index in int(area[2]):
			var at := Vector2(float(area[0].x) + randf() * float(area[1]), area[0].y)
			if randf() < 0.15:
				(debris_heal if randf() < 0.5 else debris_ammo).append(_mirror_point(at, mirrored))
			else:
				var size := 18.0 + randf() * 25.0
				var body := Rect2(at, Vector2(size * (0.6 + randf()), size * (0.6 + randf())))
				blocks.append(_mirror_rect(body, mirrored))
	var lights: Array = []
	for rect: Rect2 in LIGHTS:
		lights.append([_mirror_rect(rect, mirrored), Color("#444444")])
	var outline := PackedVector2Array()
	for index in range(0, LIGHT_PATH.size(), 2):
		outline.append(Vector2(LIGHT_PATH[index] * direction, LIGHT_PATH[index + 1]))
	var triangle := GEOMETRY.polygon_at_centroid(Vector2(-2900.0 * direction, 225.0),
		[0, 0, 0, -500, 500 * direction, -500])
	var polygons: Array[PackedVector2Array] = [triangle]
	var exit_paint := _mirror_rect(Rect2(300.0, -250.0, 350.0, 250.0), mirrored)
	return {
		"title": "warehouse", "terrain": terrain, "terrain_polygons": polygons, "dynamic_blocks": blocks,
		"spawn": Vector2(25.0 * direction, -55.0), "exit": Vector2((425.0 if not mirrored else -525.0), -20.0),
		"exit_bottom": 10.0, "zoom": 1300.0, "world_color": Color("#dcdcde"), "direction": direction,
		"background": [[exit_paint, Color("#ccffff")]], "foreground": lights, "shadows": [outline],
		"fall_mode": &"start", "block_cleanup_y": INF, "block_fall_height": 6000.0,
		"starting_supply": Vector2(-2000.0 * direction, 350.0), "early_supply": false,
		"debris_heal": debris_heal, "debris_ammo": debris_ammo,
		"friction_block": _mirror_rect(Rect2(-1418.0, 773.0, 11.0, 102.0), mirrored),
		"mob_spots": MOB_SPOTS, "boss_spots": [Vector2(-800.0, -1300.0)],
		"boss_choices": [[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"],
			[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"],
			[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"]],
		# 遭遇生成器负责镜像敌人和首领的点位。
		"second_boss": Vector2(300.0, -800.0),
		"second_boss_choices": [&"shooterBoss", &"shieldingBoss"],
		"elevators": [
			[Vector2(-1650.0 * direction, 520.0), Vector2(260.0, 40.0), 27.0],
			[Vector2(950.0 * direction, 1320.0), Vector2(260.0, 40.0), 627.0],
			[Vector2(-2770.0 * direction, 1270.0), Vector2(160.0, 40.0), 620.0],
		],
	}


static func _mirror_rect(rect: Rect2, mirrored: bool) -> Rect2:
	return Rect2(-rect.end.x, rect.position.y, rect.size.x, rect.size.y) if mirrored else rect


static func _mirror_point(point: Vector2, mirrored: bool) -> Vector2:
	return Vector2(-point.x, point.y) if mirrored else point
