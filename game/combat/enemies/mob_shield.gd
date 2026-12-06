extends "res://game/combat/enemies/starter_enemy.gd"

const BULLET_LAYERS := 8 | 128
const DENSITY := 0.00001

var _target: RigidBody2D
var _spin_step := 0.0


# 普通护盾使用非种子随机数。原版的关卡约束可提高概率和防护。
static func spawn_chance(difficulty: float, boosted: bool) -> float:
	return minf(0.02 + difficulty * 0.005, 0.2) * (4.0 if boosted else 1.0)


func attach(target: RigidBody2D, damage_scale: float, reduction: float, radius_bonus: float = 0.0) -> void:
	_target = target
	_setup_polygon(target.position, target.radius + 30.0 + radius_bonus, 6, DENSITY)
	remove_from_group(GROUP)
	is_shield = true
	leaves_remnant = false
	_campaign_combat = true
	_damage_scale = damage_scale * reduction
	rotation = randf() * PI
	_spin_step = randf_range(0.000045, 0.000055) / 60.0 * 1000.0
	collision_layer = SHIELD_LAYER
	collision_mask = BULLET_LAYERS
	# 敌人和护盾在物理解算时共用中心，护盾可独立转动。
	var tether := PinJoint2D.new()
	add_child(tether)
	tether.node_a = tether.get_path_to(target)
	tether.node_b = NodePath("..")
	target.shielded = true
	z_index = 1


func advance(_player_position: Vector2) -> void:
	if not is_instance_valid(_target) or _target.health < 0.01:
		health = 0.0
		return
	angular_velocity += _spin_step


# 护盾受损时唤醒周围敌人。破裂后立即恢复主人受伤，再由关卡移除护盾实体。
func hit_by_projectile(damage: float, player_position: Vector2, _notify_nearby: bool = true) -> bool:
	var hit := super.hit_by_projectile(damage, player_position, false)
	if hit:
		_finish_hit(player_position)
	return hit


func hit_by_block(block_mass: float, block_velocity: Vector2, relative_velocity: Vector2,
	player_position: Vector2) -> float:
	var damage := super.hit_by_block(block_mass, block_velocity, relative_velocity, player_position)
	if damage > 0.0:
		_finish_hit(player_position)
	return damage


func notice(_player_position: Vector2) -> void:
	pass


func collapse() -> void:
	health = 0.0
	if is_instance_valid(_target):
		_target.shielded = false


func _finish_hit(player_position: Vector2) -> void:
	_alert_nearby(player_position)
	if health < 0.01:
		collapse()
	queue_redraw()


func _draw() -> void:
	if health < 0.01:
		return
	draw_colored_polygon(vertices, Color(0.86275, 0.86275, 1.0, 0.3 + 0.6 * health))
	var outline := vertices.duplicate()
	outline.append(outline[0])
	draw_polyline(outline, Color("#222222"), 0.5, true)
	for index in [0, 2, 4]:
		draw_line(Vector2.ZERO, vertices[index], Color("#222222"), 0.5, true)
