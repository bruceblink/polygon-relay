extends RefCounted

# n-gon f6f42e8 labs() lootOptions：一个模板，独立抽取上层或下层奖励舱。
const GEOMETRY := preload("res://game/levels/level_geometry.gd")


static func build(at: Vector2, upper: bool) -> Dictionary:
	var terrain: Array[Rect2] = []
	var polygons: Array[PackedVector2Array] = []
	for rect: Rect2 in [Rect2(1925, -325, 125, 150), Rect2(1925, -865, 125, 150),
		Rect2(-50, -325, 125, 150), Rect2(-50, -865, 125, 150),
		Rect2(1700, -500, 200, 25), Rect2(75, -500, 200, 25)]:
		terrain.append(Rect2(at + rect.position, rect.size))
	if upper:
		for rect: Rect2 in [Rect2(550, -650, 900, 25), Rect2(450, -660, 1100, 25),
			Rect2(450, -1315, 1100, 25)]:
			terrain.append(Rect2(at + rect.position, rect.size))
		polygons.append(GEOMETRY.polygon_at_centroid(at + Vector2(1000, 0),
			[575, 0, -575, 0, -450, -100, 450, -100]))
	else:
		for rect: Rect2 in [Rect2(400, -10, 1200, 50), Rect2(450, -20, 1100, 50),
			Rect2(450, -675, 1100, 25), Rect2(550, -685, 900, 25)]:
			terrain.append(Rect2(at + rect.position, rect.size))
	var spots: Array[Vector3] = [
		Vector3(at.x + 250, at.y - 650, 0),
		Vector3(at.x + (1800 if upper else 1825), at.y + (-625 if upper else -600), 0),
	]
	# 原版前两组随机群的 chance 为 0，第三组为 Infinity。
	# 保存原版候选位置与分组策略；实际正式遭遇分发在集成批次执行。
	var groups: Array[Vector3] = []
	for point: Vector2 in ([Vector2(300, -300), Vector2(650, -275), Vector2(1125, -300)]
		if upper else [Vector2(275, -1050), Vector2(675, -975), Vector2(1225, -975)]):
		groups.append(Vector3(at.x + point.x, at.y + point.y, 1.0 if groups.size() == 2 else 0.0))
	return {
		"origin": at, "upper": upper, "terrain": terrain, "terrain_polygons": polygons,
		"reward_at": at + Vector2(998, -973 if upper else -333),
		"background": [[Rect2(at + Vector2(450, -1290 if upper else -650),
			Vector2(1100, 650)), Color("#e4e4e9")]],
		"mob_spots": spots, "group_spots": groups,
	}
