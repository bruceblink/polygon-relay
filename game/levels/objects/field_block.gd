extends RigidBody2D

const STARTER := preload("res://game/combat/enemies/starter_enemy.gd")
const TICK_RATE := 60.0

signal enemy_impact(at: Vector2, damage: float)

var vertices := PackedVector2Array()
var player: CharacterBody2D
var _enemy_contacts: Array[int] = []
var _incoming_velocity := Vector2.ZERO


func setup(at: Vector2, shape_points: PackedVector2Array, owner_body: CharacterBody2D) -> void:
	position = at
	vertices = shape_points
	player = owner_body
	mass = absf(_signed_area()) * 0.001
	gravity_scale = 2400.0 / float(ProjectSettings.get_setting("physics/2d/default_gravity"))
	linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	linear_damp = 0.06
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	contact_monitor = true
	max_contacts_reported = 12
	collision_layer = 4
	collision_mask = 1 | 2 | 4 | 16
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var collision := CollisionShape2D.new()
	var shape := ConvexPolygonShape2D.new()
	shape.points = vertices
	collision.shape = shape
	add_child(collision)
	var material := PhysicsMaterial.new()
	material.friction = 0.05
	physics_material_override = material


func launch(velocity_per_second: Vector2) -> void:
	linear_velocity = velocity_per_second
	_incoming_velocity = velocity_per_second
	_enemy_contacts.clear()


func bounds() -> Rect2:
	var corners := global_transform * vertices
	var result := Rect2(corners[0], Vector2.ZERO)
	for corner in corners:
		result = result.expand(corner)
	return result


func _signed_area() -> float:
	var result := 0.0
	for index in vertices.size():
		result += vertices[index].cross(vertices[(index + 1) % vertices.size()])
	return result * 0.5


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	var simultaneous_contacts: Array[int] = []
	for index in state.get_contact_count():
		var enemy := state.get_contact_collider_object(index) as STARTER
		if enemy == null:
			continue
		var id: int = enemy.get_instance_id()
		if id in simultaneous_contacts:
			continue
		simultaneous_contacts.append(id)
		if id not in _enemy_contacts:
			var relative: Vector2 = _incoming_velocity - state.get_contact_collider_velocity_at_position(index)
			var damage := enemy.hit_by_block(mass, _incoming_velocity / TICK_RATE, relative / TICK_RATE, player.position)
			if damage > 0.0:
				enemy_impact.emit(state.get_contact_collider_position(index), damage)
	_enemy_contacts = simultaneous_contacts
	_incoming_velocity = state.linear_velocity


func _draw() -> void:
	draw_colored_polygon(vertices, Color(0.55, 0.55, 0.55, 0.85))
	var outline := vertices.duplicate()
	outline.append(outline[0])
	draw_polyline(outline, Color("#222222"), 2.0, true)
