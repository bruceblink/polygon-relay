extends RigidBody2D

const STARTER := preload("res://game/combat/enemies/starter_enemy.gd")
const PLAYER := preload("res://game/player/player.gd")
const BULLET_LAYER := 128

signal enemy_impact(at: Vector2, damage: float)

var lifetime := 0
var explosion_radius := 0.0
var _shape: Shape2D
var _points := PackedVector2Array()
var _size := Vector2.ZERO
var _base_damage := 0.0
var _min_speed := 0.0
var _shrink := 1.0
var _scale := 1.0
var _incoming := Vector2.ZERO
var _enemy_contacts: Array[int] = []
var _player: PLAYER


func setup(at: Vector2, motion: Vector2, spec: Dictionary, player: PLAYER) -> void:
	_player = player
	position = at
	_incoming = motion * PLAYER.TICK_RATE
	linear_velocity = _incoming
	rotation = spec.get("angle", motion.angle())
	lifetime = spec.lifetime
	explosion_radius = spec.get("explosion_radius", 0.0)
	_base_damage = spec.get("damage", 0.0)
	_min_speed = spec.get("min_speed", 0.0) * PLAYER.TICK_RATE
	_shrink = spec.get("shrink", 1.0)
	gravity_scale = spec.get("gravity", 0.0) / float(ProjectSettings.get_setting("physics/2d/default_gravity"))
	linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	linear_damp = (1.0 - _shrink) * PLAYER.TICK_RATE
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	contact_monitor = true
	max_contacts_reported = 8
	collision_layer = BULLET_LAYER
	collision_mask = 1 | 4 | 8 | 16 | 32 | STARTER.SHIELD_LAYER
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var material := PhysicsMaterial.new()
	material.friction = spec.get("friction", 0.5)
	material.bounce = spec.get("bounce", 0.0)
	physics_material_override = material
	if spec.has("size"):
		_size = spec.size
		mass = _size.x * _size.y * 0.001
		var rectangle := RectangleShape2D.new()
		rectangle.size = _size
		_shape = rectangle
	else:
		var radius: float = spec.radius
		var sides: int = spec.get("sides", 12)
		for index in sides:
			_points.append(Vector2.from_angle(TAU * (index + 0.5) / sides) * radius)
		var polygon := ConvexPolygonShape2D.new()
		polygon.points = _points
		_shape = polygon
		mass = spec.get("mass", 3.0 * radius ** 2 * 0.0007)
		lock_rotation = true
	var collider := CollisionShape2D.new()
	collider.shape = _shape
	add_child(collider)


func advance() -> void:
	lifetime -= 1
	if _shrink < 1.0:
		_scale *= _shrink
		(_shape as RectangleShape2D).size = _size * _scale
		mass = _size.x * _size.y * _scale ** 2 * 0.001
		queue_redraw()


# 伤害使用解算前的相对速度。同一次持续接触只结算一次。
func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	var contacts: Array[int] = []
	for index in state.get_contact_count():
		var enemy := state.get_contact_collider_object(index) as STARTER
		if enemy == null:
			continue
		var id := enemy.get_instance_id()
		if id in contacts:
			continue
		contacts.append(id)
		if id in _enemy_contacts or _incoming.length_squared() <= _min_speed ** 2:
			continue
		if explosion_radius > 0.0:
			# 在共同的弹体更新中引爆，避免在物理解算回调里移除刚发生碰撞的弹体。
			lifetime = 0
		var relative := (_incoming - state.get_contact_collider_velocity_at_position(index)).length() / PLAYER.TICK_RATE
		var damage := _base_damage + 0.15 * mass * relative
		if enemy.hit_by_projectile(damage, _player.position):
			enemy_impact.emit(state.get_contact_collider_position(index), damage)
	_enemy_contacts = contacts
	_incoming = state.linear_velocity


func _draw() -> void:
	if _points.is_empty():
		var size := _size * _scale
		draw_rect(Rect2(-size / 2.0, size), Color("#222222"))
	else:
		draw_colored_polygon(_points, Color("#222222"))
