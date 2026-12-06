extends RefCounted

# Rooftops 实现原版常见的左上入口、屋顶平台和右侧出口路线。
# 原版另有反向布局，本图固定采用常见方向；fallMode=position 改用路线通用的出界恢复。
const TERRAIN := [
	Rect2(3400, 0, 2150, 100), Rect2(-850, -2000, 2275, 100), Rect2(-700, -2350, 50, 400),
	Rect2(-700, -2010, 500, 50), Rect2(-700, -2350, 500, 50), Rect2(-250, -2350, 50, 200),
	Rect2(1850, -2000, 650, 50), Rect2(700, -2275, 600, 50), Rect2(1000, -1350, 410, 50),
	Rect2(-725, -1000, 2150, 100), Rect2(1710, -1000, 1565, 100), Rect2(3400, -1000, 75, 25),
	Rect2(3500, -1600, 350, 50), Rect2(1725, -1600, 1435, 50), Rect2(3450, -1000, 50, 580),
	Rect2(5450, -775, 100, 875), Rect2(3450, -1250, 1090, 50), Rect2(4500, -1250, 50, 415),
	Rect2(3450, -725, 1500, 50), Rect2(5100, -725, 400, 50), Rect2(4500, -735, 50, 635),
	Rect2(4500, -885, 100, 50), Rect2(3400, -275, 450, 275),
]
const BLOCKS := [
	Rect2(1300, -2125, 50, 125), Rect2(1307, -2225, 50, 100), Rect2(-240, -2150, 30, 36),
	Rect2(-240, -2115, 30, 36), Rect2(-240, -2080, 30, 35), Rect2(-240, -2045, 30, 35),
	Rect2(200, -2150, 80, 220), Rect2(1050, -2350, 30, 30), Rect2(350, -1100, 200, 100),
	Rect2(370, -1200, 100, 100), Rect2(360, -1300, 100, 100), Rect2(950, -1050, 300, 50),
	Rect2(-575, -1150, 125, 150), Rect2(2600, -1950, 100, 250), Rect2(2700, -1125, 125, 125),
	Rect2(2710, -1250, 125, 125), Rect2(2705, -1350, 75, 100), Rect2(3100, -1015, 375, 15),
	Rect2(3500, -850, 75, 125), Rect2(3460, -420, 30, 144), Rect2(3925, -1400, 100, 150),
	Rect2(4500, -100, 50, 100),
]
const MOB_SPOTS := [
	Vector3(4100, -100, 1), Vector3(4600, -100, 1), Vector3(3765, -450, 0), Vector3(2200, -1775, 1),
	Vector3(4000, -825, 1), Vector3(-350, -3400, 1), Vector3(4250, -1350, 0), Vector3(2550, -1350, 0),
	Vector3(1875, -1075, 0), Vector3(1120, -1200, 0), Vector3(3000, -1150, 0), Vector3(3200, -1150, 0),
	Vector3(3300, -1750, 0), Vector3(3650, -1350, 0), Vector3(3600, -1800, 0), Vector3(5200, -100, 0),
	Vector3(5275, -900, 0), Vector3(0, -1075, 0),
]
const BACKGROUND := [
	[Rect2(3460, -700, 1090, 800), Color("#d4f4f4")],
	[Rect2(5450, -775, 100, 875), Color("#d4d4d7")],
]
const FOREGROUND := [
	Rect2(710, -2225, 580, 225), Rect2(3510, -1550, 330, 300), Rect2(1735, -900, 1515, 1900),
	Rect2(1735, -1550, 1405, 550), Rect2(1860, -1950, 630, 350), Rect2(-700, -1950, 2100, 2950),
	Rect2(3400, 100, 2150, 900), Rect2(4550, -725, 900, 725), Rect2(3460, -1250, 1080, 550),
]
const DEBRIS_AREAS := [[1650.0, -1800.0, 3800.0, 16]]


static func room(mirrored: bool) -> Dictionary:
	var direction := -1.0 if mirrored else 1.0
	var terrain: Array[Rect2] = []
	for rect: Rect2 in TERRAIN:
		terrain.append(_mirror_rect(rect, mirrored))
	for index in 3:
		var width := 200.0 / 3.0
		var stair := Rect2(3800.0 - width * (1.0 + index), -206.0 + index * 206.0 / 3.0,
			width + 50.0, 206.0 - index * 206.0 / 3.0 + 50.0)
		terrain.append(_mirror_rect(stair, mirrored))
	var blocks: Array[Rect2] = []
	var debris_heal: Array[Vector2] = []
	var debris_ammo: Array[Vector2] = []
	for rect: Rect2 in BLOCKS:
		blocks.append(_mirror_rect(rect, mirrored))
	if randf() < 0.6:
		blocks.append(_mirror_rect(Rect2(4850, -750, 300, 25), mirrored))
	for area: Array in DEBRIS_AREAS:
		for _index in int(area[3]):
			var at := Vector2(randf_range(float(area[0]), float(area[0]) + float(area[2])), area[1])
			if randf() < 0.15:
				(debris_heal if randf() < 0.5 else debris_ammo).append(_mirror_point(at, mirrored))
			else:
				var size := randf_range(18.0, 43.0)
				var rect := Rect2(at, Vector2(size * randf_range(0.6, 1.6), size * randf_range(0.6, 1.6)))
				blocks.append(_mirror_rect(rect, mirrored))
	var background: Array = []
	for entry: Array in BACKGROUND:
		background.append([_mirror_rect(entry[0], mirrored), entry[1]])
	var foreground: Array = []
	for rect: Rect2 in FOREGROUND:
		foreground.append([_mirror_rect(rect, mirrored), Color(0, 0, 0, 0.1)])
	var boss_choices := [
		[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"],
		[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"],
		[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"],
	]
	return {
		"title": "rooftops", "terrain": terrain, "dynamic_blocks": blocks,
		"spawn": Vector2(-450.0 * direction, -2060.0),
		"exit": Vector2(4225.0 * direction - (100.0 if mirrored else 0.0), -20.0),
		"exit_bottom": 20.0, "zoom": 1700.0, "world_color": Color("#dcdcde"), "direction": direction,
		"background": background, "foreground": foreground,
		"fall_mode": &"campaign_default", "block_cleanup_y": INF, "block_fall_height": 6000.0,
		"starting_supply": Vector2(3700.0 * direction, -1675.0), "early_supply": false,
		"debris_heal": debris_heal, "debris_ammo": debris_ammo,
		"mob_spots": MOB_SPOTS, "boss_spots": [Vector2(3200, -1900)], "boss_choices": boss_choices,
		"second_boss": Vector2(2175.0, -2425.0),
		"second_boss_choices": [&"shooterBoss", &"shieldingBoss"],
		"elevator": [Vector2(1567.5 * direction, -967.5), Vector2(235, 45), -1977.5],
		"boosts": [[Vector2(4950.0 * direction, 0.0), 1100.0, 0.0]],
	}


static func _mirror_rect(rect: Rect2, mirrored: bool) -> Rect2:
	return Rect2(-rect.end.x, rect.position.y, rect.size.x, rect.size.y) if mirrored else rect


static func _mirror_point(point: Vector2, mirrored: bool) -> Vector2:
	return Vector2(-point.x, point.y) if mirrored else point
