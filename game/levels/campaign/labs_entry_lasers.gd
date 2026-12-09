extends Node2D

# 原版 labs 入口：toggle.isOn 时，cycle % 120 > 60 开启横向两束，
# 否则开启竖向两束。关闭开关时无射线、无伤害。由入口机关聚合器传入物理开关状态。
const FIELD := preload("res://game/player/field_manipulator.gd")
const RAY_MASK := FIELD.TERRAIN_LAYER | FIELD.PLAYER_LAYER | FIELD.BLOCK_LAYER | FIELD.THROWN_LAYER
const BASE_DAMAGE := 0.12
const IMMUNITY_TICKS := 91

signal player_hit(at: Vector2, damage: float)

var _beams: Array[PackedVector2Array] = []
var _segments: Array[PackedVector2Array] = []
var _damage := 0.0


func setup(specs: Array[PackedVector2Array], depth: int) -> void:
	assert(specs.size() == 4)
	_beams.assign(specs)
	_damage = BASE_DAMAGE * 0.5 * depth
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 1


static func active_indices(tick: int, enabled: bool) -> Array[int]:
	if not enabled:
		return []
	if tick % 120 > 60:
		return [0, 1]
	return [2, 3]


func advance(tick: int, enabled: bool) -> void:
	_segments.clear()
	var space := get_world_2d().direct_space_state
	for index in active_indices(tick, enabled):
		var start := _beams[index][0]
		var finish := _beams[index][1]
		# 从发射器表面向射线方向偏移极小距离，避免鼻部边界自碰撞。
		var query := PhysicsRayQueryParameters2D.create(start + start.direction_to(finish) * 0.5,
			finish, RAY_MASK)
		query.hit_from_inside = true
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			finish = hit.position
			if hit.collider is CharacterBody2D:
				player_hit.emit(finish, _damage)
		_segments.append(PackedVector2Array([start, finish]))
	queue_redraw()


func _draw() -> void:
	for segment in _segments:
		draw_line(segment[0], segment[1], Color(1, 0, 0, 0.25), 9.0, true)
		draw_dashed_line(segment[0], segment[1], Color.RED, 4.0, 70.0, true, true)
