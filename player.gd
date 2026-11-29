extends CharacterBody2D

# 保留 Matter.js 每帧速度的单位，在调用 Godot 碰撞求解器时转为每秒速度。
const TICK_RATE := 60.0
const HISTORY_TICKS := 600
const ACCELERATION := 0.016 * 1000.0 / 18.0
const GRAVITY := 0.0024 * 1000.0 / 3.6
const JUMP_SPEED := -0.42 * 1000.0 / 18.0
const BODY_OFFSET := 24.7141
const HEAD_DROP := 39.46
const HEAD_CLEARANCE_OFFSET := Vector2(0.0, -57.0 + BODY_OFFSET)
const BODY_VERTICES := [
	Vector2(-25.0, -17.43), Vector2(25.0, -17.43),
	Vector2(25.0, 57.57), Vector2(5.0, 72.57),
	Vector2(-5.0, 72.57), Vector2(-25.0, 57.57),
]
const HEAD_VERTICES := [
	Vector2(-20.56, -39.06), Vector2(-6.56, -55.06),
	Vector2(7.44, -55.06), Vector2(20.44, -39.06),
	Vector2(20.44, -10.06), Vector2(-20.56, -10.06),
]

var motion := Vector2.ZERO
var aim_angle := 0.0
var crouched := false
var grounded := false
var carried_mass := 0.0
var _head: CollisionPolygon2D
var _head_clearance := RectangleShape2D.new()
var _coyote_ticks := 0
var _buffer_ticks := 0
var _jump_age := 60
var _hard_landing_ticks := 0
var _look_height := 70.0
var _step_size := 0.0
var _step_phase := 0.0
var _position_history := PackedVector2Array()
var _history_index := 0
var _conveyor_speed := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4 | 16
	floor_snap_length = 2.0
	var body := CollisionPolygon2D.new()
	body.polygon = PackedVector2Array(BODY_VERTICES)
	add_child(body)
	_head = CollisionPolygon2D.new()
	_head.polygon = PackedVector2Array(HEAD_VERTICES)
	add_child(_head)
	_head_clearance.size = Vector2(48.0, 45.0)


func look_origin() -> Vector2:
	return position + Vector2(0.0, BODY_OFFSET - _look_height)


func collision_bounds() -> Rect2:
	var top := minf(BODY_VERTICES[0].y, HEAD_VERTICES[1].y + _head.position.y)
	return Rect2(global_position + Vector2(BODY_VERTICES[0].x, top),
		Vector2(BODY_VERTICES[1].x - BODY_VERTICES[0].x, BODY_VERTICES[3].y - top))


func respawn(at: Vector2) -> void:
	position = at
	motion = Vector2.ZERO
	velocity = Vector2.ZERO
	grounded = false
	_set_crouched(false)
	_coyote_ticks = 0
	_buffer_ticks = 0
	_jump_age = 60
	_hard_landing_ticks = 0
	_look_height = 70.0
	_step_size = 0.0
	_step_phase = 0.0
	_conveyor_speed = 0.0


# 换关清空追踪记录。关内从高空返回时仍保留原来的路线。
func reset_position_history() -> void:
	_position_history.resize(HISTORY_TICKS)
	_position_history.fill(position)
	_history_index = 0


func position_steps_ago(ticks: int) -> Vector2:
	return _position_history[posmod(_history_index - ticks, HISTORY_TICKS)]


func ride_conveyor(speed: float, acceleration: float) -> void:
	_conveyor_speed = speed
	if (speed - motion.x) * signf(speed) > 0.0:
		motion.x += signf(speed) * acceleration / TICK_RATE ** 2


func launch_from_boost(per_tick: Vector2) -> void:
	motion = per_tick
	velocity = per_tick * TICK_RATE
	grounded = false
	_jump_age = 60
	_buffer_ticks = 0
	_coyote_ticks = 0
	_hard_landing_ticks = 0


func advance(left: bool, right: bool, down: bool, up: bool, jump_pressed: bool) -> void:
	_buffer_ticks = 7 if jump_pressed else maxi(_buffer_ticks - 1, 0)
	_coyote_ticks = 8 if grounded else maxi(_coyote_ticks - 1, 0)
	_jump_age += 1
	var acceleration := Vector2(0.0, GRAVITY)
	var direction := int(right) - int(left)
	var jumping := false
	var was_grounded := grounded
	var mass_ratio := 5.0 / (5.0 + carried_mass * 0.35)

	if grounded:
		# 原版松开下蹲键时先检查头顶空间，起跳最早在站起后的下一帧。
		if crouched:
			if not down and _hard_landing_ticks == 0 and _head_is_clear():
				_set_crouched(false)
		elif down or _hard_landing_ticks > 0:
			_set_crouched(true)
		else:
			jumping = _jump_age > 20 and (up or _buffer_ticks > 0)
		_hard_landing_ticks = maxi(_hard_landing_ticks - 1, 0)
		if direction == 0:
			motion *= 0.92
			motion.x += _conveyor_speed * 0.08
		else:
			var relative_speed := motion.x - _conveyor_speed
			acceleration.x = direction * ACCELERATION * mass_ratio * (1.5 if relative_speed * direction < 2.0 else 1.0)
		if absf(motion.x - _conveyor_speed) > 4.0:
			var stopping := 0.65 if crouched else 0.89
			motion *= stopping
			motion.x += _conveyor_speed * (1.0 - stopping)
	else:
		if crouched and _head_is_clear():
			_set_crouched(false)
		jumping = up and _jump_age > 20 and _coyote_ticks > 0
		if _jump_age < 60:
			if not up and motion.y < 0.0:
				motion.y *= 0.85
			elif up and absf(motion.y) < 3.0:
				acceleration.y *= 0.6
		if left and motion.x > -5.0 * mass_ratio:
			acceleration.x -= ACCELERATION * mass_ratio * (1.5 if motion.x > 0.0 else 1.0)
		if right and motion.x < 5.0 * mass_ratio:
			acceleration.x += ACCELERATION * mass_ratio * (1.5 if motion.x < 0.0 else 1.0)
	if jumping:
		_jump_age = 0
		_buffer_ticks = 0
		_coyote_ticks = 0
		motion.y = 0.0
		acceleration.y = JUMP_SPEED * mass_ratio ** 3 + GRAVITY

	motion = motion * 0.999 + acceleration
	velocity = motion * TICK_RATE
	if grounded and not jumping and not is_zero_approx(motion.x):
		_step_over_low_edge()
	move_and_slide()
	grounded = is_on_floor()
	if grounded and not was_grounded:
		_land(up)
	elif was_grounded and not grounded:
		_hard_landing_ticks = 0
	motion = velocity / TICK_RATE
	_conveyor_speed = 0.0
	_update_pose()
	if not _position_history.is_empty():
		_history_index = (_history_index + 1) % HISTORY_TICKS
		_position_history[_history_index] = position


func _set_crouched(value: bool) -> void:
	crouched = value
	_head.position.y = HEAD_DROP if crouched else 0.0


func _head_is_clear() -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _head_clearance
	query.transform = global_transform.translated_local(HEAD_CLEARANCE_OFFSET)
	query.collision_mask = 1
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _land(jump_held: bool) -> void:
	if crouched:
		if _head_is_clear():
			_set_crouched(false)
		return
	# 基础质量为 5。落地动量超过 130 时，按落地速度计算强制下蹲时间。
	var momentum := motion.y * (5.0 + carried_mass * 0.35)
	if momentum > 130.0 and not (jump_held and absf(motion.x) > 7.5):
		_set_crouched(true)
		_look_height = 70.0
		_hard_landing_ticks = ceili(minf(momentum / 6.5 - 6.0, 40.0))


# 浏览器版角色底部的斜边能跨过低台阶。遇到较高台阶时仍需跳跃。
func _step_over_low_edge() -> void:
	var horizontal := Vector2(motion.x, 0.0)
	var collision := KinematicCollision2D.new()
	if not test_move(global_transform, horizontal, collision) or absf(collision.get_normal().x) < 0.7:
		return
	var raised := global_transform.translated(Vector2(0.0, -16.0))
	if test_move(global_transform, Vector2(0.0, -16.0)) or test_move(raised, horizontal):
		return
	var across := raised.translated(horizontal)
	if test_move(across, Vector2(0.0, 16.0), collision) and collision.get_normal().y < -0.7:
		global_position = across.origin + collision.get_travel() - horizontal


func _update_pose() -> void:
	var height := 70.0
	if grounded:
		height = 22.0 if crouched else maxf(22.0, 49.0 - carried_mass * 0.35 * 6.0)
	_look_height = lerpf(_look_height, height, 0.15)
	var target_step := 7.0 * sqrt(minf(9.0, absf(motion.x))) if grounded else 0.0
	_step_size = lerpf(_step_size, target_step, 0.36)
	var facing := signf(cos(aim_angle))
	_step_phase += clampf(facing * motion.x * minf(0.12, PI / (4.4 * _step_size + 0.001)), -0.41, 0.41)


func _draw() -> void:
	var origin := look_origin() - position
	var facing := 1.0 if cos(aim_angle) >= 0.0 else -1.0
	draw_set_transform(origin, 0.0, Vector2(facing, 1.0))
	_draw_leg(PI, -3.0, Color("#4a4a4a"))
	_draw_leg(0.0, 0.0, Color("#333333"))
	draw_set_transform(origin, aim_angle)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for index in range(48):
		var point := Vector2.from_angle(TAU * index / 48.0) * 30.0
		points.append(point)
		colors.append(Color.WHITE.lerp(Color("#bfbfbf"), (30.0 - point.x) / 60.0))
	draw_polygon(points, colors)
	draw_arc(Vector2.ZERO, 30.0, 0.0, TAU, 48, Color("#333333"), 2.0, true)
	draw_arc(Vector2(15.0, 0.0), 4.0, 0.0, TAU, 16, Color("#333333"), 2.0, true)


# 用髋关节和脚的位置确定膝盖。角色和首关线缆读取相同的关节坐标。
func leg_joints(phase: float, offset: float) -> PackedVector2Array:
	var hip := Vector2(12.0 + offset, 24.0 + offset)
	var angle := _step_phase + phase
	var foot := Vector2(2.2 * _step_size * cos(angle) + offset,
		_look_height + 42.0 + minf(0.0, 1.2 * _step_size * sin(angle) + offset))
	var offset_to_foot := foot - hip
	var distance := clampf(offset_to_foot.length(), 15.0, 99.0)
	var direction := offset_to_foot.normalized()
	foot = hip + direction * distance
	var along := (55.0 * 55.0 - 45.0 * 45.0 + distance * distance) / (2.0 * distance)
	var across := sqrt(maxf(0.0, 55.0 * 55.0 - along * along))
	var knee := hip + direction * along + Vector2(-direction.y, direction.x) * across
	knee.x += offset
	return PackedVector2Array([hip, knee, foot])


func _draw_leg(phase: float, offset: float, stroke: Color) -> void:
	var joints := leg_joints(phase, offset)
	var foot := joints[2]
	draw_polyline(joints, stroke, 5.0, true)
	var toe := Vector2(14.0, 5.0) if grounded else Vector2(12.0, 8.0)
	draw_polyline(PackedVector2Array([foot + Vector2(-toe.x, toe.y), foot, foot + toe]),
		stroke, 4.0, true)
	_draw_joint(joints[0], 9.0, stroke)
	_draw_joint(joints[1], 5.0, stroke)
	_draw_joint(foot + Vector2.DOWN, 4.0, stroke)


func _draw_joint(at: Vector2, radius: float, stroke: Color) -> void:
	draw_circle(at, radius, Color.WHITE, true, -1.0, true)
	draw_arc(at, radius, 0.0, TAU, 20, stroke, 2.0, true)
