extends "res://game/combat/enemies/starter_enemy.gd"

const WINDUP_TICKS := 41
const RECOVERY_TICKS := 163
const DASH_SPEED := 0.25 * 0.9 * 1000.0 ** 2 / 60.0

var windup_ticks := 0
var _recovery := 0
var _dash_direction := Vector2.ZERO


func setup(at: Vector2, size: float, _levels_cleared: int) -> void:
	_setup_polygon(at, size, 5, 0.001)
	body_color = Color("#2288bb")
	contact_damage_scale = 2.1 * 0.5
	_seen_distance_squared = INF
	linear_damp = 0.022 * 60.0
	angular_damp = linear_damp
	physics_material_override.bounce = 0.0
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	linear_velocity = Vector2(0.0, 62.0 * 60.0)


# 蓄力开始时记录方向。随后旋转并冲向该方向，冷却期间继续观察玩家。
func advance(player_position: Vector2) -> void:
	if health < 0.01:
		return
	var stunned := _update_stun()
	if windup_ticks > 0:
		windup_ticks -= 1
		apply_torque(_angular_inertia() * 35.0)
		if windup_ticks == 0:
			_recovery = RECOVERY_TICKS
			apply_central_impulse(_dash_direction * mass * DASH_SPEED)
	else:
		_recovery = maxi(0, _recovery - 1)
		if not stunned:
			_update_awareness(player_position, player_position - position)
			if _recall == 0:
				apply_torque(_angular_inertia() * 1.4)
			elif _recovery == 0:
				_dash_direction = position.direction_to(_last_seen)
				windup_ticks = WINDUP_TICKS
	queue_redraw()


func _angular_inertia() -> float:
	return mass * radius ** 2 * (2.0 + cos(TAU / 5.0)) / 6.0


func _draw() -> void:
	super._draw()
	if windup_ticks > 0:
		draw_set_transform(Vector2.ZERO, -rotation)
		draw_dashed_line(Vector2.ZERO, _dash_direction * (2.5 * radius + 50.0),
			Color(0, 0, 0, 0.2), 3.0, 15.0, false, true)
