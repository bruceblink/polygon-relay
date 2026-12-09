extends RefCounted

const ROUTE := preload("res://game/campaign/run_route.gd")
const RULES := preload("res://game/campaign/difficulty_options.gd")
const MOB_TIERS := [
	[&"starter"],
	[&"slasher", &"hopper", &"flutter", &"shooter", &"grower", &"grenadier", &"laser", &"beamer",
		&"launcher", &"exploder", &"pitcher"],
	[&"slasher2", &"hopperBaby", &"stabber", &"springer", &"striker", &"dodger", &"spinner", &"sucker",
		&"pulsar", &"focuser", &"spawner"],
	[&"slasher3", &"hopMother", &"stinger", &"sniper", &"sneaker", &"slicer", &"ghoster", &"laserLayer",
		&"launcherOne", &"freezer", &"pitcher3"],
	[&"slasher4", &"hopsploder", &"stingWinger", &"sneakyStriker", &"bigSucker", &"quadLaser",
		&"launchPusher", &"slasher5", &"mortar", &"pitcher4"],
]
const BOSS_TIERS := [
	[],
	[&"snakeBoss", &"dragonFlyBoss", &"slashBoss", &"revolutionBoss", &"streamBoss", &"launcherBoss",
		&"grenadierBoss", &"shooterBoss", &"orbitalBoss", &"spiderBoss", &"shieldingBoss", &"hydraBoss",
		&"centipedeBoss", &"roundwormBoss", &"tubeWormBoss", &"jellyBoss", &"stentorBoss"],
	[&"powerUpBossBaby", &"sneakBoss", &"blockBoss", &"laserTargetingBoss", &"blinkBoss", &"pulsarBoss",
		&"spawnerBossCulture", &"growBossCulture", &"spiderBoss2", &"tendrilBoss", &"hydraBoss2",
		&"caterpillarBoss", &"mayflyBoss", &"jellyBoss2", &"floodFillBoss"],
	[&"powerUpBoss", &"laserLayerBoss", &"historyBoss", &"beetleBoss", &"snakeSpitBoss", &"mantisBoss",
		&"laserBombingBoss", &"cellBossCulture", &"bomberBoss", &"timeSkipBoss", &"conductorBoss",
		&"spiderBoss3", &"tendrilBoss3", &"larvaBoss", &"stentorBoss3"],
	[&"stagBeetleBoss", &"kingSnakeBoss", &"iceBlockBoss", &"fabricatorBoss", &"pentaLaserBoss",
		&"defendingBoss", &"quasarBoss", &"spiderBoss4", &"roundwormBoss4", &"jellyBoss4"],
]
# 原版 randomGroup 的独立敌群候选表；不把缺失敌种替换为已实现敌种。
const GROUP_TIERS := [
	[&"starter"],
	[&"laser", &"pitcher", &"beamer", &"shooter", &"launcher", &"grenadier"],
	[&"focuser", &"pulsar", &"pitcher", &"shooter", &"launcher", &"grenadier"],
	[&"launcherOne", &"sniper", &"laserLayer", &"freezer", &"pulsar", &"pitcher3"],
	[&"launcherOne", &"sniper", &"laserLayer", &"quadLaser", &"launchPusher", &"mortar", &"freezer", &"pitcher4"],
]
const STANDARD_DEPTHS := [0, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4]
const TIER_FOUR_DEPTHS := [1, 1, 1, 2, 2, 2, 3, 3, 3, 4, 4, 4, 4, 4]
const LOW_DEPTHS := [1, 1, 1, 1, 1, 1, 1, 2, 2, 2, 2, 2, 2, 2]

var _mob_tiers: Array = MOB_TIERS.duplicate(true)
var _boss_tiers: Array = BOSS_TIERS.duplicate(true)
var _boss_next := PackedInt32Array([0, 0, 0, 0, 0])
var _route: ROUTE
var _options: Array[StringName] = []
var _difficulty_mode := 1.0
var _depth_tiers: Array = []
var _mob_order: Array[StringName] = []
var _pick_list: Array[StringName] = []
var _mob_next := 0


# 原版在路线生成后、武器草案前洗牌。重开会继续使用当前页面上已洗过的列表。
func reset_spawn_order(route: ROUTE, options: Array[StringName]) -> void:
	_route = route
	set_options(options)
	for tier in range(1, 5):
		_route.shuffle(_mob_tiers[tier])
		_route.shuffle(_boss_tiers[tier])
	_depth_tiers = LOW_DEPTHS if &"isMobTier23" not in options else (
		TIER_FOUR_DEPTHS if &"isMobTier4" in options else STANDARD_DEPTHS)
	_mob_order.clear()
	for index in _depth_tiers.size():
		var variants: Array = _mob_tiers[_depth_tiers[index]]
		_mob_order.append(variants[index % variants.size()])
	_pick_list.assign([&"starter", &"starter"])
	_mob_next = 0
	advance_pool()


func set_options(options: Array[StringName]) -> void:
	_options = options.duplicate()
	_difficulty_mode = RULES.mode(_options)


func advance_pool() -> void:
	_pick_list.pop_front()
	_pick_list.append(_mob_order[_mob_next % _mob_order.size()])
	_mob_next += 1


# 点位洗牌使用路线种子。点位内敌种、小怪数量和偏移沿用独立随机数。
func ordinary_encounter(candidates: Array, depth: int, live_count: int = 0) -> Array[Dictionary]:
	var roster: Array[Dictionary] = []
	var spots: Array = candidates.duplicate()
	_route.shuffle(spots)
	var small_limit := _difficulty_mode * depth * 0.2
	var spot_limit := 2 if _difficulty_mode == 1.0 else ceili(5.0 * log(float(depth + 1)))
	spot_limit = maxi(0, spot_limit - live_count)
	if &"isDoubleMobs" in _options:
		spot_limit *= 2
	for spot: Vector3 in spots.slice(0, spot_limit):
		var at := Vector2(spot.x, spot.y)
		if spot.z == 0.0:
			roster.append({"kind": _pick_list.pick_random(), "at": at, "radius": 0.0})
			continue
		var count := clampi(roundi(randf() * small_limit), 0, 4)
		var radius := 16.0 + ceilf(randf() * 15.0)
		for index in count:
			var offset := Vector2(index * radius * 2.5 + roundf(randf_range(-10.0, 10.0)), roundf(randf_range(-10.0, 10.0)))
			roster.append({"kind": _pick_list.pick_random(), "at": at + offset, "radius": radius})

	return roster


func encounter(room: Dictionary, depth: int) -> Array[Dictionary]:
	var roster := ordinary_encounter(room.get("mob_spots", []), depth)
	var tier: int = _depth_tiers[mini(depth, _depth_tiers.size() - 1)]
	if room.has("boss_spots"):
		var boss_at: Vector2 = room.boss_spots.pick_random()
		var choices: Array = room.boss_choices[2 if depth > 7 else (1 if depth > 3 else 0)]
		var fights_boss := _difficulty_mode > 1.0 or depth > 1
		if fights_boss:
			roster.append({"kind": choices.pick_random(), "at": boss_at, "radius": 0.0})
		else:
			roster.append({"kind": &"bossReward", "at": boss_at, "radius": 0.0})
		var second: StringName = room.second_boss_choices.pick_random()
		if fights_boss and &"isSecondBoss" in _options:
			roster.append({"kind": second, "at": room.second_boss, "radius": 0.0})
	elif room.has("laser_boss_areas"):
		if _difficulty_mode > 1.0 or depth > 1:
			if randf() < 0.25:
				roster.append(_next_boss(room.boss_point, tier))
			else:
				# 原版每个候选点独立抽样，剩余概率落到最后一个点。
				var index := 0 if randf() < 0.25 else (1 if randf() < 0.33 else (2 if randf() < 0.5 else 3))
				var area: Rect2 = room.laser_boss_areas[index]
				roster.append({"kind": &"laserBoss", "at": area.position + Vector2(randf(), randf()) * area.size, "radius": 0.0})
			if &"isSecondBoss" in _options:
				roster.append(_next_boss(room.second_boss, tier))
		else:
			roster.append({"kind": &"bossReward", "at": room.boss_point, "radius": 0.0})
	elif _difficulty_mode > 1.0 or depth > 1:
		var boss_area: Rect2 = room.boss_area
		var boss_at := boss_area.position + Vector2(randf() * boss_area.size.x, randf() * boss_area.size.y)
		roster.append(_next_boss(boss_at, tier))
		if &"isSecondBoss" in _options:
			roster.append(_next_boss(room.second_boss, tier))
	if room.direction < 0.0:
		for entry in roster:
			entry.at = Vector2(-entry.at.x, entry.at.y)
	return roster


func _next_boss(at: Vector2, tier: int) -> Dictionary:
	var variants: Array = _boss_tiers[tier]
	var kind: StringName = variants[_boss_next[tier]]
	_boss_next[tier] = (_boss_next[tier] + 1) % variants.size()
	return {"kind": kind, "at": at, "radius": 0.0}


# 独立延迟触发不推进关卡敌种池；只在真正触发时消耗原路线种子或首领索引。
func extra_mob(at: Vector2, radius: float) -> Array[Dictionary]:
	return [{"kind": _pick_list.pick_random(), "at": at, "radius": radius}]


func deferred_boss(at: Vector2, depth: int) -> Dictionary:
	if _difficulty_mode <= 1.0 and depth <= 1:
		return {"kind": &"bossReward", "at": at, "radius": 0.0}
	return _next_boss(at, maxi(1, int(_depth_tiers[mini(depth, _depth_tiers.size() - 1)])))


func group_encounter(at: Vector2, depth: int, live_total: int, chance: float = 1.0) -> Array[Dictionary]:
	var roster: Array[Dictionary] = []
	var difficulty := depth * _difficulty_mode
	var max_mobs := 2.0 if _difficulty_mode == 1.0 else 5.0 * log(float(depth + 1))
	# 原版即使 chance=0 也保留 0.35*depth 的概率；Infinity 不受数量门禁。
	if not is_inf(chance):
		var allowed := randf() < chance + 0.35 * depth and live_total < max_mobs
		if not allowed or difficulty <= 2.0:
			return roster
	var tier: int = _depth_tiers[mini(depth, _depth_tiers.size() - 1)]
	var kind: StringName = GROUP_TIERS[tier].pick_random()
	var circular := randf() < 0.55
	var nodes := mini(8, 2 + ceili(randf() * (difficulty + 2.0))) if circular \
		else mini(8, 3 + ceili(randf() * difficulty + 2.0))
	var radius := float(ceili(randf() * 10.0) + (18 if circular else 17))
	var spacing := float(ceili(randf() * (100.0 if circular else 80.0)) + (70 if circular else 30))
	for i in range(nodes):
		var angle := TAU * i / nodes
		var offset := Vector2(sin(angle), cos(angle)) * spacing if circular \
			else Vector2(i * (radius + spacing), 0)
		roster.append({"kind": kind, "at": at + offset, "radius": radius})
	return roster


func themed_hop_encounter(spots: Array[Vector3], bullets: Array[Vector2], boss: Vector2,
	depth: int) -> Array[Dictionary]:
	var roster: Array[Dictionary] = []
	if _difficulty_mode > 1.0 or depth > 1:
		roster.append({"kind": &"hopMotherBoss", "at": boss, "radius": 0.0})
	else:
		roster.append({"kind": &"bossReward", "at": Vector2(2800, -1400), "radius": 0.0})
	for at: Vector2 in bullets:
		roster.append({"kind": &"hopBullet", "at": at, "radius": 0.0})
	var base_tier := maxi(1, int(_depth_tiers[mini(depth, _depth_tiers.size() - 1)]))
	for spot: Vector3 in spots:
		var tier := mini(4, base_tier + int(spot.z))
		var variants: Array = MOB_TIERS[tier].filter(func(kind: StringName) -> bool: return "hop" in String(kind))
		assert(not variants.is_empty())
		roster.append({"kind": variants.pick_random(), "at": Vector2(spot.x, spot.y), "radius": 0.0})
	return roster
