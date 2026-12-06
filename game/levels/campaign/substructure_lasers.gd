extends Node2D

signal player_hit(at: Vector2, damage: float)

const FIELD := preload("res://game/player/field_manipulator.gd")
const RAY_MASK := FIELD.TERRAIN_LAYER | FIELD.PLAYER_LAYER | FIELD.BLOCK_LAYER | FIELD.THROWN_LAYER
const WARNING_TICKS := 60
const ACTIVE_TICKS := 630
const CORE := Vector2(2800, 200)
const EXIT_MOUNT := Vector2(2375, -876)

var _direction := 1.0
var _damage := 0.0
var _center_sweep := 0
var _pillar_beam := Vector2.ZERO
var _remaining := PackedInt32Array()
var _starts := PackedVector2Array()
var _ends := PackedVector2Array()


# 每次进入关卡重新选择两束激光的轨迹，等待玩家进入光束才开始计时。
func setup(direction: float, depth: int) -> void:
	_direction = direction
	_damage = 0.06 * depth
	_center_sweep = randi_range(0, 2)
	_pillar_beam = [Vector2(-713, -295), Vector2(-250, 200), Vector2(250, 750)].pick_random()
	_remaining.resize(10)
	_starts.resize(10)
	_ends.resize(10)


# 光束每步与角色、地形和可移动方块做碰撞检测。预警结束前不会造成伤害。
func advance(tick: int) -> void:
	var cycle := float(tick)
	var world := get_world_2d().direct_space_state
	var core_sweep := PI / 2.0 - 1.47 * sin(cycle * 0.02)
	var floor_sweep := 200.0 * sin(cycle * 0.03)
	var mirror := Vector2(_direction, 1)
	var beams := [
		_radial_segment(CORE, -0.45 + core_sweep, 102.0, 2000.0),
		_radial_segment(CORE, -0.45 - core_sweep, 102.0, 2000.0),
		_radial_segment(Vector2(-1500, -963), PI / 2.0 + 0.6 * sin(cycle * 0.02), 0.0, 600.0),
		[Vector2(600 + floor_sweep, 580), Vector2(600 + 2.0 * floor_sweep, 1000)],
		[Vector2(-115, -853), Vector2(_sweep_x(tick), -50)],
		_radial_segment(EXIT_MOUNT, 1.4 + 1.15 * sin(cycle * 0.021), 0.0, 2000.0),
		_radial_segment(EXIT_MOUNT, 1.4 + 1.15 * cos(cycle * 0.021), 0.0, 2000.0),
		[Vector2(-3565, -915), Vector2(-3565, -710)],
		[Vector2(3535, -915), Vector2(3535, -575)],
		[Vector2(-400, _pillar_beam.x), Vector2(-400, _pillar_beam.y)],
	]
	for index in beams.size():
		_starts[index] = beams[index][0] * mirror
		_ends[index] = beams[index][1] * mirror
		var ray := PhysicsRayQueryParameters2D.create(_starts[index], _ends[index], RAY_MASK)
		ray.hit_from_inside = true
		var hit := world.intersect_ray(ray)
		var hit_player := false
		if not hit.is_empty():
			_ends[index] = hit.position
			hit_player = hit.collider is CharacterBody2D
		if _remaining[index] == 0:
			if hit_player:
				_remaining[index] = ACTIVE_TICKS + WARNING_TICKS
		else:
			_remaining[index] -= 1
			if hit_player and _remaining[index] < ACTIVE_TICKS:
				player_hit.emit(_ends[index], _damage)
	queue_redraw()


# 扫描器启用三种原版横向轨迹中的一种。纵向位置固定。
func _sweep_x(tick: int) -> float:
	var wave := sin(tick * 0.017)
	match _center_sweep:
		0:
			return 300.0 + absf(600.0 * wave)
		1:
			return 600.0 + 300.0 * wave
		_:
			return 300.0 + (4 * tick) % 600


func _radial_segment(center: Vector2, angle: float, from: float, to: float) -> Array[Vector2]:
	var direction := Vector2.from_angle(angle)
	return [center + direction * from, center + direction * to]


func _draw() -> void:
	for index in _starts.size():
		if _starts[index] == _ends[index]:
			continue
		var time_left := _remaining[index]
		if time_left == 0:
			draw_line(_starts[index], _ends[index], Color(1, 1, 1, 0.45), 5.0, true)
		elif time_left >= ACTIVE_TICKS:
			draw_line(_starts[index], _ends[index], Color(1, 1, 1, 0.82), 11.0, true)
		else:
			draw_line(_starts[index], _ends[index], Color(1, 0, 0, 0.21), 11.0, true)
			draw_line(_starts[index], _ends[index], Color("#e54747"), 3.0, true)
