extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const FIRE := 8

var _game: GAME


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(7631)
	_game = SCENE.instantiate() as GAME
	root.add_child(_game)
	_game._title.training_requested.emit(FIRE)
	var lesson := _game._field_training
	if not _expect(lesson.enemies.size() == 2 and lesson.block == null and lesson.door.position.y == -30.0
		and lesson.player_health == 0.25
		and lesson.weapon_orb.position == Vector2(1300, -1500) and lesson.weapons.gun == &"",
		"Fire starts with a falling gun orb, two starters, and no reusable block or equipped weapon"):
		return
	if not await _collect_gun_orb():
		return
	var first_choices := lesson.weapon_choices.duplicate()
	var frozen_position := lesson.enemies[0].position
	await _ticks(15)
	if not _expect(first_choices.size() == 2 and first_choices[0] != first_choices[1]
		and lesson.enemies[0].position == frozen_position and _game._field_instruction == 1,
		"The draft pauses mobs and offers two distinct guns"):
		return
	var cancel := _game._gun_cards.get_child(0).get_child(0) as Button
	cancel.pressed.emit()
	await _ticks(3)
	if not _expect(not paused and lesson.weapons.gun == &"" and lesson.weapon_orb != null
		and lesson.weapon_orb.position.y < -1900.0, "Cancel resumes play and a replacement gun orb falls through the tunnel"):
		return
	if not await _collect_gun_orb():
		return
	var selected: StringName = lesson.weapon_choices[0]
	if lesson.weapon_choices.has(&"nail gun"):
		selected = &"nail gun"
	elif selected == &"wave":
		selected = lesson.weapon_choices[1]
	var cards := _game._gun_cards.get_child(1) as HBoxContainer
	var chosen := cards.get_child(lesson.weapon_choices.find(selected)) as Button
	chosen.pressed.emit()
	await _ticks(9)
	var ammo_before := lesson.weapons.ammo
	if not _expect(not paused and lesson.weapons.gun == selected and ammo_before > 0 and _game._field_instruction == 2,
		"A selected gun equips with a fresh magazine, and shooting becomes the next instruction"):
		return
	if not await _check_ammo_refill():
		return
	ammo_before = lesson.weapons.ammo

	# 固定敌人的物理起点，后续伤害和残骸仍由真实碰撞产生。
	var player := _game._player
	player.respawn(Vector2(970, -24))
	await _ticks(14)
	var enemy := lesson.enemies[0]
	enemy.position = player.look_origin() + Vector2(140.0, 0.0)
	enemy.linear_velocity = Vector2.ZERO
	Input.action_press(&"fire_gun")
	Input.action_press(&"field")
	for _tick in 14:
		await _aim_at(enemy.position)
	if not _expect(lesson.weapons.ammo == ammo_before and lesson.weapons.projectiles.is_empty(),
		"Default field suppresses firing"):
		return
	Input.action_release(&"field")
	for _tick in 210:
		if lesson.enemies.size() < 2:
			break
		await _aim_at(enemy.position + enemy.linear_velocity * 0.065)
	Input.action_release(&"fire_gun")
	if not _expect(lesson.enemies.size() < 2 and lesson.weapons.ammo < ammo_before
		and lesson._blocks.size() > 0 and _game._field_instruction == 3,
		"Fired projectiles expend ammo, kill a starter, and leave a movable remnant"):
		return

	# 将同一残骸放入按钮的测试区域，再以正常移动抵达出口。
	var remnant := lesson._blocks[0]
	remnant.position = Vector2(460.0, -50.0)
	remnant.linear_velocity = Vector2.ZERO
	await _ticks(100)
	if not _expect(lesson.block_on_button and lesson.door.position.y == -215.0 and _game._field_instruction == 4,
		"An enemy remnant presses the button and raises the door 185 units"):
		return
	Input.action_press(&"walk_right")
	for _tick in 100:
		if player.position.x >= 1280.0:
			break
		await physics_frame
	Input.action_press(&"jump")
	await _ticks(9)
	Input.action_release(&"jump")
	for _tick in 430:
		if _game._room_index != FIRE:
			break
		await physics_frame
	Input.action_release(&"walk_right")
	if not _expect(_game._room_index == 9 and _game._field_training.weapons.gun == &"nail gun"
		and _game._field_training.weapons.ammo == 0, "Fire charges its lowered exit and enters NailGun with the reset weapon"):
		return
	print("Fire passed: pickup, paused draft, cancel/replacement, ammo refill, weapon fire, enemy remnant, button and exit.")
	quit()


func _collect_gun_orb() -> bool:
	var lesson := _game._field_training
	var player := _game._player
	player.respawn(Vector2(1300.0, -23.0))
	Input.action_press(&"field")
	for _tick in 320:
		if _game._gun_draft.visible:
			break
		await _aim_at(lesson.weapon_orb.position)
	Input.action_release(&"field")
	return _expect(_game._gun_draft.visible, "Player collects a falling gun orb by aiming the field up the tunnel")


func _check_ammo_refill() -> bool:
	var lesson := _game._field_training
	lesson.weapons.ammo = 0
	_game._player.respawn(Vector2(1300.0, -23.0))
	await _ticks(3)
	if not _expect(lesson.ammo_orbs.size() == 1 and lesson.ammo_orbs[0].radius == 17.0,
		"Empty ammo calls in one ammo orb through the tunnel"):
		return false
	Input.action_press(&"field")
	for _tick in 320:
		if lesson.ammo_orbs.is_empty():
			break
		await _aim_at(lesson.ammo_orbs[0].position)
	Input.action_release(&"field")
	return _expect(lesson.ammo_orbs.is_empty() and lesson.weapons.ammo > 0 and not _game._gun_draft.visible,
		"Picking up incoming ammo refills the selected gun without showing another draft")


func _aim_at(world_position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_canvas_transform() * world_position
	root.push_input(event, true)
	await physics_frame


func _ticks(count: int) -> void:
	for _tick in count:
		await physics_frame


func _expect(condition: bool, description: String) -> bool:
	if not condition:
		push_error(description)
		quit(1)
	return condition
