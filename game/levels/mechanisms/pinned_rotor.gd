extends Node2D

# 固定轴旋转机关。对应原版 level.pinRotor()，轴心固定，刚体可转动。
# 机关不是可搬运方块，不加入 field_room._blocks，也不造成方块撞击伤害。
const DENSITY := 0.001
const TICK_RATE := 60.0
const TORQUE_CONVERSION := 100.0 * 1000.0 * 1000.0
const BODY_LAYER := 4
const COLLISION_MASK := 2 | 4 | 8 | 16 | 32 | 64 | 128

var body: RigidBody2D
var _anchor: StaticBody2D
var _pin: PinJoint2D
var _size := Vector2.ZERO
var _drive_force := 0.0


func setup(rect: Rect2, drive_force: float = 0.0, air_friction: float = 0.001) -> void:
	position = rect.get_center()
	_size = rect.size
	_drive_force = drive_force
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_anchor = StaticBody2D.new()
	_anchor.name = "Anchor"
	_anchor.collision_layer = 0
	_anchor.collision_mask = 0
	add_child(_anchor)
	body = RigidBody2D.new()
	body.name = "Rotor"
	body.mass = _size.x * _size.y * DENSITY
	body.inertia = body.mass * _size.length_squared() / 12.0
	# 轴心处的重力不产生力矩；不向固定轴引入无意义的持续平移负载。
	body.gravity_scale = 0.0
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = -log(1.0 - air_friction) * TICK_RATE
	body.angular_damp = body.linear_damp
	body.collision_layer = BODY_LAYER
	body.collision_mask = COLLISION_MASK
	body.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	var material := PhysicsMaterial.new()
	material.friction = 1.0
	material.bounce = 0.0
	body.physics_material_override = material
	var shape := RectangleShape2D.new()
	shape.size = _size
	var collider := CollisionShape2D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	_pin = PinJoint2D.new()
	_pin.name = "FixedAxis"
	_pin.disable_collision = true
	add_child(_pin)
	body.draw.connect(_draw_body)


func _ready() -> void:
	# 两个刚体进入同一物理空间后再建立固定轴约束。
	_pin.node_a = _pin.get_path_to(_anchor)
	_pin.node_b = _pin.get_path_to(body)


# 只有主动转子调用原版 rotate()。力施加点距中心纵向 100 单位，
# 因此转矩为 -100 * rotationForce * mass，换算为每秒单位。
func advance() -> void:
	if not is_zero_approx(_drive_force):
		body.apply_torque(-_drive_force * body.mass * TORQUE_CONVERSION)
	body.queue_redraw()


func world_polygon() -> PackedVector2Array:
	var half := _size * 0.5
	return body.global_transform * PackedVector2Array([
		-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])


func _draw_body() -> void:
	body.draw_rect(Rect2(-_size * 0.5, _size), Color("#777e7a"))
	body.draw_circle(Vector2.ZERO, 9.0, Color("#223333"), true, -1.0, true)
