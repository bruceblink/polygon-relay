extends StaticBody2D

# n-gon level.vanish: 触碰后以物理步缩小，消失后等待 120 步恢复。
# 玩家占据恢复区域时延迟 15 步；恢复时仅清理重叠的普通可搬运方块。
const PLAYER := preload("res://game/player/player.gd")
const FIELD_ROOM := preload("res://game/levels/field_training.gd")
const RETURN_TIME := 120
const RETRY_TIME := 15
const TERRAIN_LAYER := 1
const PLAYER_LAYER := 2

var fade_time := 0
var fade_count := 0
var return_count := 0
var is_present := true
var is_touched := false
var _full_size := Vector2.ZERO
var _vertical := false
var _shape := RectangleShape2D.new()
var _probe := RectangleShape2D.new()
var _contact := PhysicsShapeQueryParameters2D.new()


func setup(rect: Rect2, vertical: bool = false) -> void:
	position = rect.get_center()
	_full_size = rect.size
	_vertical = vertical
	fade_time = 10 + ceili(0.25 * rect.size.x)
	collision_layer = TERRAIN_LAYER
	collision_mask = 0
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_shape.size = _full_size
	var collider := CollisionShape2D.new()
	collider.shape = _shape
	add_child(collider)
	_contact.shape = _probe
	_contact.collision_mask = PLAYER_LAYER
	_contact.collide_with_bodies = true
	_contact.collide_with_areas = false


# 由主游戏的物理更新调用；暂停、换关和菜单不会推进计时。
func advance(player: PLAYER, room: FIELD_ROOM) -> void:
	if is_present:
		if is_touched:
			fade_count -= 1
			_set_fraction(maxf(float(fade_count) / fade_time, 0.03))
			if fade_count < 1:
				is_present = false
				is_touched = false
				return_count = RETURN_TIME
				collision_layer = 0
				_set_fraction(1.0)
		elif _player_overlaps(2.0):
			# 小幅接触容差补偿 Godot CharacterBody 的碰撞安全边距。
			is_touched = true
			fade_count = fade_time
	else:
		return_count -= 1
		if return_count < 1:
			if _player_overlaps(0.0):
				return_count = RETRY_TIME
			else:
				_clear_overlapping_blocks(player, room)
				is_present = true
				collision_layer = TERRAIN_LAYER
	queue_redraw()


func _set_fraction(fraction: float) -> void:
	_shape.size = Vector2(_full_size.x, _full_size.y * fraction) if _vertical \
		else Vector2(_full_size.x * fraction, _full_size.y)


func _player_overlaps(margin: float) -> bool:
	_probe.size = _shape.size + Vector2.ONE * margin * 2.0
	_contact.transform = global_transform
	return not get_world_2d().direct_space_state.intersect_shape(_contact, 1).is_empty()


# 供需要实时墙体轮廓的波动枪使用，不将消失后的平台留在静态地图缓存中。
func world_polygon() -> PackedVector2Array:
	var half := _shape.size * 0.5
	return global_transform * PackedVector2Array([
		-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)
	])


func _clear_overlapping_blocks(player: PLAYER, room: FIELD_ROOM) -> void:
	var rect := Rect2(global_position - _full_size * 0.5, _full_size)
	var polygon := world_polygon()
	for candidate in room._blocks.duplicate():
		if candidate == room.field.target:
			continue
		if rect.intersects(candidate.bounds(), true) \
			and not Geometry2D.intersect_polygons(polygon, candidate.global_transform * candidate.vertices).is_empty():
			room._discard_block(candidate, player)


func _draw() -> void:
	var rect := Rect2(-_shape.size * 0.5, _shape.size)
	var color := Color("#586370")
	if is_present:
		draw_rect(rect, color)
	else:
		color.a = 1.0 - sqrt(clampf(float(return_count) / RETURN_TIME, 0.0, 1.0))
		draw_rect(rect, color, false, 1.0)
