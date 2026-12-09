extends Node2D

const PLAYER := preload("res://game/player/player.gd")
const ROOM := preload("res://game/levels/field_training.gd")
const BLOCK := preload("res://game/levels/objects/field_block.gd")
const ORB := preload("res://game/levels/objects/heal_orb.gd")
const BELTS := preload("res://game/levels/campaign/corridor_mechanisms.gd")
const PORTAL := preload("res://game/levels/mechanisms/horizontal_portal_pair.gd")
const BUTTON_TOP := -8.588235

signal encounter_ready(spec: Dictionary)
signal player_translated(delta: Vector2)

var activated := false
var conveyors: BELTS
var portals: Array[PORTAL] = []
var _terrain: StaticBody2D
var _spec: Dictionary
var _button_strip := Rect2()
var _button_polygon := PackedVector2Array()
var _button_center := Vector2.ZERO
var _added_shapes: Array[Node2D] = []


# initial_polygons 由布局生成器安装；此控制器只安装按钮及激活后的真实地形。
func setup(terrain: StaticBody2D, spec: Dictionary) -> void:
	_terrain = terrain
	_spec = spec
	var at: Vector2 = spec.button
	_button_center = at + Vector2(65,0)
	_button_strip = Rect2(at + Vector2(2,-11),Vector2(124,3))
	var top := _button_center + Vector2(0,BUTTON_TOP)
	_button_polygon = PackedVector2Array([top + Vector2(-70,0),top + Vector2(70,0),
		top + Vector2(103,22),top + Vector2(-103,22)])
	var collider := CollisionPolygon2D.new()
	collider.polygon = _button_polygon
	terrain.add_child(collider)
	process_mode = Node.PROCESS_MODE_PAUSABLE


func advance(player: PLAYER, room: ROOM, tick: int) -> void:
	if not activated:
		var pressing: BLOCK
		for block: BLOCK in room._blocks:
			if block.bounds().intersects(_button_strip,true):
				pressing = block
				break
		if pressing != null or player.collision_bounds().intersects(_button_strip,true):
			if pressing != null and (not room.field.holding or room.field.target != pressing):
				var size := pressing.bounds().size
				if size.x < 150.0 and size.y < 150.0:
					pressing.position.x = _button_center.x
				pressing.launch(Vector2.ZERO)
			_activate(room)
	else:
		for portal in portals:
			portal.advance(player,room)
		if conveyors != null:
			conveyors.move_riders(player,room,tick)
			conveyors.queue_redraw()


func _activate(room: ROOM) -> void:
	# 设置锁存后才创建实体和发信号，重复触发无法重复添加碰撞或补给。
	activated = true
	for rect: Rect2 in _spec.activation_rects:
		var collider := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		collider.shape = shape
		collider.position = rect.get_center()
		_terrain.add_child(collider)
		_added_shapes.append(collider)
	for points: PackedVector2Array in _spec.activation_polygons:
		var collider := CollisionPolygon2D.new()
		collider.polygon = points
		_terrain.add_child(collider)
		_added_shapes.append(collider)
	if not _spec.belts.is_empty():
		conveyors = BELTS.new()
		conveyors.setup(_terrain,{"belts": _spec.belts})
		add_child(conveyors)
	for spec: Dictionary in _spec.portals:
		var portal := PORTAL.new()
		portal.setup(spec)
		portal.player_translated.connect(func(delta: Vector2) -> void: player_translated.emit(delta))
		add_child(portal)
		portals.append(portal)
	for rect: Rect2 in _spec.blocks:
		room._spawn_block(rect.get_center(),room._block_rectangle(rect.size))
	for at: Vector2 in _spec.ammo:
		room._spawn_orb(ORB.Kind.AMMO,at,17.0)
	if room.weapons != null:
		room.weapons.wave_terrain = room._terrain_polygons(_terrain)
	encounter_ready.emit(_spec)
	queue_redraw()


func _draw() -> void:
	draw_colored_polygon(_button_polygon,Color("#444444"))
	draw_rect(Rect2(_button_strip.position + Vector2(0,-3 if activated else -10),
		Vector2(126,25 if activated else 20)),Color("#ff6666"))
	if activated:
		for rect: Rect2 in _spec.activation_rects:
			draw_rect(rect,Color("#444444"))
		for points: PackedVector2Array in _spec.activation_polygons:
			draw_colored_polygon(points,Color("#444444"))
