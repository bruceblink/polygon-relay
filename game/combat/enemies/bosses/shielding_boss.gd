extends "res://game/combat/enemies/starter_enemy.gd"

const ANCHOR_DELAY := 120
const ANCHOR_CORRECTION := 0.0002

var shield_ticks := 0
var shield_period := 168.0
var pulsed := false
var _anchor_ticks := ANCHOR_DELAY
var _anchor := Vector2.INF
var _pulse_lines := PackedVector2Array()


func setup(at: Vector2, size: float, _levels_cleared: int) -> void:
	_setup_polygon(at, size, 6, 0.006)
	is_boss = true
	leaves_remnant = false
	body_color = Color("#9696ff")
	_uses_vision_cone = false
	linear_damp = 60.0
	angular_damp = 60.0
	physics_material_override.friction = 0.0


func configure_campaign(depth: int, tier: int, damage_done: float, faster: bool, accel_scale: float) -> void:
	super.configure_campaign(depth, tier, damage_done, faster, accel_scale)
	_damage_scale *= 0.39
	shield_period = 140.0 * (0.8 if faster else 1.2)


# 锚点在入场后记录。柔性约束允许受到撞击时偏移，并抑制远离锚点的速度。
func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if _anchor == Vector2.INF:
		return
	var offset := _anchor - state.transform.origin
	if offset.length_squared() > 0.000001:
		var direction := offset.normalized()
		state.linear_velocity -= direction * state.linear_velocity.dot(direction)
		state.transform.origin += offset * ANCHOR_CORRECTION


func advance(_player_position: Vector2) -> void:
	if _anchor_ticks > 0:
		_anchor_ticks -= 1
		if _anchor_ticks == 0:
			_anchor = position
	_update_stun()
	_pulse_lines.clear()
	shield_ticks += 1
	pulsed = shield_ticks > shield_period
	if pulsed:
		shield_ticks = 0
	queue_redraw()


func show_pulse_to(at: Vector2) -> void:
	_pulse_lines.append(to_local(at))


func hit_by_projectile(damage: float, player_position: Vector2, notify_nearby: bool = true) -> bool:
	var hit := super.hit_by_projectile(damage, player_position, notify_nearby)
	if hit:
		shield_ticks = 0
	return hit


func hit_by_block(block_mass: float, block_velocity: Vector2, relative_velocity: Vector2,
	player_position: Vector2) -> float:
	var damage := super.hit_by_block(block_mass, block_velocity, relative_velocity, player_position)
	if damage > 0.0:
		shield_ticks = 0
	return damage


func _draw() -> void:
	super._draw()
	draw_set_transform(Vector2.ZERO)
	if not shielded:
		var outline := vertices.duplicate()
		outline.append(outline[0])
		draw_polyline(outline, Color.BLACK, 3.0, true)
		for index in [1, 3, 5]:
			draw_line(Vector2.ZERO, vertices[index], Color.BLACK, 3.0, true)
	var phase := 7.0 * shield_ticks / shield_period
	if phase > 1.0:
		draw_line(vertices[5], vertices[0], Color.WHITE, 5.0, true)
		draw_line(vertices[1], Vector2.ZERO, Color.WHITE, 5.0, true)
	for index in range(1, ceili(phase - 1.0)):
		draw_line(vertices[index - 1], vertices[index], Color.WHITE, 5.0, true)
	if phase > 3.0:
		draw_line(vertices[3], Vector2.ZERO, Color.WHITE, 5.0, true)
	if phase > 5.0:
		draw_line(vertices[5], Vector2.ZERO, Color.WHITE, 5.0, true)
	for at in _pulse_lines:
		draw_line(Vector2.ZERO, at, Color("#c8c8ff"), 20.0, true)
