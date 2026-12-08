extends SceneTree

# 独立的真实碰撞夹具：隔离机关生命周期，不作为出生点至出口通关证据。
const PLATFORM := preload("res://game/levels/mechanisms/vanish_platform.gd")
const PLAYER := preload("res://game/player/player.gd")
const FIELD_ROOM := preload("res://game/levels/field_training.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(960, 540)
	var terrain := StaticBody2D.new()
	root.add_child(terrain)
	var player := PLAYER.new()
	root.add_child(player)
	var room := FIELD_ROOM.new()
	root.add_child(room)
	room.setup({}, terrain, player, 0)
	var platform := PLATFORM.new()
	platform.setup(Rect2(100, 0, 200, 25))
	terrain.add_child(platform)
	player.respawn(Vector2(-200, -200))
	await physics_frame
	await physics_frame
	platform.advance(player, room)
	if not _expect(platform.fade_time == 60 and platform.is_present and not platform.is_touched
		and platform._shape.size == Vector2(200, 25) and _ray_hits(platform),
		"Untouched platform is a solid 200x25 collider with a 60-tick fade"):
		return

	# 从平台上方自然落下；由实际碰撞接触启动计时，不直接设置状态变量。
	player.respawn(Vector2(200, -110))
	for _tick in 30:
		await physics_frame
		player.advance(false, false, false, false, false)
		platform.advance(player, room)
		if platform.is_touched:
			break
	if not _expect(platform.is_touched and platform.fade_count == platform.fade_time,
		"Player contact starts the fade countdown: %s" % player.position):
		return
	player.respawn(Vector2(-200, -200))
	await physics_frame
	platform.advance(player, room)
	if not _expect(platform.fade_count == 59
		and is_equal_approx(platform._shape.size.x, 200.0 * 59.0 / 60.0)
		and platform._shape.size.y == 25.0,
		"The platform shrinks horizontally around its center"):
		return
	for _tick in range(59):
		await physics_frame
		platform.advance(player, room)
	if not _expect(not platform.is_present and not platform.is_touched
		and platform.return_count == 120 and platform.collision_layer == 0,
		"After precisely the source fade duration the collider disappears"):
		return
	await physics_frame
	if not _expect(not _ray_hits(platform), "A missing platform does not block terrain rays"):
		return

	var ordinary := room._spawn_block(platform.position + Vector2(-40, 0),
		room._block_rectangle(Vector2(20, 20)))
	ordinary.freeze = true
	var held := room._spawn_block(platform.position + Vector2(40, 0),
		room._block_rectangle(Vector2(20, 20)))
	room.field.restore_held_block(held, player)
	var distant := room._spawn_block(Vector2(500, 100), room._block_rectangle(Vector2(20, 20)))
	distant.freeze = true
	for _tick in range(119):
		await physics_frame
		platform.advance(player, room)
	if not _expect(platform.return_count == 1 and not platform.is_present,
		"The missing platform waits the full return duration"):
		return

	# 恢复边界：角色占据原始形状时延迟，而不清理方块。
	player.respawn(platform.position)
	await physics_frame
	await physics_frame
	platform.advance(player, room)
	if not _expect(not platform.is_present and platform.return_count == 15 and ordinary in room._blocks,
		"An overlapping player defers reappearance by exactly 15 ticks"):
		return
	player.respawn(Vector2(-200, -200))
	for _tick in range(15):
		await physics_frame
		platform.advance(player, room)
	if not _expect(platform.is_present and not platform.is_touched and platform.return_count == 0
		and platform._shape.size == Vector2(200, 25) and ordinary not in room._blocks
		and held in room._blocks and distant in room._blocks and room.field.target == held
		and room.field.holding,
		"Reappearance restores collision and removes only overlapping ordinary blocks"):
		return
	await physics_frame
	if not _expect(_ray_hits(platform), "The restored platform blocks terrain rays again"):
		return
	print("Pavilion vanish passed: player contact, shrink, disappear, 120-tick return, occupied delay, block cleanup and restored collision.")
	quit()


func _ray_hits(platform: PLATFORM) -> bool:
	var center := platform.global_position
	var query := PhysicsRayQueryParameters2D.create(center - Vector2(0, 50), center + Vector2(0, 50), 1)
	var hit := platform.get_world_2d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.collider == platform


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
	return condition
