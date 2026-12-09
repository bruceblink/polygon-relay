extends RefCounted

# Sewers 几何和机关数据。对照 n-gon f6f42e8 的 js/level.js sewers()。
# 地形、旋转机关与污水数据共用同一镜像方向。
const GEOMETRY := preload("res://game/levels/level_geometry.gd")
const TERRAIN := [
	Rect2(-50, -10, 100, 20), Rect2(-500, -600, 200, 800),
	Rect2(-400, -600, 3550, 200), Rect2(-400, 0, 3000, 200),
	Rect2(3050, -600, 200, 800), Rect2(3100, 0, 1200, 200), Rect2(4200, 0, 200, 1900),
	Rect2(3925, 2290, 310, 50), Rect2(3980, 2280, 200, 50),
	Rect2(2625, 2290, 650, 50), Rect2(2700, 2280, 500, 50),
	Rect2(2400, 0, 200, 1925), Rect2(600, 2300, 3750, 200),
	Rect2(4200, 1700, 5000, 200), Rect2(4150, 2300, 200, 400),
	Rect2(600, 1700, 2000, 200), Rect2(500, 1700, 200, 800), Rect2(675, 1875, 325, 150),
	Rect2(4450, 2900, 4900, 200), Rect2(4150, 2600, 400, 500),
	Rect2(6250, 2675, 700, 325), Rect2(8000, 2600, 600, 400),
	Rect2(6250, 1875, 700, 150), Rect2(8000, 1875, 600, 150),
	Rect2(9100, 1700, 900, 500), Rect2(9100, 2600, 900, 500),
	Rect2(9900, 1700, 200, 1400), Rect2(9300, 2590, 650, 25),
]
const DYNAMIC_BLOCKS := [
	Rect2(1450, -300, 150, 50), Rect2(3100, 410, 75, 100), Rect2(2450, -25, 250, 25),
	Rect2(3800, 275, 125, 125), Rect2(5875, 2725, 200, 200),
	Rect2(6800, 2490, 50, 50), Rect2(6800, 2540, 50, 50), Rect2(6800, 2590, 50, 50),
	Rect2(8225, 2225, 100, 100),
]
const MOB_SPOTS := [
	Vector3(8300, 2100, 0), Vector3(2575, -75, 1), Vector3(8125, 2450, 0),
	Vector3(3200, 250, 1), Vector3(2425, 2150, 0), Vector3(3500, 250, 1),
	Vector3(3800, 2175, 0), Vector3(2500, -275, 1), Vector3(4450, 2500, 0),
	Vector3(6350, 2525, 0), Vector3(1900, -250, 1), Vector3(1500, 2100, 0),
	Vector3(1700, -150, 1), Vector3(8800, 2725, 0), Vector3(7300, 2200, 0),
	Vector3(2075, 2025, 0), Vector3(3475, 2175, 0), Vector3(8900, 2825, 0),
	Vector3(9600, 2425, 0), Vector3(3600, 1725, 0), Vector3(4100, 1225, 0),
	Vector3(2825, 400, 0),
]
# 入口门、下降管三块平衡板和出口门都是无持续驱动力的固定轴刚体。
const PASSIVE_ROTORS := [
	Rect2(300, -395, 25, 390), Rect2(2605, 500, 390, 25),
	Rect2(2608, 1900, 584, 25), Rect2(9300, 2205, 25, 380),
	Rect2(2605, 1100, 390, 25),
]


static func room(mirrored: bool) -> Dictionary:
	var direction := -1.0 if mirrored else 1.0
	var terrain: Array[Rect2] = []
	for rect: Rect2 in TERRAIN:
		terrain.append(_mirror_rect(rect, mirrored))
	# 原版随机排列三处入口障碍。采用 Godot 的独立随机洗牌，
	# 不声称与 JavaScript 随机比较器的抽样分布逐步相同。
	var x_positions := [600, 1250, 2000]
	x_positions.shuffle()
	terrain.append(_mirror_rect(Rect2(x_positions[0], -200, 300, 100), mirrored))
	terrain.append(_mirror_rect(Rect2(x_positions[1], -250, 300, 300), mirrored))
	terrain.append(_mirror_rect(Rect2(x_positions[2], -150, 300, 200), mirrored))
	var polygons: Array[PackedVector2Array] = [
		GEOMETRY.polygon_at_centroid(Vector2(3500, 1000),
			[-500, -500, -400, -600, 400, -600, 500, -500, 500, 500, 400, 600, -400, 600, -500, 500]),
		GEOMETRY.polygon_at_centroid(Vector2(3600, 1950),
			[-400, -40, -350, -90, 350, -90, 400, -40, 400, 40, 350, 90, -350, 90, -400, 40]),
	]
	if mirrored:
		for i in polygons.size():
			for j in polygons[i].size():
				polygons[i][j].x = -polygons[i][j].x
			polygons[i].reverse()
	var blocks: Array[Rect2] = []
	for rect: Rect2 in DYNAMIC_BLOCKS:
		blocks.append(_mirror_rect(rect, mirrored))
	# 原版两段碎屑区域分别抽样 9 次、7 次。暂使用既有治疗/弹药补给池，
	# 其他原版科技与掉落类型由批次 D 补齐。
	var debris_heal: Array[Vector2] = []
	var debris_ammo: Array[Vector2] = []
	for region: Vector4 in [Vector4(4575, 2550, 1600, 9), Vector4(7000, 2550, 2000, 7)]:
		for _index in range(int(region.w)):
			if randf() < 0.15:
				var at := Vector2((region.x + randf() * region.z) * direction, region.y)
				(debris_heal if randf() < 0.5 else debris_ammo).append(at)
			else:
				var size := randf_range(18.0, 43.0)
				var rect := Rect2(region.x + randf() * region.z, region.y,
					size * randf_range(0.6, 1.6), size * randf_range(0.6, 1.6))
				blocks.append(_mirror_rect(rect, mirrored))
	var rotors: Array[Dictionary] = []
	# 原版镜像主动转子有 50 个单位的中心偏差，保留源坐标而非强行对称。
	rotors.append({"rect": Rect2(-5600, 2390, 850, 50) if mirrored else Rect2(4700, 2390, 850, 50),
		"drive_force": -0.001 * direction, "air_friction": 0.01})
	for rect: Rect2 in PASSIVE_ROTORS:
		rotors.append({"rect": _mirror_rect(rect, mirrored), "drive_force": 0.0, "air_friction": 0.001})
	return {
		"title": "sewers", "terrain": terrain, "terrain_polygons": polygons,
		"dynamic_blocks": blocks, "rotors": rotors,
		"spawn": Vector2(0, -50), "exit": Vector2(-9800 if mirrored else 9700, 2570),
		"exit_bottom": 20.0, "direction": direction, "zoom": 1800.0,
		"world_color": Color("#bbbfbc"),
		"terrain_color": Color("#3d4240"), "fall_mode": &"campaign_default",
		"block_cleanup_y": INF, "block_fall_height": 6000.0,
		"starting_supply": Vector2(6350.0 * direction, 2600),
		"debris_heal": debris_heal, "debris_ammo": debris_ammo, "early_supply": true,
		"background": [[_mirror_rect(Rect2(9100, 2200, 800, 400), mirrored), Color("#b9cbc9")],
			[_mirror_rect(Rect2(6250, 2025, 700, 650), mirrored), Color(0, 0, 0, 0.03)],
			[_mirror_rect(Rect2(8000, 2025, 600, 575), mirrored), Color(0, 0, 0, 0.03)]],
		"mob_spots": MOB_SPOTS, "boss_area": Rect2(6000, 2300, 0, 0),
		"second_boss": Vector2(7725, 2275),
		"sewage": _mirror_rect(Rect2(4550, 2750, 4550, 150), mirrored),
		"sewage_button": _mirror_rect(Rect2(6600, 2675, 126, 0), mirrored).position,
		"drips": [
			Vector4(6100.0 * direction, 1900, 2900, 100),
			Vector4(7300.0 * direction, 1900, 2900, 150),
			Vector4(8750.0 * direction, 1900, 2900, 70),
		],
	}


static func _mirror_rect(rect: Rect2, mirrored: bool) -> Rect2:
	return Rect2(-rect.end.x, rect.position.y, rect.size.x, rect.size.y) if mirrored else rect
