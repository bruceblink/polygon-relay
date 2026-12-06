extends Node2D

const FIELD := preload("res://game/player/field_manipulator.gd")
const BLOCK := preload("res://game/levels/objects/field_block.gd")
const PROJECTILE := preload("res://game/combat/projectiles/sniper_projectile.gd")
const PLAYER := preload("res://game/player/player.gd")
const SPAWN_X_MIN := 660.0
const SPAWN_X_MAX := 1240.0
const EMITTER_Y := -2000.0
const SPAWN_INTERVAL := 5
const IMMUNITY_TICKS := 30

var field := FIELD.new()
var projectiles: Array[PROJECTILE] = []
var _player: PLAYER
var _spawn_point := Vector2.ZERO
var _ticks := 0
var _immune_ticks := 0
var _impact_ticks := 0
var _impact_at := Vector2.ZERO


# 预先把 32 发落弹放入通道。进入关卡时，玩家无需等待通道填满。
func setup(spawn_point: Vector2, player: PLAYER) -> void:
	_spawn_point = spawn_point
	_player = player
	for index in 32:
		_spawn_projectile(Vector2(randf_range(SPAWN_X_MIN, SPAWN_X_MAX), EMITTER_Y + 40.0 * index))
	add_child(field)


func advance(player: PLAYER, pressed: bool) -> void:
	_ticks += 1
	_impact_ticks = maxi(_impact_ticks - 1, 0)
	_immune_ticks = maxi(_immune_ticks - 1, 0)
	var blocks: Array[BLOCK] = []
	for index in range(projectiles.size() - 1, -1, -1):
		var projectile := projectiles[index]
		projectile.ticks_left -= 1
		if projectile.ticks_left < 0 or _projectile_hit(projectile, player):
			field.discard_block(projectile, player)
			projectiles.remove_at(index)
			remove_child(projectile)
			projectile.queue_free()
		elif projectile.deflected:
			blocks.append(projectile)
	if _immune_ticks > 0:
		player.position = _spawn_point
		field.energy = 1.0
	if _ticks % SPAWN_INTERVAL == 0:
		_spawn_projectile(Vector2(randf_range(SPAWN_X_MIN, SPAWN_X_MAX), EMITTER_Y))
	field.advance(player.look_origin(), player.aim_angle, pressed, blocks, [], player, projectiles)
	queue_redraw()


func _spawn_projectile(at: Vector2) -> void:
	var projectile := PROJECTILE.new()
	projectile.setup_projectile(at, _player)
	projectiles.append(projectile)
	add_child(projectile)


# 地形吸收落弹。命中玩家时记录受击位置，随后在免伤期间把角色留在出发点。
func _projectile_hit(projectile: PROJECTILE, player: PLAYER) -> bool:
	if projectile.deflected:
		return false
	for body in projectile.get_colliding_bodies():
		if body == player:
			if _immune_ticks > 0:
				continue
			_impact_at = projectile.position
			_impact_ticks = 8
			_immune_ticks = IMMUNITY_TICKS
			player.motion += projectile.position.direction_to(player.position) * 8.0
			return true
		if body is StaticBody2D or (body is PROJECTILE and body.deflected):
			return true
	return false


func _draw() -> void:
	if _impact_ticks > 0:
		draw_circle(_impact_at, 38.0, Color(1.0, 0.0, 0.0, 0.3), true, -1.0, true)
