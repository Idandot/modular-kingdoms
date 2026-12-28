extends Node2D

@export var tilemap: TileMapLayer
@export var highlight_layer: TileMapLayer

var units: Array[Unit]
var selected_unit: Unit:
	set(value):
		if selected_unit:
			selected_unit.deactivate()
		selected_unit = value
		if selected_unit:
			selected_unit.activate()

func _ready() -> void:
	for unit in get_tree().get_nodes_in_group("Units"):
		if unit is Unit:
			units.append(unit)
	
	var i: int = 0
	for unit in units:
		unit.movement_finished.connect(_on_movement_finished)
		unit.set_team(i, 2)
		i += 1

func _unhandled_input(event: InputEvent) -> void:
	var mouse_event: InputEventMouseButton
	if event is InputEventMouseButton:
		mouse_event = event
	else:
		return
	if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
		var cell := tilemap.local_to_map(tilemap.get_local_mouse_position())
		var clicked_unit:= _get_unit_at_cell(cell)
		if clicked_unit:
			_select_unit(clicked_unit)
			return
		
		if selected_unit and selected_unit.can_move_to(cell):
			_clear_highlights()
			selected_unit.move_to(cell)
		else:
			print("cannot move")
		_clear_highlights()
		selected_unit = null

func _select_unit(unit: Unit) -> void:
	_clear_highlights()
	selected_unit = unit
	_highlight_reachable_cells()

func _on_movement_finished() -> void:
	_clear_highlights()
	selected_unit = null

func _on_end_turn_button_pressed() -> void:
	_clear_highlights()
	selected_unit = null
	for unit in units:
		unit.start_turn()

func _highlight_reachable_cells() -> void:
	if !selected_unit:
		return
	for cell in selected_unit.get_reachable_cells():
		highlight_layer.set_cell(cell, 0, Vector2i(1,1))

func _clear_highlights() -> void:
	highlight_layer.clear()

func _get_unit_at_cell(cell: Vector2i) -> Unit:
	var global_pos = tilemap.to_global(tilemap.map_to_local(cell))
	for unit in units:
		if unit.position.is_equal_approx(global_pos):
			return unit
	return null
