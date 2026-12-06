extends SceneTree

const GAME := preload("res://game/main.gd")
const SCENE := preload("res://game/main.tscn")
const SHIELD := preload("res://game/combat/enemies/mob_shield.gd")
const SHOOTER := preload("res://game/combat/enemies/shooter_enemy.gd")
const HOPPER := preload("res://game/combat/enemies/hopper_enemy.gd")
const BOSS := preload("res://game/combat/enemies/bosses/shielding_boss.gd")

var _game: GAME
var _shield: SHIELD
var _owner: SHOOTER


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_game = SCENE.instantiate()
	_game._settings_path = "user://mob-shield-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(_game)
	_game._start_campaign("1")
	_game._run_route.random_choice_index(12)
	_game._run_route.random_choice_index(11)
	seed(11)
	_game._advance_campaign()
	var room := _game._field_training
	for enemy in room.enemies:
		if enemy is BOSS:
			enemy.shield_period = INF
		elif enemy is SHIELD and enemy._target is SHOOTER:
			_shield = enemy
		elif enemy.is_shield:
			continue
		elif enemy is SHOOTER and enemy.shielded:
			_owner = enemy
		else:
			enemy.health = 0.0
			enemy.leaves_remnant = false
	var chance_matches := (is_equal_approx(SHIELD.spawn_chance(2.0, false), 0.03)
		and is_equal_approx(SHIELD.spawn_chance(2.0, true), 0.12)
		and is_equal_approx(SHIELD.spawn_chance(100.0, true), 0.8))
	var spawn_matches := (_shield != null and _owner != null and _shield.vertices.size() == 6
		and _shield.position == Vector2(-1700, -1300) and _shield.radius == _owner.radius + 30.0)
	if not _expect(chance_matches, "Source shield probability includes the constraint multiplier and cap") \
		or not _expect(spawn_matches, "The mirrored room and the independent roll create a centered six-sided shield"):
		quit(1)
		return
	_game._add_terrain_rectangle(Rect2(1100, 0, 1600, 60))
	_game._player.respawn(Vector2(1200, -73))
	_owner.position = Vector2(1500, -125)
	_shield.position = _owner.position
	_owner._vision_ticks = 8000
	_owner.rotation = PI
	_game._cursor = root.get_visible_rect().size * Vector2(0.80, 0.5)
	if not await _check_damage() or not await _check_field_and_owner_death():
		quit(1)
		return
	print("Mob shield passed: source spawn and reduction, attached motion, projectile and blast blocking, block and field interactions.")
	quit()


func _check_damage() -> bool:
	var room := _game._field_training
	var player := _game._player
	_owner.linear_velocity = Vector2(100, 0)
	for _tick in 20:
		await physics_frame
	if not _expect(_owner.position.x > 1515.0 and _owner.position.distance_to(_shield.position) < 2.0,
		"The shield follows the moving owner without preventing movement"):
		return false
	if not _expect(not _owner.hit_by_projectile(1.0, player.position) and _owner.health == 1.0,
		"A direct attack that hits the owner inside a shield does not damage it"):
		return false
	var hit := _owner.hit_by_block(1.0, Vector2(15, 0), Vector2(15, 0), player.position)
	const SOURCE_BLOCK_DAMAGE := 0.075 * 15.0 * 0.7
	if not _expect(is_equal_approx(hit, SOURCE_BLOCK_DAMAGE)
		and is_equal_approx(_owner.health, 1.0 - SOURCE_BLOCK_DAMAGE / sqrt(_owner.mass)) and _owner.stun_ticks == 0,
		"A physical block bypasses protection for 70 percent damage, without stun"):
		return false
	var owner_health := _owner.health
	var shield_health := _shield.health
	var range := 70.0
	var reduction := 0.073 * 0.5 * pow(0.2, 0.25)
	room.weapons._damage_blast_targets(_owner.position, range, true, room.enemies, player.position)
	var loss := 0.019 * range * 1.5 * 1.8 * reduction / sqrt(_shield.mass)
	if not _expect(is_equal_approx(_shield.health, shield_health - loss) and _owner.health == owner_health,
		"The grenade blunts against the shield with the source multiplier and ordering"):
		return false

	room.weapons.equip(&"nail gun")
	Input.action_press(&"fire_gun")
	for _tick in 185:
		await physics_frame
		if not is_instance_valid(_shield):
			break
	Input.action_release(&"fire_gun")
	if not _expect(not is_instance_valid(_shield) and not _owner.shielded and _owner.health == owner_health,
		"Actual nail collisions break the shield without damaging its owner on the same impact"):
		return false
	return _expect(_owner.hit_by_projectile(0.3, player.position) and _owner.health < owner_health,
		"After shield break the next direct attack damages the body")


func _check_field_and_owner_death() -> bool:
	var room := _game._field_training
	var player := _game._player
	_owner.health = 0.0
	_owner.leaves_remnant = false
	var hopper := HOPPER.new()
	hopper.setup(player.position + Vector2(135.0, -44.0), 32.0, 1)
	hopper.configure_campaign(1, 1, 1.0, false, 1.05)
	room.add_child(hopper)
	room.enemies.append(hopper)
	room._attach_campaign_shield(hopper, 1.0, false)
	var shield := room.enemies.front() as SHIELD
	await physics_frame
	hopper.linear_velocity = Vector2.ZERO
	player.motion = Vector2.ZERO
	var energy := room.field.energy
	room.field.advance(player.look_origin(), 0.0, true, [], room.enemies, player)
	if not _expect(is_equal_approx(energy - room.field.energy, 0.051) and shield.health == 1.0
		and hopper.linear_velocity.x > 0.0, "Field cost %f, shield health %f, hopper velocity %s, player %s, hopper %s" %
		[energy - room.field.energy, shield.health, hopper.linear_velocity, player.position, hopper.position]):
		return false
	hopper.leaves_remnant = false
	hopper.hit_by_block(5.0, Vector2(55, 0), Vector2(45, 0), player.position)
	var initial_blocks := room._blocks.size()
	for _tick in 4:
		await physics_frame
	return _expect(not is_instance_valid(hopper) and not is_instance_valid(shield) and room._blocks.size() == initial_blocks,
		"An owner killed through its shield removes the shield without a shield remnant")


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
