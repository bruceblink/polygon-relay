extends RefCounted

# n-gon f6f42e8 js/level.js labs() exitOptions。模板 0 是四块水平旋转板；
# 模板 1 的两个子变体分别采用细长板（含主动转子）和随机旋转方块。
const GEOMETRY := preload("res://game/levels/level_geometry.gd")


static func build(at: Vector2, variant: int, rng: RandomNumberGenerator,
	forced_style: int = -1) -> Dictionary:
	assert(variant == 0 or variant == 1)
	assert(forced_style >= -1 and forced_style <= 1)
	var style := 0 if variant == 0 else (forced_style if forced_style >= 0 else rng.randi_range(0, 1))
	var shelf_x := 1500.0 if variant == 0 else 1550.0
	var terrain: Array[Rect2] = [
		Rect2(at + Vector2(shelf_x, -950), Vector2(500, 25)),
		Rect2(at + Vector2(shelf_x + 50, -1300), Vector2(25, 175)),
	]
	var polygons: Array[PackedVector2Array] = []
	var blocks: Array[Rect2] = []
	var rotors: Array[Dictionary] = []
	var optional: Array[Rect2] = []
	if variant == 0:
		polygons.append(GEOMETRY.polygon_at_centroid(at + Vector2(1300, -125),
			[-400, 0, -250, -400, 250, -400, 400, 0]))
		optional.assign([Rect2(1075, -475, 125, 125), Rect2(500, -100, 125, 100),
			Rect2(200, -150, 100, 150), Rect2(1075, -1075, 100, 125)])
		for point: Vector2 in [Vector2(200, -500), Vector2(200, -950),
			Vector2(650, -750), Vector2(1250, -1000)]:
			rotors.append(_rotor(at + point, Vector2(30, 400), 0.0015, PI / 2.0, 0.03, 0.0))
	else:
		optional.assign([Rect2(1275, -475, 125, 125), Rect2(500, -100, 125, 100),
			Rect2(800, -150, 100, 150)])
		for rect: Rect2 in [Rect2(875, -50, 50, 50), Rect2(1025, -50, 50, 50)]:
			blocks.append(Rect2(at + rect.position, rect.size))
		if style == 0:
			for point: Vector2 in [Vector2(1300, -425), Vector2(750, -650), Vector2(300, -425)]:
				rotors.append(_rotor(at + point, Vector2(35, 410), 0.0012,
					PI / 2.0 + rng.randf_range(-0.1, 0.1), 0.015, 0.0))
			# 原版 torque += inertia * 0.000005；统一由固定轴机关换算物理单位。
			rotors.append(_rotor(at + Vector2(1250, -950), Vector2(50, 550),
				0.0012, PI / 2.0, 0.1, 0.0, 0.000005))
		else:
			for point: Vector2 in [Vector2(175, -300), Vector2(500, -525),
				Vector2(850, -700), Vector2(1250, -850)]:
				rotors.append(_rotor(at + point, Vector2(200, 200), 0.001,
					rng.randf_range(0.0, PI), 0.015, rng.randf_range(-0.025, 0.025)))
	for rect: Rect2 in optional:
		if rng.randf() < 0.25:
			blocks.append(Rect2(at + rect.position, rect.size))
	var spots: Array[Vector3] = []
	var lower_spot := Vector2(1700, -300) if variant == 0 else Vector2(1200, -125)
	for point: Vector2 in [Vector2(1175, -725), Vector2(1450, -725), Vector2(425, -100),
		lower_spot, Vector2(1300, -375)]:
		spots.append(Vector3(at.x + point.x, at.y + point.y, 0))
	# 原版在玩家首次进入此区域时生成敌群；只提供数据，正式延迟分发另验收。
	return {
		"variant": variant, "style": style, "origin": at,
		"exit": at + Vector2(1725 if variant == 0 else 1750, -970),
		"exit_bottom": 20.0, "terrain": terrain, "terrain_polygons": polygons,
		"dynamic_blocks": blocks, "rotors": rotors,
		"background": [[Rect2(at + Vector2(1550 if variant == 0 else 1600, -1300),
			Vector2(450 if variant == 0 else 400, 350)), Color("#d4f4f4")]],
		"encounter_region": Rect2(at + Vector2(-100, -1300), Vector2(2800, 1300)),
		"mob_spots": spots,
	}


static func _rotor(at: Vector2, size: Vector2, density: float, angle: float,
	air: float, angular_velocity: float, angular_accel: float = 0.0) -> Dictionary:
	return {"rect": Rect2(at, size), "density": density, "angle": angle,
		"air_friction": air, "drive_force": 0.0, "angular_velocity": angular_velocity,
		"angular_accel": angular_accel}
