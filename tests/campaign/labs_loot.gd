extends SceneTree

const DATA := preload("res://game/levels/campaign/labs_loot_room.gd")
const FIELD := preload("res://game/levels/campaign/labs_loot_field.gd")
const PLAYER := preload("res://game/player/player.gd")
const ROOM := preload("res://game/levels/field_training.gd")
const ORB := preload("res://game/levels/objects/heal_orb.gd")
const RULES := preload("res://game/campaign/difficulty_options.gd")

var _encounters := 0
var _emitted_spots: Array[Vector3] = []
var _emitted_groups: Array[Vector3] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for upper: bool in [false, true]:
		if not await _check_chamber(upper):
			quit(1)
			return
	print("Labs loot passed: both source chambers, actual floating tech orb, field boundaries, energy/drag/repulsion, immunity, pause-safe lifecycle and single deferred encounter event.")
	quit()


func _check_chamber(upper: bool) -> bool:
	var at := Vector2(2100, -1400)
	var shifted := DATA.build(at, upper)
	var spec := DATA.build(Vector2.ZERO, upper)
	if not _expect(shifted.reward_at == at + Vector2(998, -973 if upper else -333)
		and shifted.terrain.size() == (9 if upper else 10)
		and shifted.terrain_polygons.size() == (1 if upper else 0)
		and shifted.mob_spots.size() == 2 and shifted.group_spots.size() == 3
		and shifted.group_spots[0].z == 0.0 and shifted.group_spots[1].z == 0.0
		and shifted.group_spots[2].z == 1.0,
		"Both source chamber shapes preserve their reward and deferred encounter specifications"):
		return false
	for i in spec.terrain.size():
		var original: Rect2 = spec.terrain[i]
		if not _expect(shifted.terrain[i] == Rect2(original.position + at, original.size),
			"Every chamber rectangle follows the procedural room offset"):
			return false

	var rng := RandomNumberGenerator.new()
	rng.seed = 915
	var world := Node2D.new()
	root.add_child(world)
	var terrain := StaticBody2D.new()
	world.add_child(terrain)
	for rect: Rect2 in spec.terrain:
		var collision := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		collision.shape = shape
		collision.position = rect.get_center()
		terrain.add_child(collision)
	for points: PackedVector2Array in spec.terrain_polygons:
		var collision := CollisionPolygon2D.new()
		collision.polygon = points
		terrain.add_child(collision)
	var player := PLAYER.new()
	world.add_child(player)
	var room := ROOM.new()
	world.add_child(room)
	room.setup({}, terrain, player, 2)
	room.set_difficulty_options(RULES.defaults())
	room.spawn_campaign_enemies([], 600)
	room.player_health = 0.8
	room.field.energy = 0.5
	var control := FIELD.new()
	control.setup(spec, room, rng)
	world.add_child(control)
	control.encounter_ready.connect(_on_encounter)
	_encounters = 0
	_emitted_spots.clear()
	_emitted_groups.clear()
	var orb := control.reward
	player.respawn(Vector2(-1000, -1000))
	await physics_frame
	await physics_frame
	if not _expect(is_instance_valid(orb) and orb in room._power_ups
		and orb.kind == ORB.Kind.TECH and orb.radius == 42.0
		and orb.global_position == spec.reward_at and orb.freeze and orb.gravity_scale == 0.0,
		"The controller installs an actual floating source-size technology pickup"):
		return false
	# 原版范围以玩家观察点为准，不能用脚部位置近似。
	_place_view(player, orb.global_position + Vector2(301, 0))
	player.motion = Vector2(10, -5)
	control.advance(player, room)
	if not _expect(room.field.energy == 0.5 and player.motion == Vector2(10, -5)
		and control._electricity.size() == 7 and _encounters == 0,
		"Outside 300 units the orb draws electricity without draining or slowing the player"):
		return false
	_place_view(player, orb.global_position + Vector2(299, 0))
	player.motion = Vector2(10, -5)
	control.advance(player, room)
	if not _expect(is_equal_approx(room.field.energy, 0.49)
		and player.motion.is_equal_approx(Vector2(4.5, -4.9)) and room.player_health == 0.8,
		"Inside the source radius each step drains 0.01 energy and applies horizontal/vertical drag"):
		return false

	_place_view(player, orb.global_position + Vector2(100, 0))
	room.field.energy = 0.02
	player.motion = Vector2(10, 10)
	control.advance(player, room)
	if not _expect(is_equal_approx(room.field.energy, 0.01)
		and player.motion.is_equal_approx(Vector2(4.5, 9.8)),
		"The exact source threshold still uses the energy-drain branch"):
		return false
	for direction: float in [-1.0, 1.0]:
		_place_view(player, orb.global_position + Vector2(100.0 * direction, 0))
		room.field.energy = 0.019
		player.motion = Vector2(0, 2)
		control.advance(player, room)
		if not _expect(room.field.energy == 0.019
			and is_equal_approx(player.motion.x, FIELD.REPEL_ACCEL * direction)
			and player.motion.y == 2.0,
			"Low energy applies only an outward horizontal acceleration"):
			return false

	_place_view(player, orb.global_position + Vector2(100, 0))
	room.field.energy = 0.4
	room._hurt_cooldown = 1
	player.motion = Vector2(10, 10)
	control.advance(player, room)
	if not _expect(room.field.energy == 0.4 and player.motion == Vector2(10, 10),
		"Existing damage immunity prevents the energy and motion effects"):
		return false
	room._hurt_cooldown = 0
	player.respawn(Vector2(-1000, -1000))
	for _step in range(12):
		control.advance(player, room)
		await physics_frame
		var delta: Vector2 = orb.global_position - spec.reward_at
		if not _expect(delta.x >= 0.0 and delta.x <= 4.01 and delta.y >= 0.0 and delta.y <= 4.01,
			"The actual pickup stays within the source hovering jitter bounds"):
			return false
	var held_position := orb.global_position
	var previous_energy := room.field.energy
	await physics_frame
	await physics_frame
	if not _expect(orb.global_position == held_position and room.field.energy == previous_energy,
		"Without the explicit mechanism step the orb and field do not advance"):
		return false

	# 科技选择全局仍未实现。这里使用生产补给移除入口模拟实体消失，
	# 仅验证机关生命周期；不声称已经通过真实科技拾取或敌群生成验收。
	room._remove_opening_orb(orb)
	_place_view(player, held_position + Vector2(100, 0))
	player.motion = Vector2(3, 4)
	control.advance(player, room)
	if not _expect(control.reward == null and not control._field_visible and control._electricity.is_empty()
		and control.encounter_emitted and _encounters == 1
		and _emitted_spots == spec.mob_spots and _emitted_groups == spec.group_spots
		and room.field.energy == previous_energy and player.motion == Vector2(3, 4),
		"Actual reward removal stops the field and emits its exact deferred encounter payload once"):
		return false
	await physics_frame
	control.advance(player, room)
	control.advance(player, room)
	if not _expect(not is_instance_valid(orb) and _encounters == 1,
		"Repeated steps after reward removal cannot duplicate the encounter"):
		return false
	world.queue_free()
	await process_frame
	return true


func _place_view(player: PLAYER, at: Vector2) -> void:
	player.respawn(at + Vector2(0, 70.0 - PLAYER.BODY_OFFSET))


func _on_encounter(spots: Array[Vector3], groups: Array[Vector3]) -> void:
	_encounters += 1
	_emitted_spots.assign(spots)
	_emitted_groups.assign(groups)


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
