extends RefCounted

# n-gon f6f42e8 labs() upDownOptions: 四个模板，六边形阶梯有两个子变体。
# initial_polygons 在进入关卡时安装，其他地形仅在一次性压力按钮触发后安装。
const GEOMETRY := preload("res://game/levels/level_geometry.gd")
enum Kind { MOVER, HOP, HEX_GRID, HEX_STAIRS }


static func build(at: Vector2, variant: int, rng: RandomNumberGenerator, forced_style: int = -1) -> Dictionary:
	assert(variant >= 0 and variant <= 3)
	assert(forced_style >= -1 and forced_style <= 1)
	var style := 0 if variant != Kind.HEX_GRID else (forced_style if forced_style >= 0 else rng.randi_range(0, 1))
	var rects: Array[Rect2] = []
	var initial: Array[PackedVector2Array] = []
	var polygons: Array[PackedVector2Array] = []
	var blocks: Array[Rect2] = []
	var belts: Array = []
	var portals: Array[Dictionary] = []
	var ammo: Array[Vector2] = []
	var mobs: Array[Vector3] = []
	var groups: Array[Vector2] = []
	var hop_spots: Array[Vector3] = []
	var hop_bullets: Array[Vector2] = []
	var boss := Vector2.INF
	var second_boss := Vector2.INF
	var local_mobs: Array[Vector2] = []
	match variant:
		Kind.MOVER:
			_append_rects(rects, at, [Rect2(-50,-2700,150,110), Rect2(-50,-2440,150,25),
				Rect2(1900,-2715,150,550), Rect2(1900,-2015,150,50),
				Rect2(1900,-1115,150,150), Rect2(1900,-815,150,50), Rect2(-50,-340,150,50),
				Rect2(1975,-1015,50,225), Rect2(1975,-2190,50,200),
				Rect2(-25,-2615,50,200), Rect2(-25,-515,75,200),
				Rect2(-25,-1075,250,25), Rect2(-50,-1075,150,590)])
			for entry: Array in [[Rect2(0,-2425,1000,50),8.0], [Rect2(1000,-2000,1000,50),8.0],
				[Rect2(1000,-800,1000,50),-8.0], [Rect2(0,-325,1000,50),-8.0]]:
				var rect: Rect2 = entry[0]
				belts.append([Rect2(at + rect.position, rect.size), entry[1]])
			portals.append({"a": at + Vector2(125,-415), "b": at + Vector2(125,-2515),
				"direction": 1.0, "mode": &"launch"})
			portals.append({"a": at + Vector2(1875,-890), "b": at + Vector2(1875,-2090),
				"direction": -1.0, "mode": &"straight"})
			_append_rects(blocks, at, [Rect2(175,-2525,50,75), Rect2(300,-2525,50,50), Rect2(500,-2525,80,75)])
			local_mobs.assign([Vector2(175,-125),Vector2(1775,-125),Vector2(225,-1000),
				Vector2(1675,-1075),Vector2(425,-1850),Vector2(1425,-1200),Vector2(350,-1000)])
			boss = at + Vector2(475,-1475)
			second_boss = at + Vector2(1425,-1425)
		Kind.HOP:
			_append_rects(rects, at, [Rect2(150,-1400,750,50),Rect2(1100,-1400,750,50),
				Rect2(1825,-1050,200,50),Rect2(-25,-1050,200,50),Rect2(1825,-325,200,50),
				Rect2(-25,-325,200,50),Rect2(275,-700,525,50),Rect2(1200,-700,525,50),
				Rect2(-25,-1400,125,1125),Rect2(1900,-1400,150,1125),
				Rect2(1900,-2700,125,1000),Rect2(-50,-2725,150,1025),
				Rect2(-25,-1750,450,50),Rect2(1575,-1750,450,50),Rect2(525,-1750,950,50)])
			for point: Vector2 in [Vector2(50,-1525),Vector2(1950,-1525),Vector2(1900,-1525)]:
				ammo.append(at + point)
			for left: float in [150.0,1100.0]:
				for _i in 4:
					hop_bullets.append(at + Vector2(left + rng.randf() * 750.0,-1600))
			for point: Vector2 in [Vector2(1550,-775),Vector2(500,-775),Vector2(500,-2200),
				Vector2(1100,-2200),Vector2(1400,-775),Vector2(550,-775),Vector2(525,-1475),Vector2(1550,-1500)]:
				# z=1 表示 tier 比当前关卡高一级（上限 4）。
				hop_spots.append(Vector3(at.x + point.x, at.y + point.y, int(hop_spots.size() % 3 == 0)))
			boss = at + Vector2(800,-2200)
		Kind.HEX_GRID:
			_ledge(initial, at + Vector2(5,-1318), false)
			_ledge(initial, at + Vector2(1995,-1318), true)
			var centers: Array[Vector2] = [Vector2(775,-260),Vector2(1225,-260),
				Vector2(550,-650),Vector2(1000,-650),Vector2(1450,-650)]
			if style == 0:
				centers.append_array([Vector2(325,-1040),Vector2(775,-1040),Vector2(1225,-1040),Vector2(1675,-1040),
					Vector2(550,-1430),Vector2(1000,-1430),Vector2(1450,-1430)])
				local_mobs.assign([Vector2(225,-1775),Vector2(700,-1750),Vector2(1175,-1725),
					Vector2(1700,-1700),Vector2(1750,-250),Vector2(125,-250)])
			else:
				centers.append_array([Vector2(775,-1040),Vector2(1225,-1040),Vector2(550,-1430),
					Vector2(1000,-1430),Vector2(1450,-1430),Vector2(775,-1820),Vector2(1225,-1820)])
				local_mobs.assign([Vector2(225,-1025),Vector2(250,-1025),Vector2(200,-675),
					Vector2(225,-200),Vector2(1750,-1075),Vector2(1700,-650),Vector2(1725,-650),Vector2(1675,-175)])
			for center: Vector2 in centers:
				polygons.append(_hexagon(at + center,150.0))
			groups.assign([at + Vector2(300,-2200),at + Vector2(1625,-2200)])
			boss = at + Vector2(700,-2300)
			second_boss = at + Vector2(1250,-2300)
		Kind.HEX_STAIRS:
			for y: float in [-1868.0,-1318.0,-768.0]:
				_ledge(initial,at + Vector2(5,y),false)
				_ledge(initial,at + Vector2(2000,y),true)
			polygons.append(_hexagon(at + Vector2(1640,-365),300.0))
			for center: Vector2 in [Vector2(1750,-1100),Vector2(1750,-1650),Vector2(1750,-2200)]:
				polygons.append(_hexagon(at + center,150.0))
			polygons.append(_hexagon(at + Vector2(425,-90),350.0,true))
			for center: Vector2 in [Vector2(850,-500),Vector2(550,-850),Vector2(250,-1200),
				Vector2(250,-1700),Vector2(725,-1950),Vector2(1200,-2200)]:
				polygons.append(_hexagon(at + center,150.0))
			local_mobs.assign([Vector2(1050,-1500),Vector2(1075,-1500),Vector2(325,-550),Vector2(800,-925),
				Vector2(1400,-1250),Vector2(1325,-1725),Vector2(1350,-1725),Vector2(575,-1375),
				Vector2(225,-2275),Vector2(875,-2450),Vector2(1550,-2525),Vector2(1525,-2525)])
			boss = at + Vector2(1075,-1500)
			second_boss = at + Vector2(1200,-1000)
	for point: Vector2 in local_mobs:
		mobs.append(Vector3(at.x + point.x,at.y + point.y,0))
	return {"origin": at, "variant": variant, "style": style, "button": at + Vector2(935,0),
		"initial_polygons": initial, "activation_rects": rects, "activation_polygons": polygons,
		"blocks": blocks, "belts": belts, "portals": portals, "ammo": ammo,
		"mob_spots": mobs, "group_spots": groups, "boss": boss, "second_boss": second_boss,
		"hop_spots": hop_spots, "hop_bullets": hop_bullets}


static func _append_rects(out: Array[Rect2], at: Vector2, entries: Array) -> void:
	for rect: Rect2 in entries:
		out.append(Rect2(at + rect.position,rect.size))


static func _ledge(out: Array[PackedVector2Array], center: Vector2, right: bool) -> void:
	out.append(GEOMETRY.polygon_at_centroid(center,[0,0,0,-250,-125 if right else 125,-250]))


static func _hexagon(center: Vector2, radius: float, half: bool = false) -> PackedVector2Array:
	# 原版 mapVertex 按面积质心定位；半六边形不能直接以包围盒中心定位。
	var points: Array = [radius,0.0]
	for angle: float in [5.236,4.189]:
		points.append_array([radius * cos(angle),radius * sin(angle)])
	points.append_array([-radius,0.0])
	if not half:
		for angle: float in [2.0944,1.0472]:
			points.append_array([radius * cos(angle),radius * sin(angle)])
	return GEOMETRY.polygon_at_centroid(center,points)
