extends RefCounted

const BUILT_IN_LEVELS := [
	&"labs", &"rooftops", &"skyscrapers", &"warehouse", &"highrise", &"office", &"aerie", &"satellite",
	&"sewers", &"testChamber", &"pavilion", &"lock", &"towers", &"flocculation", &"gravitron", &"substructure",
	&"corridor", &"furnace", &"superstructure", &"HVAC", &"chute", &"refinery",
]
const COMMUNITY_PROGRESSION_LEVELS := [
	&"stronghold", &"ngon", &"vats", &"perplex", &"dripp", &"vents", &"ballast", &"crossfire", &"coliseum",
	&"commandeer", &"downpour", &"LaunchSite", &"zenith", &"turbine",
]
const LATE_BRANCHES := [&"interferometer", &"factory", &"reservoir"]
const RANDOM_LEVEL_COUNT := 9

var levels: Array[StringName] = []
var prefers_mirrored_levels := false
var _seed := 0


# 使用存档和关卡池提供的名称。local_progression 已由本地关卡数据筛选并按注册顺序排列。
# branch_roll 独立于文本种子，取值区间为 [0, 1)。
func _init(seed_text: String, branch_roll: float, banned: Array[StringName] = [],
	added: Array[StringName] = [], local_progression: Array[StringName] = []) -> void:
	var pool: Array[StringName] = []
	for name: StringName in BUILT_IN_LEVELS:
		if name not in banned:
			pool.append(name)
	for name: StringName in COMMUNITY_PROGRESSION_LEVELS:
		if name in added:
			pool.append(name)
	for name in local_progression:
		if name in added:
			pool.append(name)
	if pool.is_empty():
		pool.assign(BUILT_IN_LEVELS)

	_seed = _hash_seed(seed_text)
	# 原版在包含非内置关卡时跳过抽样，后续的洗牌也会因此使用不同的随机序列。
	if pool.all(func(name: StringName) -> bool: return name in BUILT_IN_LEVELS):
		prefers_mirrored_levels = _next_random() < 0.5
	levels = _shuffled(pool)
	while levels.size() < RANDOM_LEVEL_COUNT:
		var cycle := _shuffled(pool)
		if cycle.size() > 1 and cycle.front() == levels.back():
			cycle.push_back(cycle.pop_front())
		levels.append_array(cycle)
	levels.resize(RANDOM_LEVEL_COUNT)
	levels.insert(6, &"reactor")
	levels.push_back(LATE_BRANCHES[floori(branch_roll * LATE_BRANCHES.size())])
	levels.push_front(&"initial")
	levels.append_array([&"subway", &"final"])


# JavaScript 对 UTF-16 单元做 32 位乘法，再按有符号整数取绝对值。
func _hash_seed(seed_text: String) -> int:
	var value := 9
	var units := seed_text.to_utf16_buffer()
	for offset in range(0, units.size(), 2):
		value = ((value ^ units.decode_u16(offset)) * 387420489) & 0xffffffff
	value ^= value >> 9
	if value >= 0x80000000:
		value -= 0x100000000
	return absi(value)


func _next_random() -> float:
	_seed = (_seed * 9301 + 49297) % 233280
	return float(_seed) / 233280.0


func random_choice_index(count: int) -> int:
	return floori(_next_random() * count)


func _shuffled(pool: Array[StringName]) -> Array[StringName]:
	var shuffled: Array[StringName] = pool.duplicate()
	shuffle(shuffled)
	return shuffled


# 地图、敌人与选枪共用原版的种子状态。洗牌仍会在最后一个位置抽样。
func shuffle(values: Array) -> void:
	for index in range(values.size() - 1, -1, -1):
		var other := random_choice_index(index + 1)
		var previous: Variant = values[index]
		values[index] = values[other]
		values[other] = previous
