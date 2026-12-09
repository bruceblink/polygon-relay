extends RefCounted

# Labs 的独立遭遇生命周期。不推进路线或重复抽取敌种池。
# 正式关卡聚合器在进入、每步和实际机关事件中调用；本文件不注册未完成地图。
const SPAWNS := preload("res://game/campaign/campaign_enemies.gd")
const ROOM := preload("res://game/levels/field_training.gd")
const PLAYER := preload("res://game/player/player.gd")
const TALL := preload("res://game/levels/campaign/labs_tall_room.gd")
const STARTER := preload("res://game/combat/enemies/starter_enemy.gd")
const ENEMY_BULLET := preload("res://game/combat/projectiles/shooter_bullet.gd")
const ORB := preload("res://game/levels/objects/heal_orb.gd")

var _spawns: SPAWNS
var _room: ROOM
var _data: Dictionary
var _depth := 0
var _tick := 0
var _fired: Dictionary = {}
var requested: Array[Dictionary] = []
var unsupported: Array[Dictionary] = []


func setup(data: Dictionary, spawns: SPAWNS, room: ROOM, depth: int, tick: int) -> void:
	_data = data
	_spawns = spawns
	_room = room
	_depth = depth
	_tick = tick


func begin() -> void:
	if not _once(&"initial"):
		return
	# 原版额外大怪先于末尾 randomMobFromArray 创建，参与普通敌人预算。
	_dispatch(_spawns.extra_mob(_data.empty_room.extra_mob, _data.empty_room.extra_radius))
	var spots: Array = _data.entrance.mob_spots + _data.empty_room.mob_spots
	_ordinary(spots)


func advance(player: PLAYER, tick: int) -> void:
	_tick = tick
	# 保留原版严格开区间；不能在区域边缘提前触发。
	var region: Rect2 = _data.exit_room.encounter_region
	var at := player.look_origin()
	if at.x > region.position.x and at.x < region.end.x and at.y > region.position.y and at.y < region.end.y:
		if _once(&"exit"):
			_ordinary(_data.exit_room.mob_spots)


func tall_activated(spec: Dictionary) -> void:
	if not _once(&"tall"):
		return
	if spec.variant == TALL.Kind.HOP:
		_dispatch(_spawns.themed_hop_encounter(spec.hop_spots, spec.hop_bullets, spec.boss, _depth))
		return
	_ordinary(spec.mob_spots)
	for at: Vector2 in spec.group_spots:
		_dispatch(_spawns.group_encounter(at, _depth, _room.enemies.size()))
	if spec.boss != Vector2.INF:
		_dispatch([_spawns.deferred_boss(spec.boss, _depth)])
	if spec.second_boss != Vector2.INF and &"isSecondBoss" in _spawns._options:
		_dispatch([_spawns.deferred_boss(spec.second_boss, _depth)])
		for x: float in [-30.0, 30.0]:
			_room._spawn_orb(ORB.Kind.AMMO, spec.second_boss + Vector2(x, 0), 17.0)


func reward_removed(spots: Array[Vector3], groups: Array[Vector3]) -> void:
	if not _once(&"reward"):
		return
	_ordinary(spots)
	for group: Vector3 in groups:
		_dispatch(_spawns.group_encounter(Vector2(group.x, group.y), _depth,
			_room.enemies.size(), INF if group.z == 1.0 else 0.0))


func _once(key: StringName) -> bool:
	if _fired.has(key):
		return false
	_fired[key] = true
	return true


func _ordinary(spots: Array) -> void:
	var live := 0
	for enemy: STARTER in _room.enemies:
		if is_instance_valid(enemy) and enemy.health >= 0.01 and not enemy.is_boss and not enemy.is_shield \
			and not enemy is ENEMY_BULLET:
			live += 1
	_dispatch(_spawns.ordinary_encounter(spots, _depth, live))


func _dispatch(roster: Array[Dictionary]) -> void:
	if roster.is_empty():
		return
	requested.append_array(roster.duplicate(true))
	unsupported.append_array(_room.spawn_campaign_enemies(roster, _tick))
