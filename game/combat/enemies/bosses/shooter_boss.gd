extends "res://game/combat/enemies/shooter_enemy.gd"

const ANCHOR_DELAY := 120
const ANCHOR_CORRECTION := 0.00008
const ANCHOR_DAMPING := 0.36

var _anchor_ticks := ANCHOR_DELAY
var _anchor := Vector2.INF
var _volley_size := 2.0


func setup_boss(at: Vector2, difficulty: float, faster: bool) -> void:
	_setup_shooter(at, 110.0, 0.01 + 0.0003 * sqrt(difficulty))
	body_color = Color("#ff46b4")
	is_boss = true
	_memory_ticks = 240
	_scan_step = 6.0 / TICK_RATE
	_aim_arc = 5000.0
	_volley_size = 2.0 + 0.07 * difficulty
	_charge_step = (0.01 + 0.0005 * minf(40.0, difficulty)) / (0.8 if faster else 1.2)


func configure_campaign(depth: int, tier: int, damage_done: float, faster: bool, accel_scale: float) -> void:
	var charge_rate := _charge_step
	super.configure_campaign(depth, tier, damage_done, faster, accel_scale)
	_charge_step = charge_rate
	_damage_scale *= 0.22


# 从第 120 次更新开始取当前位置作锚点，径向阻尼保留横向位移和转动。
func advance(player_position: Vector2) -> void:
	if _anchor_ticks > 0:
		_anchor_ticks -= 1
		if _anchor_ticks == 0:
			_anchor = position
	super.advance(player_position)


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if _anchor == Vector2.INF:
		return
	var offset := _anchor - state.transform.origin
	var direction := offset.normalized()
	state.linear_velocity -= direction * state.linear_velocity.dot(direction) * ANCHOR_DAMPING
	state.transform.origin += offset * ANCHOR_CORRECTION


# 首领齐射使用各自的圆周散布。弹速不继承首领的移动速度。
func _fire() -> void:
	var at := to_global(vertices[1])
	var size := 10.0 + ceilf(radius / 25.0)
	var spread_speed := sqrt(_volley_size) + 4.0
	for _index in ceili(_volley_size):
		var spread := Vector2.from_angle(randf() * TAU) * spread_speed
		fired.emit(at, (_fire_direction * 25.0 + spread) * TICK_RATE, size)
