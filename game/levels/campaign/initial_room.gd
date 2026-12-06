extends Node2D

const PLAYER := preload("res://game/player/player.gd")
const ROOM := {
	"spawn": Vector2(460, -100), "exit": Vector2(2800, -325), "exit_bottom": 25.0,
	"room": Rect2(2600, -600, 400, 300), "zoom": 1600.0,
	"dynamic_blocks": [Rect2(2425, -120, 70, 50), Rect2(2400, -100, 100, 60), Rect2(2500, -150, 100, 130)],
	"block_cleanup_y": INF, "opening_supply": true,
	"terrain": [
		Rect2(-2750, -2800, 2600, 2515), Rect2(-3275, -185, 3125, 1985), Rect2(-3275, -2800, 400, 3250),
		Rect2(-2775, -575, 50, 25), Rect2(-2775, -950, 50, 25), Rect2(-2775, -1325, 50, 25),
		Rect2(-2775, -1700, 50, 25), Rect2(-2775, -2075, 50, 25), Rect2(-2775, -2450, 50, 25),
		Rect2(3000, -2800, 2600, 4600), Rect2(-250, 0, 2300, 1800), Rect2(2150, 0, 1200, 1800),
		Rect2(2025, 0, 150, 50), Rect2(2025, -3, 25, 15), Rect2(2150, -3, 25, 15),
		Rect2(-250, -2800, 2300, 1800), Rect2(2150, -2800, 1200, 1800),
		Rect2(2025, -1010, 25, 13), Rect2(2150, -1010, 25, 13), Rect2(2600, -300, 500, 500),
		Rect2(2600, -1200, 500, 600), Rect2(-95, -1100, 80, 110), Rect2(410, -10, 90, 20),
	],
}
const HEAD_BREAK_X := 1300.0
const CABLE_BREAK_X := [1300.0, 1325.0, 1350.0, 1400.0, 1425.0]
const CABLE_ORIGINS := [-50.0, -24.0, -34.0, -85.0, -70.0]
const CABLE_COLORS := [Color.BLACK, Color("#222222"), Color("#111111"), Color("#333333"), Color("#222222")]

var player: PLAYER
var _detached := PackedByteArray([0, 0, 0, 0, 0])
var _tips := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _tip_speed := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


func advance() -> void:
	var head := player.look_origin() - Vector2.from_angle(player.aim_angle) * 42.0
	var left_leg := player.leg_joints(PI, -3.0)
	var right_leg := player.leg_joints(0.0, 0.0)
	var facing := 1.0 if cos(player.aim_angle) >= 0.0 else -1.0
	var origin := player.look_origin() - Vector2(5, 0)
	var flip := Vector2(facing, 1)
	var attachments := PackedVector2Array([head, origin + left_leg[2] * flip + Vector2.UP,
		origin + right_leg[2] * flip + Vector2.UP, origin + left_leg[1] * flip, origin + right_leg[1] * flip])
	if _detached[0] == 0:
		player.motion.y += 0.3
		if player.position.x > 700.0 and player.motion.x > -2.0 and player.position.x < HEAD_BREAK_X:
			var drag := 0.75 * minf(0.6, 100.0 / (HEAD_BREAK_X - player.position.x))
			player.motion.x -= drag if player.grounded else drag * 3.0
		if player.position.x > HEAD_BREAK_X:
			player.motion.x += 0.06 * (1000.0 / PLAYER.TICK_RATE) ** 2 / 5.0
	for index in CABLE_BREAK_X.size():
		if _detached[index] != 0:
			var tip := _tips[index]
			var speed := _tip_speed[index]
			speed.y += 0.11 if index == 0 else 0.083
			tip += speed
			if tip.y >= -2.0:
				tip.y = -2.0
				speed = Vector2.ZERO
			_tips[index] = tip
			_tip_speed[index] = speed
		else:
			_tips[index] = attachments[index]
			if player.position.x > CABLE_BREAK_X[index]:
				_detached[index] = 1
				_tip_speed[index] = Vector2(-0.9 if index == 0 else -0.35, 0)
	queue_redraw()


func draw_background(canvas: Node2D) -> void:
	var wires := Color("#cccccc")
	for x in [80.0, 90.0, 100.0]:
		var y: float = -275.0 + x - 80.0
		canvas.draw_polyline(PackedVector2Array([Vector2(-150, y), Vector2(x, y), Vector2(x, -1000)]), wires, 5.0, true)
	for start in [Vector2(440, -195), Vector2(1125, -225)]:
		for index in 3:
			var bend: Vector2 = start + Vector2(10, -10) * index
			canvas.draw_polyline(PackedVector2Array([Vector2(-150, bend.y), bend, Vector2(bend.x, 0)]), wires, 5.0, true)
	for index in 5:
		var rise := Vector2(1155.0 + 10.0 * index, -450.0 - 10.0 * index)
		var end_x := 1000.0 + 10.0 * index
		canvas.draw_polyline(PackedVector2Array([Vector2(rise.x, 0), rise, Vector2(end_x, rise.y), Vector2(end_x, -1000)]), wires, 5.0, true)
		var x := 1625.0 + 10.0 * index
		canvas.draw_line(Vector2(x, -1000), Vector2(x, 0), wires, 5.0, true)
	for index in 4:
		var bend := Vector2(2325.0 - 10.0 * index, -465.0 + 10.0 * index)
		canvas.draw_polyline(PackedVector2Array([Vector2(1675, bend.y), bend, Vector2(bend.x, 0)]), wires, 5.0, true)
	for index in 3:
		var bend := Vector2(2335.0 + 10.0 * index, -710.0 + 10.0 * index)
		canvas.draw_polyline(PackedVector2Array([Vector2(bend.x, 0), bend, Vector2(2600, bend.y)]), wires, 5.0, true)
	for fastener in [Rect2(1600, -500, 90, 100), Rect2(-55, -285, 12, 100), Rect2(1100, -497, 8, 54),
		Rect2(2285, -200, 80, 10), Rect2(1110, -70, 100, 10)]:
		canvas.draw_rect(fastener, wires)


func draw_foreground(canvas: Node2D) -> void:
	var tube_shade := Color(0.267, 0.267, 0.267, 0.95)
	canvas.draw_rect(Rect2(2030, -2800, 150, 1800), tube_shade)
	canvas.draw_rect(Rect2(2030, 0, 150, 1800), tube_shade)
	canvas.draw_rect(Rect2(-2925, -2800, 2775, 2650), Color(0.267, 0.267, 0.267, 0.98))


func _draw() -> void:
	for index in range(1, CABLE_BREAK_X.size()):
		_draw_cable(index, 5.0)
	_draw_cable(0, 15.0)


func _draw_cable(index: int, width: float) -> void:
	var anchor := Vector2(CABLE_ORIGINS[index], -1000.0)
	var bend := Vector2(anchor.x, 0.0)
	var tip := _tips[index]
	var points := PackedVector2Array()
	for step in 33:
		var weight := step / 32.0
		points.append(anchor.lerp(bend, weight).lerp(bend.lerp(tip, weight), weight))
	if index == 0 and _detached[0] == 0:
		points.append(player.look_origin() - Vector2.from_angle(player.aim_angle) * 30.0)
	draw_polyline(points, CABLE_COLORS[index], width, true)
