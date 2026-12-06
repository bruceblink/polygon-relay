extends RigidBody2D

const STEERING := 0.00018 * 1000.0 * 1000.0
const INK := Color("#000000")
const GROUP := &"starter_enemy"
const SHIELD_LAYER := 256

var radius := 35.0
var vertices := PackedVector2Array()
var health := 1.0
var stun_ticks := 0
var _last_seen := Vector2.ZERO
var _vision_ticks := 0
var _vision_interval := 0
var _recall := 0
var _memory_ticks := 120
var _alert_ticks := 0
var _look_range := 0.0
var _scan_direction := 1.0
var _damage_scale := 1.0
var _campaign_combat := false
var _steering := STEERING
var _repels := true
var body_color := Color("#9ccdc6")
var contact_damage_scale := 0.35 * 0.5
var leaves_remnant := true
var is_shield := false
var shielded := false
var is_boss := false
var phase_invulnerable := false
var _explodes_on_contact := false
var _seen_distance_squared := 2000000.0
var _uses_vision_cone := true
var _vision_mask := 1


func setup(at: Vector2, size: float, levels_cleared: int) -> void:
	_setup_polygon(at, size, 8, 0.0005)
	_damage_scale = pow(0.2, 0.25 * levels_cleared)


func configure_campaign(depth: int, tier: int, damage_done: float, faster: bool, _accel_scale: float) -> void:
	_campaign_combat = true
	var base_reduction := 1.0 if tier == 1 and depth < 14 else 0.5 * pow(0.2, 0.25 * depth)
	_damage_scale = base_reduction * damage_done
	contact_damage_scale = (0.7 if tier == 1 else 0.35) if depth < 14 else 0.5 * depth
	_steering = 240000.0 if faster else STEERING


func _setup_polygon(at: Vector2, size: float, sides: int, density: float) -> void:
	position = at
	radius = size
	for index in sides:
		vertices.append((Vector2.from_angle(TAU * (index + 0.5) / sides) * radius).snapped(Vector2(0.001, 0.001)))
	var collider := CollisionPolygon2D.new()
	collider.polygon = vertices
	add_child(collider)
	mass = radius ** 2 * 0.5 * sides * sin(TAU / sides) * density
	gravity_scale = 0.0
	linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	linear_damp = 0.3
	angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	angular_damp = 0.3
	collision_layer = 16
	collision_mask = 1 | 2 | 4 | 8 | 16
	var material := PhysicsMaterial.new()
	material.bounce = 0.5
	material.friction = 0.1
	physics_material_override = material
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group(GROUP)
	_vision_interval = randi_range(30, 59)
	_vision_ticks = _vision_interval
	_look_range = randf_range(0.2, 0.4)
	_scan_direction = 1.0 if randf() > 0.5 else -1.0


func advance(player_position: Vector2) -> void:
	if health < 0.01:
		return
	var offset := player_position - global_position
	_update_awareness(player_position, offset)
	if _update_stun():
		queue_redraw()
		return
	if _recall > 0:
		var direction := global_position.direction_to(_last_seen)
		var multiplier := -1.0 if _repels and offset.length_squared() < 400000.0 + radius * radius else 1.0
		apply_central_force(direction * _steering * multiplier * mass)
	elif _uses_vision_cone:
		# 原版转矩按惯量缩放，各尺寸的敌人用同一角加速度扫描环境。
		apply_torque(_scan_direction * mass * radius * radius * 0.2)
	queue_redraw()


func _update_awareness(player_position: Vector2, offset: Vector2) -> void:
	_vision_ticks -= 1
	if _vision_ticks == 0:
		_vision_ticks = _vision_interval
		_check_vision(player_position, offset)
	if _alert_ticks > 0:
		_alert_ticks -= 1
		if _alert_ticks == 0 and _recall == 0:
			_recall = 120


func _update_stun() -> bool:
	if stun_ticks == 0:
		return false
	stun_ticks -= 1
	_recall = 0
	if linear_velocity.y < 120.0:
		apply_central_force(Vector2.DOWN * 400.0 * mass)
	return true


func notice(player_position: Vector2) -> void:
	var was_unaware := _recall == 0
	remember_player(player_position)
	if was_unaware:
		_alert_nearby(player_position)


func _alert_nearby(player_position: Vector2) -> void:
	var range_squared := pow(radius * 3.0 + 550.0, 2.0)
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var enemy = node
		if enemy != self and enemy.health >= 0.01 and enemy._recall == 0 and enemy._alert_ticks == 0 \
			and global_position.distance_squared_to(enemy.global_position) < range_squared:
			enemy._last_seen = player_position
			enemy._alert_ticks = randi_range(30, 89)


func remember_player(player_position: Vector2) -> void:
	_recall = randi_range(_memory_ticks, 2 * _memory_ticks)
	_last_seen = player_position


# Matter.js 在碰撞开始时读取解算前速度。调用方传入世界单位每步的速度。
func hit_by_block(block_mass: float, block_velocity: Vector2, relative_velocity: Vector2,
	player_position: Vector2) -> float:
	var relative_speed := relative_velocity.length()
	var block_min_speed_squared := 36.0 if _campaign_combat else 81.0
	var relative_min_speed := 9.0 if _campaign_combat else 11.0
	if health < 0.01 or phase_invulnerable or block_velocity.length_squared() <= block_min_speed_squared or relative_speed <= relative_min_speed:
		return 0.0
	var damage := 0.075 * relative_speed * block_mass * (0.7 if shielded else 1.0)
	health -= damage * _damage_scale / sqrt(mass)
	var stun := damage / sqrt(block_mass)
	if stun > 0.5 and not shielded and not is_shield:
		stun_ticks = int((60.0 + 60.0 * sqrt(stun)) * (0.2 if is_boss else 1.0))
		if linear_velocity.length_squared() > 180.0 * 180.0:
			linear_velocity *= 0.8
		angular_velocity *= 0.8
	if health >= 0.01 and global_position.distance_squared_to(player_position) < 1000000.0:
		notice(player_position)
	return damage


func hit_by_projectile(damage: float, player_position: Vector2, notify_nearby: bool = true) -> bool:
	if health < 0.01 or phase_invulnerable:
		return false
	if shielded:
		if notify_nearby:
			notice(player_position)
		return false
	health -= damage * _damage_scale * (1.0 if _campaign_combat else 0.5) / sqrt(mass)
	if health >= 0.01:
		if notify_nearby:
			notice(player_position)
		else:
			remember_player(player_position)
	return true


# 拼接小怪的接触伤害和自爆伤害，只有真实接触且玩家可受伤时执行。
func hit_player() -> float:
	var damage := clampf(0.025 * sqrt(mass), 0.05, 0.3)
	if _explodes_on_contact:
		health = 0.0
		damage += clampf(0.03 * sqrt(mass), 0.01, 0.4)
	return damage * contact_damage_scale


func _check_vision(player_position: Vector2, offset: Vector2) -> void:
	if _uses_vision_cone and _recall == 0 and Vector2.from_angle(rotation).dot(offset.normalized()) <= _look_range:
		return
	var ray := PhysicsRayQueryParameters2D.create(global_position,
		player_position + Vector2(0.0, randf_range(-55.0, 55.0)), _vision_mask)
	if offset.length_squared() < _seen_distance_squared and get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
		notice(player_position)
	else:
		_recall = maxi(0, _recall - _vision_interval)


func _draw() -> void:
	draw_colored_polygon(vertices, body_color if stun_ticks == 0 else Color("#9e9e9e"))
	var outline := vertices.duplicate()
	outline.append(outline[0])
	draw_polyline(outline, INK, 2.0, true)
	if _recall > 0:
		draw_set_transform(Vector2.ZERO, -rotation)
		var bar := Rect2(-radius, -radius * 1.4, radius * 2.0, radius * 0.3)
		draw_rect(bar, Color(0.0, 0.0, 0.0, 0.3))
		bar.size.x *= maxf(0.0, health)
		draw_rect(bar, Color(1.0, 0.0, 0.0, 0.7))
	elif _uses_vision_cone:
		var cone := PackedVector2Array()
		var half_angle := PI * _look_range
		for index in 17:
			var angle := lerpf(-half_angle, half_angle, index / 16.0)
			cone.append(Vector2.from_angle(angle) * radius * 2.5)
		for index in range(16, -1, -1):
			var angle := lerpf(-half_angle, half_angle, index / 16.0)
			cone.append(Vector2.from_angle(angle) * radius * 1.4)
		draw_colored_polygon(cone, Color(0.0, 0.0, 0.0, 0.07))
