extends RigidBody2D

const COLOR := Color("#00eebb")
const WORLD_GRAVITY := 2400.0
const ORB_LAYER := 64
enum Kind { HEAL, AMMO, WEAPON, RESEARCH, DIFFICULTY, FIELD, TECH }
const TINTS := {
	Kind.HEAL: COLOR, Kind.AMMO: Color("#446677"),
	Kind.WEAPON: Color("#2266aa"), Kind.RESEARCH: Color("#ff77bb"), Kind.DIFFICULTY: Color.BLACK,
	Kind.FIELD: Color("#00ccff"), Kind.TECH: Color("#958aff"),
}

var kind: Kind
var radius := 0.0
var age := 0
var _relocation := Vector2.INF


func setup(type: Kind, at: Vector2, size: float, launch := Vector2.ZERO) -> void:
	kind = type
	position = at
	radius = size
	mass = 3.0 * radius ** 2 * 0.001
	gravity_scale = WORLD_GRAVITY / float(ProjectSettings.get_setting("physics/2d/default_gravity"))
	linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	linear_damp = 1.8
	linear_velocity = launch
	lock_rotation = true
	collision_layer = ORB_LAYER
	collision_mask = 1 | ORB_LAYER
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var material := PhysicsMaterial.new()
	material.bounce = 0.85
	physics_material_override = material
	var shape := ConvexPolygonShape2D.new()
	var points := PackedVector2Array()
	for side in 12:
		points.append(Vector2.from_angle(TAU * (side + 0.5) / 12.0) * radius)
	shape.points = points
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)


# 原版吸取会取消当步重力并降低已有速度，使球沿力场方向靠近角色。
func pull(offset: Vector2, distance: float) -> void:
	linear_velocity *= 0.11
	apply_central_force((offset * (40000.0 / distance) - Vector2(0.0, WORLD_GRAVITY)) * mass)


# 将卡在管道里的球移出。物理引擎在下一步更新位置并保留速度。
func relocate(at: Vector2) -> void:
	_relocation = at
	sleeping = false


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if _relocation != Vector2.INF:
		state.transform.origin = _relocation
		_relocation = Vector2.INF


func _draw() -> void:
	var alpha := 0.4 * sin(age * 0.15) + 0.6
	draw_circle(Vector2.ZERO, minf(float(age), radius), Color(TINTS[kind], alpha), true, -1.0, true)
