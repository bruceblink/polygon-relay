extends "res://game/combat/enemies/starter_enemy.gd"

signal self_destructed(damage: float)


func setup(at: Vector2, size: float, _levels_cleared: int) -> void:
	_setup_polygon(at, size, 4, 0.0013)
	body_color = Color.RED
	_uses_vision_cone = false
	_repels = false
	_seen_distance_squared = INF
	gravity_scale = 400.0 / float(ProjectSettings.get_setting("physics/2d/default_gravity"))


func configure_campaign(depth: int, tier: int, damage_done: float, faster: bool, accel_scale: float) -> void:
	super.configure_campaign(depth, tier, damage_done, faster, accel_scale)
	_steering = 1000000.0 * accel_scale * (1.2 if faster else 0.9)


# 自爆取消掉落与残骸。原版在接触伤害之后另行结算自爆伤害。
func hit_player() -> float:
	var contact := super.hit_player()
	var blast := clampf(0.03 * sqrt(2.5 * mass), 0.01, 0.4) * contact_damage_scale
	self_destructed.emit(blast)
	leaves_remnant = false
	health = 0.0
	return contact


func _draw() -> void:
	super._draw()
	draw_set_transform(Vector2.ZERO)
	var outline := vertices.duplicate()
	outline.append(outline[0])
	draw_polyline(outline, Color(1.0, 0.0, 0.2, 0.34), 30.0, true)
	draw_polyline(outline, Color(1.0, 0.0, 0.2, 0.1), 70.0, true)
