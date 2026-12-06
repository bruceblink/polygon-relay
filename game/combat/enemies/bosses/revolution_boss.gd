extends "res://game/combat/enemies/starter_enemy.gd"

const PLAYER := preload("res://game/player/player.gd")
const PLAYER_AND_MAP := 2 | 1
const SWEEP_COLOR := Color(0.392, 0.392, 1.0, 0.5)
const BENDS := [-1.8, 0.0, 0.0, 0.9, 1.2]

signal beam_hit(at: Vector2, damage: float)

var _player: PLAYER
var _laser_phase := 0.0
var _max_laser_length := 0.0
var _bend := 0.0
var _sweep_divisor := 1.0
var _phase_ticks := 0
var _next_phase_health := 0.75
var _beams := PackedVector2Array()
var _dash_length := 70.0
var _dash_gap := 1.0
var _outline_width := 13.0
var _outline_alpha := 0.5


func setup_boss(at: Vector2, player: PLAYER, difficulty: float) -> void:
	_player = player
	_setup_polygon(at, 70.0, 9 + floori(minf(12.0, 0.2 * difficulty)), 0.005)
	rotation = randf() * TAU
	_bend = BENDS.pick_random()
	_max_laser_length = 400.0 + 10.0 * difficulty
	body_color = Color("#c9cae1")
	is_boss = true
	linear_damp = 0.6
	angular_damp = 0.6
	_uses_vision_cone = false
	_seen_distance_squared = INF


func configure_campaign(depth: int, tier: int, damage_done: float, faster: bool, accel_scale: float) -> void:
	super.configure_campaign(depth, tier, damage_done, faster, accel_scale)
	_damage_scale *= 0.13
	_sweep_divisor = 0.8 if faster else 1.2
	_steering = (180.0 + 180.0 * sqrt(accel_scale)) * (1.1 if faster else 0.9)


func sync_vision_cycle(simulation_tick: int) -> void:
	_vision_ticks = _vision_interval - simulation_tick % _vision_interval


func advance(player_position: Vector2) -> void:
	_advance_phase()
	_update_stun()
	_update_awareness(player_position, player_position - position)
	if _recall > 0:
		apply_central_force(position.direction_to(_last_seen) * _steering * mass)
	_sweep_beams()
	queue_redraw()


# 单次高伤害可以跨过多个阈值。无敌从下一次首领更新开始，结束后恢复伤害。
func _advance_phase() -> void:
	if health < _next_phase_health:
		_next_phase_health = floorf(health * 4.0) / 4.0
		phase_invulnerable = true
		_phase_ticks = 106
	if phase_invulnerable:
		if _phase_ticks > 0:
			_phase_ticks -= 1
			_outline_width = randf_range(13.0, 18.0)
			_outline_alpha = randf_range(0.5, 0.7)
		else:
			phase_invulnerable = false


# 丢失视线后尝试之前仍可见的位置。原版最多回看 60 个间隔 10 步的位置。
func _check_vision(player_position: Vector2, _offset: Vector2) -> void:
	var space := get_world_2d().direct_space_state
	var direct := PhysicsRayQueryParameters2D.create(position, player_position + Vector2(0.0, randf_range(-55.0, 55.0)), 1)
	if space.intersect_ray(direct).is_empty():
		notice(player_position)
		return
	if _recall == 0:
		return
	_recall = maxi(0, _recall - _vision_interval)
	for index in 60:
		var history_point := _player.position_steps_ago(index * 10)
		var ray := PhysicsRayQueryParameters2D.create(position, history_point, 1)
		if space.intersect_ray(ray).is_empty():
			remember_player(history_point)
			break


# 每条激光从对应顶点射出。地形和玩家截断光束，可搬运方块不会遮挡它。
func _sweep_beams() -> void:
	_laser_phase += (0.025 if phase_invulnerable else 0.006) / _sweep_divisor
	_beams.clear()
	var world := get_world_2d().direct_space_state
	for index in vertices.size():
		var phase := _laser_phase + TAU * index / vertices.size()
		var length := _max_laser_length * sin(phase)
		if length <= 0.0:
			continue
		var angle := TAU * (index + 0.5) / vertices.size() + _bend * cos(phase)
		var start := to_global(vertices[index])
		var end := start + Vector2.from_angle(angle + rotation) * length
		var ray := PhysicsRayQueryParameters2D.create(start, end, PLAYER_AND_MAP)
		var result := world.intersect_ray(ray)
		if not result.is_empty():
			end = result.position
			if result.collider == _player:
				beam_hit.emit(end, 0.025 * contact_damage_scale)
		_beams.append(vertices[index])
		_beams.append(to_local(end))
	_dash_length = randf_range(70.0, 370.0)
	_dash_gap = randf_range(0.0, 55.0)


func _draw() -> void:
	super._draw()
	draw_set_transform(Vector2.ZERO)
	if phase_invulnerable:
		var outline := vertices.duplicate()
		outline.append(outline[0])
		draw_polyline(outline, Color(1.0, 1.0, 1.0, _outline_alpha), _outline_width, true)
	for index in range(0, _beams.size(), 2):
		var start := _beams[index]
		var end := _beams[index + 1]
		draw_line(start, end, Color(SWEEP_COLOR, 0.1), 10.0, true)
		draw_line(start, end, SWEEP_COLOR, 2.0, true)
		var segment := start.direction_to(end)
		var length := start.distance_to(end)
		var along := 0.0
		while along < length:
			draw_line(start + segment * along, start + segment * minf(along + _dash_length, length), SWEEP_COLOR, 2.0, true)
			along += _dash_length + _dash_gap
