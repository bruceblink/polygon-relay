extends RefCounted

const OPTIONS := [
	{"key": &"isHalfDamage", "label": "0.5x damage", "required": true, "weight": 0.5},
	{"key": &"isDoubleDamageTaken", "label": "2x damage taken", "required": true, "weight": 0.5},
	{"key": &"isMobTier23", "label": "Tier 3 mobs", "required": true},
	{"key": &"isSecondBoss", "label": "2 bosses each level", "required": true, "weight": 1.0},
	{"key": &"isMobTier4", "label": "Tier 4 mobs", "weight": 1.0},
	{"key": &"isDoubleMobs", "label": "2x mobs"},
	{"key": &"isNextTierMobs", "label": "Next tier mob each level"},
	{"key": &"isFasterMobs", "label": "1.2x mob speed"},
	{"key": &"isFewerAmmoHeal", "label": "2 fewer heal and ammo orbs each level", "weight": 0.5},
	{"key": &"isLateEquipment", "label": "Gun and field orbs spawn later", "weight": 0.5},
	{"key": &"isFewerResearch", "label": "1 fewer research orb each level"},
	{"key": &"isFewerTech", "label": "4 fewer tech orbs spawn", "weight": 0.5},
	{"key": &"isConstraint", "label": "Random constraints", "weight": 0.5},
	{"key": &"isStrongerConstraints", "label": "Stronger constraints", "requires": &"isConstraint", "weight": 0.5},
	{"key": &"isExtraHalfDamage", "label": "0.5x damage"},
	{"key": &"isExtraDoubleDamageTaken", "label": "2x damage taken"},
]


static func defaults() -> Array[StringName]:
	return [&"isHalfDamage", &"isDoubleDamageTaken", &"isMobTier23"]


static func is_allowed(key: StringName, selected: Array[StringName]) -> bool:
	var option: Dictionary
	for candidate: Dictionary in OPTIONS:
		if candidate.key == key:
			option = candidate
			break
	if option.is_empty():
		return false
	if option.get("required", false):
		return true
	if option.has("requires") and option.requires not in selected:
		return false
	for base: Dictionary in OPTIONS:
		if base.get("required", false) and base.key not in selected:
			return false
	return true


# 按原版选项顺序保留有效选择。移除基础条件后，高级项会立即取消。
static func normalize(selected: Array[StringName]) -> Array[StringName]:
	var normalized: Array[StringName] = []
	for option: Dictionary in OPTIONS:
		if option.key in selected and is_allowed(option.key, selected):
			normalized.append(option.key)
	return normalized


static func mode(selected: Array[StringName]) -> float:
	var result := 1.0
	var normalized := normalize(selected)
	for option: Dictionary in OPTIONS:
		if option.key in normalized:
			result += option.get("weight", 0.0)
	return result


static func damage_done(selected: Array[StringName]) -> float:
	var normalized := normalize(selected)
	var result := 1.0 if &"isHalfDamage" in normalized else 2.0
	return result * (0.5 if &"isExtraHalfDamage" in normalized else 1.0)


static func damage_taken(selected: Array[StringName]) -> float:
	var normalized := normalize(selected)
	var result := 1.0 if &"isDoubleDamageTaken" in normalized else 0.5
	return result * (2.0 if &"isExtraDoubleDamageTaken" in normalized else 1.0)
