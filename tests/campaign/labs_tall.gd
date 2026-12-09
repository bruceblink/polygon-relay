extends SceneTree

const DATA := preload("res://game/levels/campaign/labs_tall_room.gd")
const CONTROL := preload("res://game/levels/campaign/labs_tall_mechanisms.gd")
const PLAYER := preload("res://game/player/player.gd")
const ROOM := preload("res://game/levels/field_training.gd")

var _events := 0
var _payload: Dictionary


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for index in range(5):
		var variant := index if index < 3 else index - 1
		var style := 1 if index == 3 else 0
		if not await _check(variant,style):
			quit(1)
			return
	print("Labs tall rooms passed: four source templates, five concrete layouts, physical one-shot trigger, live terrain and wave geometry, conveyors, supplies and exact deferred encounter payload.")
	quit()


func _check(variant: int, style: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 906
	var spec := DATA.build(Vector2.ZERO,variant,rng,style)
	rng.seed = 906
	var shift := Vector2(2100,0)
	var shifted := DATA.build(shift,variant,rng,style)
	var counts := [[13,0,0],[15,0,0],[0,12,2],[0,11,6]]
	if not _expect([spec.activation_rects.size(),spec.activation_polygons.size(),spec.initial_polygons.size()] == counts[variant]
		and shifted.button == spec.button + shift and shifted.boss == spec.boss + shift,
		"Exact source template geometry counts and shifted coordinates: %s" % variant):
		return false
	if variant == DATA.Kind.MOVER:
		if not _expect(spec.belts.size() == 4 and spec.portals.size() == 2 and spec.blocks.size() == 3
			and spec.belts[0] == [Rect2(0,-2425,1000,50),8.0] and spec.belts[3][1] == -8.0
			and spec.portals[0].a == Vector2(125,-415) and spec.portals[1].mode == &"straight",
			"Source four belts and paired portal specifications"):
			return false
	elif variant == DATA.Kind.HOP:
		if not _expect(spec.ammo.size() == 3 and spec.hop_spots.size() == 8 and spec.hop_bullets.size() == 8
			and spec.hop_spots[0].z == 1.0 and spec.hop_spots[1].z == 0.0,
			"Source ammunition, hop tier offsets and bullet candidates"):
			return false
	elif variant == DATA.Kind.HEX_GRID:
		if not _expect(spec.mob_spots.size() == (6 if style == 0 else 8)
			and spec.group_spots.size() == 2,"Both source hex-grid encounter variants"):
			return false
	var world := Node2D.new()
	root.add_child(world)
	var terrain := StaticBody2D.new()
	world.add_child(terrain)
	_add_rect(terrain,Rect2(-100,0,2200,100))
	for points: PackedVector2Array in spec.initial_polygons:
		var polygon := CollisionPolygon2D.new()
		polygon.polygon = points
		terrain.add_child(polygon)
	var player := PLAYER.new()
	world.add_child(player)
	var room := ROOM.new()
	world.add_child(room)
	room.setup({"starting_gun": &"wave","block_cleanup_y": INF},terrain,player,2)
	var controller := CONTROL.new()
	controller.setup(terrain,spec)
	world.add_child(controller)
	controller.encounter_ready.connect(_on_encounter)
	_events = 0
	_payload = {}
	var before := terrain.get_child_count()
	var wave_before := room.weapons.wave_terrain.size()
	var sample: Vector2
	if not spec.activation_rects.is_empty():
		sample = spec.activation_rects[0].get_center()
	else:
		var points: PackedVector2Array = spec.activation_polygons[0]
		sample = Vector2.ZERO
		for point in points:
			sample += point
		sample /= points.size()
	player.respawn(Vector2(1000,-130))
	await physics_frame
	await physics_frame
	if not _expect(not controller.activated and not _hits(terrain,sample)
		and _events == 0 and controller.portals.is_empty() and room._blocks.is_empty() and room.ammo_orbs.is_empty(),
		"No future terrain or supply exists before contact"):
		return false
	for tick in range(60):
		await physics_frame
		player.advance(false,false,false,false,false)
		controller.advance(player,room,tick)
		if controller.activated:
			break
	if not _expect(controller.activated and player.grounded and _events == 1 and _payload == spec,
		"Actual player collision activates the source room exactly once: %s" % player.position):
		return false
	await physics_frame
	await physics_frame
	var added: int = spec.activation_rects.size() + spec.activation_polygons.size() + spec.belts.size()
	if not _expect(terrain.get_child_count() == before + added and _hits(terrain,sample)
		and room.weapons.wave_terrain.size() >= wave_before + added
		and room._blocks.size() == spec.blocks.size() and room.ammo_orbs.size() == spec.ammo.size()
		and controller.portals.size() == spec.portals.size(),
		"Activation installs actual colliders, wave terrain and source supplies"):
		return false
	# 再次触发不能添加地形或补给，也不能重复发出遭遇事件。
	player.respawn(Vector2(1000,-1000))
	controller.advance(player,room,100)
	player.respawn(Vector2(1000,-81.0))
	controller.advance(player,room,101)
	if not _expect(_events == 1 and terrain.get_child_count() == before + added,
		"One-shot button cannot create duplicate terrain"):
		return false
	if variant == DATA.Kind.MOVER:
		# 使用真实输送带碰撞面上的刚体，验证被动运输，不传送玩家。
		var block := room._spawn_block(Vector2(600,-2460),room._block_rectangle(Vector2(30,30)))
		player.respawn(Vector2(1000,-1000))
		var start := block.position.x
		for tick in range(35):
			await physics_frame
			controller.advance(player,room,110 + tick)
		if not _expect(block.position.x > start + 40 and controller.conveyors._belts.size() == 4,
			"An actual rigid body is transported on an activated fixed belt: %s" % block.position):
			return false
	world.queue_free()
	await process_frame
	return true


func _hits(terrain: StaticBody2D, at: Vector2) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(at,at + Vector2(0,3),1)
	ray.hit_from_inside = true
	return not terrain.get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func _on_encounter(spec: Dictionary) -> void:
	_events += 1
	_payload = spec


func _add_rect(parent: StaticBody2D, rect: Rect2) -> void:
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	collider.shape = shape
	collider.position = rect.get_center()
	parent.add_child(collider)


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
