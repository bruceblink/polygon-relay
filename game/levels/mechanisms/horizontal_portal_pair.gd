extends Node2D

# n-gon f6f42e8 level.portal() / portalExit: Labs 的两组水平传送门。
# 本机关只支持同向水平端点，不泛化未验收的垂直/旋转传送门或科技效果。
const PLAYER := preload("res://game/player/player.gd")
const ROOM := preload("res://game/levels/field_training.gd")
const BLOCK := preload("res://game/levels/objects/field_block.gd")
const PROJECTILE := preload("res://game/combat/projectiles/weapon_projectile.gd")
const APERTURE := Vector2(50,150)
const BACKING := Vector2(200,160)
const DEPTH := 100.0
const PLAYER_IMMUNITY := 30
const BLOCK_SPREAD := 0.5

signal player_translated(delta: Vector2)

var _centers: Array[Vector2] = []
var _direction := 1.0
var _mode: StringName
var _rng: RandomNumberGenerator
# 每个真实实体独立锁存目标端口；离开出口通道后才允许再传送。
var _exit_locks: Dictionary[int,int] = {}


func setup(spec: Dictionary, rng: RandomNumberGenerator = null) -> void:
	_centers.assign([spec.a,spec.b])
	_direction = spec.direction
	_mode = spec.mode
	assert(absf(_direction) == 1.0 and _mode in [&"straight",&"launch"])
	_rng = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		_rng.randomize()
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for at: Vector2 in _centers:
		# 原版背板只挡敌人、敌弹和补给；玩家、方块和玩家弹体可以通过。
		var back := StaticBody2D.new()
		back.position = at - Vector2(_direction * DEPTH,0)
		back.collision_layer = 0
		back.collision_mask = 16 | 32 | 64 | 256
		var collision := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = BACKING
		collision.shape = shape
		back.add_child(collision)
		add_child(back)


func exit_velocity(incoming: Vector2) -> Vector2:
	var speed := clampf(incoming.y * 0.8,10.0,50.0) + 11.0 if _mode == &"launch" \
		else clampf(incoming.length(),6.0,50.0)
	return Vector2(_direction * speed,0)


func advance(player: PLAYER, room: ROOM) -> void:
	for id: int in _exit_locks.keys():
		if not is_instance_id_valid(id):
			_exit_locks.erase(id)
	var source := _entry_index(player,false)
	if source >= 0:
		var before := player.global_position
		var target := 1 - source
		var destination := _exit_position(player,target)
		var velocity := exit_velocity(player.motion)
		player.global_position = destination
		player.launch_from_boost(velocity)
		player.force_update_transform()
		if room.field.holding and is_instance_valid(room.field.target):
			room.field.target.global_position += destination - before
		room._hurt_cooldown = maxi(room._hurt_cooldown,PLAYER_IMMUNITY)
		_exit_locks[player.get_instance_id()] = target
		player_translated.emit(destination - before)
	for block: BLOCK in room._blocks:
		if block.freeze or (room.field.holding and room.field.target == block):
			_exit_locks.erase(block.get_instance_id())
			continue
		source = _entry_index(block,false)
		if source < 0:
			continue
		var target := 1 - source
		var velocity := exit_velocity(block.linear_velocity / PLAYER.TICK_RATE)
		if _mode == &"launch":
			velocity = velocity.rotated(_rng.randf_range(-BLOCK_SPREAD / 2.0,BLOCK_SPREAD / 2.0))
		_sync_body(block,_exit_position(block,target))
		block.launch(velocity * PLAYER.TICK_RATE)
		_exit_locks[block.get_instance_id()] = target
	if room.weapons != null:
		for bullet: PROJECTILE in room.weapons.projectiles:
			_advance_projectile(bullet)
		for bullet: PROJECTILE in room.weapons.missiles:
			_advance_projectile(bullet)


func _advance_projectile(bullet: PROJECTILE) -> void:
	var source := _entry_index(bullet,true)
	if source < 0:
		return
	var target := 1 - source
	var incoming := bullet.linear_velocity
	# 同向水平传送门：反转入射法向分量，保留切向分量及实际速度。
	var outgoing := Vector2(-incoming.x,incoming.y)
	var across := bullet.global_position.y - _centers[source].y
	bullet.rotation += angle_difference(incoming.angle(),outgoing.angle())
	bullet.force_update_transform()
	var extents := _extent(bullet)
	var lo := -APERTURE.y / 2.0 - extents.position.y + 3.0
	var hi := APERTURE.y / 2.0 - extents.end.y - 3.0
	across = clampf(across,lo,hi) if lo <= hi else (lo + hi) / 2.0
	var forward_min := extents.position.x if _direction > 0.0 else -extents.end.x
	var destination := _centers[target] + Vector2(_direction * (3.0 - forward_min),across)
	_sync_body(bullet,destination)
	bullet.linear_velocity = outgoing
	bullet._incoming = outgoing
	_exit_locks[bullet.get_instance_id()] = target


func _exit_position(body: Node2D, target: int) -> Vector2:
	var extent := _extent(body)
	if extent.size.y / 2.0 > APERTURE.y / 2.0 + 5.0:
		return _centers[target] + Vector2(_direction * (extent.size.x / 2.0 + 5.0),0)
	return _centers[target] - Vector2(_direction * DEPTH,0)


func _entry_index(body: Node2D, swept: bool) -> int:
	var id := body.get_instance_id()
	var polygons := _polygons(body)
	if polygons.is_empty():
		return -1
	if _exit_locks.has(id):
		var target: int = _exit_locks[id]
		var extent := _extent(body)
		var bounds := Rect2(body.global_position + extent.position,extent.size)
		var aperture := _aperture(target)
		# 小物体从背板内退出，不能在穿过目标传感区时立即折返。
		var cleared_front := bounds.position.x > aperture.end.x if _direction > 0.0 \
			else bounds.end.x < aperture.position.x
		var cleared_vertical := bounds.end.y < aperture.position.y or bounds.position.y > aperture.end.y
		if cleared_front or cleared_vertical:
			_exit_locks.erase(id)
		else:
			return -1
	for i in range(2):
		var rect := _aperture(i)
		var outline := _rect_points(rect)
		for points: PackedVector2Array in polygons:
			if not Geometry2D.intersect_polygons(points,outline).is_empty():
				return i
			if swept:
				var rigid := body as RigidBody2D
				var delta := rigid.linear_velocity / PLAYER.TICK_RATE
				# 原版提前一物理步捕获玩家弹体；检查真实顶点的扫掠线段。
				for point: Vector2 in points:
					if rect.has_point(point + delta):
						return i
					for side in range(4):
						if Geometry2D.segment_intersects_segment(point,point + delta,
							outline[side],outline[(side + 1) % 4]) != null:
							return i
	return -1


func _aperture(index: int) -> Rect2:
	return Rect2(_centers[index] - APERTURE * 0.5,APERTURE)


func _polygons(body: Node2D) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	for child in body.get_children():
		if child is CollisionPolygon2D:
			if not child.disabled:
				result.append(child.global_transform * child.polygon)
		elif child is CollisionShape2D and not child.disabled:
			var shape: Shape2D = child.shape
			if shape is RectangleShape2D:
				result.append(child.global_transform * _rect_points(Rect2(-shape.size * 0.5,shape.size)))
			elif shape is ConvexPolygonShape2D:
				result.append(child.global_transform * shape.points)
	return result


func _extent(body: Node2D) -> Rect2:
	var found := false
	var bounds := Rect2()
	for points: PackedVector2Array in _polygons(body):
		for point: Vector2 in points:
			var offset := point - body.global_position
			if not found:
				bounds = Rect2(offset,Vector2.ZERO)
				found = true
			else:
				bounds = bounds.expand(offset)
	return bounds


func _rect_points(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),
		rect.end,Vector2(rect.position.x,rect.end.y)])


func _sync_body(body: RigidBody2D, destination: Vector2) -> void:
	body.global_position = destination
	body.force_update_transform()
	PhysicsServer2D.body_set_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM,body.global_transform)
	body.sleeping = false


func _draw() -> void:
	for i in range(_centers.size()):
		draw_rect(Rect2(_centers[i] - Vector2(_direction * DEPTH,0) - BACKING * 0.5,BACKING),Color("#444444"))
		draw_rect(_aperture(i),Color(0,0.7,1,0.7) if i == 0 else Color(1,0.5,0,0.7))
