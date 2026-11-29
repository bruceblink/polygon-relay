extends Node2D

signal difficulty_requested

const FIELD := preload("res://field_manipulator.gd")
const BLOCK := preload("res://field_block.gd")
const STARTER := preload("res://starter_enemy.gd")
const SPINNER := preload("res://spinner_enemy.gd")
const HOPPER := preload("res://hopper_enemy.gd")
const EXPLODER := preload("res://exploder_enemy.gd")
const SHOOTER := preload("res://shooter_enemy.gd")
const SHOOTER_BULLET := preload("res://shooter_bullet.gd")
const MOB_SHIELD := preload("res://mob_shield.gd")
const REVOLUTION_BOSS := preload("res://revolution_boss.gd")
const SHIELDING_BOSS := preload("res://shielding_boss.gd")
const SHOOTER_BOSS := preload("res://shooter_boss.gd")
const LASER_BOSS := preload("res://laser_boss.gd")
const ORBITAL := preload("res://orbital_enemy.gd")
const SPAWNER := preload("res://spawner_enemy.gd")
const SPRINGER := preload("res://springer_enemy.gd")
const PLAYER := preload("res://player.gd")
const HEAL_ORB := preload("res://heal_orb.gd")
const WEAPONS := preload("res://training_weapons.gd")
const RUN_ROUTE := preload("res://run_route.gd")
const DIFFICULTY := preload("res://difficulty_options.gd")
const INITIAL_ROOM := preload("res://initial_room.gd")

const BUTTON_WIDTH := 126.0
const DOOR_TRAVEL := 185.0
const DOOR_STEP := 3.0
const BUTTON_TOP := -8.588235
const TRAINING_HEAL_SCALE := 1.0 / 1.043
const OPENING_SUPPLY_TICK := 11
const TUBE_CHECK_INTERVAL := 30
const TUBE_RELEASE_TICK := 300

var field := FIELD.new()
var block: BLOCK
var enemies: Array[STARTER] = []
var _shielding_bosses: Array[SHIELDING_BOSS] = []
var _blocks: Array[BLOCK] = []
var _reflected_blocks: Dictionary[BLOCK, int] = {}
var door: AnimatableBody2D
var block_on_button := false
var heal_orbs: Array[HEAL_ORB] = []
var weapons: WEAPONS
var weapon_orb: HEAL_ORB
var difficulty_orb: HEAL_ORB
var ammo_orbs: Array[HEAL_ORB] = []
var research_orbs: Array[HEAL_ORB] = []
var research_count := 0
var weapon_choices: Array[StringName] = []
var button_pressed: bool:
	get:
		return _pressed

var _button: Vector2
var _door_rect: Rect2
var _replacement_center: Vector2
var _block_shape := PackedVector2Array()
var _cleanup_y := -INF
var _block_fall_height := 3000.0
var _pressed := false
var _uses_button := false
var _uses_heal := false
var _has_replacement_block := false
var _ammo_requires_empty_room := false
var _route: RUN_ROUTE
var _has_opening_supply := false
var _difficulty_options: Array[StringName] = DIFFICULTY.defaults()
var _difficulty_mode := 2.0
var _opening_supply_at := OPENING_SUPPLY_TICK
var _opening_ticks := 0
var _ammo_positions: Array[Vector2] = []
var _power_ups: Array[HEAL_ORB] = []
var _recent_weapon_choices: Array[StringName] = []
var _player: PLAYER
var _hurt_cooldown := 0
var player_health := 1.0
var _impacts: Array[Vector4] = []
var _beam_impacts: Array[Vector4] = []
var _orbital_impacts: Array[Vector4] = []
var _heal_flash := 0
var _heal_display := 0
var _heal_amount := 0
var _levels_cleared := 0
var _campaign_defense := 1.0
var _self_destruct_ticks := 0
var _self_destruct_damage := 0.0
var _boss_field_spawned := false
var _shields_boosted := false


func block_completes_instruction() -> bool:
	return block_on_button and block.position.distance_squared_to(_button + Vector2(2, -11)) < 10000.0


func setup(room: Dictionary, terrain: StaticBody2D, player: PLAYER, levels_cleared: int,
	incoming_health: float = 0.25, route: RUN_ROUTE = null) -> void:
	var data: Dictionary = room.get("field_puzzle", {})
	_player = player
	_route = route
	_has_opening_supply = room.get("opening_supply", false)
	_levels_cleared = levels_cleared
	_uses_button = room.has("button")
	_uses_heal = room.has("heal_orbs")
	_has_replacement_block = data.has("block")
	_cleanup_y = room.get("block_cleanup_y", -INF)
	_block_fall_height = room.get("block_fall_height", 3000.0)
	if _uses_button:
		_button = room.button
		var button_base := CollisionPolygon2D.new()
		button_base.polygon = _button_base()
		terrain.add_child(button_base)
	if data.has("door"):
		_door_rect = data.door
		door = AnimatableBody2D.new()
		door.collision_layer = FIELD.BLOCK_LAYER
		door.collision_mask = 0
		door.sync_to_physics = false
		door.position = _door_rect.get_center()
		_add_rectangle(door, _door_rect.size)
		add_child(door)
	if _has_replacement_block:
		_replacement_center = data.respawn_block
		var spawn: Rect2 = data.block
		_block_shape = _block_rectangle(spawn.size)
		block = _spawn_block(spawn.get_center(), _block_shape)
	for spawn: Rect2 in room.get("dynamic_blocks", []):
		_spawn_block(spawn.get_center(), _block_rectangle(spawn.size))
	var friction_blocks: Array = room.get("friction_blocks", [])
	if room.has("friction_block"):
		friction_blocks = [room.friction_block]
	for rect: Rect2 in friction_blocks:
		var friction_block := _spawn_block(rect.get_center(), _block_rectangle(rect.size))
		friction_block.physics_material_override.friction = 0.5
		friction_block.linear_damp = 1.2
	for index: int in room.get("falling_blocks", 0):
		var size := Vector2(randf_range(30.0, 110.0), randf_range(30.0, 110.0))
		_spawn_block(Vector2(280.0, -2000.0 - 500.0 * index) + size * 0.5, _block_rectangle(size))
	if _uses_heal:
		player_health = 0.25 * TRAINING_HEAL_SCALE
		for entry: Vector3 in room.heal_orbs:
			_spawn_orb(HEAL_ORB.Kind.HEAL, Vector2(entry.x, entry.y), entry.z)
	for entry: Vector3 in room.get("enemies", []):
		var enemy := STARTER.new()
		enemy.setup(Vector2(entry.x, entry.y), entry.z, levels_cleared)
		add_child(enemy)
		enemies.append(enemy)
	for entry: Vector3 in room.get("spinners", []):
		var enemy := SPINNER.new()
		enemy.setup(Vector2(entry.x, entry.y), entry.z, levels_cleared)
		add_child(enemy)
		enemies.append(enemy)
	for entry: Vector3 in room.get("hoppers", []):
		var enemy := HOPPER.new()
		enemy.setup(Vector2(entry.x, entry.y), entry.z, levels_cleared)
		add_child(enemy)
		enemies.append(enemy)
	for at: Vector2 in room.get("spawners", []):
		var enemy := SPAWNER.new()
		enemy.setup(at, 55.0 + ceilf(randf() * 50.0), levels_cleared)
		add_child(enemy)
		enemies.append(enemy)
	for entry: Vector3 in room.get("springers", []):
		var enemy := SPRINGER.new()
		var size := entry.z if entry.z > 0.0 else 20.0 + ceilf(randf() * 35.0)
		enemy.setup(Vector2(entry.x, entry.y), size, levels_cleared)
		add_child(enemy)
		enemies.append(enemy)
	if _route != null or room.has("weapon_orb") or room.has("starting_gun"):
		player_health = incoming_health
		weapons = WEAPONS.new()
		weapons.enemy_impact.connect(_show_impact)
		weapons.blast.connect(_on_blast)
		add_child(weapons)
		weapons.wave_terrain = _terrain_polygons(terrain)
		if _route == null:
			_ammo_positions.assign(room.get("ammo_positions", [Vector2(1300.0, -2000.0)]))
		if room.has("starting_gun"):
			weapons.equip(room.starting_gun)
			weapons.ammo = room.get("starting_ammo", weapons.ammo)
		elif room.has("weapon_orb"):
			_ammo_requires_empty_room = true
			_spawn_orb(HEAL_ORB.Kind.WEAPON, room.weapon_orb, 35.0)
	if room.has("medical_supply"):
		player_health = incoming_health
		if player_health < 1.0:
			for entry: Vector3 in room.medical_supply:
				_spawn_orb(HEAL_ORB.Kind.HEAL, Vector2(entry.x, entry.y), entry.z)
	add_child(field)


# 在旧关销毁前记录跨关状态。活动子弹和未拾取的补给属于旧关。
func campaign_state() -> Dictionary:
	var held: Dictionary = {}
	if field.holding:
		var target := field.target
		held = {"vertices": Transform2D(target.rotation, Vector2.ZERO) * target.vertices,
			"friction": target.physics_material_override.friction, "damp": target.linear_damp}
	return {"gun": weapons.gun, "ammo": weapons.ammo, "research": research_count,
		"energy": field.energy, "recent": _recent_weapon_choices.duplicate(), "held": held,
		"boss_field_spawned": _boss_field_spawned}


func restore_campaign_state(state: Dictionary) -> void:
	if state.gun != &"":
		weapons.gun = state.gun
		weapons.ammo = state.ammo
	research_count = state.research
	field.energy = state.energy
	_boss_field_spawned = state.boss_field_spawned
	_recent_weapon_choices.assign(state.recent)
	if not state.held.is_empty():
		var held := _spawn_block(_player.look_origin(), state.held.vertices)
		held.physics_material_override.friction = state.held.friction
		held.linear_damp = state.held.damp
		field.restore_held_block(held, _player)


func spawn_campaign_supply(room: Dictionary) -> void:
	for at: Vector2 in room.get("debris_heal", []):
		_spawn_orb(HEAL_ORB.Kind.HEAL, at, sqrt(0.35) * 40.0 * _heal_scale() ** 0.25)
	for at: Vector2 in room.get("debris_ammo", []):
		_spawn_orb(HEAL_ORB.Kind.AMMO, at, 17.0)
	var supply: Vector2 = room.starting_supply
	var equipment_delay := int(&"isLateEquipment" in _difficulty_options)
	var early_supply: bool = room.get("early_supply", false) and (_levels_cleared <= 4 or _difficulty_mode < 2.0)
	if early_supply and _levels_cleared in [2, 3, 4] and &"isFewerTech" not in _difficulty_options:
		var tech_launch := Vector2(randf_range(-7.5, 7.5), randf_range(-12.0, -3.0)) * PLAYER.TICK_RATE
		_spawn_orb(HEAL_ORB.Kind.TECH, supply, 42.0, tech_launch)
	if weapons.gun == &"" and _levels_cleared >= equipment_delay:
		_spawn_orb(HEAL_ORB.Kind.WEAPON, supply, 35.0)
	else:
		_spawn_orb(HEAL_ORB.Kind.AMMO, supply + Vector2(-22.0 * room.direction, -50.0), 17.0)
		if early_supply:
			_spawn_orb(HEAL_ORB.Kind.TECH, supply, 42.0)
	if (room.has("second_boss_choices") or room.has("laser_boss_areas")) and &"isSecondBoss" in _difficulty_options:
		for offset in [-30.0, 30.0]:
			var ammo_launch := Vector2(randf_range(-7.5, 7.5), randf_range(-12.0, -3.0)) * PLAYER.TICK_RATE
			var second_location: Vector2 = room.second_boss * Vector2(room.direction, 1.0)
			_spawn_orb(HEAL_ORB.Kind.AMMO, second_location + Vector2(offset, 0.0), 17.0, ammo_launch)
	if &"isFewerResearch" not in _difficulty_options:
		var roster: Array = room.encounter.filter(func(entry: Dictionary) -> bool: return entry.kind != &"bossReward")
		var research_at: Vector2 = room.exit + Vector2(50.0, -50.0) if roster.is_empty() else roster.pick_random().at
		_spawn_orb(HEAL_ORB.Kind.RESEARCH, research_at, 20.0)


# 只实例化已复刻的敌种。其他敌人的名称和点位保留给后续实现。
func spawn_campaign_enemies(roster: Array[Dictionary], simulation_tick: int, shields_boosted := false, direction := 1.0) -> void:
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


func _spawn_orb(kind: HEAL_ORB.Kind, at: Vector2, radius: float, launch := Vector2.ZERO) -> void:
	var orb := HEAL_ORB.new()
	orb.setup(kind, at, radius, launch)
	_power_ups.append(orb)
	match kind:
		HEAL_ORB.Kind.HEAL:
			heal_orbs.append(orb)
		HEAL_ORB.Kind.AMMO:
			ammo_orbs.append(orb)
		HEAL_ORB.Kind.WEAPON:
			weapon_orb = orb
		HEAL_ORB.Kind.RESEARCH:
			research_orbs.append(orb)
		HEAL_ORB.Kind.DIFFICULTY:
			difficulty_orb = orb
	add_child(orb)


func set_difficulty_options(selected: Array[StringName]) -> void:
	_difficulty_options = selected.duplicate()
	_difficulty_mode = DIFFICULTY.mode(_difficulty_options)


func replace_opening_supply() -> void:
	if not _has_opening_supply:
		return
	for orb in _power_ups.duplicate():
		_remove_opening_orb(orb)
	# 重发补给等待 11 步。竖井移出补给的时限仍从进入房间开始计算。
	_opening_supply_at = _opening_ticks + OPENING_SUPPLY_TICK


func _remove_opening_orb(orb: HEAL_ORB) -> void:
	_power_ups.erase(orb)
	heal_orbs.erase(orb)
	ammo_orbs.erase(orb)
	research_orbs.erase(orb)
	if weapon_orb == orb:
		weapon_orb = null
	if difficulty_orb == orb:
		difficulty_orb = null
	remove_child(orb)
	orb.queue_free()


func restore_difficulty_orb() -> void:
	_spawn_orb(HEAL_ORB.Kind.DIFFICULTY, Vector2(-60.0, -950.0), 80.0 / _difficulty_mode ** 1.5)


# 默认正式开局用难度模式 2。原版先轻推竖井中的补给，再将滞留的补给移到井口下方。
func _advance_opening_supply(simulation_tick: int) -> void:
	_opening_ticks += 1
	if _opening_ticks == _opening_supply_at:
		if weapons.gun == &"":
			_spawn_orb(HEAL_ORB.Kind.WEAPON, Vector2(randf_range(2085.0, 2105.0), -2200.0), 35.0)
		if &"isFewerAmmoHeal" not in _difficulty_options:
			for height in [-2300.0, -2100.0]:
				_spawn_orb(HEAL_ORB.Kind.HEAL, Vector2(2095.0, height), sqrt(0.35) * 40.0)
			if _difficulty_mode <= 2.0:
				_spawn_orb(HEAL_ORB.Kind.HEAL, Vector2(2095.0, -2400.0), sqrt(0.35) * 40.0)
				_spawn_orb(HEAL_ORB.Kind.AMMO, Vector2(2095.0, -2550.0), 17.0)
				_spawn_orb(HEAL_ORB.Kind.RESEARCH, Vector2(2095.0, -2120.0), 20.0)
			if _difficulty_mode == 1.0:
				_spawn_orb(HEAL_ORB.Kind.AMMO, Vector2(2095.0, -2600.0), 17.0)
				_spawn_orb(HEAL_ORB.Kind.RESEARCH, Vector2(2095.0, -2120.0), 20.0)
		if &"isFewerResearch" not in _difficulty_options:
			_spawn_orb(HEAL_ORB.Kind.RESEARCH, Vector2(2095.0, -2060.0), 20.0)
		for orb in _power_ups:
			orb.lock_rotation = false
			orb.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
			orb.angular_damp = 1.8
			orb.angular_velocity = randf_range(-2.5, 2.5) * PLAYER.TICK_RATE
	elif simulation_tick % TUBE_CHECK_INTERVAL == 0:
		for orb in _power_ups:
			if orb.position.y >= -1000.0:
				continue
			if _opening_ticks > TUBE_RELEASE_TICK:
				orb.relocate(Vector2(randf_range(2075.0, 2125.0), randf_range(-900.0, -800.0)))
			else:
				orb.apply_central_force(Vector2(randf_range(-0.005, 0.005) * 1000.0 ** 2 * orb.mass, 0.0))


# 关卡的静态碰撞多边形也是波动枪计算介质覆盖的依据。
func _terrain_polygons(terrain: StaticBody2D) -> Array[PackedVector2Array]:
	var polygons: Array[PackedVector2Array] = []
	for child in terrain.get_children():
		if child is CollisionPolygon2D:
			polygons.append(child.global_transform * child.polygon)
		elif child is CollisionShape2D:
			var half := (child.shape as RectangleShape2D).size * 0.5
			var corners := PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])
			polygons.append(child.global_transform * corners)
	return polygons


# Fire 取消后补发武器球。独立的枪械教程在弹药耗尽时补发弹药球。
func _restock_training_room() -> void:
	if ammo_orbs.is_empty() and weapons.gun != &"" and weapons.ammo == 0 \
		and (not _ammo_requires_empty_room or _power_ups.is_empty()):
		for at in _ammo_positions:
			_spawn_orb(HEAL_ORB.Kind.AMMO, at, 17.0)
	elif _ammo_requires_empty_room and weapon_orb == null and weapon_choices.is_empty() and weapons.gun == &"":
		_spawn_orb(HEAL_ORB.Kind.WEAPON, Vector2(1300.0, -2000.0), 35.0)


func _prepare_weapon_choices() -> void:
	var choices: Array[StringName] = []
	choices.assign(WEAPONS.GUNS.keys())
	for recent: StringName in WEAPONS.GUNS:
		if choices.size() > 2 and recent in _recent_weapon_choices:
			choices.erase(recent)
	if _route == null:
		choices.shuffle()
		weapon_choices = choices.slice(0, 2)
	else:
		weapon_choices.clear()
		for _index in 2:
			weapon_choices.append(choices.pop_at(_route.random_choice_index(choices.size())))
	_recent_weapon_choices = weapon_choices.duplicate()


func reroll_weapon_choices() -> void:
	research_count -= 1
	_prepare_weapon_choices()


func finish_weapon_choice(gun: StringName) -> void:
	if gun in weapon_choices:
		weapons.equip(gun)
	weapon_choices.clear()
	_hurt_cooldown = maxi(5, _hurt_cooldown)
	field.drop_on_fire(_player)


# 原版按生成顺序吸取补给。每一步最多收取一颗，即使多种补给都在范围内。
func _update_power_ups(player: PLAYER) -> void:
	_heal_flash = maxi(0, _heal_flash - 2)
	_heal_display = maxi(0, _heal_display - 1)
	for orb in _power_ups:
		orb.age += 1
		orb.queue_redraw()
	for orb in _power_ups:
		# 力场和科技球先按原版生成，选择界面接入后再允许拾取。
		if orb.kind in [HEAL_ORB.Kind.FIELD, HEAL_ORB.Kind.TECH]:
			continue
		if not _pull_orb(orb, player):
			continue
		if orb.kind == HEAL_ORB.Kind.HEAL and 1.0 - player_health <= 0.01:
			continue
		_collect_orb(orb, player)
		break


func _pull_orb(orb: HEAL_ORB, player: PLAYER) -> bool:
	var offset := player.look_origin() - orb.position
	var distance_squared := offset.length_squared() + 10.0
	if orb.age < 10 or not field.can_pull_power_up(orb.position, distance_squared):
		return false
	orb.pull(offset, sqrt(distance_squared))
	return distance_squared < 5000.0


func _collect_orb(orb: HEAL_ORB, player: PLAYER) -> void:
	player.motion += orb.linear_velocity / PLAYER.TICK_RATE * (4.0 * orb.mass / 5.0)
	_power_ups.erase(orb)
	match orb.kind:
		HEAL_ORB.Kind.HEAL:
			heal_orbs.erase(orb)
			_apply_heal(orb)
		HEAL_ORB.Kind.AMMO:
			ammo_orbs.erase(orb)
			if weapons.gun != &"":
				weapons.add_ammo()
		HEAL_ORB.Kind.WEAPON:
			weapon_orb = null
			_prepare_weapon_choices()
		HEAL_ORB.Kind.RESEARCH:
			research_orbs.erase(orb)
			research_count += 1
		HEAL_ORB.Kind.DIFFICULTY:
			difficulty_orb = null
			difficulty_requested.emit()
	remove_child(orb)
	orb.queue_free()


# 治疗量按球半径换算。超过生命上限 0.2 时，原版生成一颗剩余治疗球。
func _apply_heal(orb: HEAL_ORB) -> void:
	var previous := player_health
	var scale := _heal_scale()
	var radius_scale := scale ** 0.25
	var total := previous + (orb.radius / (40.0 * radius_scale)) ** 2 * scale
	player_health = minf(1.0, total)
	_heal_amount = ceili(100.0 * (player_health - previous))
	_heal_flash = 25
	_heal_display = 60
	if total > 1.2:
		var launch := Vector2(randf_range(-7.5, 7.5), randf_range(-12.0, -3.0)) * PLAYER.TICK_RATE
		_spawn_orb(HEAL_ORB.Kind.HEAL, orb.position, minf(1.0, total - 1.0) * 40.0 * radius_scale, launch)


func _heal_scale() -> float:
	return TRAINING_HEAL_SCALE if _route == null else 1.0 / (1.0 + _levels_cleared * _difficulty_mode * 0.043)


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


func _clear_escaped_block(player: PLAYER) -> void:
	for candidate in _blocks:
		if (candidate.position.x > 1675.0 and candidate.position.y > _cleanup_y) or candidate.position.y > _block_fall_height:
			_discard_block(candidate, player)
			break
	if _blocks.is_empty() and _has_replacement_block:
		_spawn_block(_replacement_center, _block_shape)
	block = _blocks[0] if not _blocks.is_empty() else null


func _discard_block(candidate: BLOCK, player: PLAYER) -> void:
	field.discard_block(candidate, player)
	_reflected_blocks.erase(candidate)
	_blocks.erase(candidate)
	remove_child(candidate)
	candidate.queue_free()


func _spawn_block(center: Vector2, points: PackedVector2Array) -> BLOCK:
	var created := BLOCK.new()
	created.setup(center, points, _player)
	created.enemy_impact.connect(_show_impact)
	_blocks.append(created)
	add_child(created)
	return created


func _block_rectangle(size: Vector2) -> PackedVector2Array:
	var half := size * 0.5
	return PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])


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


func _spawn_boss_rewards(at: Vector2, second_boss_enabled: bool) -> void:
	var field_eligible := not _boss_field_spawned and _levels_cleared >= 1 + int(&"isLateEquipment" in _difficulty_options)
	for index in (1 if second_boss_enabled else 2):
		var launch := Vector2(randf_range(-7.5, 7.5), randf_range(-12.0, -3.0)) * PLAYER.TICK_RATE
		if index == 0 and field_eligible:
			_spawn_orb(HEAL_ORB.Kind.FIELD, at, 45.0, launch)
			_boss_field_spawned = true
		elif randf() < 0.97:
			_spawn_orb(HEAL_ORB.Kind.TECH, at, 42.0, launch)
		else:
			_spawn_orb(HEAL_ORB.Kind.WEAPON, at, 35.0, launch)
	_spawn_orb(HEAL_ORB.Kind.AMMO, at + Vector2(25.0, -25.0), 17.0)
	if _difficulty_mode > 6.0:
		_spawn_orb(HEAL_ORB.Kind.AMMO, at + Vector2(-25.0, -50.0), 17.0)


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
	var pressing_block: BLOCK
	for candidate in _blocks:
		if candidate.bounds().intersects(strip, true):
			pressing_block = candidate
			break
	block_on_button = pressing_block != null
	var head_top := -17.43 if player.crouched else -55.06
	var player_bounds := Rect2(player.position + Vector2(-25, head_top), Vector2(50, 72.57 - head_top))
	var pressed := block_on_button or player_bounds.intersects(strip, true)
	if block_on_button and not _pressed and (not field.holding or field.target != pressing_block):
		pressing_block.position.x = strip.position.x + BUTTON_WIDTH / 2.0
		pressing_block.linear_velocity = Vector2.ZERO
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
	probe.collision_mask = FIELD.PLAYER_LAYER | FIELD.BLOCK_LAYER | FIELD.THROWN_LAYER | FIELD.ENEMY_LAYER
	probe.exclude = [door.get_rid()]
	if get_world_2d().direct_space_state.intersect_shape(probe, 1).is_empty():
		door.position.y = next_y


func _draw() -> void:
	if _uses_button:
		draw_rect(Rect2(_button + Vector2(2, -14 if _pressed else -21),
			Vector2(BUTTON_WIDTH, 25 if _pressed else 20)), Color("#ff6666"))
		draw_colored_polygon(_button_base(), Color("#444444"))
	if door != null:
		draw_rect(Rect2(door.position - _door_rect.size / 2.0, _door_rect.size), Color("#666666"))
	for impact in _impacts:
		draw_circle(Vector2(impact.x, impact.y), impact.z, Color(0.0, 0.0, 0.0, 0.7), true, -1.0, true)
	for impact in _beam_impacts:
		draw_circle(Vector2(impact.x, impact.y), impact.z, Color(0.314, 0.0, 1.0, 0.5), true, -1.0, true)
	for impact in _orbital_impacts:
		draw_circle(Vector2(impact.x, impact.y), impact.z, Color(1.0, 0.0, 0.0, 0.7), true, -1.0, true)
	if _heal_flash > 4:
		draw_circle(_player.look_origin(), _heal_flash, Color(HEAL_ORB.COLOR, 0.25), true, -1.0, true)
	if _heal_display > 0:
		var font := ThemeDB.fallback_font
		var number := "+%d" % _heal_amount
		var rise := 13.0 + (60.0 - _heal_display) * 0.6
		draw_string(font, _player.look_origin() - Vector2(12, rise), number,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(HEAL_ORB.COLOR, minf(1.0, _heal_display / 20.0)))
