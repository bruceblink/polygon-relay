extends RefCounted

# n-gon f6f42e8 labs() emptyOptions: pulse, six temporary blocks, physical magazine.
# 仅最左列反转此房间局部布局；Labs 整图仍不镜像。
enum Kind { PULSE, VOLLEY, MAGAZINE }


static func build(at: Vector2, variant: int, flipped: bool, rng: RandomNumberGenerator) -> Dictionary:
	assert(variant >= 0 and variant < 3)
	var direction := -1.0 if flipped else 1.0
	var terrain: Array[Rect2] = []
	var blocks: Array[Rect2] = []
	for rect: Rect2 in [Rect2(1575, -625, 25, 375), Rect2(1575, -1325, 25, 525),
		Rect2(1525, -350, 250, 450), Rect2(530, -190, 25, 80),
		Rect2(175 if variant == Kind.MAGAZINE else 245, -200,
			370 if variant == Kind.MAGAZINE else 300, 100)]:
		terrain.append(_rect(at, rect, flipped))
	var button_x := 280.0 if variant == Kind.MAGAZINE else 290.0
	if flipped:
		# 原版反向按钮有显式的 140 单位偏移，并非 126 宽度严格镜像。
		button_x = 2000.0 - button_x - 140.0
	var spots: Array[Vector3] = []
	for local: Vector2 in [Vector2(1600, -425), Vector2(1725, -1250),
		Vector2(1250, -1200), Vector2(300, -1200), Vector2(800, -125)]:
		var point := _point(at, local, flipped)
		spots.append(Vector3(point.x, point.y, 0))
	var spec := {
		"variant": variant, "origin": at, "direction": direction,
		"terrain": terrain, "dynamic_blocks": blocks,
		"button": at + Vector2(button_x, -200),
		"muzzle": _point(at, Vector2(560, -150), flipped),
		"starting_supply": _point(at, Vector2(1650, -400), flipped and variant != Kind.VOLLEY),
		"mob_spots": spots, "extra_mob": _point(at, Vector2(1275, -150), flipped),
		"extra_radius": rng.randf_range(90.0, 130.0),
		"background": [[_rect(at, Rect2(255, -100, 280, 100), flipped), Color(0, 0, 0, 0.05)]],
	}
	if variant == Kind.VOLLEY:
		# 原版反向临时方块生成 x=1350+random*30，而不是只镜像左上角。
		spec["volley_origin"] = at + Vector2(1350 if flipped else 560, -140)
	elif variant == Kind.MAGAZINE:
		for rect: Rect2 in [Rect2(545, -770, 10, 325), Rect2(620, -770, 10, 325),
			Rect2(-50, -425, 150, 50), Rect2(175, -650, 370, 50)]:
			terrain.append(_rect(at, rect, flipped))
		for i in range(6):
			var x := (1385 if flipped else 555) + rng.randi_range(0, 9)
			blocks.append(Rect2(at + Vector2(x, -520 - 50 * i), Vector2(50, 50)))
		for rect: Rect2 in [Rect2(250, -700, 40, 50), Rect2(350, -700, 30, 35), Rect2(425, -700, 40, 70)]:
			blocks.append(_rect(at, rect, flipped))
		# 闸门单独管理碰撞，不能重复加入静态地形。
		spec["gate"] = _rect(at, Rect2(540, -460, 95, 15), flipped)
		spec["launch_region"] = _rect(at, Rect2(530, -125, 50, 15), flipped)
		spec["background"] = [[_rect(at, Rect2(200, -625, 325, 650), flipped), Color(0, 0, 0, 0.05)]]
	return spec


static func _rect(at: Vector2, rect: Rect2, flipped: bool) -> Rect2:
	return Rect2(at + Vector2(2000.0 - rect.end.x if flipped else rect.position.x, rect.position.y), rect.size)


static func _point(at: Vector2, point: Vector2, flipped: bool) -> Vector2:
	return at + Vector2(2000.0 - point.x if flipped else point.x, point.y)
