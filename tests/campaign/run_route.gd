extends SceneTree

const ROUTE := preload("res://game/campaign/run_route.gd")


func _initialize() -> void:
	# 期望值来自固定基准中的 populateLevels，使用 Node 运行原函数并固定独立分支随机数。
	var route := ROUTE.new("1", 0.12)
	if not _expect(route.prefers_mirrored_levels and _matches(route,
		"initial,skyscrapers,corridor,satellite,office,sewers,substructure,reactor,gravitron,towers,HVAC,interferometer,subway,final"),
		"Seed 1 matches the source route and enables mirroring"):
		return
	route = ROUTE.new("地形🧪", 0.4)
	if not _expect(not route.prefers_mirrored_levels and _matches(route,
		"initial,highrise,superstructure,lock,corridor,office,substructure,reactor,gravitron,warehouse,towers,factory,subway,final"),
		"UTF-16 seed units reproduce the source route and its factory branch"):
		return
	var two: Array[StringName] = [&"labs", &"warehouse"]
	route = ROUTE.new("n-gon", 0.8, _ban_except(two))
	if not _expect(_matches(route,
		"initial,warehouse,labs,warehouse,labs,warehouse,labs,reactor,warehouse,labs,warehouse,reservoir,subway,final"),
		"A two-level pool rotates a repeated boundary and then truncates to nine maps"):
		return
	route = ROUTE.new("n-gon", 0.1, _ban_except([&"labs"]))
	if not _expect(_matches(route,
		"initial,labs,labs,labs,labs,labs,labs,reactor,labs,labs,labs,interferometer,subway,final"),
		"A one-level pool repeats the only available map"):
		return
	route = ROUTE.new("n-gon", 0.25, _ban_except([&"labs"]), [&"stronghold", &"house"])
	if not _expect(not route.prefers_mirrored_levels and _matches(route,
		"initial,labs,stronghold,labs,stronghold,labs,stronghold,reactor,labs,stronghold,labs,interferometer,subway,final"),
		"Community progression disables the mirror draw and excludes training-only maps"):
		return
	var custom := ROUTE.new("1", 0.25, _ban_except([]), [&"myMap"], [&"myMap"])
	if not _expect(not custom.prefers_mirrored_levels and custom.levels.count(&"myMap") == 9,
		"An added local progression map is eligible and prevents mirroring"):
		return
	var fallback := ROUTE.new("n-gon", 0.5, _ban_except([]), [&"house"])
	if not _expect(_matches(fallback,
		"initial,refinery,testChamber,satellite,sewers,superstructure,labs,reactor,chute,gravitron,HVAC,factory,subway,final"),
		"An empty eligible pool restores the original built-in list"):
		return
	print("Run route passed: source seeds, UTF-16, mirror roll, special slots, pool repetition and fallback.")
	quit()


func _ban_except(allowed: Array[StringName]) -> Array[StringName]:
	var banned: Array[StringName] = []
	for name: StringName in ROUTE.BUILT_IN_LEVELS:
		if name not in allowed:
			banned.append(name)
	return banned


func _matches(route: ROUTE, expected: String) -> bool:
	return ",".join(route.levels) == expected


func _expect(condition: bool, description: String) -> bool:
	if not condition:
		push_error(description)
		quit(1)
	return condition
