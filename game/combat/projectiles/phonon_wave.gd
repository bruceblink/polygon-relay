extends Node2D

const STARTER := preload("res://game/combat/enemies/starter_enemy.gd")
const BLOCK := preload("res://game/levels/objects/field_block.gd")
const FRONT_SPEED := 17.0
const CONTACT_WIDTH := 50.0

var radius := 25.0
var half_arc := 0.24
var elapsed := 0.0
var limit := 71.0
var _edge_speeds := Vector2.ONE


func setup(at: Vector2, direction: float, crouched: bool) -> void:
	position = at
	rotation = direction
	if crouched:
		half_arc = 0.07
		limit = 85.0


# 波前用弦检测敌人与方块。地形和敌人的覆盖率分别改变两端的传播速度。
func advance(terrain: Array[PackedVector2Array], enemies: Array[STARTER], blocks: Array[BLOCK],
	player_position: Vector2) -> bool:
	var edge1 := Vector2.from_angle(rotation - half_arc)
	var edge2 := Vector2.from_angle(rotation + half_arc)
	var first := position + edge1 * radius
	var last := position + edge2 * radius
	var middle := position + Vector2.from_angle(rotation) * radius
	var coverage := Vector2(_coverage(first, middle, terrain), _coverage(middle, last, terrain))
	elapsed += 1.0 - 0.25 * (coverage.x + coverage.y)
	var normal := (last - first).normalized().orthogonal() * (CONTACT_WIDTH / 2.0)
	var contact := PackedVector2Array([first - normal, last - normal, last + normal, first + normal])
	var slow := 1.0
	var block_hits := 0
	for block in blocks:
		if not Geometry2D.intersect_polygons(contact, block.global_transform * block.vertices).is_empty():
			block.apply_central_force(Vector2(randf_range(-2500.0, 2500.0), randf_range(-2500.0, 2500.0) - 312.0) * block.mass)
			slow = 0.7
			block_hits += 1
			if block_hits == 10:
				break
	var targets: Array[PackedVector2Array] = []
	for enemy in enemies:
		var margin := enemy.radius + CONTACT_WIDTH * 0.5
		if enemy.health < 0.01 or enemy.shielded \
			or enemy.position.distance_squared_to(Geometry2D.get_closest_point_to_segment(enemy.position, first, last)) > margin ** 2:
			continue
		var polygon := enemy.global_transform * enemy.vertices
		if Geometry2D.intersect_polygons(contact, polygon).is_empty():
			continue
		targets.append(polygon)
		enemy.apply_central_force(Vector2(randf_range(-2000.0, 2000.0), randf_range(-2000.0, 2000.0)) * enemy.mass)
		enemy.linear_velocity *= 0.98
		if randf() > 0.5:
			var hit := _clip(first, last, polygon)
			var overlap := clampf((hit.y - hit.x) * first.distance_to(last) / enemy.radius, 0.0, 1.0)
			var damage := 1.2 * (0.5 + overlap) / sqrt(enemy.radius)
			enemy.hit_by_projectile(damage, player_position, false)
	coverage.x += _coverage(first, middle, targets)
	coverage.y += _coverage(middle, last, targets)
	var target_speeds := Vector2.ONE * slow + coverage.clamp(Vector2.ZERO, Vector2.ONE) * (0.3 - slow)
	_edge_speeds = _edge_speeds.lerp(target_speeds, 0.25)
	_advance_front(edge1, edge2, _edge_speeds * FRONT_SPEED)
	queue_redraw()
	return elapsed > limit


func _advance_front(edge1: Vector2, edge2: Vector2, distance: Vector2) -> void:
	var average := (distance.x + distance.y) * 0.5
	if absf(distance.x - distance.y) > 0.0001:
		var next_first := position + edge1 * (radius + distance.x)
		var next_last := position + edge2 * (radius + distance.y)
		var next_angle := (next_last - next_first).angle() - PI / 2.0
		rotation += clampf(angle_difference(rotation, next_angle), -0.04, 0.04)
		position = (next_first + next_last) * 0.5 - Vector2.from_angle(rotation) * (radius + average) * cos(half_arc)
	radius += average


# 合并线段落在各多边形里的区间，重叠的墙体只覆盖一次。
func _coverage(first: Vector2, last: Vector2, polygons: Array[PackedVector2Array]) -> float:
	var intervals: Array[Vector2] = []
	for polygon in polygons:
		var hit := _clip(first, last, polygon)
		if hit.x < hit.y:
			intervals.append(hit)
	intervals.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var total := 0.0
	var end := 0.0
	for interval in intervals:
		total += maxf(0.0, interval.y - maxf(end, interval.x))
		end = maxf(end, interval.y)
	return total


func _clip(first: Vector2, last: Vector2, polygon: PackedVector2Array) -> Vector2:
	var interval := Vector2(0.0, 1.0)
	var travel := last - first
	var facing := -1.0 if Geometry2D.is_polygon_clockwise(polygon) else 1.0
	for index in polygon.size():
		var edge := polygon[(index + 1) % polygon.size()] - polygon[index]
		var start := facing * edge.cross(first - polygon[index])
		var rate := facing * edge.cross(travel)
		if is_zero_approx(rate):
			if start < 0.0:
				return Vector2.ZERO
		elif rate > 0.0:
			interval.x = maxf(interval.x, -start / rate)
		else:
			interval.y = minf(interval.y, -start / rate)
		if interval.x >= interval.y:
			return Vector2.ZERO
	return interval


func _draw() -> void:
	draw_arc(Vector2.ZERO, radius, -half_arc, half_arc, 24, Color("#001414"), 2.0, true)
