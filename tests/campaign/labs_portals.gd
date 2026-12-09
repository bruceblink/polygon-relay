extends SceneTree

const DATA := preload("res://game/levels/campaign/labs_tall_room.gd")
const PAIR := preload("res://game/levels/mechanisms/horizontal_portal_pair.gd")
const PLAYER := preload("res://game/player/player.gd")
const ROOM := preload("res://game/levels/field_training.gd")
const BLOCK := preload("res://game/levels/objects/field_block.gd")
const PROJECTILE := preload("res://game/combat/projectiles/weapon_projectile.gd")

var _moves := 0
var _delta := Vector2.ZERO


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 917
	var data := DATA.build(Vector2.ZERO,DATA.Kind.MOVER,rng)
	for spec: Dictionary in data.portals:
		if not await _check(spec):
			quit(1)
			return
	print("Labs portals passed: both source horizontal pairs, actual shape contact, launch/straight speed bounds, held-block exclusion, large-body exit, swept projectile speed/offset and no immediate return.")
	quit()


func _check(spec: Dictionary) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 917
	var world := Node2D.new()
	root.add_child(world)
	var terrain := StaticBody2D.new()
	world.add_child(terrain)
	var player := PLAYER.new()
	world.add_child(player)
	var room := ROOM.new()
	world.add_child(room)
	room.setup({"starting_gun": &"nail gun","block_cleanup_y": INF},terrain,player,2)
	var pair := PAIR.new()
	pair.setup(spec,rng)
	world.add_child(pair)
	pair.player_translated.connect(_on_move)
	_moves = 0
	_delta = Vector2.ZERO
	var a: Vector2 = spec.a
	var b: Vector2 = spec.b
	var direction: float = spec.direction
	var launch: bool = spec.mode == &"launch"
	if not _expect(pair.exit_velocity(Vector2.ZERO) == Vector2((21.0 if launch else 6.0)*direction,0)
		and pair.exit_velocity(Vector2(100,100)) == Vector2((61.0 if launch else 50.0)*direction,0)
		and pair.get_child_count() == 2,
		"Source exit velocity limits and two physical backing bodies"):
		return false
	player.respawn(a + Vector2(180.0*direction,0))
	await physics_frame
	await physics_frame
	pair.advance(player,room)
	if not _expect(_moves == 0,"Outside the real aperture the player cannot teleport"):
		return false

	# 从真实传送门面前使用移动碰撞进入，不能直接调用传送位置函数。
	player.launch_from_boost(Vector2(-20.0*direction,0))
	var before := player.position
	var measured := Vector2.ZERO
	for _tick in range(20):
		await physics_frame
		player.advance(false,false,false,false,false)
		before = player.position
		measured = player.motion
		pair.advance(player,room)
		if _moves == 1:
			break
	if not _expect(_moves == 1 and player.position == b - Vector2(direction*100,0)
		and player.motion.is_equal_approx(pair.exit_velocity(measured))
		and room._hurt_cooldown == 30 and _delta == player.position - before,
		"Actual player shape crossing teleports to the paired source exit with velocity and camera delta: %s" % player.position):
		return false
	for _tick in range(4):
		pair.advance(player,room)
	if not _expect(_moves == 1,"The destination lock prevents immediate return behind the face"):
		return false
	player.respawn(b + Vector2(150.0*direction,0))
	pair.advance(player,room)
	player.respawn(b)
	player.motion = Vector2(-12.0*direction,10)
	pair.advance(player,room)
	if not _expect(_moves == 2 and player.position == a - Vector2(direction*100,0),
		"Leaving the destination aperture rearms the reverse direction"):
		return false
	player.respawn(Vector2(3000,1000))
	pair.advance(player,room)

	var block := room._spawn_block(a,room._block_rectangle(Vector2(40,40)))
	block.launch(Vector2(-600.0*direction,1200))
	await physics_frame
	await physics_frame
	var expected_speed := pair.exit_velocity(block.linear_velocity / PLAYER.TICK_RATE).length()
	pair.advance(player,room)
	if not _expect(block.position.distance_to(b - Vector2(direction*100,0)) < 1.0
		and absf(block.linear_velocity.length() / PLAYER.TICK_RATE - expected_speed) < 0.01
		and block.linear_velocity.x * direction > 0,
		"Ordinary physical block transfers with the source exit speed and optional spread"):
		return false
	var large := room._spawn_block(a,room._block_rectangle(Vector2(100,180)))
	large.launch(Vector2(-600*direction,0))
	pair.advance(player,room)
	if not _expect(large.position.distance_to(b + Vector2(55.0*direction,0)) < 1.0,
		"Oversize physical block exits in front of the portal instead of inside the aperture"):
		return false
	var held := room._spawn_block(a,room._block_rectangle(Vector2(30,30)))
	room.field.restore_held_block(held,player)
	pair.advance(player,room)
	if not _expect(held.position == a and room.field.holding and room.field.target == held,
		"A held block cannot independently enter the portal"):
		return false

	var bullet := PROJECTILE.new()
	bullet.setup(a + Vector2(72.0*direction,22),Vector2(-65.0*direction,3),
		{"size": Vector2(20,4),"lifetime": 120,"damage": 1.0},player)
	room.weapons.add_child(bullet)
	room.weapons.projectiles.append(bullet)
	var incoming := bullet.linear_velocity
	pair.advance(player,room)
	if not _expect(absf(bullet.position.y - b.y - 22.0) < 0.01
		and bullet.position.x * direction > b.x * direction
		and bullet.linear_velocity.is_equal_approx(Vector2(-incoming.x,incoming.y))
		and is_equal_approx(bullet.linear_velocity.length(),incoming.length()) and bullet.lifetime == 120,
		"Real swept projectile crosses before contact, preserving speed, lateral offset and lifetime: %s" % bullet.position):
		return false
	var previous := bullet.position
	pair.advance(player,room)
	if not _expect(bullet.position == previous,"Projectile destination lock prevents an instant second teleport"):
		return false
	world.queue_free()
	await process_frame
	return true


func _on_move(delta: Vector2) -> void:
	_moves += 1
	_delta = delta


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
