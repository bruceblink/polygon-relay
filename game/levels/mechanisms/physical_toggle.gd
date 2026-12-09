extends "res://game/levels/mechanisms/pinned_rotor.gd"

# n-gon level.toggle(): 杆体只能在两个角度限位之间转动；中间位置保留上次状态。
# 复用固定轴约束和玩家接触载荷，不把开关加入可搬运方块集合。
const OFF_ANGLE := -3.0 * PI / 4.0
const ON_ANGLE := -PI / 4.0
const LEVER_SIZE := Vector2(120.0, 15.0)
const LEVER_DENSITY := 0.003

var is_on := false
var _base: PackedVector2Array


func setup_toggle(terrain: StaticBody2D, spec: Dictionary) -> void:
	var origin: Vector2 = spec.origin
	var pivot := origin + Vector2(65.0, -5.0)
	is_on = bool(spec.initial_on)
	_base = spec.base
	# 原版零长度约束将杆体中心固定到 (x+65,y-5)。
	setup(Rect2(pivot - LEVER_SIZE * 0.5, LEVER_SIZE), 0.0, 0.01)
	body.mass = LEVER_SIZE.x * LEVER_SIZE.y * LEVER_DENSITY
	body.inertia = body.mass * LEVER_SIZE.length_squared() / 12.0
	body.rotation = ON_ANGLE if is_on else OFF_ANGLE
	body.collision_mask = 2 | 4
	body.physics_material_override.friction = 0.05
	var collider := CollisionPolygon2D.new()
	collider.polygon = _base
	terrain.add_child(collider)


func advance() -> void:
	var angle := body.rotation
	if angle < OFF_ANGLE:
		_stop_at(OFF_ANGLE)
		is_on = false
	elif angle > ON_ANGLE:
		_stop_at(ON_ANGLE)
		is_on = true
	body.queue_redraw()


# 仅在超过原版限位时修正真实物理变换，不在中间角度施加驱动或自动复位。
func _stop_at(angle: float) -> void:
	body.rotation = angle
	body.angular_velocity = 0.0
	body.force_update_transform()
	PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, body.global_transform)
	PhysicsServer2D.body_set_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)


func _draw_body() -> void:
	body.draw_rect(Rect2(-LEVER_SIZE * 0.5, LEVER_SIZE), Color("#33ddff") if is_on else Color("#777e7a"))
	body.draw_rect(Rect2(-LEVER_SIZE * 0.5, LEVER_SIZE), Color("#333333"), false, 1.0)


func _draw() -> void:
	draw_colored_polygon(Transform2D(0.0, -position) * _base, Color("#444444"))
