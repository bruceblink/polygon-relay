extends Node2D

const PLAYER := preload("res://game/player/player.gd")
const BLOCK := preload("res://game/levels/objects/field_block.gd")
const STARTER := preload("res://game/combat/enemies/starter_enemy.gd")
const PROJECTILE := preload("res://game/combat/projectiles/sniper_projectile.gd")
const SHOOTER_BULLET := preload("res://game/combat/projectiles/shooter_bullet.gd")
const ORBITAL := preload("res://game/combat/projectiles/orbital_enemy.gd")
const TICKS_PER_SECOND := PLAYER.TICK_RATE
const HALF_ARC := PI * 0.2
const FIELD_RANGE := 155.0
const PICKUP_REACH := 180.0
const HOLD_DISTANCE := 70.0
const REGEN := 0.001
const MIN_DEFLECT_ENERGY := 0.05
const REFLECT_BLOCK_LIMIT := 40
const TERRAIN_LAYER := 1
const PLAYER_LAYER := 2
const BLOCK_LAYER := 4
const THROWN_LAYER := 8
const ENEMY_LAYER := 16

var target: BLOCK
var holding := false
var charge := 0.0
var energy := 1.0

var _origin := Vector2.ZERO
var _aim := Vector2.RIGHT
var _active := false
var _cooldown := 0
var _throw_checks: Dictionary[BLOCK, int] = {}


func position_meter(origin: Vector2) -> void:
	_origin = origin
	queue_redraw()


func can_pull_power_up(point: Vector2, distance_squared: float) -> bool:
	return _active and distance_squared < 200000.0 and _clear_path(point) \
		and (distance_squared < 10000.0 or _aim.dot(_origin.direction_to(point)) > cos(HALF_ARC))


func drop_on_fire(player: PLAYER) -> void:
	if holding:
		_release(player, true)
	target = null


# 方块被搬运时随玩家位置更新。释放后由 Godot 物理处理重力和碰撞。
func advance(origin: Vector2, aim_angle: float, pressed: bool, blocks: Array[BLOCK],
	enemies: Array[STARTER], player: PLAYER, projectiles: Array[PROJECTILE] = []) -> void:
	_origin = origin
	_aim = Vector2.from_angle(aim_angle)
	_cooldown = maxi(_cooldown - 1, 0)
	_restore_player_collision(player.position)
	_active = pressed and not holding and _cooldown == 0
	if holding:
		_carry(player, pressed)
	elif _active:
		if energy > REGEN:
			energy -= REGEN
		target = _select_block(blocks)
		if energy > MIN_DEFLECT_ENERGY:
			_deflect_enemies(enemies, player, blocks)
		if energy > MIN_DEFLECT_ENERGY:
			_deflect_projectiles(projectiles, player)
	elif target != null and _cooldown == 0:
		_pick_up(player)
	else:
		target = null
	if _cooldown == 0:
		energy = minf(1.0, energy + REGEN)
	queue_redraw()


func reset(player: PLAYER) -> void:
	if holding:
		_release(player, true)
	_throw_checks.clear()
	target = null
	_active = false
	_cooldown = 0
	energy = 1.0
	queue_redraw()


func discard_block(block: BLOCK, player: PLAYER) -> void:
	if target == block:
		if holding:
			_release(player, true)
		target = null
	_throw_checks.erase(block)


func _select_block(blocks: Array[BLOCK]) -> BLOCK:
	var selected: BLOCK
	var reach := PICKUP_REACH
	for candidate in blocks:
		var offset := candidate.global_position - _origin
		var distance := offset.length()
		if distance < reach and _aim.dot(offset.normalized()) > cos(HALF_ARC) and _clear_path(candidate.global_position):
			reach = distance + 30.0
			selected = candidate
	return selected


func _clear_path(point: Vector2) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(_origin, point, TERRAIN_LAYER)
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _deflect_enemies(enemies: Array[STARTER], player: PLAYER, blocks: Array[BLOCK]) -> void:
	for enemy in enemies:
		if enemy.health < 0.01 or enemy.is_shield or not _can_deflect(enemy.position, enemy.radius):
			continue
		enemy.notice(player.position)
		var toward_player := enemy.position.direction_to(player.position)
		var relative := player.motion - enemy.linear_velocity / TICKS_PER_SECOND
		var mass_root := sqrt(enemy.mass)
		_spend_deflect_energy(mass_root, relative.length(), 2.0 if enemy.shielded else 1.0)
		if enemy is SHOOTER_BULLET and enemy.mass < 10.0 and blocks.size() < REFLECT_BLOCK_LIMIT:
			enemy.reflect()
		elif enemy is ORBITAL:
			# 轨道弹即使无法生成方块也会在偏转时消失。
			enemy.health = 0.0
			enemy.hide()
		mass_root = clampf(mass_root, sqrt(0.15), sqrt(12.0))
		var speed := 15.0 / mass_root
		var needed := speed - relative.dot(toward_player)
		if needed > 0.0:
			enemy.linear_velocity -= toward_player * needed * TICKS_PER_SECOND
			player.motion += toward_player * minf(1.0, needed / speed) * mass_root * (0.4 if player.crouched else 4.0)
		if energy <= MIN_DEFLECT_ENERGY:
			break


func _deflect_projectiles(projectiles: Array[PROJECTILE], player: PLAYER) -> void:
	for projectile in projectiles:
		if projectile.deflected or not _can_deflect(projectile.position, PROJECTILE.RADIUS):
			continue
		var toward_player := projectile.position.direction_to(player.position)
		var relative := player.motion - projectile.linear_velocity / TICKS_PER_SECOND
		_spend_deflect_energy(sqrt(projectile.mass), relative.length())
		var recoil_mass := sqrt(maxf(0.15, projectile.mass))
		var speed := 15.0 / recoil_mass
		var recoil := clampf(1.0 - relative.dot(toward_player) / speed, 0.0, 1.0)
		player.motion += toward_player * recoil * recoil_mass * (0.4 if player.crouched else 4.0)
		projectile.reflect()
		if energy <= MIN_DEFLECT_ENERGY:
			break


func _can_deflect(point: Vector2, radius: float) -> bool:
	var offset := point - _origin
	return offset.length() - radius < FIELD_RANGE and _aim.dot(offset.normalized()) > cos(HALF_ARC) \
		and _clear_path(point)


func _spend_deflect_energy(mass_root: float, relative_speed: float, cost_scale := 1.0) -> void:
	energy -= (0.025 + mass_root * relative_speed * 0.002) * cost_scale
	_cooldown = 11
	if energy < MIN_DEFLECT_ENERGY:
		energy = 0.0
		_cooldown = 61


func _pick_up(player: PLAYER) -> void:
	_throw_checks.erase(target)
	player.motion = (5.0 * player.motion + target.mass * target.linear_velocity / TICKS_PER_SECOND) / (5.0 + target.mass)
	restore_held_block(target, player)


# 换关后复制原有方块的形状和材质。此时玩家已在新出生点，不再结算拾取冲量。
func restore_held_block(block: BLOCK, player: PLAYER) -> void:
	target = block
	player.carried_mass = target.mass
	holding = true
	target.collision_layer = 0
	target.collision_mask = 0
	target.freeze = true


func _carry(player: PLAYER, pressed: bool) -> void:
	energy = maxf(0.0, energy - REGEN)
	target.global_position = _origin + HOLD_DISTANCE * _aim
	target.rotation += 0.01 / target.mass
	if pressed:
		if energy <= REGEN:
			_release(player, true)
			return
		charge += 0.5 / target.mass
		if charge < 6.0:
			energy = maxf(0.0, energy - REGEN)
	elif charge > 0.0:
		_release(player, false)


func _release(player: PLAYER, forced_drop: bool) -> void:
	var speed := 0.0 if forced_drop else _throw_speed()
	var inherited: Vector2 = player.motion * (1.0 if forced_drop else 0.5)
	target.freeze = false
	target.sleeping = false
	_cooldown = 16 if forced_drop else 21
	target.collision_layer = BLOCK_LAYER if forced_drop else THROWN_LAYER
	target.collision_mask = TERRAIN_LAYER | BLOCK_LAYER | ENEMY_LAYER
	target.set_collision_mask_value(2, forced_drop)
	if not forced_drop:
		target.collision_mask |= STARTER.SHIELD_LAYER | SHOOTER_BULLET.LAYER
	target.launch((inherited + _aim * speed) * TICKS_PER_SECOND)
	if not forced_drop:
		_throw_checks[target] = 12
	var recoil := _aim * speed * sqrt(target.mass)
	player.motion -= Vector2(recoil.x / (30.0 if player.crouched else 10.0), recoil.y / 30.0)
	player.carried_mass = 0.0
	holding = false
	target = null
	charge = 0.0


func _throw_speed() -> float:
	var speed := _charged_speed()
	if not _clear_path(target.global_position):
		return 0.0
	var collision := target.get_child(0) as CollisionShape2D
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = collision.shape
	query.transform = collision.global_transform
	query.collision_mask = TERRAIN_LAYER
	if not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty():
		return speed * 0.7
	return speed


func _charged_speed() -> float:
	return 80.0 * minf(charge / 5.0, 1.0) * minf(0.85, 0.8 / pow(target.mass, 0.25))


func _restore_player_collision(player_position: Vector2) -> void:
	for block in _throw_checks.keys():
		var remaining := _throw_checks[block] - 1
		if remaining == 0:
			if block.global_position.distance_squared_to(player_position) > 10000.0:
				block.collision_layer = BLOCK_LAYER
				block.set_collision_mask_value(2, true)
				block.collision_mask &= ~STARTER.SHIELD_LAYER
				_throw_checks.erase(block)
				continue
			remaining = 3
		_throw_checks[block] = remaining


func _draw() -> void:
	var meter_position := _origin + Vector2(-30, -50)
	draw_rect(Rect2(meter_position, Vector2(60, 10)), Color(0, 0, 0, 0.4))
	draw_rect(Rect2(meter_position, Vector2(60 * energy, 10)), Color("#00ccff"))
	if _active and energy > MIN_DEFLECT_ENERGY:
		_draw_field()
		draw_line(_origin + _aim * 15.0, _origin + _aim * FIELD_RANGE, Color(0.47, 0.67, 1.0, 0.6), 1.0, true)
	if is_instance_valid(target):
		var corners := target.global_transform * target.vertices
		draw_colored_polygon(corners, Color(0.74, 0.84, 0.9, 0.6))
		var eye := _origin + _aim * 15.0
		for index in corners.size():
			var first := corners[index]
			var next := corners[(index + 1) % corners.size()]
			# 力场起点与方块边共线时，三角形没有可绘制的面积。
			if absf((first - eye).cross(next - eye)) > 0.1:
				# 三个顶点已构成单个三角形，直接提交以避免大坐标下的多边形分割误差。
				draw_primitive(PackedVector2Array([eye, first, next]),
					PackedColorArray([Color(0.43, 0.67, 0.78, 0.23)]), PackedVector2Array())
		if holding and charge > 0.0:
			_draw_throw_preview(corners)


func _draw_throw_preview(corners: PackedVector2Array) -> void:
	var eye := _origin + _aim * 15.0
	var radius := pow(charge, 3)
	if radius >= 1.0:
		for index in corners.size():
			var first := (corners[index] - eye).limit_length(radius)
			var next := (corners[(index + 1) % corners.size()] - eye).limit_length(radius)
			if absf(first.cross(next)) > 0.1:
				draw_colored_polygon(PackedVector2Array([eye, eye + first, eye + next]), Color(1.0, 0.20, 0.59, 0.30))
	var trajectory := PackedVector2Array()
	var launch := _aim * _charged_speed()
	for sample in range(1, 11):
		var ticks := sample * 3.0
		trajectory.append(_origin + launch * ticks + Vector2(0.0, 0.34 * ticks * ticks))
	draw_polyline(trajectory, Color(0.27, 0.27, 0.27, 0.15), 2.0, true)


func _draw_field() -> void:
	var angle := _aim.angle()
	var outline := PackedVector2Array()
	for index in 25:
		outline.append(_origin + FIELD_RANGE * Vector2.from_angle(angle + lerpf(-HALF_ARC, HALF_ARC, index / 24.0)))
	var aim_point := _origin + _aim * 13.0
	var control := _origin + FIELD_RANGE * 0.6 * Vector2.from_angle(angle + HALF_ARC * 0.75)
	var far_edge := outline[24]
	for index in range(1, 9):
		var weight := index / 8.0
		outline.append(far_edge.lerp(control, weight).lerp(control.lerp(aim_point, weight), weight))
	control = _origin + FIELD_RANGE * 0.6 * Vector2.from_angle(angle - HALF_ARC * 0.75)
	far_edge = outline[0]
	for index in range(1, 8):
		var weight := index / 8.0
		outline.append(aim_point.lerp(control, weight).lerp(control.lerp(far_edge, weight), weight))
	draw_colored_polygon(outline, Color(0.43, 0.67, 0.78, energy * (0.075 if target != null else 0.23)))
	draw_arc(_origin, FIELD_RANGE, angle - HALF_ARC, angle + HALF_ARC,
		24, Color(0.43, 0.78, 0.92, 0.34 if target != null else 0.7), 2.0, true)
