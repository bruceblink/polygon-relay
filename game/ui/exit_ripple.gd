extends RefCounted

const WIDTH := 100.0
const SIDE_TOP := -80.0
const ARCH_TOP := -148.0
const SPACING := 6.0
const DECAY_TICKS := 15.0

var rest_outline: PackedVector2Array
var _origin: Vector2
var _bottom: float
var _rng: RandomNumberGenerator
var _spread: float
var _wave_speed: float
var _damping: float
var _points := PackedVector2Array()
var _normals := PackedVector2Array()
var _height := PackedFloat32Array()
var _velocity := PackedFloat32Array()
var _curvature := PackedFloat32Array()
var _pushes: Array[Vector4] = []
var _was_inside := false
var _active := false


func _init(origin: Vector2, bottom: float, rng := RandomNumberGenerator.new()) -> void:
	_origin = origin
	_bottom = bottom
	_rng = rng
	_spread = 1.7 + (_rng.randf() - 0.5)
	_wave_speed = 0.03 + 0.05 * _rng.randf()
	_damping = 0.95 + 0.04 * _rng.randf()
	var dense := PackedVector2Array([Vector2(0.0, bottom)])
	var left := Vector2(0.0, SIDE_TOP)
	var top := Vector2(WIDTH * 0.5, ARCH_TOP)
	var control := Vector2(0.0, ARCH_TOP)
	for index in range(61):
		dense.append(left.bezier_interpolate(control, top, top, index / 60.0))
	var lengths := PackedFloat64Array([0.0])
	for index in range(1, dense.size()):
		lengths.append(lengths[-1] + dense[index - 1].distance_to(dense[index]))
	var segments := maxi(2, roundi(lengths[-1] / SPACING))
	var dense_index := 1
	for index in range(segments + 1):
		var target := lengths[-1] * index / segments
		while dense_index < dense.size() - 1 and lengths[dense_index] < target:
			dense_index += 1
		var weight := inverse_lerp(lengths[dense_index - 1], lengths[dense_index], target)
		_points.append(dense[dense_index - 1].lerp(dense[dense_index], weight))
	for index in range(segments - 1, -1, -1):
		_points.append(Vector2(WIDTH - _points[index].x, _points[index].y))
	for index in range(_points.size()):
		var tangent := _points[mini(index + 1, _points.size() - 1)] - _points[maxi(0, index - 1)]
		_normals.append(Vector2(tangent.y, -tangent.x).normalized())
	_height.resize(_points.size())
	_velocity.resize(_points.size())
	_curvature.resize(_points.size())
	for point in dense:
		rest_outline.append(origin + point)
	for index in range(dense.size() - 2, -1, -1):
		rest_outline.append(origin + Vector2(WIDTH - dense[index].x, dense[index].y))


# 波纹按轮廓的边界触发。出口充能用另一块区域，并另外检查下落速度。
func advance(body_position: Vector2, head_position: Vector2, motion: Vector2) -> void:
	var at := body_position - _origin
	var across := (at.x - WIDTH * 0.5) / (WIDTH * 0.5)
	var arch_height := (at.y - SIDE_TOP) / (SIDE_TOP - ARCH_TOP)
	var inside := at.y <= _bottom and (absf(across) < 1.0 if at.y >= SIDE_TOP
		else across * across + arch_height * arch_height < 1.0)
	if inside != _was_inside:
		_add_crossing(head_position - _origin, motion, inside)
		_was_inside = inside
		_active = true
	if not _active:
		return
	_step_waves()


func _add_crossing(head: Vector2, motion: Vector2, inside: bool) -> void:
	var nearest := 1
	var best := INF
	for index in range(1, _points.size() - 1):
		var distance := _points[index].distance_squared_to(head)
		if distance < best:
			best = distance
			nearest = index
	var speed := minf(Vector2(motion.x, 0.3 * motion.y).length(), 12.0)
	var impulse := -6.0 * _rng.randf() - 2.5 * speed if inside else 2.0 * _rng.randf() + 0.4 * speed
	_pushes.append(Vector4(nearest, 0.65 * impulse, 0.0, 0.0))


# 两个底端固定。每次穿越产生逐步衰减的振荡，振动沿相邻轮廓点传播。
func _step_waves() -> void:
	var last := _points.size() - 1
	var reach := ceili(3.0 * _spread)
	for index in range(_pushes.size() - 1, -1, -1):
		var push := _pushes[index]
		push.z += 1.0
		var done := push.z >= 5.0 * DECAY_TICKS
		var bob := 0.0 if done else exp(-push.z / DECAY_TICKS) * sin(0.5 * push.z)
		var impulse := push.y * (bob - push.w)
		var center := int(push.x)
		for point in range(maxi(1, center - reach), mini(last, center + reach + 1)):
			_velocity[point] += impulse * exp(-float((point - center) ** 2) / (2.0 * _spread * _spread))
		if done:
			_pushes.remove_at(index)
		else:
			push.w = bob
			_pushes[index] = push
	var peak := 0.0
	for _step in range(2):
		for index in range(1, last):
			_curvature[index] = _velocity[index - 1] - 2.0 * _velocity[index] + _velocity[index + 1]
		for index in range(1, last):
			var height_curvature := _height[index - 1] - 2.0 * _height[index] + _height[index + 1]
			_velocity[index] = (_velocity[index] + _wave_speed * height_curvature - 0.005 * _height[index]
				+ 0.005 * _curvature[index]) * _damping
		for index in range(1, last):
			_height[index] = clampf(_height[index] + _velocity[index], -70.0, 70.0)
			peak = maxf(peak, maxf(absf(_height[index]), absf(_velocity[index])))
	if peak < 0.02 and _pushes.is_empty():
		_height.fill(0.0)
		_active = false


# 在每段的中点之间采样二次曲线，填充区域和描边共用这些顶点。
func outline() -> PackedVector2Array:
	if not _active:
		return rest_outline
	var start := _points[0]
	var control := _points[1] + _normals[1] * _height[1]
	var result := PackedVector2Array([_origin + start])
	for index in range(2, _points.size()):
		var next := _points[index] + _normals[index] * _height[index]
		var end := (control + next) * 0.5
		for sample in range(1, 4):
			var t := sample / 3.0
			result.append(_origin + start.lerp(control, t).lerp(control.lerp(end, t), t))
		start = end
		control = next
	result.append(_origin + control)
	return result
