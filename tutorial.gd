extends RefCounted

const CROUCH_INDEX := 1
const FIELD_ROOM_TERRAIN := [
	Rect2(10, -10, 100, 20), Rect2(-250, 50, 3500, 1750),
	Rect2(-200, 0, 950, 100), Rect2(1575, 0, 500, 100), Rect2(-250, -2800, 3500, 2200),
	Rect2(725, 12, 50, 25), Rect2(725, 25, 75, 25), Rect2(750, 38, 75, 25),
	Rect2(1525, 25, 75, 50), Rect2(1500, 38, 50, 25), Rect2(1550, 12, 50, 25),
	Rect2(1600, -400, 50, 225),
]
const FIELD_PUZZLE := {
	"block": Rect2(1025, -75, 50, 50), "respawn_block": Vector2(1050, -525),
	"door": Rect2(1612.5, -175, 25, 190),
}
const AMMO_TUNNEL := Rect2(1250, -2800, 100, 2200)
const AMMO_TUNNEL_ROOF := [Rect2(-150, -2800, 1400, 2200), Rect2(1350, -2800, 675, 2200)]
const GUN_ROOM_TERRAIN := [
	Rect2(10, -10, 100, 20), Rect2(-250, 50, 3500, 1750), Rect2(-200, 0, 950, 100),
	Rect2(1575, 0, 500, 100), Rect2(725, 12, 50, 25), Rect2(725, 25, 75, 25), Rect2(750, 38, 75, 25),
	Rect2(1525, 25, 75, 50), Rect2(1500, 38, 50, 25), Rect2(1550, 12, 50, 25),
	Rect2(1600, -400, 50, 225),
]
const GUN_ROOM_EXIT_ROOF := [Rect2(1600, -600, 425, 250)]
const GUN_ROOM_MEDICAL_SUPPLY := [Vector3(1298, -3500, 23), Vector3(1305, -3000, 35)]
const GUN_ROOM_AMMO := [Vector2(1300, -2000), Vector2(1301, -2200)]

# 坐标取自基准提交的 js/level2.js。进门与出门使用原脚本的绘制原点。
const ROOMS := [
	{
		"title": "Walk", "spawn": Vector2(60, -50),
		"room": Rect2(1600, -400, 400, 400),
		"hint": "move with A and D", "hint_position": Vector2(1050, 50),
		"terrain": [
			Rect2(10, -10, 100, 20), Rect2(-250, 0, 3500, 1800),
			Rect2(1575, 0, 500, 100), Rect2(-250, -2800, 3500, 2200),
			Rect2(700, -8, 50, 25), Rect2(725, -16, 75, 25),
			Rect2(1375, -16, 50, 50), Rect2(1400, -8, 50, 25),
			Rect2(750, -24, 650, 100), Rect2(1600, -400, 50, 225),
		],
	},
	{
		"title": "Crouch", "spawn": Vector2(75, -100),
		"room": Rect2(1625, -350, 375, 350), "shadow": Rect2(500, -100, 1125, 175),
		"hint": "press S to crouch", "hint_position": Vector2(1150, 75),
		"terrain": [
			Rect2(25, -60, 100, 20), Rect2(0, -50, 150, 25), Rect2(-25, -40, 200, 25),
			Rect2(-50, -30, 250, 25), Rect2(-75, -20, 300, 25), Rect2(-100, -10, 350, 25),
			Rect2(-150, -50, 175, 75), Rect2(500, -650, 1125, 550),
			Rect2(-200, -650, 875, 300), Rect2(-250, 50, 3500, 1750),
			Rect2(-200, 0, 950, 100), Rect2(1575, 0, 500, 100), Rect2(-250, -2800, 3500, 2200),
			Rect2(725, 12, 50, 25), Rect2(725, 25, 75, 25), Rect2(750, 38, 75, 25),
			Rect2(1525, 25, 75, 50), Rect2(1500, 38, 50, 25), Rect2(1550, 12, 50, 25),
		],
	},
	{
		"title": "Jump", "spawn": Vector2(60, -50),
		"room": Rect2(1600, -400, 400, 400), "shadow": Rect2(1000, 0, 450, 1800),
		"hint": "hold down W longer to jump higher", "hint_position": Vector2(400, 50),
		"terrain": [
			Rect2(10, -10, 100, 20), Rect2(275, -350, 200, 375),
			Rect2(-250, 0, 1250, 1800), Rect2(1450, 0, 1075, 1800),
			Rect2(-250, -2800, 1250, 2200), Rect2(1450, -2800, 1075, 2200),
			Rect2(1600, -400, 50, 225), Rect2(1000, -650, 25, 25),
			Rect2(1000, -675, 50, 25), Rect2(1000, -700, 75, 25), Rect2(1000, -725, 100, 25),
			Rect2(1425, -650, 25, 25), Rect2(1400, -675, 50, 25), Rect2(1375, -700, 75, 25),
			Rect2(1350, -725, 100, 25), Rect2(1325, -750, 150, 25), Rect2(1300, -775, 150, 25),
			Rect2(1000, -750, 125, 25), Rect2(1275, -2800, 200, 2025),
			Rect2(975, -2800, 200, 2025), Rect2(1000, -775, 150, 25),
		],
		# Matter.js 将 mapVertex 的坐标作为多边形质心。
		"base": [Vector2(275, -26.666667), Vector2(475, -26.666667),
			Vector2(525, 23.333333), Vector2(225, 23.333333)],
	},
	{
		"title": "Hold", "spawn": Vector2(60, -50),
		"room": Rect2(1600, -400, 400, 400), "hint_position": Vector2(750, 100),
		"field_puzzle": FIELD_PUZZLE, "button": Vector2(500, 0),
		"field_lesson": "hold",
		"terrain": FIELD_ROOM_TERRAIN,
	},
	{
		"title": "Throw", "spawn": Vector2(60, -50),
		"room": Rect2(1600, -400, 400, 400), "hint_position": Vector2(750, 100),
		"field_puzzle": FIELD_PUZZLE, "button": Vector2(1635, -400),
		"field_lesson": "throw", "block_cleanup_y": -350.0, "open_exit_roof": true,
		"terrain": FIELD_ROOM_TERRAIN + [Rect2(1790, -600, 250, 225), Rect2(1625, -400, 400, 50)],
	},
	{
		"title": "ThrowAt", "spawn": Vector2(60, -50),
		"room": Rect2(1600, -400, 400, 400), "hint_position": Vector2(750, 100),
		"field_lesson": "throw_at", "block_cleanup_y": -350.0, "open_exit_roof": true,
		"field_puzzle": {
			"block": Rect2(1025, -75, 60, 60), "respawn_block": Vector2(1055, -520),
			"door": Rect2(1612.5, -175, 25, 190),
		},
		"enemies": [Vector3(425, -350, 35), Vector3(800, -350, 44)],
		"terrain": FIELD_ROOM_TERRAIN + [Rect2(1600, -600, 425, 250)],
	},
	{
		"title": "Deflect", "spawn": Vector2(60, -50),
		"room": Rect2(1600, -400, 400, 400), "hint_position": Vector2(950, 100),
		"field_lesson": "deflect", "projectile_lane": Rect2(650, -2800, 600, 2800),
		"terrain": [
			Rect2(10, -10, 100, 20), Rect2(-250, 0, 3000, 1800),
			Rect2(-250, -2800, 900, 2200), Rect2(1250, -2800, 1275, 2200),
			Rect2(1600, -400, 50, 225),
		],
		"base": [Vector2(650, -26.190476), Vector2(1250, -26.190476),
			Vector2(1350, 23.809524), Vector2(550, 23.809524)],
	},
	{
		"title": "Heal", "spawn": Vector2(60, -50),
		"room": Rect2(1600, -400, 400, 400), "hint_position": Vector2(750, 100),
		"field_lesson": "heal", "field_puzzle": {"door": Rect2(1612.5, -175, 25, 190)},
		"heal_orbs": [Vector3(875, -40, 15), Vector3(1075, -50, 25), Vector3(1275, -65, 35)],
		"terrain": [
			Rect2(10, -10, 100, 20), Rect2(-250, 0, 3500, 1800),
			Rect2(1575, 0, 500, 100), Rect2(-250, -2800, 3500, 2200),
			Rect2(700, -8, 50, 25), Rect2(725, -16, 75, 25),
			Rect2(1375, -16, 50, 50), Rect2(1400, -8, 50, 25),
			Rect2(750, -24, 650, 100), Rect2(1600, -400, 50, 225),
		],
	},
	{
		"title": "Fire", "spawn": Vector2(60, -50), "exit": Vector2(1775, 30),
		"room": Rect2(1600, -350, 400, 400), "hint_position": Vector2(750, 100),
		"field_lesson": "fire", "field_puzzle": {"door": Rect2(1612.5, -125, 25, 190)},
		"button": Vector2(400, 0), "weapon_orb": Vector2(1300, -1500), "open_exit_roof": true,
		"ammo_tunnel": AMMO_TUNNEL,
		"enemies": [Vector3(900, -300, 35), Vector3(1400, -400, 44)],
		"terrain": [
			Rect2(10, -10, 100, 20), Rect2(-250, 50, 3500, 1750), Rect2(-200, 0, 950, 100),
			Rect2(725, -588, 50, 25), Rect2(725, -600, 75, 25), Rect2(750, -612, 75, 25),
			Rect2(-275, -650, 1025, 87), Rect2(725, 12, 50, 25),
			Rect2(725, 25, 75, 25), Rect2(750, 38, 75, 25),
			Rect2(1600, -600, 425, 300), Rect2(1600, -400, 50, 275),
		] + AMMO_TUNNEL_ROOF,
	},
	{
		"title": "NailGun", "spawn": Vector2(60, -50),
		"room": Rect2(1600, -400, 400, 400), "hint_position": Vector2(750, 100),
		"field_lesson": "nail_gun", "field_puzzle": {"door": Rect2(1612.5, -175, 25, 190)},
		"starting_gun": &"nail gun", "starting_ammo": 0, "ammo_tunnel": AMMO_TUNNEL, "open_exit_roof": true,
		"ammo_positions": [Vector2(1300, -2000), Vector2(1305, -2200), Vector2(1302, -2300),
			Vector2(1303, -2400), Vector2(1301, -2500), Vector2(1306, -2600), Vector2(1304, -2700)],
		"medical_supply": GUN_ROOM_MEDICAL_SUPPLY,
		"spinners": [Vector3(1300, -3000, 25), Vector3(1301, -3200, 30)],
		"terrain": GUN_ROOM_TERRAIN + GUN_ROOM_EXIT_ROOF + AMMO_TUNNEL_ROOF,
	},
	{
		"title": "ShotGun", "spawn": Vector2(60, -50),
		"room": Rect2(1600, -400, 400, 400), "hint_position": Vector2(750, 100),
		"field_lesson": "clear_with_gun", "field_puzzle": {"door": Rect2(1612.5, -175, 25, 190)},
		"starting_gun": &"shotgun", "ammo_tunnel": AMMO_TUNNEL, "open_exit_roof": true,
		"ammo_positions": GUN_ROOM_AMMO, "medical_supply": GUN_ROOM_MEDICAL_SUPPLY,
		"hoppers": [Vector3(1300, -3000, 25), Vector3(1301, -5000, 30), Vector3(1302, -7000, 35)],
		"terrain": GUN_ROOM_TERRAIN + GUN_ROOM_EXIT_ROOF + AMMO_TUNNEL_ROOF,
	},
	{
		"title": "SuperBall", "spawn": Vector2(60, -50),
		"room": Rect2(1600, -400, 400, 400), "hint_position": Vector2(750, 100),
		"field_lesson": "clear_with_gun", "field_puzzle": {"door": Rect2(1612.5, -175, 25, 190)},
		"starting_gun": &"super balls", "open_exit_roof": true, "shadow": Rect2(-150, -2800, 1500, 2450),
		"hint": "use super balls to clear the room of mobs",
		"ammo_positions": GUN_ROOM_AMMO, "medical_supply": GUN_ROOM_MEDICAL_SUPPLY,
		"spawners": [Vector2(0, -800), Vector2(230, -800), Vector2(460, -800),
			Vector2(690, -800), Vector2(920, -800), Vector2(1150, -800)],
		"terrain": GUN_ROOM_TERRAIN + [Rect2(-225, -2800, 1450, 2000), Rect2(1350, -2800, 675, 2450)],
		# Matter.js 的 fromVertices 将 (510, -430) 作为多边形质心。
		"base": [Vector2(-168.341014, -510.737327), Vector2(1131.658986, -510.737327),
			Vector2(1206.658986, -430.737327), Vector2(1206.658986, -350.737327),
			Vector2(-168.341014, -350.737327)],
	},
	{
		"title": "MatterWave", "spawn": Vector2(60, -50),
		"room": Rect2(1600, -400, 400, 400), "hint_position": Vector2(750, 100),
		"field_lesson": "clear_with_gun", "field_puzzle": {"door": Rect2(1612.5, -175, 25, 190)},
		"starting_gun": &"wave", "open_exit_roof": true, "shadow": Rect2(-150, -2800, 1500, 2450),
		"hint": "use wave to clear the room of mobs", "medical_supply": GUN_ROOM_MEDICAL_SUPPLY,
		"springers": [Vector3(0, -800, 0), Vector3(200, -800, 0), Vector3(400, -800, 0),
			Vector3(600, -800, 0), Vector3(800, -800, 0), Vector3(1000, -800, 0), Vector3(1825, -330, 20)],
		"terrain": GUN_ROOM_TERRAIN + [Rect2(1175, -850, 50, 500), Rect2(-225, -400, 1450, 50),
			Rect2(-225, -2800, 1450, 2000), Rect2(1350, -2800, 675, 2450)],
	},
	{
		"title": "Missile", "spawn": Vector2(60, -50),
		"room": Rect2(1600, -400, 400, 400), "hint_position": Vector2(750, 100),
		"field_lesson": "missile", "field_puzzle": {"door": Rect2(1612.5, -175, 25, 190)},
		"starting_gun": &"missiles", "open_exit_roof": true, "right_wall": Rect2(3050, -2800, 1550, 4600),
		"hint": "use missiles to drop a block on the button", "button": Vector2(2500, 50),
		"block_cleanup_y": INF,
		"ammo_positions": GUN_ROOM_AMMO, "medical_supply": GUN_ROOM_MEDICAL_SUPPLY,
		"ammo_tunnel": AMMO_TUNNEL, "missile_tunnel": Rect2(1550, 25, 475, 25),
		"springers": [Vector3(2100, -250, 0), Vector3(2200, -250, 0), Vector3(2300, -250, 0),
			Vector3(2400, -250, 0), Vector3(2500, -250, 0), Vector3(2600, -250, 0), Vector3(2700, -250, 0),
			Vector3(2800, -250, 0), Vector3(2900, -250, 0), Vector3(3000, -250, 0)],
		"terrain": [Rect2(10, -10, 100, 20), Rect2(-250, 50, 3500, 1750), Rect2(-200, 0, 950, 100),
			Rect2(725, 12, 50, 25), Rect2(725, 25, 75, 25), Rect2(750, 38, 75, 25), Rect2(1550, 0, 475, 35),
			Rect2(1600, -400, 50, 225), Rect2(1600, -600, 425, 250), Rect2(1975, -600, 50, 625),
			Rect2(2025, -2800, 1075, 2450)] + AMMO_TUNNEL_ROOF,
	},
	{
		"title": "Stack", "spawn": Vector2(60, -50), "exit": Vector2(1775, -670),
		"room": Rect2(1600, -1050, 400, 400), "hint_position": Vector2(750, 100),
		"field_lesson": "stack", "hint": "use your field to stack the blocks", "open_exit_roof": true,
		"falling_blocks": 15, "block_cleanup_y": INF, "ammo_tunnel": Rect2(250, -2800, 200, 1800),
		"medical_supply": [Vector3(298, -3500, 23), Vector3(305, -3000, 35)],
		"terrain": [Rect2(10, -10, 100, 20), Rect2(-250, 0, 3500, 1800), Rect2(1600, -650, 450, 775),
			Rect2(-150, -2800, 400, 1800), Rect2(450, -2800, 1675, 1800)],
		# Matter.js 按面积质心对齐后的世界坐标。
		"base": [Vector2(1002.083333, -65.104167), Vector2(1702.083333, -65.104167),
			Vector2(1702.083333, 59.895833), Vector2(802.083333, 59.895833)],
	},
]

const LEFT_WALL := Rect2(-2750, -2800, 2600, 4600)
const RIGHT_WALL := Rect2(2000, -2800, 2600, 4600)
const EXIT_ROOF := Rect2(1600, -1200, 500, 850)
const EXIT := Vector2(1775, -20)
const ZOOM_SCALE := 1400.0
const FALL_HEIGHT := 3000.0
