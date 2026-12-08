extends Node2D

const BLOCK := preload("res://game/levels/objects/field_block.gd")
const PLAYER := preload("res://game/player/player.gd")
const FIELD_ROOM := preload("res://game/levels/field_training.gd")
const BUTTONS := [Vector2(-4100, 991), Vector2(4050, 991)]
const BUTTON_TOP := -8.588235
const CONVEYOR_LAYER_MASK := 4 | 8 | 16 | 32 | 64 | 256
const BELT_ACCELERATION := 500.0

var _belts: Array
var _has_direction_buttons := false
var _fizzlers: Array
var _belt_probes: Array[PhysicsShapeQueryParameters2D] = []
var _button_polygons: Array[PackedVector2Array] = []
var _raised := [true, false]
var _raise_next := -1
var _lower_speed := -15.0
var _tick := 0
var _bursts: Array[Vector3] = []
var _line_widths := PackedFloat32Array()


func setup(terrain: StaticBody2D, room: Dictionary) -> void:
	_belts = room.belts
	_has_direction_buttons = room.get("switchable_belt", false)
	_fizzlers = room.get("fizzlers", [])
	_line_widths.resize(_fizzlers.size())
	if _has_direction_buttons:
		for at in BUTTONS:
			var left: Vector2 = at + Vector2(65.0, BUTTON_TOP)
			var button := CollisionPolygon2D.new()
			button.polygon = PackedVector2Array([left + Vector2(-70.0, 0), left + Vector2(70.0, 0),
				left + Vector2(103.0, 22.0), left + Vector2(-103.0, 22.0)])
			_button_polygons.append(button.polygon)
			terrain.add_child(button)
	for entry in _belts:
		var rect: Rect2 = entry[0]
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		var collision := CollisionShape2D.new()
		collision.shape = shape
		collision.position = rect.get_center()
		terrain.add_child(collision)
		var probe := PhysicsShapeQueryParameters2D.new()
		var probe_shape := RectangleShape2D.new()
		probe_shape.size = rect.size + Vector2(3.0, 3.0)
		probe.shape = probe_shape
		probe.transform.origin = collision.position
		probe.collision_mask = CONVEYOR_LAYER_MASK
		_belt_probes.append(probe)


# 两个按钮交替触发。踩下或放置方块后，反向按钮到下一步才重新抬起。
func move_riders(player: PLAYER, room: FIELD_ROOM, simulation_tick: int) -> void:
	_tick = simulation_tick
	if _has_direction_buttons:
		if _raise_next >= 0:
			_raised[_raise_next] = true
			_raise_next = -1
		var active := 1 if _raised[1] else 0
		if _raised[active]:
			var at: Vector2 = BUTTONS[active]
			var strip := Rect2(at + Vector2(2, -11), Vector2(124, 1))
			var pressing := _first_block(room._blocks, strip)
			if pressing != null or strip.intersects(player.collision_bounds(), true):
				if pressing != null:
					if pressing.bounds().size.x < 150.0 and pressing.bounds().size.y < 150.0:
						pressing.position.x = at.x + 65.0
					pressing.launch(Vector2.ZERO)
				_raised[active] = false
				_raise_next = 1 - active
				_lower_speed = 20.0 if active == 0 else -15.0
				var other_strip := Rect2(BUTTONS[1 - active] + Vector2(2, -11), Vector2(124, 1))
				var released := _first_block(room._blocks, other_strip)
				if released != null:
					released.launch(Vector2(15.0 if active == 1 else -15.0, -20.0) * PLAYER.TICK_RATE)
	var world := get_world_2d().direct_space_state
	var bounds := player.collision_bounds()
	for index in _belts.size():
		var rect: Rect2 = _belts[index][0]
		var goal := _belt_speed(index)
		if player.grounded and bounds.end.x > rect.position.x and bounds.position.x < rect.end.x \
			and absf(bounds.end.y - rect.position.y) < 4.0:
			player.ride_conveyor(goal, BELT_ACCELERATION)
		var carried: Array[RigidBody2D] = []
		for hit in world.intersect_shape(_belt_probes[index], 64):
			var body := hit.collider as RigidBody2D
			if body == null or body.freeze or body in carried:
				continue
			carried.append(body)
			var step_velocity := body.linear_velocity.x / PLAYER.TICK_RATE
			if (goal - step_velocity) * signf(goal) > 0.0:
				var pull := BELT_ACCELERATION * (2.0 if body.collision_layer == 64 else 1.0)
				body.apply_central_force(Vector2(signf(goal) * pull * body.mass, 0))
			body.linear_velocity.x = lerpf(step_velocity, goal, 0.5) * PLAYER.TICK_RATE
			if body.collision_layer != 64:
				body.angular_velocity *= 0.9


# Corridor 的第一条带受按钮控制；普通 mover 使用固定速度。
func _belt_speed(index: int) -> float:
	return _lower_speed if _has_direction_buttons and index == 0 else float(_belts[index][1])


func _first_block(blocks: Array[BLOCK], strip: Rect2) -> BLOCK:
	for candidate in blocks:
		if strip.intersects(candidate.bounds(), true):
			return candidate
	return null


# 用方块实际轮廓检测清除线。被举起的方块已关闭碰撞层，仍需参与检测。
func clear_blocks(player: PLAYER, room: FIELD_ROOM) -> void:
	for index in range(_bursts.size() - 1, -1, -1):
		_bursts[index].z -= 1.0
		if _bursts[index].z <= 0.0:
			_bursts.remove_at(index)
	for index in _fizzlers.size():
		var line: Vector4 = _fizzlers[index]
		_line_widths[index] = 35.0 + 25.0 * randf() * randf()
		var band := PackedVector2Array([Vector2(line.x - 12.5, line.y), Vector2(line.x + 12.5, line.y),
			Vector2(line.z + 12.5, line.w), Vector2(line.z - 12.5, line.w)])
		var bounds := Rect2(line.x - 12.5, line.y, 25.0, line.w - line.y)
		for block in room._blocks.duplicate():
			if bounds.intersects(block.bounds(), true) \
				and not Geometry2D.intersect_polygons(band, block.global_transform * block.vertices).is_empty():
				_bursts.append(Vector3(block.position.x, block.position.y, 10.0))
				room._discard_block(block, player)
	queue_redraw()


func _draw() -> void:
	if _has_direction_buttons:
		for index in BUTTONS.size():
			var at: Vector2 = BUTTONS[index]
			var raised: bool = _raised[index]
			draw_colored_polygon(_button_polygons[index], Color("#444444"))
			draw_rect(Rect2(at + Vector2(2, -21 if raised else -14), Vector2(126, 20 if raised else 25)), Color("#ff6666"))
	for index in _belts.size():
		var rect: Rect2 = _belts[index][0]
		var speed := _belt_speed(index)
		draw_rect(rect, Color("#444444"))
		var left := rect.position.x + 2.0
		var right := rect.end.x - 2.0
		var phase := fposmod(_tick * speed, 80.0)
		for offset in range(-80, ceili(rect.size.x), 80):
			var start := maxf(left, left + offset + phase)
			var finish := minf(right, left + offset + phase + 40.0)
			if finish > start:
				draw_line(Vector2(start, rect.position.y), Vector2(finish, rect.position.y), Color.BLACK, 4.0)
	for index in _fizzlers.size():
		var line: Vector4 = _fizzlers[index]
		draw_line(Vector2(line.x, line.y), Vector2(line.z, line.w), Color(0.196, 0.627, 1.0, 0.17), _line_widths[index])
	for burst in _bursts:
		draw_circle(Vector2(burst.x, burst.y), 11.0, Color(0.0, 0.627, 1.0, 0.7), true, -1.0, true)
