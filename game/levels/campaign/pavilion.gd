extends RefCounted

# Pavilion 沿用原版的多层庭院和高处出口，消失平台独立管理碰撞和计时。
const TERRAIN := [
	Rect2(-200, -750, 1500, 100), Rect2(-575, 0, 2150, 165), Rect2(-1300, 275, 4025, 3300),
	Rect2(-1050, 0, 325, 50), Rect2(-775, 0, 50, 140), Rect2(-200, -750, 100, 600),
	Rect2(2475, -1800, 250, 2300), Rect2(1200, -750, 100, 450), Rect2(1200, -375, 250, 75),
	Rect2(125, -10, 850, 50), Rect2(175, -20, 750, 50), Rect2(1950, -1500, 225, 25),
	Rect2(-1300, -1800, 250, 2300), Rect2(650, -1800, 225, 225),
	Rect2(-575, -1800, 50, 200), Rect2(-1050, -1800, 525, 75), Rect2(-1050, -1450, 700, 75),
]
const VANISH_PLATFORMS := [
	Rect2(-725, 13, 150, 25), Rect2(-525, -150, 425, 150), Rect2(-475, -300, 275, 150),
	Rect2(-425, -450, 225, 150), Rect2(-375, -600, 175, 150), Rect2(-325, -750, 125, 150),
	Rect2(1900, -25, 325, 25), Rect2(1925, -375, 275, 25), Rect2(1950, -725, 225, 25),
	Rect2(1950, -1075, 225, 25), Rect2(1350, -1075, 225, 25), Rect2(1637, -1300, 225, 25),
	Rect2(600, -1575, 100, 225), Rect2(825, -1575, 100, 225), Rect2(1125, -1800, 625, 25),
	Rect2(-50, -1800, 450, 25),
]
const DYNAMIC_BLOCKS := [
	Rect2(-1050, -75, 75, 75), Rect2(-573, 170, 30, 105), Rect2(1350, -175, 150, 175),
	Rect2(1350, -600, 125, 225), Rect2(1575, 50, 50, 225), Rect2(215, -1175, 100, 100),
	Rect2(225, -850, 50, 100), Rect2(1050, -1825, 250, 20),
]
const MOB_SPOTS := [
	Vector3(-1175, -1975, 0), Vector3(275, -1500, 0), Vector3(700, -1875, 0),
	Vector3(2000, -800, 0), Vector3(2600, -1850, 0), Vector3(1425, -525, 0),
	Vector3(2025, -1600, 0), Vector3(1625, -1875, 0), Vector3(-150, -1975, 0),
	Vector3(900, -825, 1), Vector3(1050, -50, 1),
]
# 原版 mover 是固定位置的输送带，而不是往返移动的刚体平台。
const MOVER := Rect2(-525, 270, 2050, 75)
const MOVER_SPEED := 15.0
const SUPPLY_POINTS := [Vector2(2075, -1525), Vector2(2550, -1825), Vector2(1975, 250)]
const BOSS_CHOICES := [
	[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"],
	[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"],
	[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"],
]


# 生成正向或左右镜像的关卡数据，并把随机路线点交给正式遭遇系统。
static func room(mirrored: bool) -> Dictionary:
	var direction := -1.0 if mirrored else 1.0
	var terrain: Array[Rect2] = []
	for rect: Rect2 in TERRAIN:
		terrain.append(_mirror_rect(rect, mirrored))
	var vanish_platforms: Array[Rect2] = []
	for rect: Rect2 in VANISH_PLATFORMS:
		vanish_platforms.append(_mirror_rect(rect, mirrored))
	# 复用原版的两组随机支撑块高度。
	if randf() < 0.5:
		terrain.append(_mirror_rect(Rect2(500, -1350, 525, 425), mirrored))
		terrain.append(_mirror_rect(Rect2(25, -1050, 300, 198), mirrored))
	else:
		terrain.append(_mirror_rect(Rect2(500, -1350, 525, 497), mirrored))
		terrain.append(_mirror_rect(Rect2(25, -1050, 300, 150), mirrored))
	var blocks: Array[Rect2] = []
	for rect: Rect2 in DYNAMIC_BLOCKS:
		blocks.append(_mirror_rect(rect, mirrored))
	var debris_heal: Array[Vector2] = []
	var debris_ammo: Array[Vector2] = []
	for at: Vector2 in SUPPLY_POINTS:
		(debris_heal if randf() < 0.5 else debris_ammo).append(_mirror_point(at, mirrored))
	var exit_x := 750.0 if mirrored else -850.0
	var background_rect := _mirror_rect(Rect2(-1075, -1800, 3575, 2100), mirrored)
	var exit_paint := _mirror_rect(Rect2(-1050, -1800, 525, 350), mirrored)
	var header_shadow := _mirror_rect(Rect2(-575, 150, 2150, 150), mirrored)
	return {
		"title": "pavilion", "terrain": terrain, "dynamic_blocks": blocks,
		"vanish_platforms": vanish_platforms,
		"belts": [[_mirror_rect(MOVER, mirrored), MOVER_SPEED * direction]],
		"spawn": Vector2(900.0 if mirrored else -900.0, 225.0),
		"exit": Vector2(exit_x, -1475.0), "exit_bottom": 25.0,
		"direction": direction, "zoom": 1500.0, "world_color": Color("#dcdcde"),
		# 正式关不使用训练关右侧出口方块清理线；只回收落出世界的方块。
		"fall_mode": &"start", "block_cleanup_y": INF, "block_fall_height": 6000.0,
		"starting_supply": _mirror_point(Vector2(768, -1850), mirrored),
		"debris_heal": debris_heal, "debris_ammo": debris_ammo, "early_supply": false,
		"background": [[background_rect, Color(0.0, 0.039, 0.118, 0.04)],
			[exit_paint, Color("#ccffff")]],
		"foreground": [[header_shadow, Color(0.267, 0.267, 0.267, 0.93)]],
		"mob_spots": MOB_SPOTS, "boss_spots": [Vector2(2050, -2025)],
		"boss_choices": BOSS_CHOICES, "second_boss": Vector2(100, -1500),
		"second_boss_choices": [&"shooterBoss", &"shieldingBoss"],
	}


# 保持矩形宽高，并将左上角映射到水平镜像侧。
static func _mirror_rect(rect: Rect2, mirrored: bool) -> Rect2:
	return Rect2(-rect.end.x, rect.position.y, rect.size.x, rect.size.y) if mirrored else rect


# 镜像补给点时只改变横坐标。
static func _mirror_point(point: Vector2, mirrored: bool) -> Vector2:
	return Vector2(-point.x, point.y) if mirrored else point
