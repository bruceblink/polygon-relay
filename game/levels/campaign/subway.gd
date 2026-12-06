extends RefCounted

# Subway 是原创的正式关卡。阶梯站台和加速台组成连续的长距离路线。
const GEOMETRY := preload("res://game/levels/level_geometry.gd")

const TERRAIN := [
	Rect2(-800, 400, 7600, 250), Rect2(-800, -1500, 180, 1900), Rect2(6800, -1500, 180, 1900),
	Rect2(0, -150, 700, 70), Rect2(950, -550, 700, 70), Rect2(1900, -950, 700, 70),
	Rect2(2850, -550, 700, 70), Rect2(3800, -1150, 700, 70), Rect2(4750, -650, 700, 70),
	Rect2(5700, -1050, 700, 70), Rect2(6350, -300, 400, 70),
]
const POLYGONS := [
	[Vector2(1700, -300), [-330, 0, -220, -160, 220, -160, 330, 0, 220, 160, -220, 160]],
	[Vector2(4250, -600), [-350, 0, -250, -170, 250, -170, 350, 0, 250, 170, -250, 170]],
]
const BLOCKS := [Rect2(500, -300, 90, 70), Rect2(1150, -720, 80, 80), Rect2(2250, -1100, 110, 55),
	Rect2(3250, -700, 80, 80), Rect2(4200, -1300, 100, 50), Rect2(5200, -800, 100, 65), Rect2(6100, -1200, 80, 80)]
const MOB_SPOTS := [Vector3(350, 100, 0), Vector3(1200, -500, 0), Vector3(2050, -900, 1),
	Vector3(3000, -500, 0), Vector3(4000, -1100, 0), Vector3(5000, -600, 1), Vector3(6100, -1000, 0)]


static func room(mirrored: bool) -> Dictionary:
	var direction := -1.0 if mirrored else 1.0
	var terrain: Array[Rect2] = []
	for rect: Rect2 in TERRAIN:
		terrain.append(_mirror_rect(rect, mirrored))
	var polygons: Array[PackedVector2Array] = []
	for entry: Array in POLYGONS:
		var center: Vector2 = entry[0]
		center.x *= direction
		polygons.append(GEOMETRY.polygon_at_centroid(center, entry[1]))
	var blocks: Array[Rect2] = []
	for rect: Rect2 in BLOCKS:
		blocks.append(_mirror_rect(rect, mirrored))
	return {
		"title": "subway", "terrain": terrain, "terrain_polygons": polygons, "dynamic_blocks": blocks,
		"spawn": Vector2(-600.0 * direction, 280.0), "exit": Vector2(6400.0 * direction, -220.0),
		"exit_bottom": 20.0, "zoom": 2200.0, "world_color": Color("#1d2630"), "direction": direction,
		"background": [[Rect2(-600, -1400, 7000, 1800), Color("#2a343f")]],
		"foreground": [[Rect2(900, -1450, 500, 1500), Color(0.0, 0.05, 0.12, 0.28)],
			[Rect2(4700, -1450, 500, 1500), Color(0.0, 0.05, 0.12, 0.28)]],
		"fall_mode": &"campaign_default", "block_cleanup_y": INF, "block_fall_height": 6000.0,
		"starting_supply": Vector2(3300.0 * direction, -700.0), "early_supply": true, "mob_spots": MOB_SPOTS,
		"boss_spots": [Vector2(5850, -900)],
		"boss_choices": [[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"],
			[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"],
			[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"]],
		"second_boss": Vector2(6100.0 * direction, -900.0),
		"second_boss_choices": [&"shooterBoss", &"shieldingBoss"],
		"boosts": [[Vector2(6350.0 * direction, 300.0), 900.0, -0.1 * direction]],
	}


static func _mirror_rect(rect: Rect2, mirrored: bool) -> Rect2:
	return Rect2(-rect.end.x, rect.position.y, rect.size.x, rect.size.y) if mirrored else rect
