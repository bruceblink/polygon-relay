extends "res://game/levels/field_room.gd"

const EXPLODER := preload("res://game/combat/enemies/exploder_enemy.gd")
const SHOOTER := preload("res://game/combat/enemies/shooter_enemy.gd")
const SHOOTER_BULLET := preload("res://game/combat/projectiles/shooter_bullet.gd")
const MOB_SHIELD := preload("res://game/combat/enemies/mob_shield.gd")
const REVOLUTION_BOSS := preload("res://game/combat/enemies/bosses/revolution_boss.gd")
const SHIELDING_BOSS := preload("res://game/combat/enemies/bosses/shielding_boss.gd")
const SHOOTER_BOSS := preload("res://game/combat/enemies/bosses/shooter_boss.gd")
const LASER_BOSS := preload("res://game/combat/enemies/bosses/laser_boss.gd")
const ORBITAL := preload("res://game/combat/projectiles/orbital_enemy.gd")

var _shielding_bosses: Array[SHIELDING_BOSS] = []
var _impacts: Array[Vector4] = []
var _beam_impacts: Array[Vector4] = []
var _orbital_impacts: Array[Vector4] = []
var _campaign_defense := 1.0
var _self_destruct_ticks := 0
var _self_destruct_damage := 0.0
var _shields_boosted := false


# 根据当前难度实例化已实现的敌种，并连接受击、掉落和清理逻辑。
func spawn_campaign_enemies(roster: Array[Dictionary], simulation_tick: int, shields_boosted := false, direction := 1.0) -> Array[Dictionary]:
	# 现有地图仍可忽略返回值；程序化延迟遭遇必须记录尚未实现的候选实体。
	var unsupported: Array[Dictionary] = []
	var damage_done := DIFFICULTY.damage_done(_difficulty_options)
	var faster := &"isFasterMobs" in _difficulty_options
	var accel_scale := 1.1 if _difficulty_mode == 1.0 else minf(6.0, pow(1.024, _levels_cleared * _difficulty_mode))
	_campaign_defense = DIFFICULTY.damage_taken(_difficulty_options)
	_shields_boosted = shields_boosted
	var shield_chance := MOB_SHIELD.spawn_chance(_levels_cleared * _difficulty_mode, shields_boosted)
	for entry: Dictionary in roster:
		var enemy: STARTER
		var radius: float = entry.radius
		var tier := 1
		match entry.kind:
			&"starter":
				enemy = STARTER.new()
				tier = 0
				if radius == 0.0:
					radius = floorf(15.0 + 20.0 * randf())
			&"hopper":
				enemy = HOPPER.new()
				if radius == 0.0:
					radius = 35.0 + ceilf(randf() * 30.0)
			&"spinner":
				enemy = SPINNER.new()
				if radius == 0.0:
					radius = 20.0 + ceilf(randf() * 35.0)
			&"springer":
				enemy = SPRINGER.new()
				if radius == 0.0:
					radius = 20.0 + ceilf(randf() * 35.0)
			&"spawner":
				enemy = SPAWNER.new()
				if radius == 0.0:
					radius = 55.0 + ceilf(randf() * 50.0)
			&"exploder":
				enemy = EXPLODER.new()
				if radius == 0.0:
					radius = 40.0 + ceilf(randf() * 50.0)
			&"shooter":
				enemy = SHOOTER.new()
				if radius == 0.0:
					radius = 25.0 + ceilf(randf() * 50.0)
			&"revolutionBoss":
				enemy = REVOLUTION_BOSS.new()
			&"shieldingBoss":
				enemy = SHIELDING_BOSS.new()
				radius = 200.0
			&"shooterBoss":
				enemy = SHOOTER_BOSS.new()
			&"laserBoss":
				enemy = LASER_BOSS.new()
				tier = 0
			&"bossReward":
				_spawn_boss_rewards(entry.at, &"isSecondBoss" in _difficulty_options)
				continue
			_:
				unsupported.append(entry.duplicate(true))
				continue
		if enemy is REVOLUTION_BOSS:
			enemy.setup_boss(entry.at, _player, _levels_cleared * _difficulty_mode)
			enemy.sync_vision_cycle(simulation_tick)
			enemy.beam_hit.connect(_hurt_by_beam)
		elif enemy is SHOOTER_BOSS:
			enemy.setup_boss(entry.at, _levels_cleared * _difficulty_mode, faster)
		elif enemy is LASER_BOSS:
			enemy.setup_laser(entry.at, direction)
			enemy.beam_hit.connect(_hurt_by_beam.bind(61))
		else:
			enemy.setup(entry.at, radius, _levels_cleared)
		enemy.configure_campaign(_levels_cleared, tier, damage_done, faster, accel_scale)
		if enemy is EXPLODER:
			enemy.self_destructed.connect(_schedule_self_destruct)
		elif enemy is SHOOTER:
			enemy.sync_vision_cycle(simulation_tick)
			enemy.fired.connect(_spawn_shooter_bullet)
		add_child(enemy)
		enemies.append(enemy)
		if enemy is SHIELDING_BOSS:
			_shielding_bosses.append(enemy)
			_attach_campaign_shield(enemy, damage_done, shields_boosted)
		if enemy is SHIELDING_BOSS or enemy is LASER_BOSS:
			var distance := enemy.radius + 50.0 + randf() * 200.0
			if randf() < 0.25 + _levels_cleared * _difficulty_mode * 0.005:
				_spawn_orbital_ring(enemy, distance, damage_done, faster)
		elif enemy is SHOOTER_BOSS:
			var rings := ceili(3.0 + 0.5 * sqrt(_levels_cleared * _difficulty_mode))
			for ring in rings:
				_spawn_orbital_ring(enemy, enemy.radius + 40.0 + 10.0 * ring, damage_done, faster)
		elif (enemy is SHOOTER or enemy is HOPPER) and randf() < shield_chance:
			_attach_campaign_shield(enemy, damage_done, shields_boosted)
	return unsupported


func _attach_campaign_shield(enemy: STARTER, damage_done: float, boosted: bool, reinforced := false) -> void:
	var shield := MOB_SHIELD.new()
	add_child(shield)
	var stronger := boosted and &"isStrongerConstraints" in _difficulty_options
	var depth_scale := 0.5 * pow(0.2, 0.25 * _levels_cleared)
	var reduction := 0.0375 if reinforced else (0.0365 if stronger else 0.073)
	var radius_bonus := enemy.radius * 0.5 if enemy is SHIELDING_BOSS else 0.0
	shield.attach(enemy, damage_done * depth_scale, reduction, radius_bonus)
	enemies.push_front(shield)


func _spawn_orbital_ring(boss: STARTER, distance: float, damage_done: float, faster: bool) -> void:
	var difficulty := _levels_cleared * _difficulty_mode
	var count := floori(minf(15.0, 3.0 + sqrt(difficulty)))
	var speed := (0.003 + 0.004 * randf() + 0.002 * sqrt(difficulty)) * (1.0 if randf() < 0.5 else -1.0)
	speed *= 1.1 if faster else 0.9
	var phase := randf() * 6.28
	for index in count:
		var orbital := ORBITAL.new()
		orbital.setup_orbit(boss, distance, phase + TAU * index / count, speed)
		orbital.configure_campaign(_levels_cleared, 0, damage_done, false, 1.0)
		orbital.reflected.connect(_reflect_shooter_bullet)
		add_child(orbital)
		enemies.append(orbital)


# 护盾必须等本步的敌人更新结束再插入列表。首领脉冲覆盖全关。
func _apply_shield_pulses() -> void:
	for boss in _shielding_bosses:
		if not boss.pulsed:
			continue
		var damage_done := DIFFICULTY.damage_done(_difficulty_options)
		for enemy in enemies.duplicate():
			if enemy.health >= 0.01 and not (enemy.is_boss or enemy.is_shield or enemy.shielded or enemy is SHOOTER_BULLET):
				boss.show_pulse_to(enemy.position)
				_attach_campaign_shield(enemy, damage_done, _shields_boosted, true)
		if not boss.shielded:
			_attach_campaign_shield(boss, damage_done, _shields_boosted)


func _spawn_shooter_bullet(at: Vector2, velocity_per_second: Vector2, radius: float) -> void:
	var bullet := SHOOTER_BULLET.new()
	bullet.setup_bullet(at, velocity_per_second, radius)
	bullet.configure_campaign(_levels_cleared, 1, DIFFICULTY.damage_done(_difficulty_options), false, 1.0)
	bullet.self_destructed.connect(_schedule_self_destruct)
	bullet.reflected.connect(_reflect_shooter_bullet)
	add_child(bullet)
	enemies.append(bullet)


func _schedule_self_destruct(damage: float) -> void:
	_self_destruct_damage = damage
	_self_destruct_ticks = 2


func _hurt_by_beam(at: Vector2, damage: float, immunity_ticks := 31) -> void:
	if _hurt_cooldown == 0 and player_health >= 0.0:
		player_health -= damage * _campaign_defense
		_hurt_cooldown = immunity_ticks
		_beam_impacts.append(Vector4(at.x, at.y, damage * 1500.0, 20.0))


# 默认力场将敌弹变为有重量的临时方块。保留转换前的速度来确定反向发射。
func _reflect_shooter_bullet(bullet: SHOOTER_BULLET) -> void:
	var reflected := _spawn_block(bullet.position, bullet.vertices)
	reflected.rotation = bullet.rotation
	reflected.mass *= 2.0
	reflected.collision_layer = FIELD.THROWN_LAYER
	reflected.collision_mask = FIELD.TERRAIN_LAYER | FIELD.BLOCK_LAYER | FIELD.THROWN_LAYER \
		| FIELD.ENEMY_LAYER | SHOOTER_BULLET.LAYER | STARTER.SHIELD_LAYER
	var speed := maxf(40.0 * PLAYER.TICK_RATE, bullet.linear_velocity.length())
	reflected.launch(-bullet.linear_velocity.normalized() * speed)
	_reflected_blocks[reflected] = 120


func advance(player: PLAYER, pressed: bool, shoot: bool, simulation_tick: int) -> void:
	_hurt_cooldown = maxi(0, _hurt_cooldown - 1)
	if _self_destruct_ticks > 0:
		_self_destruct_ticks -= 1
		if _self_destruct_ticks == 0:
			player_health -= _self_destruct_damage * _campaign_defense
	for index in range(enemies.size() - 1, -1, -1):
		var enemy := enemies[index]
		if enemy.health < 0.01:
			_replace_enemy(enemy)
			enemies.remove_at(index)
			continue
		if enemy is ORBITAL:
			if enemy.advance_orbit(simulation_tick, _hurt_cooldown == 0):
				var damage := 0.03 * enemy.contact_damage_scale
				player_health -= damage * _campaign_defense
				_hurt_cooldown = 31
				_orbital_impacts.append(Vector4(enemy.position.x, enemy.position.y, sqrt(damage) * 200.0, 8.0))
		else:
			enemy.advance(player.position)
		if enemy.health < 0.01 and (enemy.is_shield or enemy is ORBITAL):
			_replace_enemy(enemy)
			enemies.remove_at(index)
	_apply_shield_pulses()
	for reflected: BLOCK in _reflected_blocks.keys():
		_reflected_blocks[reflected] -= 1
		if _reflected_blocks[reflected] < 0:
			_discard_block(reflected, player)
	if not _blocks.is_empty():
		_clear_escaped_block(player)
	if _uses_button:
		_update_button(player)
	else:
		_pressed = player_health == 1.0 if _uses_heal else enemies.is_empty()
	if door != null:
		_update_door()
	field.advance(player.look_origin(), player.aim_angle, pressed, _blocks, enemies, player)
	if _has_opening_supply:
		if difficulty_orb != null and player.position.x > INITIAL_ROOM.HEAD_BREAK_X:
			_remove_opening_orb(difficulty_orb)
		_advance_opening_supply(simulation_tick)
	_update_power_ups(player)
	if weapons != null:
		if _route == null:
			_restock_training_room()
		if weapon_choices.is_empty() and weapons.advance(player, shoot, pressed, enemies):
			field.drop_on_fire(player)
		weapons.advance_waves(player, shoot or field.holding, enemies, _blocks)
		weapons.advance_missiles(player, enemies)
	_update_player_contact(player)
	for index in range(_impacts.size() - 1, -1, -1):
		_impacts[index].w -= 1.0
		if _impacts[index].w <= 0.0:
			_impacts.remove_at(index)
	for index in range(_beam_impacts.size() - 1, -1, -1):
		_beam_impacts[index].w -= 1.0
		if _beam_impacts[index].w <= 0.0:
			_beam_impacts.remove_at(index)
	for index in range(_orbital_impacts.size() - 1, -1, -1):
		_orbital_impacts[index].w -= 1.0
		if _orbital_impacts[index].w <= 0.0:
			_orbital_impacts.remove_at(index)
	queue_redraw()


func _update_player_contact(player: PLAYER) -> void:
	if _hurt_cooldown != 0:
		return
	for enemy in enemies:
		if enemy is SHOOTER_BULLET and enemy.contact_monitor and enemy.health >= 0.01 and player in enemy.get_colliding_bodies():
			_hurt_by_enemy(player, enemy)
			return
	for index in player.get_slide_collision_count():
		var enemy := player.get_slide_collision(index).get_collider() as STARTER
		if enemy == null or enemy.stun_ticks != 0 or enemy.health < 0.01 or enemy is SHOOTER_BULLET:
			continue
		_hurt_by_enemy(player, enemy)
		break


func _hurt_by_enemy(player: PLAYER, enemy: STARTER) -> void:
	var away := enemy.position.direction_to(player.position) * 8.0
	enemy.notice(player.position)
	player.motion += away
	enemy.linear_velocity -= away * PLAYER.TICK_RATE
	player_health -= enemy.hit_player() * _campaign_defense
	_hurt_cooldown = 31


func _show_impact(at: Vector2, damage: float) -> void:
	_impacts.append(Vector4(at.x, at.y, log(damage + 1.1) * 40.0 + 3.0, 8.0))


# 爆炸在训练关里推动残骸与补给，也会影响距离过近的玩家。
func _on_blast(at: Vector2, radius: float, damaging: bool) -> void:
	var strength := sqrt(radius * 0.019) * 1000.0 ** 2 / PLAYER.TICK_RATE
	var reach := 100.0 + radius * 2.0
	for block_body in _blocks:
		_push_from_blast(block_body, at, radius, reach, strength, 0.022, 0.011)
	for orb in _power_ups:
		_push_from_blast(orb, at, radius, reach, strength, 0.013, 0.007)
	var distance := at.distance_to(_player.position)
	if _hurt_cooldown == 0 and distance < reach:
		_player.motion += at.direction_to(_player.position) * strength / PLAYER.TICK_RATE * (0.013 if distance < radius else 0.005)
		if damaging and distance < radius:
			var scale := 0.25 if _route == null else 0.5 * _campaign_defense
			player_health -= 0.05 * scale * _levels_cleared


func _push_from_blast(body: RigidBody2D, at: Vector2, radius: float, reach: float,
		strength: float, near_scale: float, far_scale: float) -> void:
	var offset := body.position - at
	var distance := offset.length()
	if distance < reach and not body.freeze:
		body.apply_central_impulse(offset.normalized() * body.mass * strength * (near_scale if distance < radius else far_scale))


func _replace_enemy(enemy: STARTER) -> void:
	if enemy.is_boss:
		_spawn_boss_rewards(enemy.position, &"isSecondBoss" in _difficulty_options)
	if enemy is SHIELDING_BOSS:
		_shielding_bosses.erase(enemy)
		for other in enemies:
			if other is MOB_SHIELD:
				other.collapse()
	# 原版敌人死亡后保留可搬运的残骸。分裂时各块按面积质心创建。
	if enemy.leaves_remnant:
		if enemy.vertices.size() > 5 and randf() < 0.25:
			var cut := randi_range(3, enemy.vertices.size() - 3)
			var first := enemy.vertices.slice(0, cut + 1)
			var second := enemy.vertices.slice(cut)
			second.append(enemy.vertices[0])
			_spawn_remnant(enemy, first)
			_spawn_remnant(enemy, second)
		else:
			_spawn_remnant(enemy, enemy.vertices)
	elif enemy is SPAWNER and not enemy._explodes_on_contact:
		_spawn_children(enemy)
	remove_child(enemy)
	enemy.queue_free()


func _spawn_children(parent: SPAWNER) -> void:
	# 原版每次检查循环条件时重新抽取数量上限。
	var index := 0
	while index < ceili(parent.mass * 0.15 + randf() * 2.5):
		var spread := 1.25 * parent.radius
		var at := parent.position + Vector2(randf_range(-spread, spread), randf_range(-spread, spread))
		var launch := parent.linear_velocity + Vector2(randf_range(-7.5, 7.5), randf_range(-7.5, 7.5)) * PLAYER.TICK_RATE
		var enemy := SPAWNER.new()
		enemy.setup_spawn(at, launch, _levels_cleared)
		add_child(enemy)
		enemies.append(enemy)
		index += 1


func _spawn_remnant(enemy: STARTER, points: PackedVector2Array) -> void:
	var weighted_center := Vector2.ZERO
	var twice_area := 0.0
	for index in points.size():
		var first := points[index]
		var next := points[(index + 1) % points.size()]
		var area := first.cross(next)
		weighted_center += (first + next) * area
		twice_area += area
	var center := weighted_center / (3.0 * twice_area)
	var centered := PackedVector2Array()
	for point in points:
		centered.append(point - center)
	var remains := _spawn_block(enemy.transform * center, centered)
	remains.rotation = enemy.rotation
	remains.launch(enemy.linear_velocity * 0.5)
	remains.angular_velocity = enemy.angular_velocity


func _draw() -> void:
	_draw_floor_mechanisms()
	for impact in _impacts:
		draw_circle(Vector2(impact.x, impact.y), impact.z, Color(0.0, 0.0, 0.0, 0.7), true, -1.0, true)
	for impact in _beam_impacts:
		draw_circle(Vector2(impact.x, impact.y), impact.z, Color(0.314, 0.0, 1.0, 0.5), true, -1.0, true)
	for impact in _orbital_impacts:
		draw_circle(Vector2(impact.x, impact.y), impact.z, Color(1.0, 0.0, 0.0, 0.7), true, -1.0, true)
	_draw_heal_feedback()
