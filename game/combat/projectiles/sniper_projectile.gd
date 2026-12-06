extends "res://game/levels/objects/field_block.gd"

const RADIUS := 10.0
const CORNER := RADIUS / sqrt(2.0)
const VERTICES := [Vector2(-CORNER, -CORNER), Vector2(CORNER, -CORNER),
	Vector2(CORNER, CORNER), Vector2(-CORNER, CORNER)]
const HOSTILE_LAYER := 32

var deflected := false
var ticks_left := 300


func setup_projectile(at: Vector2, player_body: CharacterBody2D) -> void:
	setup(at, PackedVector2Array(VERTICES), player_body)
	mass = 2.0 * RADIUS * RADIUS * 0.00005
	gravity_scale = 0.0
	linear_damp = 0.0
	launch(Vector2(0.0, 8.0 * TICK_RATE))
	collision_layer = HOSTILE_LAYER
	collision_mask = 1 | 2 | 4 | 8


# 力场把落弹转换为灰色方块。转换后的方块反向发射，受重力影响，且不会伤害玩家。
func reflect() -> void:
	deflected = true
	ticks_left = 120
	mass = 2.0 * RADIUS * RADIUS * 0.002
	gravity_scale = 2400.0 / float(ProjectSettings.get_setting("physics/2d/default_gravity"))
	linear_damp = 0.06
	collision_layer = 8
	collision_mask = 1 | 4 | 8 | 16 | HOSTILE_LAYER
	launch(-linear_velocity.normalized() * maxf(40.0 * TICK_RATE, linear_velocity.length()))
	sleeping = false
	queue_redraw()


func _draw() -> void:
	if deflected:
		super._draw()
	else:
		draw_colored_polygon(vertices, Color("#ff009b"))
