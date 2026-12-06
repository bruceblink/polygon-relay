extends RefCounted

const TERRAIN := [
	Rect2(-100, -20, 100, 20), Rect2(-600, 0, 5400, 300), Rect2(-300, -350, 50, 400),
	Rect2(-300, -10, 500, 50), Rect2(-300, -350, 500, 50), Rect2(150, -350, 50, 200),
	Rect2(700, -1100, 400, 990), Rect2(1600, -400, 1500, 500), Rect2(1345, -1100, 250, 25),
	Rect2(1755, -1100, 250, 25), Rect2(1300, -1850, 800, 50), Rect2(1300, -2150, 50, 350),
	Rect2(1300, -2150, 450, 50), Rect2(2400, -850, 600, 300), Rect2(2500, -1450, 450, 350),
	Rect2(2500, -1675, 50, 300), Rect2(2500, -1700, 300, 50), Rect2(3275, -750, 200, 25),
	Rect2(3275, -1300, 200, 25), Rect2(3800, -1100, 400, 990),
]
const BLOCKS := [
	[Rect2(3200, -1375, 300, 25), 0.9], [Rect2(1825, -1875, 400, 25), 0.9],
	[Rect2(1800, -600, 110, 150), 0.8], [Rect2(2557, -450, 35, 55), 0.7],
	[Rect2(2957, -450, 30, 15), 0.7], [Rect2(2900, -450, 60, 45), 0.7],
	[Rect2(915, -1200, 60, 100), 0.95], [Rect2(925, -1300, 50, 100), 0.95],
	[Rect2(2925, -1100, 25, 250), 0.8], [Rect2(3325, -1550, 50, 200), 0.3],
	[Rect2(1025, -1110, 400, 25), 0.9], [Rect2(1425, -1110, 115, 25), 0.9],
	[Rect2(1540, -1110, 300, 25), 0.9],
]
const BACKGROUND := [
	[Rect2(1350, -2100, 400, 250), Color("#d4f4f4")],
	[Rect2(3350, -1300, 50, 1325), Color("#d4d4d7")],
	[Rect2(1300, -1800, 750, 1800), Color("#d4d4d7")],
]
const FOREGROUND := [
	[Rect2(2500, -1100, 450, 250), Color(0, 0, 0, 0.1)],
	[Rect2(2400, -550, 600, 150), Color(0, 0, 0, 0.1)],
	[Rect2(2550, -1650, 250, 200), Color(0, 0, 0, 0.1)],
	[Rect2(700, -110, 400, 110), Color(0, 0, 0, 0.2)],
	[Rect2(3800, -110, 400, 110), Color(0, 0, 0, 0.2)],
	[Rect2(-250, -300, 450, 300), Color(0, 0, 0, 0.15)],
]
const MOB_SPOTS := [
	Vector3(-100, -1300, 0), Vector3(1850, -600, 1), Vector3(3200, -100, 1), Vector3(4450, -100, 1),
	Vector3(2700, -475, 1), Vector3(2650, -975, 0), Vector3(2650, -1550, 0), Vector3(4150, -200, 0),
	Vector3(1700, -1300, 0), Vector3(1850, -1950, 0), Vector3(2610, -1880, 0), Vector3(3350, -950, 0),
	Vector3(1690, -2250, 0), Vector3(2200, -600, 0), Vector3(850, -1300, 0), Vector3(-100, -1700, 0),
]


# 保留原版的非种子抽样。镜像关仍从相同坐标表生成。
static func room(mirrored: bool) -> Dictionary:
	var direction := -1.0 if mirrored else 1.0
	var blocks: Array[Rect2] = []
	var debris_heal: Array[Vector2] = []
	var debris_ammo: Array[Vector2] = []
	for _index in 16:
		if randf() < 0.15:
			var orbs := debris_heal if randf() < 0.5 else debris_ammo
			orbs.append(Vector2(direction * randf_range(750.0, 4450.0), -2200.0))
		else:
			var size := randf_range(18.0, 43.0)
			blocks.append(_mirror_rect(Rect2(randf_range(750.0, 4450.0), -2200.0,
				size * randf_range(0.6, 1.6), size * randf_range(0.6, 1.6)), mirrored))
	for entry: Array in BLOCKS:
		if randf() < entry[1]:
			blocks.append(_mirror_rect(entry[0], mirrored))
	if randf() < 0.9:
		blocks.append(_mirror_rect(Rect2(2300, -1720, 400, 20), mirrored))
		blocks.append(_mirror_rect(Rect2(2590, -1780, 80, 80), mirrored))
	if randf() < 0.8:
		blocks.append(_mirror_rect(Rect2(1400, -75, 200, 75), mirrored))
		blocks.append(_mirror_rect(Rect2(1525, -125, 50, 50), mirrored))
	var terrain: Array[Rect2] = []
	for rect: Rect2 in TERRAIN:
		terrain.append(_mirror_rect(rect, mirrored))
	var background: Array = []
	var foreground: Array = []
	for entry: Array in BACKGROUND:
		background.append([_mirror_rect(entry[0], mirrored), entry[1]])
	for entry: Array in FOREGROUND:
		foreground.append([_mirror_rect(entry[0], mirrored), entry[1]])
	return {
		"title": "skyscrapers", "terrain": terrain, "dynamic_blocks": blocks,
		"friction_block": _mirror_rect(Rect2(170, -130, 14, 140), mirrored),
		"spawn": Vector2(-50 * direction, -60), "exit": Vector2(-1600.0 if mirrored else 1500.0, -1865),
		"exit_bottom": 15.0, "zoom": 2000.0, "world_color": Color("#dcdcde"),
		"background": background, "foreground": foreground, "direction": direction,
		"fall_mode": &"start", "block_cleanup_y": INF, "block_fall_height": 6000.0,
		"starting_supply": Vector2(2625 * direction, -1525),
		"debris_heal": debris_heal, "debris_ammo": debris_ammo,
		"mob_spots": MOB_SPOTS, "boss_area": Rect2(2800, -2200, 200, 200), "second_boss": Vector2(4000, -1825),
		"boosts": [
			[Vector2(525 * direction, 35), 1300.0, 0.0],
			[Vector2(4700 * direction, 23), 1400.0, -0.15 * direction],
		],
	}


static func _mirror_rect(rect: Rect2, mirrored: bool) -> Rect2:
	return Rect2(-rect.end.x, rect.position.y, rect.size.x, rect.size.y) if mirrored else rect
