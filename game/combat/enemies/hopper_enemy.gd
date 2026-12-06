extends "res://game/combat/enemies/starter_enemy.gd"

const FORCE_TO_STEP_SPEED := 1000.0 ** 2 / 60.0
const TARGET_HOP_DELAY := 126
const HOP_LIFT := sqrt(0.85)

var _target_delay := 0
var _target_hop_cooldown := TARGET_HOP_DELAY
var _target_hop_lift := HOP_LIFT
var _wander_delay := 0
var _wander_interval := 0.0
var _touches_terrain := false


func setup(at: Vector2, size: float, _levels_cleared: int) -> void:
	_setup_polygon(at, size, 5, 0.0015)
	body_color = Color("#00c8b4")
	contact_damage_scale = 0.7 * 0.5
	_damage_scale = 2.0
	_seen_distance_squared = INF
	_uses_vision_cone = false
	gravity_scale = 3200.0 / float(ProjectSettings.get_setting("physics/2d/default_gravity"))
	linear_damp = 0.6
	angular_damp = 0.6
	rotation = randf_range(0.0, PI)
	physics_material_override.bounce = 0.0
	physics_material_override.friction = 1.0
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	max_contacts_reported = 8
	_wander_interval = randi_range(200, 349)
	_wander_delay = floori(_wander_interval) + 1


func configure_campaign(depth: int, tier: int, damage_done: float, faster: bool, accel_scale: float) -> void:
	super.configure_campaign(depth, tier, damage_done, faster, accel_scale)
	if faster:
		_target_hop_cooldown = 51
		_target_hop_lift = sqrt(1.3)


# Hopper 只从地形或可搬运物体起跳。发现玩家后瞄准上次看到的位置。
func advance(player_position: Vector2) -> void:
	_target_delay = maxi(0, _target_delay - 1)
	_wander_delay = maxi(0, _wander_delay - 1)
	_update_awareness(player_position, player_position - position)
	var stunned := _update_stun()
	if not stunned and _touches_terrain:
		if _recall > 0 and _target_delay == 0:
			_target_delay = _target_hop_cooldown
			var force := position.direction_to(_last_seen) * randf_range(0.05, 0.1)
			force.y = (force.y - randf_range(0.1, 0.16)) * _target_hop_lift
			apply_central_impulse(force * mass * FORCE_TO_STEP_SPEED)
		elif _recall == 0 and _wander_delay == 0:
			_wander_delay = floori(_wander_interval) + 1
			_wander_interval = maxf(100.0, _wander_interval + randf_range(-100.0, 100.0))
			var force := Vector2.from_angle(randf_range(-PI, 0.0)) * randf_range(0.05, 0.1) * randf_range(0.1, 0.4)
			force.y -= 0.07
			apply_central_impulse(force * mass * FORCE_TO_STEP_SPEED)
	queue_redraw()


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	_touches_terrain = false
	for index in state.get_contact_count():
		var collider := state.get_contact_collider_object(index) as PhysicsBody2D
		if collider != null and collider.collision_layer & (1 | 4 | 8):
			_touches_terrain = true
			break
