extends RefCounted

# Final 是原创的终局竞技场。中央平台承载首领战，外圈平台提供回避路线。
const GEOMETRY := preload("res://game/levels/level_geometry.gd")

const TERRAIN := [
	Rect2(-900, 450, 5000, 250), Rect2(-900, -1700, 220, 2150), Rect2(3900, -1700, 220, 2150),
	Rect2(-250, -250, 700, 70), Rect2(650, -650, 700, 70), Rect2(1550, -1050, 700, 70),
	Rect2(2450, -650, 700, 70), Rect2(3350, -250, 500, 70), Rect2(1250, -1500, 1700, 70),
]
const POLYGONS := [
	[Vector2(2050, -700), [-600, -140, -420, -360, 420, -360, 600, -140, 500, 280, -500, 280]],
	[Vector2(2050, -1350), [-300, 0, -150, -220, 150, -220, 300, 0, 150, 220, -150, 220]],
]
const BLOCKS := [Rect2(300, -430, 80, 80), Rect2(820, -850, 90, 50), Rect2(1800, -1250, 120, 60),
	Rect2(2800, -850, 90, 90), Rect2(3450, -420, 110, 60)]
const MOB_SPOTS := [Vector3(250, 120, 0), Vector3(850, -500, 0), Vector3(1650, -900, 1),
	Vector3(2350, -900, 0), Vector3(3050, -500, 0), Vector3(3600, 100, 1)]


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
		"title": "final", "terrain": terrain, "terrain_polygons": polygons, "dynamic_blocks": blocks,
		"spawn": Vector2(-600.0 * direction, 300.0), "exit": Vector2(3500.0 * direction, 300.0),
		"exit_bottom": 20.0, "zoom": 1900.0, "world_color": Color("#281f35"), "direction": direction,
		"background": [[Rect2(-650, -1600, 4200, 2000), Color("#352849")]],
		"foreground": [[Rect2(1200, -1450, 1700, 1400), Color(0.18, 0.05, 0.25, 0.25)]],
		"fall_mode": &"campaign_default", "block_cleanup_y": INF, "block_fall_height": 6000.0,
		"starting_supply": Vector2(2050.0 * direction, -1250.0), "mob_spots": MOB_SPOTS,
		"boss_spots": [Vector2(2050, -1350)],
		"boss_choices": [[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"],
			[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"],
			[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"]],
		"second_boss": Vector2(2800.0 * direction, -700.0),
		"second_boss_choices": [&"shooterBoss", &"shieldingBoss"],
		"boosts": [[Vector2(3400.0 * direction, 300.0), 800.0, 0.0]],
	}


static func _mirror_rect(rect: Rect2, mirrored: bool) -> Rect2:
	return Rect2(-rect.end.x, rect.position.y, rect.size.x, rect.size.y) if mirrored else rect
