extends Node2D
class_name GameManager

@export var tilemap: TileMapLayer
@export var highlight_layer: TileMapLayer

signal turn_started(team: int, teams: int)

var units: Array[Unit] = []
var teams_count: int = 0
var current_team: int = 0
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
			if unit.team > teams_count - 1:
				teams_count = unit.team + 1
	
	for unit in units:
		unit.movement_finished.connect(_on_movement_finished)
		var hue = unit.team / float(teams_count)
		unit.set_team_color(Color.from_hsv(hue, 0.75, 1))
	
	if !teams_count == 0:
		_start_turn()

func _start_turn() -> void:
	_clear_highlights()
	selected_unit = null
	
	var empty_team: bool = true
	for unit in units:
		if unit.team == current_team:
			empty_team = false
			unit.start_turn()
		else:
			unit.end_turn()
	
	turn_started.emit(current_team, teams_count)
	if empty_team:
		_end_turn()

func _end_turn() -> void:
	if teams_count == 0:
		return
	
	current_team = (current_team + 1) % teams_count
	_start_turn()

func _is_current_team(unit: Unit) -> bool:
	return teams_count != 0 and unit.team == current_team

func _unhandled_input(event: InputEvent) -> void:
	if not(event is InputEventMouseButton):
		return
	var mouse_event: = event as InputEventMouseButton
	if not(mouse_event.pressed or mouse_event.button_index == MOUSE_BUTTON_LEFT):
		return
	
	var cell := tilemap.local_to_map(tilemap.get_local_mouse_position())
	var clicked_unit:= _get_unit_at_cell(cell)
	if clicked_unit:
		if _is_current_team(clicked_unit):
			_select_unit(clicked_unit)
			return
	
	if selected_unit and selected_unit.can_move_to(cell):
		_clear_highlights()
		await selected_unit.move_to(cell)
	elif selected_unit and cell in selected_unit.get_possible_attacks():
		_clear_highlights()
		await selected_unit.attack(cell)
	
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
	_end_turn()

func _highlight_reachable_cells() -> void:
	if !selected_unit:
		return
	for cell in selected_unit.get_reachable_cells():
		highlight_layer.set_cell(cell, 0, Vector2i(1,1))
	for cell in selected_unit.get_possible_attacks():
		highlight_layer.set_cell(cell, 0, Vector2i(1, 1))

func _clear_highlights() -> void:
	highlight_layer.clear()

func _get_unit_at_cell(cell: Vector2i) -> Unit:
	var global_pos = tilemap.to_global(tilemap.map_to_local(cell))
	for unit in units:
		if unit.position.is_equal_approx(global_pos):
			return unit
	return null
