extends Node2D

# 对照 n-gon f6f42e8 的 level.hazard()、level.button() 和 level.drip()。
# 默认力场规则：每五个物理步先耗能，低能量时结算生命损伤。
# 未实现的耐辐射及能量生命科技仍属于批次 D。
const PLAYER := preload("res://game/player/player.gd")
const FIELD_ROOM := preload("res://game/levels/field_training.gd")
const BLOCK := preload("res://game/levels/objects/field_block.gd")
const ORB := preload("res://game/levels/objects/heal_orb.gd")
const BUTTON_TOP := -8.588235
const ENERGY_DRAIN := 0.02
const BASE_DAMAGE := 0.0025
const DAMAGE_INTERVAL := 5
const LIQUID_COLOR := Color(0.0, 0.7, 0.4666667, 0.75)
const DRIP_COLOR := Color(0.0, 0.7, 0.4666667, 0.5)

var button_pressed := false
var liquid_height := 0.0
var _full_rect := Rect2()
var _button_center := Vector2.ZERO
var _button_strip := Rect2()
var _button_polygon := PackedVector2Array()
var _drips: Array[Vector4] = []
var _drop_y := PackedFloat32Array()
var _drop_speed := PackedFloat32Array()
var _drop_cycle := PackedInt32Array()
var _tick := 0


func setup(terrain: StaticBody2D, room: Dictionary) -> void:
	_full_rect = room.sewage
	liquid_height = _full_rect.size.y
	var button: Vector2 = room.sewage_button
	var mirrored: bool = room.direction < 0.0
	# 原版按钮的形状中心偏移 65；镜像后保留该实体的反射中心。
	_button_center = button + Vector2(61.0 if mirrored else 65.0, 0)
	# 原版 Query.region 检测上缘一单位；Godot 接触安全边距使用既有三单位容差。
	# 镜像检测区依照原版翻转后的 min/max，而非再次翻转实体。
	_button_strip = Rect2(button + Vector2(-2.0 if mirrored else 2.0, -11.0),
		Vector2(128.0 if mirrored else 124.0, 3.0))
	var top := _button_center + Vector2(0, BUTTON_TOP)
	_button_polygon = PackedVector2Array([top + Vector2(-70, 0), top + Vector2(70, 0),
		top + Vector2(103, 22), top + Vector2(-103, 22)])
	var collision := CollisionPolygon2D.new()
	collision.polygon = _button_polygon
	terrain.add_child(collision)
	_drips.assign(room.get("drips", []))
	_drop_y.resize(_drips.size())
	_drop_speed.resize(_drips.size())
	_drop_cycle.resize(_drips.size())
	for i in _drips.size():
		_drop_y[i] = _drips[i].y
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 1


func liquid_rect() -> Rect2:
	return Rect2(Vector2(_full_rect.position.x, _full_rect.end.y - liquid_height),
		Vector2(_full_rect.size.x, liquid_height))


# 只由关卡的有效物理步推进。先查询当前液面，再更新下一步的液位，
# 对应原版 hazard.query() 后调用 hazard.level(button.isUp) 的顺序。
func advance(player: PLAYER, room: FIELD_ROOM, tick: int) -> void:
	_tick = tick
	_update_button(player, room)
	if liquid_height > 0.0:
		var wet := liquid_rect()
		if wet.intersects(player.collision_bounds(), true):
			_apply_player_exposure(player, room, tick)
		_float_power_ups(room, wet)
	liquid_height = move_toward(liquid_height, 0.0 if button_pressed else _full_rect.size.y, 1.0)
	_advance_drips(tick)
	queue_redraw()


func _update_button(player: PLAYER, room: FIELD_ROOM) -> void:
	var pressing: BLOCK
	for candidate: BLOCK in room._blocks:
		if candidate.bounds().intersects(_button_strip, true):
			pressing = candidate
			break
	var pressed := pressing != null or _button_strip.intersects(player.collision_bounds(), true)
	if pressed and not button_pressed and pressing != null \
		and (not room.field.holding or room.field.target != pressing):
		# 只有小于 150×150 的方块吸附到按钮中心；大方块只停下，不改变位置。
		var size := pressing.bounds().size
		if size.x < 150.0 and size.y < 150.0:
			pressing.position.x = _button_center.x
		pressing.launch(Vector2.ZERO)
	button_pressed = pressed


func _apply_player_exposure(player: PLAYER, room: FIELD_ROOM, tick: int) -> void:
	if room._hurt_cooldown == 0 and tick % DAMAGE_INTERVAL == 0 and room.player_health >= 0.0:
		if room.field.energy > ENERGY_DRAIN:
			room.field.energy -= ENERGY_DRAIN
		else:
			# 原版 spawn.dmgToPlayerByLevelsCleared() = 0.5 * depth。
			# 污水没有额外免伤周期；已有接触/激光免伤仍生效。
			var damage := DAMAGE_INTERVAL * BASE_DAMAGE * 0.5 * room._levels_cleared
			room.player_health -= minf(damage * room._campaign_defense, 0.4)
	var falling_speed := player.motion.y
	var slow_y := maxf(0.8, 1.0 - 0.002 * falling_speed * falling_speed) if falling_speed > 0.0 \
		else maxf(0.98, 1.0 - 0.001 * absf(falling_speed))
	player.motion.x *= maxf(0.95, 1.0 - 0.036 * absf(player.motion.x))
	player.motion.y = falling_speed * slow_y
	player.motion.y -= PLAYER.GRAVITY * (1.45 if falling_speed > 5.0 else 0.5)
	player.velocity = player.motion * PLAYER.TICK_RATE


func _float_power_ups(room: FIELD_ROOM, wet: Rect2) -> void:
	for orb: ORB in room._power_ups:
		if orb.freeze:
			continue
		var diameter := 2.0 * orb.radius
		if diameter <= 0.0:
			continue
		var bounds := Rect2(orb.position - Vector2.ONE * orb.radius, Vector2.ONE * diameter)
		if not wet.intersects(bounds, true):
			continue
		var buoyancy := 1.0 - 0.2 * clampf(wet.position.y - orb.position.y + orb.radius, 0.0, diameter) / diameter
		orb.apply_central_force(Vector2.UP * buoyancy * 1.24 * orb.mass * ORB.WORLD_GRAVITY)
		orb.linear_velocity *= 0.97


func _advance_drips(tick: int) -> void:
	for i in _drips.size():
		var drip := _drips[i]
		if _drop_cycle[i] < tick:
			_drop_cycle[i] = tick + int(drip.w) + randi_range(0, 39)
			_drop_y[i] = drip.y
			_drop_speed[i] = 1.0
		else:
			_drop_speed[i] += 0.35
			_drop_y[i] += _drop_speed[i]


func _draw() -> void:
	draw_colored_polygon(_button_polygon, Color("#3d4240"))
	draw_rect(Rect2(_button_strip.position + Vector2(0, -3 if button_pressed else -10),
		Vector2(126, 25 if button_pressed else 20)), Color("#ff6666"))
	var wet := liquid_rect()
	if liquid_height > 0.0:
		var offset := clampf(5.0 * sin(_tick * 0.015), -liquid_height, liquid_height)
		wet.position.y += offset
		wet.size.y -= offset
		draw_rect(wet, LIQUID_COLOR)
	for i in _drips.size():
		if _drop_y[i] < _drips[i].z:
			draw_circle(Vector2(_drips[i].x, _drop_y[i]), 8.0, DRIP_COLOR)
