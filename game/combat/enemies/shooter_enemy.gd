extends "res://game/combat/enemies/starter_enemy.gd"

signal fired(at: Vector2, velocity_per_second: Vector2, bullet_radius: float)

const TICK_RATE := 60.0
const FIRE_THRESHOLD := 0.1
const WINDUP := 1.5
const SCAN_STEP := 2.5 / TICK_RATE
const AIM_STEP := 4.0 / TICK_RATE

var _nose_collider: CollisionPolygon2D
var _charge := 0.0
var _charge_step := 0.0
var _fire_direction := Vector2.ZERO
var _scan_step := SCAN_STEP
var _aim_arc := 2500.0


func setup(at: Vector2, size: float, _levels_cleared: int) -> void:
	_setup_shooter(at, size, 0.001)
	_charge_step = randf_range(0.007, 0.012)
	physics_material_override.friction = 0.0


func _setup_shooter(at: Vector2, size: float, density: float) -> void:
	_setup_polygon(at, size, 3, density)
	body_color = Color("#ff6496")
	_seen_distance_squared = INF
	_nose_collider = get_child(0) as CollisionPolygon2D
	for index in vertices.size():
		vertices[index] = -vertices[index]
	_nose_collider.polygon = vertices
	linear_damp = 3.0
	angular_damp = 3.0


func configure_campaign(depth: int, tier: int, damage_done: float, faster: bool, accel_scale: float) -> void:
	super.configure_campaign(depth, tier, damage_done, faster, accel_scale)
	_charge_step /= 0.6 if faster else 1.2


func sync_vision_cycle(simulation_tick: int) -> void:
	_vision_ticks = _vision_interval - simulation_tick % _vision_interval


# 瞄准方向只在原版视野检测的物理步更新。蓄力完成后仍需等枪口转到发射范围。
func advance(player_position: Vector2) -> void:
	var updates_aim := _vision_ticks == 1
	_update_awareness(player_position, player_position - position)
	if _recall == 0:
		angular_velocity += _scan_direction * _scan_step
	_update_stun()
	if _recall > 0:
		if updates_aim:
			var offset := _last_seen - position
			_fire_direction = offset.normalized() - Vector2(0.0, absf(offset.x) / _aim_arc)
		var dot := Vector2.from_angle(rotation + PI / 2.0).dot(_fire_direction)
		if absf(dot) > FIRE_THRESHOLD:
			angular_velocity += signf(dot) * AIM_STEP
		elif _charge > WINDUP:
			_fire()
			_charge = 0.0
		if _charge < WINDUP:
			_charge += _charge_step
	elif _charge > 0.1:
		_charge -= _charge_step * 0.5
	var tip := radius * (1.0 + _charge)
	if not is_equal_approx(vertices[1].x, tip):
		vertices[1].x = tip
		_nose_collider.polygon = vertices
	queue_redraw()


func _fire() -> void:
	var spread := Vector2(randf(), randf()) * 3.0
	fired.emit(to_global(vertices[1]), linear_velocity + (_fire_direction * 15.0 + spread) * TICK_RATE,
		9.0 + ceilf(radius / 15.0))
	apply_central_force(-_fire_direction * 5000.0 * mass)
