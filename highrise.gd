extends RefCounted

# Highrise 使用三栋高差建筑和两部自动往返电梯，出口位于第三栋建筑顶部。
const TERRAIN := [
	Rect2(-350, -660, 100, 20), Rect2(-2225, 0, 2475, 150), Rect2(175, -1000, 75, 1100), Rect2(-600, -1075, 50, 475),
	Rect2(-600, -650, 625, 50), Rect2(-1300, -650, 500, 50), Rect2(-600, -200, 500, 250),
	Rect2(-925, -1575, 50, 325), Rect2(-1675, -1575, 650, 50), Rect2(-600, -1150, 850, 175),
	Rect2(-1850, -1150, 1050, 175), Rect2(-4450, -600, 2300, 750), Rect2(-2225, -450, 175, 550),
	Rect2(-3425, -1325, 525, 75), Rect2(-3425, -2200, 525, 50), Rect2(-2600, -1700, 450, 50),
	Rect2(-2515, -2000, 180, 50), Rect2(-4450, -1000, 100, 500),
	Rect2(-4450, -1750, 800, 1050), Rect2(-4000, -2390, 200, 800), Rect2(-4450, -2775, 475, 1125),
	Rect2(-4450, -3075, 25, 300), Rect2(-4450, -3075, 450, 25), Rect2(-4025, -3075, 25, 100),
]
const BLOCKS := [
	Rect2(-1000, -675, 25, 25), Rect2(-500, -300, 100, 100), Rect2(-425, -1375, 400, 225),
	Rect2(-1475, -1275, 250, 125), Rect2(-1907, -1600, 550, 25), Rect2(-2275, -2700, 50, 60),
	Rect2(-3410, -1425, 50, 50), Rect2(-3390, -1525, 40, 60),
	Rect2(-3715, -2050, 50, 50), Rect2(-2970, -2250, 50, 50), Rect2(-3080, -2250, 40, 40),
	Rect2(-3420, -650, 50, 50), Rect2(-3900, -2400, 50, 50), Rect2(-3300, -750, 150, 150),
	Rect2(-1600, -125, 125, 125), Rect2(-1560, -200, 75, 75),
]
const LIFT_TRACKS := [Rect2(-700, -1140, 2, 975), Rect2(-3540, -1720, 2, 770)]
const MOB_SPOTS := [
	Vector3(-2500, -2700, 0), Vector3(-3200, -750, 0), Vector3(-1875, -775, 0), Vector3(-950, -1675, 0),
	Vector3(-1525, -1750, 0), Vector3(-1375, -1400, 0), Vector3(-1625, -1275, 0), Vector3(-1900, -1250, 0),
	Vector3(-2250, -1850, 0), Vector3(-2475, -2200, 0), Vector3(-3000, -1475, 0), Vector3(-3850, -2500, 0),
	Vector3(-3650, -2125, 0), Vector3(-4010, -3200, 0), Vector3(-3500, -1825, 0), Vector3(-975, -100, 0),
	Vector3(-1050, -725, 0), Vector3(-1525, -100, 0), Vector3(-525, -1700, 0), Vector3(-125, -1500, 0),
	Vector3(-325, -1900, 0), Vector3(-550, -100, 0),
]


# 镜像地图，并保留两部电梯连接的上下通道。
static func room(mirrored: bool) -> Dictionary:
	var direction := -1.0 if mirrored else 1.0
	var terrain: Array[Rect2] = []
	var blocks: Array[Rect2] = []
	for rect: Rect2 in TERRAIN:
		terrain.append(_mirror_rect(rect, mirrored))
	for rect: Rect2 in BLOCKS:
		blocks.append(_mirror_rect(rect, mirrored))
	var background: Array = [
		[_mirror_rect(Rect2(-4450, -3075, 4700, 3075), mirrored), Color("#d4d4d7")],
		[_mirror_rect(Rect2(-4425, -3050, 425, 275), mirrored), Color("#ccffff")],
	]
	for track: Rect2 in LIFT_TRACKS:
		background.append([_mirror_rect(track, mirrored), Color("#444444")])
	return {
		"title": "highrise", "terrain": terrain, "dynamic_blocks": blocks,
		"spawn": Vector2(-300.0 * direction, -700.0),
		"exit": Vector2((-4275.0 if not mirrored else 4175.0), -2795.0), "exit_bottom": 15.0, "zoom": 1500.0,
		"world_color": Color("#dcdcde"), "direction": direction, "fall_mode": &"start",
		"block_cleanup_y": INF, "block_fall_height": 6000.0,
		"background": background,
		"foreground": [
			[_mirror_rect(Rect2(-4450, -750, 800, 200), mirrored), Color(0.251, 0.251, 0.251, 0.97)],
			[_mirror_rect(Rect2(-1830, -1150, 2030, 1150), mirrored), Color(0, 0, 0, 0.12)],
			[_mirror_rect(Rect2(-3410, -2150, 495, 1550), mirrored), Color(0, 0, 0, 0.12)],
			[_mirror_rect(Rect2(-2585, -1675, 420, 1125), mirrored), Color(0, 0, 0, 0.12)],
			[_mirror_rect(Rect2(-1650, -1575, 775, 450), mirrored), Color(0, 0, 0, 0.12)],
			[_mirror_rect(Rect2(-2500, -1975, 150, 300), mirrored), Color(0, 0, 0, 0.12)],
		],
		"starting_supply": Vector2(-3906.0 * direction, -2467.0),
		"debris_heal": [_mirror_point(Vector2(-4300, -700), mirrored)],
		"debris_ammo": [_mirror_point(Vector2(-4200, -700), mirrored), _mirror_point(Vector2(-4000, -700), mirrored)],
		"mob_spots": MOB_SPOTS,
		"boss_spots": [Vector2(-2400, -2650)],
		"boss_choices": [[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"],
			[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"],
			[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"]],
		"second_boss": Vector2(-1825, -1975),
		"second_boss_choices": [&"shooterBoss", &"shieldingBoss"],
		"elevators": [
			[_mirror_point(Vector2(-790, -190), mirrored), Vector2(180, 25), -1150.0],
			[_mirror_point(Vector2(-3630, -970), mirrored), Vector2(180, 25), -1740.0],
		],
	}


static func _mirror_point(point: Vector2, mirrored: bool) -> Vector2:
	return Vector2(-point.x, point.y) if mirrored else point


static func _mirror_rect(rect: Rect2, mirrored: bool) -> Rect2:
	return Rect2(-rect.end.x, rect.position.y, rect.size.x, rect.size.y) if mirrored else rect
