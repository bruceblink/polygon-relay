extends RefCounted

# Reactor 是原创的正式关卡。它使用中央反应堆平台和两段高差路线。
const GEOMETRY := preload("res://game/levels/level_geometry.gd")

const TERRAIN := [
	Rect2(-900, 250, 6000, 300), Rect2(-900, -1600, 200, 1850), Rect2(4700, -1600, 200, 1850),
	Rect2(-250, -450, 900, 80), Rect2(1050, -850, 90, 480), Rect2(1500, -450, 850, 80),
	Rect2(2750, -1000, 100, 630), Rect2(3150, -450, 900, 80), Rect2(1750, -1450, 1250, 80),
]
const POLYGONS := [
	[Vector2(2350, -750), [-520, -120, -350, -340, 350, -340, 520, -120, 420, 240, -420, 240]],
	[Vector2(3900, -1150), [-300, 0, -150, -220, 150, -220, 300, 0, 150, 220, -150, 220]],
]
const BLOCKS := [Rect2(700, -550, 80, 80), Rect2(1240, -1100, 100, 45), Rect2(2450, -520, 110, 60),
	Rect2(3020, -1300, 80, 80), Rect2(3600, -650, 120, 50)]
const MOB_SPOTS := [Vector3(350, 100, 0), Vector3(850, -650, 0), Vector3(1700, -100, 0),
	Vector3(2200, -1100, 1), Vector3(2900, -700, 0), Vector3(3550, -1150, 0), Vector3(4300, -100, 1)]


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
		"title": "reactor", "terrain": terrain, "terrain_polygons": polygons, "dynamic_blocks": blocks,
		"spawn": Vector2(-650.0 * direction, 160.0), "exit": Vector2(4400.0 * direction, 160.0),
		"exit_bottom": 20.0, "zoom": 1900.0, "world_color": Color("#202b30"), "direction": direction,
		"background": [[Rect2(-600, -1400, 5200, 1650), Color("#26383e")]],
		"foreground": [[Rect2(1900, -1450, 900, 1450), Color(0.0, 0.2, 0.22, 0.24)]],
		"fall_mode": &"campaign_default", "block_cleanup_y": INF, "block_fall_height": 6000.0,
		"starting_supply": Vector2(2350.0 * direction, -1100.0), "early_supply": true, "mob_spots": MOB_SPOTS,
		"boss_spots": [Vector2(2200, -1100), Vector2(3600, -1150)],
		"boss_choices": [[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"],
			[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"],
			[&"shooterBoss", &"shieldingBoss", &"revolutionBoss"]],
		"second_boss": Vector2(3900.0 * direction, -700.0),
		"second_boss_choices": [&"shooterBoss", &"shieldingBoss"],
		"boosts": [[Vector2(4350.0 * direction, 220.0), 1000.0, 0.0]],
	}


static func _mirror_rect(rect: Rect2, mirrored: bool) -> Rect2:
	return Rect2(-rect.end.x, rect.position.y, rect.size.x, rect.size.y) if mirrored else rect
