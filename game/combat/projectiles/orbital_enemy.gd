extends "res://game/combat/projectiles/shooter_bullet.gd"

const PLAYER := preload("res://game/player/player.gd")

var _host: RigidBody2D
var _orbit_radius := 0.0
var _orbit_speed := 0.0
var _orbit_phase := 0.0
var _contact_probe := PhysicsShapeQueryParameters2D.new()


func setup_orbit(host: RigidBody2D, distance: float, phase: float, speed: float) -> void:
	_host = host
	_orbit_radius = distance
	_orbit_phase = phase
	_orbit_speed = speed
	_setup_polygon(host.position, 12.0, 8, 0.01)
	remove_from_group(GROUP)
	leaves_remnant = false
	collision_layer = LAYER
	collision_mask = 8 | 128
	freeze = true
	freeze_mode = RigidBody2D.FREEZE_MODE_KINEMATIC
	var shape := ConvexPolygonShape2D.new()
	shape.points = vertices
	_contact_probe.shape = shape
	_contact_probe.collision_mask = 2


# 轨道位置按全局物理步计算。轨道弹穿过地形，用独立形状检测玩家。
func advance_orbit(simulation_tick: int, player_can_be_hurt: bool) -> bool:
	if not is_instance_valid(_host) or _host.health < 0.01:
		health = 0.0
		return false
	var direction := Vector2.from_angle(simulation_tick * _orbit_speed + _orbit_phase)
	position = _host.position + _host.linear_velocity / PLAYER.TICK_RATE + direction * _orbit_radius
	if not player_can_be_hurt:
		return false
	_contact_probe.transform = global_transform
	if get_world_2d().direct_space_state.intersect_shape(_contact_probe, 1).is_empty():
		return false
	health = 0.0
	hide()
	return true


func _draw() -> void:
	draw_colored_polygon(vertices, Color("#ff0096"))
