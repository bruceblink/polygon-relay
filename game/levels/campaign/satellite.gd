extends RefCounted

const GEOMETRY := preload("res://game/levels/level_geometry.gd")
const TERRAIN := [
	Rect2(-150, 240, 100, 30), Rect2(-575, -850, 325, 1400), Rect2(150, -510, 50, 365),
	Rect2(-350, 250, 6350, 300), Rect2(-350, -850, 550, 100), Rect2(150, -800, 50, 110),
	Rect2(-300, -400, 500, 150), Rect2(-500, -1900, 400, 50), Rect2(0, -1900, 400, 50),
	Rect2(-150, -1350, 200, 25), Rect2(150, -500, 1410, 100), Rect2(625, -2450, 1000, 50),
	Rect2(1725, -2800, 1000, 50), Rect2(1790, -300, 870, 100), Rect2(2850, -3150, 1000, 50),
	Rect2(5200, -725, 200, 870), Rect2(5300, -1075, 350, 1220), Rect2(3900, -300, 450, 50),
	Rect2(4675, -375, 450, 50), Rect2(4000, -1300, 200, 100), Rect2(4600, -1300, 450, 100),
	Rect2(4100, -2250, 100, 650), Rect2(4100, -3450, 100, 850), Rect2(4600, -3450, 100, 1850),
]
const POLYGONS := [
	[Vector2(175, 200), [625, 0, 300, 0, 425, -300, 500, -300]],
	[Vector2(2225, 250), [575, 0, -575, 0, -450, -100, 450, -100]],
	[Vector2(1125, -450), [325, 0, 250, 80, -250, 80, -325, 0, -250, -80, 250, -80]],
	[Vector2(2225, -250), [325, 0, 250, 80, -250, 80, -325, 0, -250, -80, 250, -80]],
	[Vector2(3350, 175), [425, 0, -425, 0, -275, -300, 275, -300]],
	[Vector2(4525, 250), [-650, 0, -625, -20, 625, -20, 650, 0]],
	[Vector2(4525, 237), [-550, 0, -525, -20, 525, -20, 550, 0]],
]
const BLOCKS := [
	Rect2(2100, 50, 80, 80), Rect2(2000, 50, 60, 60), Rect2(140, -2100, 150, 200),
	Rect2(1300, -3600, 150, 150), Rect2(2400, -2950, 150, 150), Rect2(3350, -150, 200, 120),
	Rect2(3675, -3470, 525, 20), Rect2(3600, -3450, 200, 300),
]
const BACKGROUND := [
	[Rect2(-250, -750, 420, 450), Color("#d4f4f4")], [Rect2(-300, -1900, 500, 1100), Color("#d0d4d6")],
	[Rect2(900, -2450, 450, 2050), Color("#d0d4d6")], [Rect2(2000, -2800, 450, 2500), Color("#d0d4d6")],
	[Rect2(3125, -3100, 450, 3300), Color("#d0d4d6")],
]
const FOREGROUND := [
	[Rect2(-250, -400, 1800, 775), Color(0, 0.07843, 0.15686, 0.25)],
	[Rect2(1800, -275, 850, 775), Color(0, 0.07843, 0.15686, 0.25)],
	[Rect2(5200, 125, 450, 200), Color(0, 0.07843, 0.15686, 0.25)],
	[Rect2(4000, -1200, 1050, 1500), Color(0, 0.07843, 0.15686, 0.1)],
	[Rect2(4100, -3450, 600, 2250), Color(0, 0.07843, 0.15686, 0.1)],
]
const MOB_SPOTS := [
	Vector3(4400, -3500, 1), Vector3(4800, -800, 1), Vector3(800, -2600, 0), Vector3(700, -600, 0),
	Vector3(3100, -3600, 0), Vector3(3300, -1000, 0), Vector3(4200, -250, 0), Vector3(4900, -1500, 0),
	Vector3(3800, 175, 0), Vector3(5750, 125, 0), Vector3(5900, -1500, 0), Vector3(4700, -800, 0),
	Vector3(1400, 200, 0), Vector3(2850, 175, 0), Vector3(2000, -2800, 0), Vector3(2400, -400, 0),
	Vector3(4475, -3550, 0),
]


static func room(mirrored: bool) -> Dictionary:
	var direction := -1.0 if mirrored else 1.0
	var terrain: Array[Rect2] = []
	for rect: Rect2 in TERRAIN:
		terrain.append(_mirror_rect(rect, mirrored))
	# 原版镜像移动多边形的质心，保留各边在局部坐标中的方向。
	var polygons: Array[PackedVector2Array] = []
	for entry: Array in POLYGONS:
		var center: Vector2 = entry[0]
		center.x *= direction
		polygons.append(GEOMETRY.polygon_at_centroid(center, entry[1]))
	var blocks: Array[Rect2] = []
	var debris_heal: Array[Vector2] = []
	var debris_ammo: Array[Vector2] = []
	for _index in 6:
		if randf() < 0.15:
			var debris := debris_heal if randf() < 0.5 else debris_ammo
			debris.append(Vector2(randf_range(1000.0, 2800.0) * direction, 20.0))
		else:
			var size := randf_range(18.0, 43.0)
			var rect := Rect2(randf_range(1000.0, 2800.0), 20.0, size * randf_range(0.6, 1.6), size * randf_range(0.6, 1.6))
			blocks.append(_mirror_rect(rect, mirrored))
	for rect: Rect2 in BLOCKS:
		blocks.append(_mirror_rect(rect, mirrored))
	var background: Array = []
	var foreground: Array = []
	for entry: Array in BACKGROUND:
		background.append([_mirror_rect(entry[0], mirrored), entry[1]])
	for entry: Array in FOREGROUND:
		foreground.append([_mirror_rect(entry[0], mirrored), entry[1]])
	return {
		"title": "satellite", "terrain": terrain, "terrain_polygons": polygons, "dynamic_blocks": blocks,
		"friction_blocks": [_mirror_rect(Rect2(170, -140, 20, 163), mirrored), _mirror_rect(Rect2(170, -690, 14, 180), mirrored)],
		"spawn": Vector2(-100.0 * direction, 210.0), "exit": Vector2(0.0 if mirrored else -100.0, -415.0),
		"exit_bottom": 15.0, "zoom": 1700.0, "world_color": Color("#dbdcde"), "direction": direction,
		"background": background, "foreground": foreground, "fall_mode": &"start",
		"block_cleanup_y": INF, "block_fall_height": 6000.0,
		"starting_supply": Vector2(4756.0 * direction, -1381.0), "early_supply": true,
		"debris_heal": debris_heal, "debris_ammo": debris_ammo, "mob_spots": MOB_SPOTS,
		"boss_point": Vector2(2800, -1400), "laser_boss_areas": [
			Rect2(2900, -2950, 300, 150), Rect2(1800, -2600, 250, 150),
			Rect2(3500, -2600, 250, 1000), Rect2(600, -2150, 200, 250),
		],
		"second_boss": Vector2(3950, -850), "boosts": [[Vector2(5875.0 * direction, 270.0), 1400.0, 0.0]],
		"elevator": [Vector2(4400.0 * direction, -1240.0), Vector2(380.0, 50.0), -3425.0],
	}


static func _mirror_rect(rect: Rect2, mirrored: bool) -> Rect2:
	return Rect2(-rect.end.x, rect.position.y, rect.size.x, rect.size.y) if mirrored else rect
