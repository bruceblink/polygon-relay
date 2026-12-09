extends Node2D

# Labs three empty-room mechanisms, active only through explicit level physics steps.
# Fixed-step lifetime adapts the original one-second JS timeout to pause-safe Godot simulation.
const DATA := preload("res://game/levels/campaign/labs_empty_room.gd")
const PLAYER := preload("res://game/player/player.gd")
const ROOM := preload("res://game/levels/field_training.gd")
const BLOCK := preload("res://game/levels/objects/field_block.gd")
const STARTER := preload("res://game/combat/enemies/starter_enemy.gd")
const BUTTON_TOP := -8.588235
const TEMP_TICKS := 60
const PULSE_RADIUS := 495.0
const PULSE_RANGE := 5000.0
const PULSE_MASK := 1 | 4 | 8 | 16 | 32 | STARTER.SHIELD_LAYER

var pressed := false
var ready_to_fire := true
var fire_count := 0
var gate: StaticBody2D
var last_pulse := PackedVector2Array()
var _spec: Dictionary
var _rng: RandomNumberGenerator
var _button_strip := Rect2()
var _button_center := Vector2.ZERO
var _button_polygon := PackedVector2Array()
var _temporary: Dictionary[int, int] = {}
var _flash_ticks := 0


func setup(terrain: StaticBody2D, spec: Dictionary, rng: RandomNumberGenerator = null) -> void:
	_spec = spec
	_rng = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		_rng.randomize()
	var origin: Vector2 = spec.button
	_button_center = origin + Vector2(65, 0)
	_button_strip = Rect2(origin + Vector2(2, -11), Vector2(124, 3))
	var top := _button_center + Vector2(0, BUTTON_TOP)
	_button_polygon = PackedVector2Array([top + Vector2(-70, 0), top + Vector2(70, 0),
		top + Vector2(103, 22), top + Vector2(-103, 22)])
	var base := CollisionPolygon2D.new()
	base.polygon = _button_polygon
	terrain.add_child(base)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 1
	if int(spec.variant) == DATA.Kind.MAGAZINE:
		var rect: Rect2 = spec.gate
		gate = StaticBody2D.new()
		gate.position = rect.get_center()
		gate.collision_layer = 1
		gate.collision_mask = 0
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		var collider := CollisionShape2D.new()
		collider.shape = shape
		gate.add_child(collider)
		add_child(gate)


func advance(player: PLAYER, room: ROOM, tick: int) -> void:
	_expire_blocks(player, room, tick)
	_flash_ticks = maxi(0, _flash_ticks - 1)
	_update_button(player, room)
	if not pressed:
		ready_to_fire = true
		if gate != null:
			gate.collision_layer = 1
	elif ready_to_fire:
		ready_to_fire = false
		fire_count += 1
		match int(_spec.variant):
			DATA.Kind.PULSE:
				_fire_pulse(player, room)
			DATA.Kind.VOLLEY:
				_fire_volley(room, tick)
			DATA.Kind.MAGAZINE:
				gate.collision_layer = 0
	elif gate != null:
		_advance_magazine(player, room)
	queue_redraw()


# 检测与现有训练关和 Sewers 采用同样的接触容差。小方块吸附中心。
func _update_button(player: PLAYER, room: ROOM) -> void:
	var pressing: BLOCK
	for candidate: BLOCK in room._blocks:
		if candidate.bounds().intersects(_button_strip, true):
			pressing = candidate
			break
	var next := pressing != null or player.collision_bounds().intersects(_button_strip, true)
	if next and not pressed and pressing != null \
		and (not room.field.holding or room.field.target != pressing):
		var size := pressing.bounds().size
		if size.x < 150.0 and size.y < 150.0:
			pressing.position.x = _button_center.x
		pressing.launch(Vector2.ZERO)
	pressed = next


func _fire_pulse(player: PLAYER, room: ROOM) -> void:
	var muzzle: Vector2 = _spec.muzzle
	var facing := Vector2(float(_spec.direction), 0)
	var start := muzzle + facing * 20.0
	var end := muzzle + facing * PULSE_RANGE
	var ray := PhysicsRayQueryParameters2D.create(start, end, PULSE_MASK)
	ray.hit_from_inside = true
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		end = hit.position
		# 默认 pulse(90): 半径 5.5*90，首次撞击加两次随机偏移爆炸。
		# 复用既有正式战斗爆炸结算；科技修正及原版精确伤害对照另验收。
		room.weapons._explode(end, PULSE_RADIUS, true, room.enemies, player.position)
		for _index in 2:
			var offset := Vector2(_rng.randf() - 0.5, _rng.randf() - 0.5) * PULSE_RADIUS * 1.2
			room.weapons._explode(end + offset, PULSE_RADIUS, true, room.enemies, player.position)
	last_pulse = PackedVector2Array([start, end])
	_flash_ticks = 8


func _fire_volley(room: ROOM, tick: int) -> void:
	var at: Vector2 = _spec.volley_origin
	var velocity := Vector2(120.0 * float(_spec.direction), -5.0) * PLAYER.TICK_RATE
	for i in range(6):
		var size := Vector2(_rng.randf_range(35.0, 85.0), _rng.randf_range(35.0, 85.0))
		var corner := at + Vector2(_rng.randf_range(0.0, 30.0), -20.0 * i)
		var bullet := room._spawn_block(corner + size * 0.5, room._block_rectangle(size))
		bullet.launch(velocity)
		_temporary[bullet.get_instance_id()] = tick + TEMP_TICKS


func _expire_blocks(player: PLAYER, room: ROOM, tick: int) -> void:
	for id: int in _temporary.keys():
		if tick < _temporary[id]:
			continue
		var bullet := instance_from_id(id) as BLOCK
		if is_instance_valid(bullet) and bullet in room._blocks:
			# 同一入口统一清除手持状态与投掷跟踪，避免悬空引用。
			room._discard_block(bullet, player)
		_temporary.erase(id)


func _advance_magazine(player: PLAYER, room: ROOM) -> void:
	var region: Rect2 = _spec.launch_region
	var direction: float = _spec.direction
	for block: BLOCK in room._blocks:
		if not block.freeze and block.bounds().intersects(region, true):
			block.launch(Vector2(120.0 * direction, -5.0) * PLAYER.TICK_RATE)
	if player.collision_bounds().intersects(region, true):
		player.launch_from_boost(Vector2(100.0 * direction, -5.0))
	_flash_ticks = 2


func _draw() -> void:
	draw_colored_polygon(_button_polygon, Color("#444444"))
	draw_rect(Rect2(_button_strip.position + Vector2(0, -3 if pressed else -10),
		Vector2(126, 25 if pressed else 20)), Color("#ff6666"))
	if gate != null:
		draw_rect(_spec.gate, Color("#555555"))
		if _flash_ticks > 0:
			var region: Rect2 = _spec.launch_region
			draw_rect(Rect2(region.position + Vector2(0, -60), Vector2(38, 70)),
				Color(1.0, 0.0, 1.0, 0.55))
	elif _flash_ticks > 0 and last_pulse.size() == 2:
		draw_line(last_pulse[0], last_pulse[1], Color(1.0, 0.0, 0.0, 0.1), 70.0, true)
		draw_line(last_pulse[0], last_pulse[1], Color(1.0, 0.0, 0.0, 0.25), 20.0, true)
		draw_line(last_pulse[0], last_pulse[1], Color.RED, 4.0, true)
