extends "res://game/combat/enemies/starter_enemy.gd"

const UNIT_CONVERSION := 1000000.0
const TRAINING_ACCELERATION := 1.1 * 0.9

var _attraction := 0.001 * TRAINING_ACCELERATION * UNIT_CONVERSION


func setup(at: Vector2, size: float, _levels_cleared: int) -> void:
	_configure(at, size, 0.001, Color("#ff9600"), 400.0, 0.3)
	contact_damage_scale = 2.1 * 0.5


func setup_spawn(at: Vector2, launch: Vector2, levels_cleared: int) -> void:
	_configure(at, 15.0, 0.0001, Color.RED, 20.0, 0.24)
	_damage_scale = pow(0.2, 0.25 * levels_cleared)
	contact_damage_scale = 0.25 * levels_cleared
	_explodes_on_contact = true
	_attraction *= 0.12
	_vision_interval = randi_range(80, 129)
	_vision_ticks = _vision_interval
	linear_velocity = launch


func _configure(at: Vector2, size: float, density: float, tint: Color, gravity: float, damping: float) -> void:
	_setup_polygon(at, size, 4, density)
	body_color = tint
	leaves_remnant = false
	_uses_vision_cone = false
	_seen_distance_squared = INF
	gravity_scale = gravity / float(ProjectSettings.get_setting("physics/2d/default_gravity"))
	linear_damp = damping
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE


func advance(player_position: Vector2) -> void:
	_update_awareness(player_position, player_position - position)
	var stunned := _update_stun()
	if not stunned and _recall > 0:
		apply_central_force(position.direction_to(_last_seen) * mass * _attraction)
	queue_redraw()
