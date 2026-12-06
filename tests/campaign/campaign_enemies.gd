extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const ROUTE := preload("res://game/campaign/run_route.gd")
const SPAWNS := preload("res://game/campaign/campaign_enemies.gd")
const SKYSCRAPERS := preload("res://game/levels/campaign/skyscrapers.gd")
const EXPLODER := preload("res://game/combat/enemies/exploder_enemy.gd")
const RULES := preload("res://game/campaign/difficulty_options.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _check_source_seed_samples() or not await _check_encounter_and_death():
		quit(1)
		return
	print("Campaign enemies passed: source tiers, shared seed, actual map enemies, damage and death.")
	quit()


func _check_source_seed_samples() -> bool:
	# 用固定提交的 populateLevels、setMobTypeSpawnOrder 和 randomMobFromArray 得到下列期望值。
	var route := ROUTE.new("59", 0.12)
	var spawns := SPAWNS.new()
	spawns.reset_spawn_order(route, RULES.defaults())
	if not _expect(route._seed == 229436 and spawns._pick_list == [&"starter", &"starter"],
		"The opening enemy shuffle advances the source seed before any draft"):
		return false
	spawns.advance_pool()
	var roster := spawns.encounter(SKYSCRAPERS.room(false), 1)
	if not _expect(spawns._pick_list == [&"starter", &"exploder"] and route._seed == 113388
		and roster.size() == 3 and roster[0].at == Vector2(2200, -600) and roster[1].at == Vector2(-100, -1300)
		and roster[2].kind == &"revolutionBoss" and Rect2(2800, -2200, 200, 200).has_point(roster[2].at),
		"Seed 59 reproduces the source pool, normal spots and boss. Its small spots are empty at difficulty 2"):
		return false

	route = ROUTE.new("1", 0.12)
	spawns = SPAWNS.new()
	spawns.reset_spawn_order(route, RULES.defaults())
	if not _expect(route._seed == 199558, "Seed 1 reproduces the source shuffle on a fresh page"):
		return false
	# 选枪在同一个种子状态上抽两次，随后镜像关按新的点位顺序加载。
	route.random_choice_index(12)
	route.random_choice_index(11)
	spawns.advance_pool()
	roster = spawns.encounter(SKYSCRAPERS.room(true), 1)
	if not _expect(spawns._pick_list == [&"starter", &"shooter"] and route._seed == 174844
		and roster.size() == 4 and roster[0].at == Vector2(-1700, -1300)
		and roster[1].at == Vector2(-850, -1300) and roster[2].at == Vector2(-2200, -600)
		and roster[3].kind == &"shieldingBoss" and Rect2(-3000, -2200, 200, 200).has_point(roster[3].at),
		"Two earlier weapon draws change the source spawn order, and positions reflect with the map"):
		return false

	var harder := RULES.defaults()
	harder.append(&"isSecondBoss")
	var seed_before := route._seed
	spawns.set_options(harder)
	if not _expect(route._seed == seed_before and spawns._pick_list == [&"starter", &"shooter"],
		"Changing the boss count preserves the previously shuffled tier order"):
		return false
	spawns.reset_spawn_order(ROUTE.new("1", 0.12), harder)
	spawns.advance_pool()
	roster = spawns.encounter(SKYSCRAPERS.room(true), 1)
	return _expect(roster[-2].kind != roster[-1].kind and roster[-1].at == Vector2(-4000, -1825),
		"The second boss advances the same tier and keeps its exact mirror position")


func _check_encounter_and_death() -> bool:
	var game := SCENE.instantiate() as GAME
	game._settings_path = "user://campaign-enemies-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(game)
	game._start_campaign("59")
	seed(0)
	game._advance_campaign()
	var room := game._field_training
	if not _expect(game._room.title == "skyscrapers" and room.enemies.size() == 3 and room.enemies[2].is_boss,
		"The real transition instantiates the available enemies at the source points"):
		return false
	var exploder := room.enemies[0] as EXPLODER
	if not _expect(exploder != null and exploder.position == Vector2(2200, -600),
		"The sampled Exploder spawns at the exact unmirrored source position"):
		return false
	if not _expect(room.research_orbs.size() == 1 and game._room.encounter.any(func(entry: Dictionary) -> bool:
		return entry.at == room.research_orbs[0].position), "A selected encounter point gets the research orb"):
		return false
	var hit_at := game._player.position
	exploder.hit_by_projectile(sqrt(exploder.mass) * 0.25, hit_at, false)
	if not _expect(is_equal_approx(exploder.health, 0.75), "The default Tier 1 projectile factor is one"):
		return false
	var other := room.enemies[1]
	other.configure_campaign(1, 1, RULES.damage_done([&"isDoubleDamageTaken", &"isMobTier23"]), false, 1.0)
	other.hit_by_projectile(sqrt(other.mass) * 0.25, hit_at, false)
	if not _expect(is_equal_approx(other.health, 0.5), "Removing the half-damage option doubles damage to the same Tier 1 body"):
		return false
	room.player_health = 0.8
	var contact := clampf(0.025 * sqrt(exploder.mass), 0.05, 0.3) * 0.7
	var blast := clampf(0.03 * sqrt(2.5 * exploder.mass), 0.01, 0.4) * 0.7
	var blocks_before: int = room._blocks.size()
	exploder.position = Vector2(350, -65)
	exploder.freeze = true
	game._player.respawn(Vector2(225, -72))
	await physics_frame
	Input.action_press(&"walk_right")
	for _tick in 120:
		await physics_frame
		if not is_instance_valid(exploder) or exploder.health < 0.01:
			break
	Input.action_release(&"walk_right")
	if not _expect(is_equal_approx(room.player_health, 0.8 - contact),
		"Real contact applies the Tier 1 impact before the blast. Health: %f, expected %f, player: %s" %
		[room.player_health, 0.8 - contact, game._player.position]):
		return false
	for _tick in 4:
		await physics_frame
	if not _expect(not is_instance_valid(exploder) and room._blocks.size() == blocks_before
		and is_equal_approx(room.player_health, 0.8 - contact - blast), "Self-destruction adds delayed damage and leaves no body"):
		return false
	room.player_health = -0.01
	await physics_frame
	await physics_frame
	if not _expect(paused and game._campaign_death_age >= 0.0 and room.player_health == 0.0,
		"A fatal injury freezes campaign physics before a level can advance"):
		return false
	for _tick in 310:
		await process_frame
		if game._title.visible:
			break
	return _expect(game._title.visible and game._run_route == null and not paused, "Death returns to the title")


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
