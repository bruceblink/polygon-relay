extends "res://game/combat/enemies/starter_enemy.gd"

signal self_destructed(damage: float)
signal reflected(bullet: RigidBody2D)

const LAYER := 32
const LIFETIME := 220

var ticks_left := LIFETIME


func setup_bullet(at: Vector2, velocity_per_second: Vector2, size: float) -> void:
	var sides := maxi(10, ceili(minf(25.0, size)))
	sides += sides % 2
	_setup_polygon(at, size, sides, 0.00004)
	remove_from_group(GROUP)
	leaves_remnant = false
	gravity_scale = 1000.0 / float(ProjectSettings.get_setting("physics/2d/default_gravity"))
	linear_damp = 0.0
	angular_damp = 0.0
	linear_velocity = velocity_per_second
	physics_material_override.bounce = 0.8
	collision_layer = LAYER
	collision_mask = 1 | 2 | 4 | 8 | 128
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	contact_monitor = true
	max_contacts_reported = 8


func advance(_player_position: Vector2) -> void:
	ticks_left -= 1
	if ticks_left < 0:
		health = 0.0
		# 关卡在下一次敌人更新时移除实体。
		hide()


func notice(_player_position: Vector2) -> void:
	pass


# 敌弹与普通接触共用玩家免伤时间，自爆部分再延后结算。
func hit_player() -> float:
	var contact := super.hit_player()
	self_destructed.emit(clampf(0.03 * sqrt(mass * 15.0), 0.01, 0.4) * contact_damage_scale)
	health = 0.0
	hide()
	return contact


func reflect() -> void:
	reflected.emit(self)
	health = 0.0
	collision_layer = 0
	collision_mask = 0
	hide()


func _draw() -> void:
	draw_colored_polygon(vertices, Color.RED)
