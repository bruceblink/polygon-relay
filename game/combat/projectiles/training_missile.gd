extends "res://game/combat/projectiles/weapon_projectile.gd"

const THRUST := 6600.0
const TURN_LIMIT := 0.08
const SHOOTER_BULLET := preload("res://game/combat/projectiles/shooter_bullet.gd")

var blast_radius := 0.0
var lock_interval := 0
var target: STARTER
var detonated := false
var _struck: STARTER


func launch(player: PLAYER) -> void:
	var direction := Vector2.from_angle(player.aim_angle)
	var speed := 25.0 if player.crouched else -12.0
	setup(player.look_origin() + direction * 40.0, player.motion * 0.5 + direction * speed,
		{"lifetime": randi_range(230, 269), "size": Vector2(30, 4), "angle": player.aim_angle}, player)
	mass = 2.4
	linear_damp = 0.045 * PLAYER.TICK_RATE
	lock_interval = randi_range(10, 12)
	blast_radius = randf_range(180.0, 240.0)
	if not player.crouched:
		apply_central_impulse(Vector2.DOWN * randf_range(-0.008, 0.032) * 1000.0 ** 2 / PLAYER.TICK_RATE)


# 定期切换到预计位置附近且无遮挡的敌人。命中敌人和进入引爆范围都会结束飞行。
func steer(enemies: Array[STARTER], tick: int) -> void:
	lifetime -= 1
	if is_instance_valid(_struck) or tick % lock_interval == 0:
		_refresh_target(enemies)
		if is_instance_valid(target) and position.distance_to(target.position) < blast_radius:
			target.hit_by_projectile(4.0, _player.position, false)
			detonated = true
	if is_instance_valid(_struck):
		detonated = true
	if detonated or lifetime < 0:
		return
	if is_instance_valid(target) and target.health >= 0.01:
		var turn := angle_difference(rotation, position.angle_to_point(target.position))
		var adjustment := 1.0 - cos(turn)
		rotation += signf(turn) * minf(TURN_LIMIT, adjustment)
		linear_damp = clampf(adjustment, 0.04, 0.10) * PLAYER.TICK_RATE
	apply_central_force(Vector2.from_angle(rotation) * THRUST * mass)
	queue_redraw()


func _refresh_target(enemies: Array[STARTER]) -> void:
	var future := position + linear_velocity * (30.0 / PLAYER.TICK_RATE)
	var nearest := INF
	target = null
	var space := get_world_2d().direct_space_state
	for enemy in enemies:
		var distance := future.distance_squared_to(enemy.position)
		if enemy.health >= 0.01 and not enemy.phase_invulnerable and distance < nearest and not enemy is SHOOTER_BULLET:
			var ray := PhysicsRayQueryParameters2D.create(position, enemy.position, 1)
			if space.intersect_ray(ray).is_empty():
				nearest = distance
				target = enemy


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if _incoming.length() > 10.0 * PLAYER.TICK_RATE and not is_instance_valid(_struck):
		for index in state.get_contact_count():
			var enemy := state.get_contact_collider_object(index) as STARTER
			if enemy == null or enemy.health < 0.01:
				continue
			_struck = enemy
			mass = 0.012
			var relative := (_incoming - state.get_contact_collider_velocity_at_position(index)).length() / PLAYER.TICK_RATE
			var damage := 0.15 * mass * relative
			if enemy.hit_by_projectile(damage, _player.position):
				enemy_impact.emit(state.get_contact_collider_position(index), damage)
			break
	_incoming = state.linear_velocity


func _draw() -> void:
	super._draw()
	draw_circle(Vector2(-22, 0), 11.0, Color(1.0, 0.61, 0.0, 0.5), true, -1.0, true)
