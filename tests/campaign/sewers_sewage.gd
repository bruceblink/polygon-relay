extends SceneTree

const MAP := preload("res://game/levels/campaign/sewers.gd")
const SEWAGE := preload("res://game/levels/campaign/sewers_sewage.gd")
const PLAYER := preload("res://game/player/player.gd")
const FIELD_ROOM := preload("res://game/levels/field_training.gd")
const ORB := preload("res://game/levels/objects/heal_orb.gd")
const RULES := preload("res://game/campaign/difficulty_options.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not await _check_orientation(false) or not await _check_orientation(true):
		quit(1)
		return
	print("Sewers sewage passed: physical player and block button, liquid clamp and refill, energy and damage cadence, immunity, damping, buoyancy and mirrored drips.")
	quit()


# 独立真实物理夹具：完整静态地形、实际玩家与正式战斗对象。
# 不声称是正式路线内的通关或原版逐步物理对照。
func _check_orientation(mirrored: bool) -> bool:
	seed(710)
	var data := MAP.room(mirrored)
	var direction := -1.0 if mirrored else 1.0
	var world := Node2D.new()
	root.add_child(world)
	var terrain := StaticBody2D.new()
	world.add_child(terrain)
	for rect: Rect2 in data.terrain:
		var collider := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		collider.shape = shape
		collider.position = rect.get_center()
		terrain.add_child(collider)
	var player := PLAYER.new()
	world.add_child(player)
	var room := FIELD_ROOM.new()
	world.add_child(room)
	room.setup({}, terrain, player, 2)
	room.set_difficulty_options(RULES.defaults())
	room.spawn_campaign_enemies([], 600)
	var controller := SEWAGE.new()
	controller.setup(terrain, data)
	world.add_child(controller)
	var center := Vector2(6665.0 * direction, 2675.0)
	if not _expect(controller.liquid_rect() == data.sewage and controller.liquid_height == 150.0
		and controller._button_center == center and controller._drips.size() == 3,
		"The source liquid bounds, mirrored button center and three drip sources initialize"):
		return false
	player.respawn(center + Vector2(0, -130))
	var tick := 600
	for _step in 40:
		await physics_frame
		player.advance(false, false, false, false, false)
		tick += 1
		controller.advance(player, room, tick)
		if controller.button_pressed:
			break
	if not _expect(player.grounded and controller.button_pressed and controller.liquid_height == 149.0,
		"A real falling player presses the button and drains one unit: %s" % player.position):
		return false
	for _step in 160:
		tick += 1
		controller.advance(player, room, tick)
	if not _expect(controller.liquid_height == 0.0 and controller.liquid_rect().end.y == 2900.0,
		"Pressed liquid drains to zero without moving its bottom or becoming negative"):
		return false
	player.respawn(Vector2(0, -150))
	tick += 1
	controller.advance(player, room, tick)
	if not _expect(not controller.button_pressed and controller.liquid_height == 1.0,
		"Releasing the player refills one unit"):
		return false
	for _step in 160:
		tick += 1
		controller.advance(player, room, tick)
	if not _expect(controller.liquid_height == 150.0, "Refill clamps to the original maximum"):
		return false
	# 小刚体通过真实碰撞落在按钮上；不能靠直接修改按钮状态完成测试。
	var block := room._spawn_block(center + Vector2(22.0 * direction, -85.0),
		room._block_rectangle(Vector2(40, 40)))
	for _step in 60:
		await physics_frame
		tick += 1
		controller.advance(player, room, tick)
		if controller.button_pressed:
			break
	if not _expect(controller.button_pressed and absf(block.position.x - center.x) < 2.0,
		"A small physical block depresses the button and snaps to its center: %s" % block.position):
		return false
	for _step in 160:
		tick += 1
		controller.advance(player, room, tick)
	# 液面完全消失时，即使角色位于原液体范围内，也不耗能或减速。
	player.respawn(Vector2(5500.0 * direction, 2780))
	player.motion = Vector2(10, 10)
	room.field.energy = 0.5
	room.player_health = 0.8
	controller.advance(player, room, 1500)
	if not _expect(controller.liquid_height == 0.0 and room.field.energy == 0.5
		and room.player_health == 0.8 and player.motion == Vector2(10, 10),
		"An empty liquid has no energy, health or motion side effects"):
		return false
	room._discard_block(block, player)
	player.respawn(Vector2(0, -150))
	for _step in 150:
		controller.advance(player, room, 1600 + _step)
	if not _expect(controller.liquid_height == 150.0, "Removing the block refills the pool"):
		return false

	player.respawn(Vector2(5500.0 * direction, 2780))
	player.motion = Vector2(10.0 * direction, 10.0)
	room.field.energy = 0.8
	room.player_health = 0.8
	controller.advance(player, room, 2000)
	if not _expect(is_equal_approx(room.field.energy, 0.78) and room.player_health == 0.8
		and is_equal_approx(player.motion.x, 9.5 * direction)
		and is_equal_approx(player.motion.y, 8.0 - 1.45 * PLAYER.GRAVITY),
		"Liquid drains energy first, damps actual motion and applies source buoyancy"):
		return false
	controller.advance(player, room, 2001)
	if not _expect(is_equal_approx(room.field.energy, 0.78), "Damage cadence is five physics ticks"):
		return false
	room.field.energy = 0.02
	controller.advance(player, room, 2005)
	# depth=2, 默认受伤倍率=1：5 * 0.0025 * (0.5 * 2) = 0.0125。
	if not _expect(is_equal_approx(room.player_health, 0.7875) and is_equal_approx(room.field.energy, 0.02)
		and room._hurt_cooldown == 0, "At the exact energy threshold the default depth-two damage is 0.0125: health=%s defense=%s" % [room.player_health, room._campaign_defense]):
		return false
	controller.advance(player, room, 2010)
	if not _expect(is_equal_approx(room.player_health, 0.775), "Liquid damage does not introduce extra immunity"):
		return false
	room._hurt_cooldown = 1
	controller.advance(player, room, 2015)
	if not _expect(is_equal_approx(room.player_health, 0.775), "Existing damage immunity protects against liquid damage"):
		return false
	room._hurt_cooldown = 0
	# 使用生产难度配置与分发器初始化低难度倍率，不直接修改伤害倍率。
	var easier: Array[StringName] = []
	room.set_difficulty_options(easier)
	room.spawn_campaign_enemies([], 2020)
	controller.advance(player, room, 2020)
	if not _expect(is_equal_approx(room.player_health, 0.76875) and is_equal_approx(room._campaign_defense, 0.5),
		"Low difficulty halves depth-two liquid damage: health=%s defense=%s" % [room.player_health, room._campaign_defense]):
		return false
	player.respawn(Vector2(0, -150))

	# 两个真实补给刚体采用相同初始速度；池内补给应比池外补给下落更慢。
	room._spawn_orb(ORB.Kind.AMMO, Vector2(5800.0 * direction, 2780), 17.0)
	room._spawn_orb(ORB.Kind.AMMO, Vector2(12000.0 * direction, 2780), 17.0)
	var wet_orb: ORB = room._power_ups[-2]
	var dry_orb: ORB = room._power_ups[-1]
	await physics_frame
	wet_orb.linear_velocity = Vector2(0, 100)
	dry_orb.linear_velocity = Vector2(0, 100)
	for i in 8:
		controller.advance(player, room, 2100 + i)
		await physics_frame
	if not _expect(wet_orb.linear_velocity.y < dry_orb.linear_velocity.y - 20.0,
		"Liquid damps and floats a real pickup: wet=%s dry=%s"
		% [wet_orb.linear_velocity, dry_orb.linear_velocity]):
		return false
	if not _expect(controller._drips[0].x == 6100.0 * direction
		and controller._drips[1].x == 7300.0 * direction
		and controller._drips[2].x == 8750.0 * direction,
		"Drip coordinates follow the same mirror direction"):
		return false
	# 无主动推进时，真实物理帧不应推进机关自己的计时。
	var last_tick := controller._tick
	await physics_frame
	await physics_frame
	if not _expect(controller._tick == last_tick, "The mechanism advances only via the explicit game physics step"):
		return false
	world.queue_free()
	await process_frame
	return true


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
