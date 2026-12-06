extends Node2D

const PLAYER := preload("res://game/player/player.gd")
const PROJECTILE := preload("res://game/combat/projectiles/weapon_projectile.gd")
const WAVE := preload("res://game/combat/projectiles/phonon_wave.gd")
const MISSILE := preload("res://game/combat/projectiles/training_missile.gd")
const STARTER := preload("res://game/combat/enemies/starter_enemy.gd")
const BLOCK := preload("res://game/levels/objects/field_block.gd")
const UNLIMITED_AMMO := -1
const GRENADE_RADIUS := 15.0
const GRENADE_SIDES := 16
const GRENADE_DENSITY := 0.0003
const GRENADE_SINGLE_SHOT_SCALE := 0.93
const GUNS := {
	&"nail gun": {"pack": 27.0, "description": "Fires nails faster as you hold the trigger."},
	&"shotgun": {"pack": 1.6, "description": "Fires a wide burst of short-range pellets."},
	&"super balls": {"pack": 4.05, "description": "Fires three balls that bounce and retain energy."},
	&"wave": {"pack": INF, "description": "Emits expanding waves through solid terrain. Hold fire to stop emitting."},
	&"missiles": {"pack": 2.3, "description": "Launches homing missiles that can explode when close to a target."},
	&"grenades": {"pack": 3.2, "description": "Lobs a bouncing projectile that explodes on enemy contact or after a short fuse."},
}

signal enemy_impact(at: Vector2, damage: float)
signal blast(at: Vector2, radius: float, damaging: bool)

var gun: StringName
var ammo := 0
var projectiles: Array[PROJECTILE] = []
var waves: Array[WAVE] = []
var missiles: Array[MISSILE] = []
var wave_terrain: Array[PackedVector2Array] = []
var _ticks := 0
var _ready_tick := 0
var _nail_start := 0
var _nail_next := 0.0
var _flash_ticks := 0
var _flash_point := Vector2.ZERO
var _blast_flashes: Array[Vector4] = []


func equip(name: StringName) -> void:
	gun = name
	var pack: float = GUNS[gun].pack
	ammo = UNLIMITED_AMMO if is_inf(pack) else ceili(pack * 22.0)
	_ready_tick = _ticks + 6


func add_ammo() -> void:
	if ammo != UNLIMITED_AMMO:
		ammo += ceili((randf() + randf()) * GUNS[gun].pack)


# 射击用固定物理步计算冷却。有效开火每次扣一发，空仓尝试有独立冷却。
func advance(player: PLAYER, fire_pressed: bool, field_pressed: bool, enemies: Array[STARTER]) -> bool:
	_ticks += 1
	_flash_ticks = maxi(0, _flash_ticks - 1)
	for index in range(_blast_flashes.size() - 1, -1, -1):
		var flash := _blast_flashes[index]
		flash.w -= 1.0
		if flash.w == 0.0:
			_blast_flashes.remove_at(index)
		else:
			_blast_flashes[index] = flash
	for index in range(projectiles.size() - 1, -1, -1):
		var projectile := projectiles[index]
		projectile.advance()
		if projectile.lifetime < 0:
			if projectile.explosion_radius > 0.0:
				_explode(projectile.position, projectile.explosion_radius, true, enemies, player.position)
			projectiles.remove_at(index)
			remove_child(projectile)
			projectile.queue_free()
	queue_redraw()
	if gun == &"wave":
		return false
	if gun == &"" or not fire_pressed or field_pressed or _ticks <= _ready_tick:
		return false
	if ammo == 0:
		_ready_tick = _ticks + 30
		return true
	match gun:
		&"nail gun":
			_fire_nail(player)
		&"shotgun":
			_fire_shotgun(player)
		&"super balls":
			_fire_balls(player)
		&"grenades":
			_fire_grenade(player)
		&"missiles":
			_ready_tick = _ticks + floori(45.0 / 0.86)
			var missile := MISSILE.new()
			missile.launch(player)
			missile.enemy_impact.connect(enemy_impact.emit)
			missiles.append(missile)
			add_child(missile)
	ammo -= 1
	return true


func advance_missiles(player: PLAYER, enemies: Array[STARTER]) -> void:
	for index in range(missiles.size() - 1, -1, -1):
		var missile := missiles[index]
		missile.steer(enemies, _ticks)
		if not missile.detonated and missile.lifetime >= 0:
			continue
		var damaging := missile.detonated or (is_instance_valid(missile.target) and missile.target.health >= 0.01)
		_explode(missile.position, missile.blast_radius, damaging, enemies, player.position)
		missiles.remove_at(index)
		remove_child(missile)
		missile.queue_free()


func _explode(at: Vector2, radius: float, damaging: bool, enemies: Array[STARTER], player_position: Vector2) -> void:
	if damaging:
		_blast_flashes.append(Vector4(at.x, at.y, radius, 8.0))
	_blast_flashes.append(Vector4(at.x, at.y, -(100.0 + 2.0 * radius), 8.0))
	blast.emit(at, radius, damaging)
	_damage_blast_targets(at, radius, damaging, enemies, player_position)


# 每次命中都会缩小后继目标的伤害和半径。隔着地形时伤害减半。
func _damage_blast_targets(at: Vector2, radius: float, damaging: bool,
	enemies: Array[STARTER], player_position: Vector2) -> void:
	var reach := 100.0 + radius * 2.0
	var damage := radius * 0.019
	var scale := 1.5
	var space := get_world_2d().direct_space_state
	for enemy in enemies:
		if enemy.health < 0.01 or enemy.shielded:
			continue
		var distance := at.distance_to(enemy.position) - enemy.radius
		if distance < radius:
			var ray := PhysicsRayQueryParameters2D.create(enemy.position, at, 1)
			var hit := damage * scale * (1.8 if enemy.is_shield else 1.0)
			if not space.intersect_ray(ray).is_empty():
				hit *= 0.5
			if damaging:
				enemy.hit_by_projectile(hit, player_position, false)
			enemy.remember_player(player_position)
			if not enemy.phase_invulnerable:
				var force_scale := 3000.0 if enemy.is_boss else 10000.0
				enemy.apply_central_force(at.direction_to(enemy.position) * sqrt(hit) * enemy.mass * force_scale)
			radius *= 0.95
			scale *= 0.87
		elif distance < reach and enemy._recall == 0:
			enemy.remember_player(player_position)
			if not enemy.is_boss and not enemy.phase_invulnerable:
				enemy.apply_central_force(at.direction_to(enemy.position) * sqrt(damage * scale) * enemy.mass * 6000.0)


# 默认波动枪自动发射。按住射击键或搬运方块时暂停发射，已发出的波继续传播。
func advance_waves(player: PLAYER, suppressed: bool, enemies: Array[STARTER], blocks: Array[BLOCK]) -> void:
	if gun == &"wave" and not suppressed and _ticks > _ready_tick:
		_ready_tick = _ticks + (10 if player.crouched else 15)
		var wave := WAVE.new()
		wave.setup(player.look_origin(), player.aim_angle, player.crouched)
		waves.append(wave)
		add_child(wave)
	for index in range(waves.size() - 1, -1, -1):
		var wave := waves[index]
		if wave.advance(wave_terrain, enemies, blocks, player.position):
			waves.remove_at(index)
			remove_child(wave)
			wave.queue_free()


func _fire_nail(player: PLAYER) -> void:
	if _nail_next + 1.0 < _ticks:
		_nail_start = _ticks
	var delay := maxf(11.0 - 0.06 * (_ticks - _nail_start), 1.0)
	_nail_next = _ticks + delay
	_ready_tick = _ticks + floori(delay)
	var angle := player.aim_angle + (randf() - 0.5) * (0.05 if player.crouched else 0.3) / delay
	var launch := Vector2(player.motion.x * 0.8, player.motion.y * 0.5) + Vector2.from_angle(angle) * randf_range(30.0, 36.0)
	_spawn(player, player.look_origin() + Vector2.from_angle(player.aim_angle) * 30.0, launch,
		{"lifetime": floori(80.0 + randf() * 18.0), "size": Vector2(25, 2), "damage": 1.0, "min_speed": 10.0})


func _fire_shotgun(player: PLAYER) -> void:
	_ready_tick = _ticks + (73 if player.crouched else 56)
	var facing := Vector2.from_angle(player.aim_angle)
	var at := player.look_origin()
	var recoil := (0.01 if player.crouched else 0.1) * (1000.0 / 18.0)
	player.motion -= Vector2(facing.x, facing.y * 0.5) * recoil
	_flash_point = at + facing * 20.0
	_flash_ticks = 4
	var spread := 0.65 if player.crouched else 1.3
	for _index in 16:
		var angle := player.aim_angle + (randf() - 0.5) * spread
		_spawn(player, at, Vector2.from_angle(angle) * randf_range(52.0, 60.0),
			{"lifetime": 40, "size": Vector2(22, 22), "min_speed": 15.0, "shrink": 0.966})


func _fire_balls(player: PLAYER) -> void:
	_ready_tick = _ticks + (23 if player.crouched else 15)
	var spread := 0.08 if player.crouched else 0.13
	var speed := 43.0 if player.crouched else 36.0
	for index in range(-1, 2):
		var direction := Vector2.from_angle(player.aim_angle + spread * index)
		_spawn(player, player.look_origin() + direction * 30.0, direction * speed,
			{"lifetime": randi_range(270, 359), "radius": 11.0, "bounce": 1.0, "gravity": 1000.0,
			"friction": 0.0, "angle": player.aim_angle})


# 默认配置每次发射一发。下蹲提高初速并延长起爆时间，弹体继承玩家一半的速度。
func _fire_grenade(player: PLAYER) -> void:
	# 原版以 0.93 的一发倍率缩小爆炸范围，并用同一倍率换算冷却。
	var cooldown := 35.0 if player.crouched else 27.0
	_ready_tick = _ticks + floori(cooldown / GRENADE_SINGLE_SHOT_SCALE)
	var direction := Vector2.from_angle(player.aim_angle)
	var speed := 43.0 if player.crouched else 32.0
	var area := 0.5 * GRENADE_SIDES * GRENADE_RADIUS ** 2 * sin(TAU / GRENADE_SIDES)
	_spawn(player, player.look_origin() + direction * 30.0, player.motion * 0.5 + direction * speed,
		{"lifetime": 120 if player.crouched else 80, "radius": GRENADE_RADIUS, "sides": GRENADE_SIDES,
		"mass": area * GRENADE_DENSITY, "bounce": 0.4, "gravity": 2500.0, "min_speed": 1.0,
		"explosion_radius": 300.0 * GRENADE_SINGLE_SHOT_SCALE, "angle": player.aim_angle})


func _spawn(player: PLAYER, at: Vector2, motion: Vector2, spec: Dictionary) -> void:
	var projectile := PROJECTILE.new()
	projectile.setup(at, motion, spec, player)
	projectile.enemy_impact.connect(enemy_impact.emit)
	projectiles.append(projectile)
	add_child(projectile)


func _draw() -> void:
	if _flash_ticks > 0:
		draw_circle(_flash_point, 35.0, Color("#ffbb00"), true, -1.0, true)
	for flash in _blast_flashes:
		var color := Color(1.0, 0.098, 0.0, 0.6) if flash.z > 0.0 else Color(0.39, 0.08, 0.0, 0.03)
		draw_circle(Vector2(flash.x, flash.y), absf(flash.z), color, true, -1.0, true)
