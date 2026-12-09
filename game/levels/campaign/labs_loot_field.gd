extends Node2D

# Labs reward orb: 原版以悬浮科技球为中心的能量场。
# 科技选择和正式敌群分发由后续模块接入；这里只管理真实补给实体及一次性移除事件。
const PLAYER := preload("res://game/player/player.gd")
const ROOM := preload("res://game/levels/field_training.gd")
const ORB := preload("res://game/levels/objects/heal_orb.gd")
const FIELD_RADIUS := 300.0
const ENERGY_THRESHOLD := 0.02
const ENERGY_DRAIN := 0.01
# Matter.js 施加 0.02 * mass 的水平力，换算到 60 Hz 的玩家每步速度单位。
const REPEL_ACCEL := 0.02 * 1000.0 / 3.6

signal encounter_ready(mob_spots: Array[Vector3], group_spots: Array[Vector3])

var reward: ORB
var encounter_emitted := false
var _spec: Dictionary
var _rng: RandomNumberGenerator
var _hold_position := Vector2.ZERO
var _field_center := Vector2.ZERO
var _electricity := PackedVector2Array()
var _field_visible := false


func setup(spec: Dictionary, room: ROOM, rng: RandomNumberGenerator = null) -> void:
	_spec = spec
	_rng = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		_rng.randomize()
	_hold_position = spec.reward_at
	_field_center = _hold_position
	room._spawn_orb(ORB.Kind.TECH, _hold_position, 42.0)
	reward = room._power_ups[-1]
	# 使用真实补给实体与现有补给集合，而不是单独画一个假奖励球。
	# 原版每步强制悬浮；Godot 冻结刚体，避免重力与浮动位置争用。
	reward.freeze = true
	reward.gravity_scale = 0.0
	_field_visible = true
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 1


func advance(player: PLAYER, room: ROOM) -> void:
	# 不依赖原版 velocity.y 的脆弱存活判断；以实际房间集合与实体有效性为准。
	if not is_instance_valid(reward) or reward not in room._power_ups:
		reward = null
		_field_visible = false
		_electricity.clear()
		if not encounter_emitted:
			encounter_emitted = true
			encounter_ready.emit(_spec.mob_spots, _spec.group_spots)
		queue_redraw()
		return
	_field_visible = true
	_field_center = reward.global_position
	var offset := player.look_origin() - _field_center
	var inside := offset.length_squared() < FIELD_RADIUS * FIELD_RADIUS
	if inside and room._hurt_cooldown == 0:
		if room.field.energy < ENERGY_THRESHOLD:
			player.motion.x += REPEL_ACCEL if player.position.x > _field_center.x else -REPEL_ACCEL
		else:
			room.field.energy = maxf(0.0, room.field.energy - ENERGY_DRAIN)
			player.motion *= Vector2(0.45, 0.98)
		player.velocity = player.motion * PLAYER.TICK_RATE
	# 原版范围内朝向玩家、范围外随机方向产生电弧；视觉随机不影响伤害判定。
	var direction := offset.normalized() if inside else Vector2.from_angle(_rng.randf_range(0.0, TAU))
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	_electricity.clear()
	var at := _field_center + direction * 40.0
	_electricity.append(at)
	for _step in 6:
		at += 40.0 * (direction + Vector2(_rng.randf() - 0.5, _rng.randf() - 0.5) * 1.5)
		_electricity.append(at)
	reward.global_position = _hold_position + Vector2(_rng.randf_range(0.0, 4.0), _rng.randf_range(0.0, 4.0))
	reward.linear_velocity = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	if _field_visible:
		draw_arc(_field_center, FIELD_RADIUS, 0.0, TAU, 72, Color.MAGENTA, 2.0, true)
		if _electricity.size() > 1:
			draw_polyline(_electricity, Color.MAGENTA, 1.5, true)
