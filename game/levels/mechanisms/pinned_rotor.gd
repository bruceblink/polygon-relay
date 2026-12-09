extends Node2D

# 固定轴旋转机关。对应原版 level.pinRotor()，轴心固定，刚体可转动。
# 机关不是可搬运方块，不加入 field_room._blocks，也不造成方块撞击伤害。
const PLAYER := preload("res://game/player/player.gd")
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
var _angular_accel := 0.0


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


# Labs spinner 保留各模板的源密度、初始角度和每步角速度。
# 原版 Matter.js torque / inertia 使用毫秒平方；Godot 使用秒平方。
# 该单位换算不声称两种求解器的逐步轨迹相同。
func setup_spec(spec: Dictionary) -> void:
	setup(spec.rect, float(spec.get("drive_force", 0.0)), float(spec.get("air_friction", 0.001)))
	body.mass = _size.x * _size.y * float(spec.get("density", DENSITY))
	body.inertia = body.mass * _size.length_squared() / 12.0
	body.rotation = float(spec.get("angle", 0.0))
	body.angular_velocity = float(spec.get("angular_velocity", 0.0)) * TICK_RATE
	_angular_accel = float(spec.get("angular_accel", 0.0)) * 1000.0 * 1000.0


func _ready() -> void:
	# 两个刚体进入同一物理空间后再建立固定轴约束。
	_pin.node_a = _pin.get_path_to(_anchor)
	_pin.node_b = _pin.get_path_to(body)


# 只有主动转子调用原版 rotate()。力施加点距中心纵向 100 单位，
# 因此转矩为 -100 * rotationForce * mass，换算为每秒单位。
func advance() -> void:
	if not is_zero_approx(_drive_force):
		body.apply_torque(-_drive_force * body.mass * TORQUE_CONVERSION)
	if not is_zero_approx(_angular_accel):
		body.apply_torque(body.inertia * _angular_accel)
	body.queue_redraw()


# 原版玩家是有质量的 Matter 刚体；Godot CharacterBody 的移动求解不会
# 等价施加持续重力载荷。将实际滑动碰撞的法向载荷传递至接触点。
# 仅处理本机关的真实接触；不直接修改转角、玩家坐标或旋转方向。
func apply_player_load(player: PLAYER, input_direction: float) -> void:
	var drive := Vector2(input_direction * PLAYER.ACCELERATION, PLAYER.GRAVITY)
	var force := drive * PLAYER.TICK_RATE ** 2 * (5.0 + player.carried_mass * 0.35)
	for index in player.get_slide_collision_count():
		var collision := player.get_slide_collision(index)
		if collision.get_collider() != body:
			continue
		var normal := collision.get_normal()
		var load := maxf(0.0, -force.dot(normal))
		if load > 0.0:
			body.apply_force(-normal * load, collision.get_position() - body.global_position)
		break


func world_polygon() -> PackedVector2Array:
	var half := _size * 0.5
	return body.global_transform * PackedVector2Array([
		-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])


func _draw_body() -> void:
	body.draw_rect(Rect2(-_size * 0.5, _size), Color("#777e7a"))
	body.draw_circle(Vector2.ZERO, 9.0, Color("#223333"), true, -1.0, true)
