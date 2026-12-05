extends RefCounted

# Office 保留原版办公室的多层地形、固定方块和单按钮滑门。
const TERRAIN := [
	Rect2(-600, 0, 2000, 325), Rect2(1400, 25, 1600, 300), Rect2(3000, 0, 2000, 325),
	Rect2(-600, -1700, 50, 1900), Rect2(1550, -2000, 50, 550), Rect2(1350, -1500, 50, 1125),
	Rect2(-600, -1750, 1300, 50), Rect2(700, -2000, 50, 300), Rect2(700, -2025, 900, 75),
	Rect2(-300, -1500, 1900, 75), Rect2(800, -1480, 50, 375),
	Rect2(-600, -1000, 1100, 50), Rect2(600, -1000, 500, 50), Rect2(375, -600, 350, 150),
	Rect2(-300, -500, 1690, 50), Rect2(1390, 17, 30, 20), Rect2(1390, 9, 20, 20),
	Rect2(2980, 17, 30, 20), Rect2(2990, 9, 30, 20),
	Rect2(3000, -1000, 50, 625), Rect2(4950, -1300, 50, 1100), Rect2(4150, -600, 350, 150),
	Rect2(3650, -1300, 50, 700), Rect2(3650, -1325, 1350, 75),
	Rect2(3025, -600, 250, 125), Rect2(3175, -550, 175, 75),
	Rect2(3000, -1000, 700, 50), Rect2(3010, -500, 1690, 50),
]
const BLOCKS := [
	Rect2(-295, -1540, 40, 40), Rect2(-298, -1580, 40, 40), Rect2(1500, -1540, 30, 30),
	Rect2(800, -1106, 50, 106), Rect2(700, -200, 100, 100), Rect2(700, -300, 100, 100),
	Rect2(700, -400, 100, 100), Rect2(4250, -700, 50, 100), Rect2(3665, -600, 20, 100),
]
const MOB_SPOTS := [
	Vector3(4575, -560, 1), Vector3(1315, -880, 1), Vector3(800, -600, 1), Vector3(4100, -225, 0),
	Vector3(-250, -700, 0), Vector3(4500, -225, 0), Vector3(3250, -225, 0), Vector3(-100, -225, 0),
	Vector3(1150, -225, 0), Vector3(2000, -225, 0), Vector3(450, -225, 0), Vector3(100, -1200, 0),
	Vector3(950, -1150, 0), Vector3(1800, -800, 0), Vector3(4150, -1000, 0),
]
const SHADE_RECTS := [
	Rect2(3650, -1300, 1300, 1300), Rect2(3000, -1000, 650, 1000),
	Rect2(750, -1950, 800, 450), Rect2(750, -1450, 650, 1450), Rect2(-550, -1700, 1300, 1700),
]


# reversed 交换路线端点；玩家、敌人和补给的镜像由正式路线共用逻辑处理。
static func room(reversed: bool, mirrored: bool) -> Dictionary:
	var direction := -1.0 if mirrored else 1.0
	var terrain: Array[Rect2] = []
	for rect: Rect2 in TERRAIN:
		terrain.append(_mirror_rect(rect, mirrored))
	# 反向入口从右侧接入时，二层右楼梯补足到原版右侧平台。
	var second_floor_stairs := _stairs(1340, -1000, 4, 250, 350, true) if reversed else \
		_stairs(-600, -1000, 4, 250, 350, false)
	for stair: Rect2 in second_floor_stairs:
		terrain.append(_mirror_rect(stair, mirrored))
	for stair: Rect2 in _stairs(1340, -500, 4, 250, 350, true):
		terrain.append(_mirror_rect(stair, mirrored))
	for stair: Rect2 in _stairs(-600, 0, 4, 250, 350, false):
		terrain.append(_mirror_rect(stair, mirrored))
	for stair: Rect2 in _stairs(4950, 0, 4, 250, 350, true):
		terrain.append(_mirror_rect(stair, mirrored))
	var blocks: Array[Rect2] = []
	for rect: Rect2 in BLOCKS:
		blocks.append(_mirror_rect(rect, mirrored))
	var background: Array = []
	var painted_exit := Rect2(725, -1950, 825, 450) if reversed else Rect2(3050, -950, 625, 500)
	background.append([_mirror_rect(painted_exit, mirrored), Color("#ddffff")])
	var foreground: Array = []
	for rect: Rect2 in SHADE_RECTS:
		foreground.append([_mirror_rect(rect, mirrored), Color(0.0, 0.0, 0.0, 0.1)])
	var button_x := 3800.0 if reversed else 525.0
	if mirrored:
		button_x = -button_x - 126.0
	var closed_door := Rect2(3012, -400, 25, 400) if reversed else Rect2(1362, -400, 25, 400)
	closed_door = _mirror_rect(closed_door, mirrored)
	var spawn_x := 3137.0 if reversed else 1200.0
	var spawn_y := -650.0 if reversed else -1550.0
	var exit_x := 1375.0 if reversed else 3088.0
	var exit_y := -1520.0 if reversed else -620.0
	if mirrored:
		spawn_x = -spawn_x
		exit_x = -exit_x - 100.0
	return {
		"title": "office", "terrain": terrain, "dynamic_blocks": blocks,
		"button": Vector2(button_x, 0.0),
		"field_puzzle": {"door": closed_door, "door_travel": 355.0, "door_step": 1.5},
		"spawn": Vector2(spawn_x, spawn_y), "exit": Vector2(exit_x, exit_y),
		"exit_bottom": 20.0, "zoom": 1400.0, "world_color": Color("#e0e5e0"), "direction": direction,
		"background": background, "foreground": foreground,
		"fall_mode": &"campaign_default", "block_cleanup_y": INF,
		"block_fall_height": 6000.0, "starting_supply": Vector2(-525.0 * direction, -700.0),
		"early_supply": true, "debris_heal": [], "debris_ammo": [], "mob_spots": MOB_SPOTS,
		"boss_spots": [Vector2(2800, -1400), Vector2(2200, -450), Vector2(2850, -80)],
		"boss_choices": [[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"],
			[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"],
			[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"]],
		"second_boss": Vector2(1875.0, -675.0),
		"second_boss_choices": [&"shooterBoss", &"shieldingBoss"],
	}


# 按原版 spawnStairs 的矩形组合生成阶梯碰撞体。
static func _stairs(x: float, y: float, count: int, width: float, height: float,
	step_right: bool) -> Array[Rect2]:
	var stair_rects: Array[Rect2] = []
	var full_width := width + 50.0
	for index in count:
		if step_right:
			stair_rects.append(Rect2(x - full_width / count * (1.0 + index),
				y - height + index * height / count, full_width / count + 50.0,
				height - index * height / count + 50.0))
		else:
			stair_rects.append(Rect2(x + index * full_width / count,
				y - height + index * height / count, full_width / count + 50.0,
				height - index * height / count + 50.0))
	return stair_rects


# 把左上角矩形换到镜像侧，并保持宽高不变。
static func _mirror_rect(rect: Rect2, mirrored: bool) -> Rect2:
	return Rect2(-rect.end.x, rect.position.y, rect.size.x, rect.size.y) if mirrored else rect
