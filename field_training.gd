extends Node2D

const FIELD := preload("res://field_manipulator.gd")
const PLAYER := preload("res://player.gd")

const BUTTON_WIDTH := 126.0
const DOOR_TRAVEL := 185.0
const DOOR_STEP := 3.0
const BUTTON_TOP := -8.588235
const BLOCK_SIZE := Vector2(50, 50)
const BLOCK_GRAVITY := 2400.0

var field := FIELD.new()
var block: RigidBody2D
var door: AnimatableBody2D
var block_on_button := false

var _button: Vector2
var _door_rect: Rect2
var _replacement_center: Vector2
var _cleanup_y := -INF
var _pressed := false


func block_completes_instruction() -> bool:
	return block_on_button and block.position.distance_squared_to(_button + Vector2(2, -11)) < 10000.0


func setup(data: Dictionary, button_position: Vector2, cleanup_y: float, terrain: StaticBody2D) -> void:
	_button = button_position
	_cleanup_y = cleanup_y
	_door_rect = data.door
	_replacement_center = data.respawn_block
	var button_base := CollisionPolygon2D.new()
	button_base.polygon = _button_base()
	terrain.add_child(button_base)
	door = AnimatableBody2D.new()
	door.collision_layer = FIELD.BLOCK_LAYER
	door.collision_mask = 0
	door.sync_to_physics = false
	door.position = _door_rect.get_center()
	_add_rectangle(door, _door_rect.size)
	add_child(door)
	var spawn: Rect2 = data.block
	_spawn_block(spawn.get_center())
	add_child(field)


func advance(player: PLAYER, pressed: bool) -> void:
	if (block.position.x > 1675.0 and block.position.y > _cleanup_y) or block.position.y > 3000.0:
		field.discard_block(player)
		remove_child(block)
		block.queue_free()
		_spawn_block(_replacement_center)
	_update_button(player)
	_update_door()
	field.advance(player.look_origin(), player.aim_angle, pressed, block, player)
	queue_redraw()


func _spawn_block(center: Vector2) -> void:
	block = RigidBody2D.new()
	block.process_mode = Node.PROCESS_MODE_PAUSABLE
	block.position = center
	block.mass = BLOCK_SIZE.x * BLOCK_SIZE.y * 0.001
	block.gravity_scale = BLOCK_GRAVITY / float(ProjectSettings.get_setting("physics/2d/default_gravity"))
	block.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	block.linear_damp = 0.06
	block.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	block.collision_layer = FIELD.BLOCK_LAYER
	block.collision_mask = FIELD.TERRAIN_LAYER | FIELD.PLAYER_LAYER | FIELD.BLOCK_LAYER
	var material := PhysicsMaterial.new()
	material.friction = 0.05
	material.bounce = 0.0
	block.physics_material_override = material
	_add_rectangle(block, BLOCK_SIZE)
	add_child(block)


func _add_rectangle(body: PhysicsBody2D, size: Vector2) -> void:
	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size
	collision.shape = rectangle
	body.add_child(collision)


func _button_base() -> PackedVector2Array:
	return PackedVector2Array([
		_button + Vector2(-5, BUTTON_TOP), _button + Vector2(135, BUTTON_TOP),
		_button + Vector2(168, BUTTON_TOP + 22), _button + Vector2(-38, BUTTON_TOP + 22),
	])


func _update_button(player: PLAYER) -> void:
	var strip := Rect2(_button + Vector2(2, -11), Vector2(BUTTON_WIDTH - 2, 3))
	var corners := _block_corners()
	var bounds := Rect2(corners[0], Vector2.ZERO)
	for corner in corners:
		bounds = bounds.expand(corner)
	block_on_button = bounds.intersects(strip, true)
	var head_top := -17.43 if player.crouched else -55.06
	var player_bounds := Rect2(player.position + Vector2(-25, head_top), Vector2(50, 72.57 - head_top))
	var pressed := block_on_button or player_bounds.intersects(strip, true)
	if block_on_button and not _pressed and not field.holding:
		block.position.x = strip.position.x + BUTTON_WIDTH / 2.0
		block.linear_velocity = Vector2.ZERO
	_pressed = pressed


func _update_door() -> void:
	var closed_y := _door_rect.get_center().y
	if _pressed:
		door.position.y = move_toward(door.position.y, closed_y - DOOR_TRAVEL, DOOR_STEP)
		return
	var next_y := move_toward(door.position.y, closed_y, DOOR_STEP)
	if next_y == door.position.y:
		return
	var probe := PhysicsShapeQueryParameters2D.new()
	probe.shape = (door.get_child(0) as CollisionShape2D).shape
	probe.transform = Transform2D(0.0, Vector2(door.position.x, next_y))
	probe.collision_mask = FIELD.PLAYER_LAYER | FIELD.BLOCK_LAYER | FIELD.THROWN_LAYER
	probe.exclude = [door.get_rid()]
	if get_world_2d().direct_space_state.intersect_shape(probe, 1).is_empty():
		door.position.y = next_y


func _block_corners() -> PackedVector2Array:
	var corners := PackedVector2Array()
	for corner: Vector2 in [Vector2(-25, -25), Vector2(25, -25), Vector2(25, 25), Vector2(-25, 25)]:
		corners.append(block.transform * corner)
	return corners


func _draw() -> void:
	if not is_instance_valid(block):
		return
	draw_rect(Rect2(_button + Vector2(2, -14 if _pressed else -21),
		Vector2(BUTTON_WIDTH, 25 if _pressed else 20)), Color("#ff6666"))
	draw_colored_polygon(_button_base(), Color("#444444"))
	draw_rect(Rect2(door.position - _door_rect.size / 2.0, _door_rect.size), Color("#666666"))
	var corners := _block_corners()
	draw_colored_polygon(corners, Color(0.55, 0.55, 0.55, 0.85))
	corners.append(corners[0])
	draw_polyline(corners, Color("#222222"), 2.0, true)
