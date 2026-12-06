extends SceneTree

const DIFFICULTY := preload("res://game/campaign/difficulty_options.gd")
const EXPECTED_KEYS: Array[StringName] = [
	&"isHalfDamage", &"isDoubleDamageTaken", &"isMobTier23", &"isSecondBoss",
	&"isMobTier4", &"isDoubleMobs", &"isNextTierMobs", &"isFasterMobs",
	&"isFewerAmmoHeal", &"isLateEquipment", &"isFewerResearch", &"isFewerTech",
	&"isConstraint", &"isStrongerConstraints", &"isExtraHalfDamage", &"isExtraDoubleDamageTaken",
]
const EXPECTED_WEIGHTS := {
	&"isHalfDamage": 0.5, &"isDoubleDamageTaken": 0.5, &"isSecondBoss": 1.0, &"isMobTier4": 1.0,
	&"isFewerAmmoHeal": 0.5, &"isLateEquipment": 0.5, &"isFewerTech": 0.5,
	&"isConstraint": 0.5, &"isStrongerConstraints": 0.5,
}


func _initialize() -> void:
	_run()


func _run() -> void:
	var keys: Array[StringName] = []
	var required_count := 0
	for option: Dictionary in DIFFICULTY.OPTIONS:
		keys.append(option.key)
		required_count += int(option.get("required", false))
	if not _expect(keys == EXPECTED_KEYS and required_count == 4,
		"The difficulty model retains the original 16 option keys and four required options"):
		return
	if not _expect(DIFFICULTY.defaults() == [&"isHalfDamage", &"isDoubleDamageTaken", &"isMobTier23"]
		and DIFFICULTY.mode(DIFFICULTY.defaults()) == 2.0,
		"The default selection matches legacy difficulty mode 2"):
		return
	var complete := DIFFICULTY.normalize([&"isHalfDamage", &"isDoubleDamageTaken", &"isMobTier23", &"isSecondBoss"])
	for key: StringName in complete:
		if not _expect(DIFFICULTY.is_allowed(key, DIFFICULTY.defaults()),
			"Required option %s remains selectable before the other required options" % key):
			return
	for key: StringName in complete:
		var without_required: Array[StringName] = complete.duplicate()
		without_required.erase(key)
		if not _expect(not DIFFICULTY.is_allowed(&"isMobTier4", without_required),
			"Optional options stay locked while required option %s is missing" % key):
			return
	for key: StringName in [&"isMobTier4", &"isDoubleMobs", &"isNextTierMobs", &"isFasterMobs",
		&"isFewerAmmoHeal", &"isLateEquipment", &"isFewerResearch", &"isFewerTech", &"isConstraint",
		&"isStrongerConstraints", &"isExtraHalfDamage", &"isExtraDoubleDamageTaken"]:
		if not _expect(not DIFFICULTY.is_allowed(key, DIFFICULTY.defaults()),
			"Optional option %s stays locked until every required option is selected" % key):
			return
	for key: StringName in [&"isMobTier4", &"isDoubleMobs", &"isNextTierMobs", &"isFasterMobs",
		&"isFewerAmmoHeal", &"isLateEquipment", &"isFewerResearch", &"isFewerTech", &"isConstraint",
		&"isExtraHalfDamage", &"isExtraDoubleDamageTaken"]:
		if not _expect(DIFFICULTY.is_allowed(key, complete),
			"Optional option %s unlocks after every required option is selected" % key):
			return
	if not _expect(not DIFFICULTY.is_allowed(&"unknown", complete), "Unknown options are unavailable"):
		return
	var constraint_selected := complete.duplicate()
	constraint_selected.append(&"isConstraint")
	constraint_selected.append(&"isStrongerConstraints")
	if not _expect(DIFFICULTY.normalize(constraint_selected).has(&"isStrongerConstraints"),
		"Stronger constraints unlock when random constraints are enabled"):
		return
	constraint_selected.erase(&"isConstraint")
	if not _expect(not DIFFICULTY.normalize(constraint_selected).has(&"isStrongerConstraints"),
		"Stronger constraints are removed when their prerequisite is disabled"):
		return
	var extra_damage: Array[StringName] = complete.duplicate()
	extra_damage.append(&"isExtraHalfDamage")
	var extra_damage_taken: Array[StringName] = complete.duplicate()
	extra_damage_taken.append(&"isExtraDoubleDamageTaken")
	var locked_damage: Array[StringName] = DIFFICULTY.defaults().duplicate()
	locked_damage.append(&"isExtraHalfDamage")
	locked_damage.append(&"isExtraDoubleDamageTaken")
	if not _expect(DIFFICULTY.mode(complete) == 3.0, "The four required selections produce mode 3"):
		return
	for option: Dictionary in DIFFICULTY.OPTIONS:
		var expected_weight: float = EXPECTED_WEIGHTS.get(option.key, 0.0)
		if not _expect(option.get("weight", 0.0) == expected_weight,
			"Option %s has its original difficulty weight" % option.key):
			return
	if not _expect(DIFFICULTY.damage_done(DIFFICULTY.defaults()) == 1.0
		and DIFFICULTY.damage_taken(DIFFICULTY.defaults()) == 1.0
		and DIFFICULTY.damage_done(extra_damage) == 0.5
		and DIFFICULTY.damage_taken(extra_damage_taken) == 2.0
		and DIFFICULTY.mode(locked_damage) == 2.0
		and DIFFICULTY.damage_done(locked_damage) == 1.0
		and DIFFICULTY.damage_taken(locked_damage) == 1.0,
		"Difficulty and player damage multipliers match the original formulas"):
		return
	print("Difficulty options passed: order, required selection, prerequisites, difficulty scale and damage multipliers.")
	quit()


func _expect(condition: bool, description: String) -> bool:
	if not condition:
		push_error(description)
		quit(1)
	return condition
