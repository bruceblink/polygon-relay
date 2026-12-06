extends AnimatableBody2D

const PLAYER := preload("res://game/player/player.gd")
const LIFT_ACCELERATION := 3000.0
const FALL_ACCELERATION := 2400.0

var _bottom := Vector2.ZERO
var _top_y := 0.0
var _size := Vector2.ZERO
var _rising := false
var _speed := 0.0
var _draw_y := 0.0


func setup(bottom: Vector2, size: Vector2, top_y: float) -> void:
	position = bottom
	_bottom = bottom
	_top_y = top_y
	_size = size
	_draw_y = bottom.y
	process_mode = Node.PROCESS_MODE_PAUSABLE
	sync_to_physics = false
	collision_layer = 4
	collision_mask = 2 | 4 | 8 | 16 | 32 | 128
	var material := PhysicsMaterial.new()
	material.friction = 1.0
	physics_material_override = material
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	collider.shape = shape
	add_child(collider)


# 电梯作为移动平台传递速度。到顶急停，下行在底部提前减速。
func advance(delta: float) -> void:
	var y := position.y
	# 本步乘客和刚体的移动基于上一轮已经解算的平台位置，绘制也使用该位置。
	_draw_y = y
	if _rising:
		_speed = _speed * 0.99 - LIFT_ACCELERATION * delta
		y += _speed * delta
		if y <= _top_y:
			_rising = false
			y = _top_y
			_speed = 0.0
	else:
		_speed = _speed * 0.8 + FALL_ACCELERATION * delta
		if y + 10.0 * _speed / PLAYER.TICK_RATE > _bottom.y:
			_speed *= 0.7
		y += _speed * delta
		if y >= _bottom.y:
			y = _bottom.y
			_speed = 0.0
			_rising = true
	position = Vector2(_bottom.x, y)
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2(0.0, _draw_y - position.y) - _size * 0.5, _size)
	draw_rect(rect, Color("#8c8c8c"))
	draw_rect(rect, Color("#222222"), false, 2.0)
