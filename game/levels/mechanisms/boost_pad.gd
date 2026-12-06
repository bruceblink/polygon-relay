extends Node2D

const PLAYER := preload("res://game/player/player.gd")
const OBJECT_LAYERS := 4 | 8 | 16 | 64 | 128
const BLOCK_LAYERS := 4 | 8
const LIGHT := Color(200.0 / 255.0, 0.0, 1.0, 0.05)
const BRIGHT := Color(200.0 / 255.0, 0.0, 1.0, 0.15)

var _query := PhysicsShapeQueryParameters2D.new()
var _direction: Vector2
var _speed: float
var _tilt: float
var _polygon: PackedVector2Array
var _vertical_bounds: Rect2


# 将梯形原点放在面积质心。镜像斜台模型只需反转倾角。
func setup(terrain: StaticBody2D, origin: Vector2, launch_height: float, tilt: float) -> void:
	position = origin
	_tilt = tilt
	_direction = Vector2.UP.rotated(tilt)
	_speed = 1.21 * sqrt(launch_height)
	var half_bottom := 120.0 if is_zero_approx(tilt) else 80.0
	var centroid_y := 40.0 * (half_bottom - 50.0) / (3.0 * (half_bottom + 50.0))
	for point: Vector2 in [Vector2(-50, -40), Vector2(50, -40),
		Vector2(half_bottom, 40), Vector2(-half_bottom, 40)]:
		_polygon.append((point - Vector2(0, centroid_y)).rotated(tilt))
	var collision := CollisionPolygon2D.new()
	collision.position = origin
	collision.polygon = _polygon
	terrain.add_child(collision)
	var shape := RectangleShape2D.new()
	if is_zero_approx(tilt):
		shape.size = Vector2(100, 20)
		_query.transform = Transform2D(0.0, origin + Vector2(0, -45))
		_vertical_bounds = Rect2(_query.transform.origin - shape.size * 0.5, shape.size)
	else:
		shape.size = Vector2(100, 100)
		_query.transform = Transform2D(tilt, origin + _direction * 50.0)
	_query.shape = shape
	_query.collision_mask = OBJECT_LAYERS if is_zero_approx(tilt) else OBJECT_LAYERS | 2


# 每个物体类别只弹射一个接触对象。下蹲只绕过直立弹射台。
func advance(player: PLAYER, down: bool, falling_speed: float) -> void:
	if is_zero_approx(_tilt) and not down and _vertical_bounds.intersects(player.collision_bounds(), true):
		# 滑动求解会先将落地速度归零，用同一步进入弹射区前的速度判断快速落地。
		player.launch_from_boost(Vector2(player.motion.x, -15.0) if falling_speed > 26.0 else _launch_velocity(player.motion))
	var hits := get_world_2d().direct_space_state.intersect_shape(_query, 64)
	var bodies: Dictionary[int, RigidBody2D] = {}
	for hit: Dictionary in hits:
		if hit.collider == player:
			player.launch_from_boost(_launch_velocity(player.motion))
			continue
		var body := hit.collider as RigidBody2D
		if body == null or body.freeze:
			continue
		var layer := BLOCK_LAYERS if body.collision_layer & BLOCK_LAYERS else body.collision_layer
		if not bodies.has(layer) or body.get_instance_id() < bodies[layer].get_instance_id():
			bodies[layer] = body
	for body: RigidBody2D in bodies.values():
		body.linear_velocity = _launch_velocity(body.linear_velocity / PLAYER.TICK_RATE) * PLAYER.TICK_RATE
		body.sleeping = false


func _launch_velocity(incoming: Vector2) -> Vector2:
	if is_zero_approx(_tilt):
		return Vector2(incoming.x + randf_range(-1.25, 1.25), -_speed)
	return _direction * _speed


func _draw() -> void:
	draw_colored_polygon(_polygon, Color("#444444"))
	if is_zero_approx(_tilt):
		draw_rect(Rect2(-50, -65, 100, 30), BRIGHT)
		draw_rect(Rect2(-50, -105, 100, 70), LIGHT)
	else:
		var left := _polygon[0]
		var right := _polygon[1]
		draw_colored_polygon(PackedVector2Array([left, right, right + _direction * 60.0,
			left + _direction * 60.0]), LIGHT)
		draw_colored_polygon(PackedVector2Array([left, right, right + _direction * 20.0,
			left + _direction * 20.0]), BRIGHT)
