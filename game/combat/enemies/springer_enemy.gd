extends "res://game/combat/enemies/starter_enemy.gd"

const STIFFNESS := 0.00014 * 0.9 ** 2 * 60.0 ** 2 * 2.0
const SPRING_DAMPING := 0.0005 * 60.0 * 2.0
const STEP_RANGE := 600.0

var anchors: Array[Vector2] = []
var rest_lengths: Array[float] = []
var _spring_ticks := 0
var _rest_length := 0.0


func setup(at: Vector2, size: float, _levels_cleared: int) -> void:
	_setup_polygon(at, size, 10, 0.001)
	body_color = Color("#b386e8")
	contact_damage_scale = 1.05
	_seen_distance_squared = INF
	_vision_mask = 1 | 4 | 8
	gravity_scale = 200.0 / float(ProjectSettings.get_setting("physics/2d/default_gravity"))
	linear_damp = 0.36
	angular_damp = 0.36
	physics_material_override.friction = 0.0
	_vision_interval = floori(randf_range(40.0, 65.0) / 0.9)
	_vision_ticks = _vision_interval
	_rest_length = 100.0 + 1.5 * radius
	anchors.assign([at, at])
	rest_lengths.assign([_rest_length, _rest_length])


# 两个弹簧轮流将锚点移到目标方向。失去视线时，弹簧改为抓住扫到的地形。
func advance(player_position: Vector2) -> void:
	_spring_ticks += 1
	_update_awareness(player_position, player_position - position)
	_update_stun()
	var space := get_world_2d().direct_space_state
	if _recall > 0 and space.intersect_ray(PhysicsRayQueryParameters2D.create(position, _last_seen, 1)).is_empty():
		if _spring_ticks % _vision_interval == 0:
			var leg := 1 if _spring_ticks % (_vision_interval * 2) != 0 else 0
			anchors[leg] = position + position.direction_to(_last_seen) * STEP_RANGE
			rest_lengths[leg] = -200.0
			rest_lengths[1 - leg] = _rest_length
	else:
		apply_torque(mass * radius ** 2 * 0.36)
		if _spring_ticks % (_vision_interval * 4) == 0:
			var probe := PhysicsRayQueryParameters2D.create(position, position + Vector2.from_angle(rotation) * 3000.0, 1 | 4 | 8)
			var contact := space.intersect_ray(probe)
			if not contact.is_empty():
				anchors[randi_range(0, 1)] = contact.position
				rest_lengths.fill(_rest_length)
	for leg in 2:
		var offset := anchors[leg] - position
		var distance := offset.length()
		if distance > 0.001:
			var direction := offset / distance
			var acceleration := STIFFNESS * (distance - rest_lengths[leg]) - SPRING_DAMPING * linear_velocity.dot(direction)
			apply_central_force(direction * acceleration * mass)
	queue_redraw()


func _draw() -> void:
	super._draw()
	draw_set_transform(Vector2.ZERO)
	for anchor in anchors:
		var local := to_local(anchor)
		draw_line(Vector2.ZERO, local, Color("#222222"), 1.0, true)
		draw_circle(local, 6.0, Color("#222222"), true, -1.0, true)
