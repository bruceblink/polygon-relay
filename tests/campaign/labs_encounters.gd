extends SceneTree

const SPAWNS := preload("res://game/campaign/campaign_enemies.gd")
const ROUTE := preload("res://game/campaign/run_route.gd")
const RULES := preload("res://game/campaign/difficulty_options.gd")
const LAYOUT := preload("res://game/levels/campaign/labs_layout.gd")
const TALL := preload("res://game/levels/campaign/labs_tall_room.gd")
const TALL_CONTROL := preload("res://game/levels/campaign/labs_tall_mechanisms.gd")
const LOOT := preload("res://game/levels/campaign/labs_loot_field.gd")
const DISPATCH := preload("res://game/levels/campaign/labs_encounters.gd")
const PLAYER := preload("res://game/player/player.gd")
const ROOM := preload("res://game/levels/field_training.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _check_budget() or not await _check_lifecycle():
		quit(1)
		return
	print("Labs encounters passed: live mob budget, independent group and boss draws, production enemy dispatch, strict exit region, one-shot tall/reward events, explicit unsupported roster.")
	quit()


func _check_budget() -> bool:
	var spawns := SPAWNS.new()
	var options := RULES.defaults()
	spawns.reset_spawn_order(ROUTE.new("59",0.12),options)
	spawns._pick_list.assign([&"starter",&"starter"])
	var points: Array[Vector3] = []
	for i in range(16):
		points.append(Vector3(i * 100,0,0))
	var pool_before := spawns._mob_next
	var boss_before := spawns._boss_next.duplicate()
	if not _expect(spawns.ordinary_encounter(points,2,5).size() == 1
		and spawns.ordinary_encounter(points,2,6).is_empty()
		and spawns._boss_next == boss_before and spawns._mob_next == pool_before,
		"Deferred normal mobs use the source live count budget without advancing the pool or boss order"):
		return false
	options.append(&"isDoubleMobs")
	spawns.set_options(options)
	if not _expect(spawns.ordinary_encounter(points,2,5).size() == 2,
		"Double mobs multiplies the remaining budget, not the total before subtracting live mobs"):
		return false
	if not _expect(spawns.group_encounter(Vector2.ZERO,2,100,0.0).is_empty(),
		"Non-guaranteed groups obey the source total population gate"):
		return false
	var group := spawns.group_encounter(Vector2.ZERO,2,100,INF)
	if not _expect(group.size() >= 2 and group.size() <= 8 and SPAWNS.GROUP_TIERS[1].has(group[0].kind),
		"The guaranteed source group keeps its actual tier instead of replacing unsupported kinds"):
		return false
	for entry: Dictionary in group:
		if not _expect(entry.kind == group[0].kind and entry.radius >= 17 and entry.radius <= 28,
			"Group members use the common sampled enemy type and source radius bounds"):
			return false
	var low: Array[StringName] = []
	spawns.set_options(low)
	return _expect(spawns.deferred_boss(Vector2(100,200),1).kind == &"bossReward",
		"Low-difficulty first-level boss slot produces the source reward")


func _check_lifecycle() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 710
	var roles: Array[StringName] = [&"enter",&"loot",&"empty",&"exit"]
	var data := LAYOUT.build(1,roles,rng)
	# 固定 HOP 模板验证特殊敌种缺口显式记录，其他房间仍来自真实生成器。
	data.tall_room = TALL.build(Vector2(2100,0),TALL.Kind.HOP,rng)
	var route := ROUTE.new("59",0.12)
	var spawns := SPAWNS.new()
	var options := RULES.defaults()
	spawns.reset_spawn_order(route,options)
	# 固定已实现的普通敌种测试向量；不改变实际生产候选池。
	spawns._pick_list.assign([&"starter",&"starter"])
	var world := Node2D.new()
	root.add_child(world)
	var terrain := StaticBody2D.new()
	world.add_child(terrain)
	var player := PLAYER.new()
	world.add_child(player)
	var room := ROOM.new()
	world.add_child(room)
	room.setup({"starting_gun": &"nail gun","block_cleanup_y": INF},terrain,player,2,0.8,route)
	room.set_difficulty_options(options)
	var dispatch := DISPATCH.new()
	dispatch.setup(data,spawns,room,2,600)
	dispatch.begin()
	var initial := room.enemies.size()
	var requests := dispatch.requested.size()
	dispatch.begin()
	if not _expect(initial == 6 and room.enemies.size() == initial
		and requests == 6 and dispatch.requested.size() == requests and dispatch.unsupported.is_empty()
		and room.enemies[0].position == data.empty_room.extra_mob,
		"Initial encounter creates one real large enemy first and fills only the remaining five slots"):
		return false
	# 保留活着的五个敌人；死亡实体不计入延迟预算。
	room.enemies[-1].health = 0.0
	var region: Rect2 = data.exit_room.encounter_region
	player.respawn(region.position + Vector2(0,70.0 - PLAYER.BODY_OFFSET + 50))
	dispatch.advance(player,601)
	if not _expect(not dispatch._fired.has(&"exit"),"Exact exit region boundary does not trigger"):
		return false
	player.respawn(region.get_center() + Vector2(0,70.0 - PLAYER.BODY_OFFSET))
	dispatch.advance(player,602)
	var after_exit := dispatch.requested.size()
	dispatch.advance(player,603)
	if not _expect(dispatch._fired.has(&"exit") and after_exit == requests + 1
		and dispatch.requested.size() == after_exit and room.enemies.size() == initial + 1,
		"First exit-room entry dispatches exactly one live-budget enemy through the production factory"):
		return false

	var tall := TALL_CONTROL.new()
	tall.setup(terrain,data.tall_room)
	world.add_child(tall)
	tall.encounter_ready.connect(dispatch.tall_activated)
	player.respawn(data.tall_room.button + Vector2(65,-81))
	await physics_frame
	tall.advance(player,room,604)
	var after_tall := dispatch.requested.size()
	tall.advance(player,room,605)
	var hop_missing := dispatch.unsupported.filter(func(entry: Dictionary) -> bool: return entry.kind == &"hopBullet")
	var bosses_missing := dispatch.unsupported.filter(func(entry: Dictionary) -> bool: return entry.kind == &"hopMotherBoss")
	if not _expect(tall.activated and dispatch._fired.has(&"tall")
		and after_tall == after_exit + 17 and dispatch.requested.size() == after_tall
		and hop_missing.size() == 8 and bosses_missing.size() == 1
		and room.ammo_orbs.size() == 3,
		"Actual one-shot tall activation dispatches the source roster and reports unsupported hop bullets/boss without substitutes"):
		return false

	var loot := LOOT.new()
	loot.setup(data.loot_room,room,rng)
	world.add_child(loot)
	loot.encounter_ready.connect(dispatch.reward_removed)
	player.respawn(Vector2(-1000,-1000))
	loot.advance(player,room)
	if not _expect(not dispatch._fired.has(&"reward"),"Live reward does not dispatch its encounter"):
		return false
	# 科技选择仍按批次 D；用真实补给移除入口验证奖励事件分发。
	room._remove_opening_orb(loot.reward)
	loot.advance(player,room)
	var after_reward := dispatch.requested.size()
	loot.advance(player,room)
	if not _expect(dispatch._fired.has(&"reward") and after_reward > after_tall
		and dispatch.requested.size() == after_reward,
		"Actual reward removal dispatches its mandatory group exactly once"):
		return false
	world.queue_free()
	await process_frame
	return true


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
