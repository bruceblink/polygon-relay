extends "res://game/combat/enemies/starter_enemy.gd"

signal beam_hit(at: Vector2, damage: float)

const BEAM_MASK := 1 | 2 | 4 | 8
const BEAM_RANGE := 7000.0
const RAY_ANGLES := [PI / 3.0, PI, -PI / 3.0]

var _anchor_ticks := 120
var _anchor := Vector2.INF
var _rotation_step := 0.0
var _sweep_ticks := 0
var _map_direction := 1.0
var _segments := PackedVector2Array()
var _dash_length := 70.0
var _dash_gap := 20.0


func setup_laser(at: Vector2, direction: float) -> void:
	_setup_polygon(at, 30.0, 3, 0.03)
	_map_direction = direction
	is_boss = true
	_uses_vision_cone = false
	body_color = Color.RED
	linear_damp = 1.8
	angular_damp = 1.8


func configure_campaign(depth: int, tier: int, damage_done: float, faster: bool, accel_scale: float) -> void:
	super.configure_campaign(depth, tier, damage_done, faster, accel_scale)
	_damage_scale *= 0.25
	contact_damage_scale = 0.5 * depth
	_rotation_step = minf(0.0045, 0.0015 * accel_scale ** 2) * (1.0 if depth > 8 else -1.0) \
		* _map_direction * (1.1 if faster else 0.9)


# 固定中心后仍允许旋转。眩晕时暂停光束，结束后从原相位继续。
func advance(_player_position: Vector2) -> void:
	if _anchor_ticks > 0:
		_anchor_ticks -= 1
		if _anchor_ticks == 0:
			_anchor = position
	_segments.clear()
	body_color = Color(randf(), randf(), randf())
	if not _update_stun():
		_sweep_ticks += 1
		rotation = _sweep_ticks * _rotation_step
		angular_velocity = 0.0
		_trace_beams()
	queue_redraw()


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if _anchor != Vector2.INF:
		state.transform.origin = _anchor
		state.linear_velocity = Vector2.ZERO


func _trace_beams() -> void:
	var world := get_world_2d().direct_space_state
	for index in vertices.size():
		var start := to_global(vertices[index])
		var end := start + Vector2.from_angle(rotation + RAY_ANGLES[index]) * BEAM_RANGE
		var ray := PhysicsRayQueryParameters2D.create(start, end, BEAM_MASK)
		ray.hit_from_inside = true
		var hit := world.intersect_ray(ray)
		if not hit.is_empty():
			end = hit.position
			if hit.collider is CharacterBody2D:
				beam_hit.emit(end, 0.13 * contact_damage_scale)
		_segments.append(vertices[index])
		_segments.append(to_local(end))
	_dash_length = randf_range(70.0, 370.0)
	_dash_gap = randf_range(0.0, 55.0)


func _draw() -> void:
	draw_colored_polygon(vertices, body_color)
	var outline := vertices.duplicate()
	outline.append(outline[0])
	draw_polyline(outline, INK, 2.0, true)
	for index in range(0, _segments.size(), 2):
		var start := _segments[index]
		var end := _segments[index + 1]
		draw_line(start, end, Color(0.314, 0.0, 1.0, 0.07), 20.0, true)
		var direction := start.direction_to(end)
		var distance := start.distance_to(end)
		var offset := 0.0
		while offset < distance:
			draw_line(start + direction * offset, start + direction * minf(distance, offset + _dash_length),
				Color("#5500ff"), 1.5, true)
			offset += _dash_length + _dash_gap
