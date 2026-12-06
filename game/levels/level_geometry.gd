extends RefCounted


# Matter.js 将地图多边形的面积质心对齐指定坐标。保留原版轮廓和接触边。
static func polygon_at_centroid(at: Vector2, coordinates: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(0, coordinates.size(), 2):
		points.append(Vector2(coordinates[index], coordinates[index + 1]))
	var twice_area := 0.0
	var total := Vector2.ZERO
	for index in points.size():
		var start := points[index]
		var end := points[(index + 1) % points.size()]
		var area := start.cross(end)
		twice_area += area
		total += (start + end) * area
	var offset := at - total / (3.0 * twice_area)
	for index in points.size():
		points[index] += offset
	return points
