extends Node2D

# Labs 入口机关聚合：开关、激光共用一个物理步，由未来正式关卡生命周期调用。
const TOGGLE := preload("res://game/levels/mechanisms/physical_toggle.gd")
const LASERS := preload("res://game/levels/campaign/labs_entry_lasers.gd")
const PLAYER := preload("res://game/player/player.gd")
const FIELD_ROOM := preload("res://game/levels/field_training.gd")

var toggle: TOGGLE
var lasers: LASERS


func setup(terrain: StaticBody2D, entry: Dictionary, room: FIELD_ROOM, depth: int) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	toggle = TOGGLE.new()
	toggle.setup_toggle(terrain, entry.toggle)
	add_child(toggle)
	lasers = LASERS.new()
	lasers.setup(entry.beams, depth)
	lasers.player_hit.connect(room._hurt_by_beam.bind(LASERS.IMMUNITY_TICKS))
	add_child(lasers)


func advance(player: PLAYER, input_direction: float, tick: int) -> void:
	toggle.apply_player_load(player, input_direction)
	toggle.advance()
	lasers.advance(tick, toggle.is_on)
