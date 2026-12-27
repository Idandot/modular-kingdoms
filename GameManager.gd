extends Node2D

@export var tilemap: TileMapLayer
@export var highlight_layer: TileMapLayer

var units: Array[Unit]
var turn_taken: bool = false
var current_unit_index: int = -1:
	set(value):
		value = value % units.size()
		current_unit_index = value
		current_unit = units[current_unit_index]
var current_unit: Unit

func _ready() -> void:
	for unit in get_tree().get_nodes_in_group("Units"):
		if unit is Unit:
			units.append(unit)
	for unit in units:
		unit.movement_finished.connect(_on_movement_finished)
	current_unit_index = 0
	_begin_current_unit_turn()

func _begin_current_unit_turn() -> void:
	if !current_unit:
		return
	current_unit.start_turn()
	turn_taken = false
	_highlight_reachable_cells()

func _unhandled_input(event: InputEvent) -> void:
	if turn_taken:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cell := tilemap.local_to_map(tilemap.get_local_mouse_position())
		if cell in current_unit.get_reachable_cells():
			if current_unit.can_move_to(cell):
				_clear_highlights()
				turn_taken = true
				current_unit.move_to(cell)
			else:
				print("cannot move")

func _on_movement_finished() -> void:
	current_unit_index += 1
	_begin_current_unit_turn()

func _highlight_reachable_cells() -> void:
	var r_cells = current_unit.get_reachable_cells()
	for cell in r_cells:
		_highlight_cell(cell)

func _highlight_cell(cell: Vector2i) -> void:
	highlight_layer.set_cell(cell, 0, Vector2i(1,1))

func _clear_highlights() -> void:
	highlight_layer.clear()

func does_cell_contain_unit(cell: Vector2i) -> bool:
	var global_pos = tilemap.to_global(tilemap.map_to_local(cell))
	for unit in units:
		if unit.position == global_pos:
			return true
	return false
