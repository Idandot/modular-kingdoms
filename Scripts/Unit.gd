extends AnimatedSprite2D
class_name Unit

@export var team: int
@export var movement_points = 5
@export var tilemap: TileMapLayer
@export var move_duration_per_cell: float = 0.15

var grid_position: Vector2i:
	set(value):
		grid_position = value
		if !tilemap:
			push_error("No tilemap")
			return
		global_position = tilemap.to_global(tilemap.map_to_local(value))
var current_movement: int
var is_moving: bool = false

signal movement_finished

func _ready() -> void:
	current_movement = movement_points
	add_to_group("Units")
	deactivate()
	
	grid_position = tilemap.local_to_map(tilemap.to_local(position))

func start_turn() -> void:
	current_movement = movement_points
	deactivate()

func end_turn() -> void:
	current_movement = 0
	deactivate()

func activate() -> void:
	play(&"Active")

func set_team_color(teams_number: int) -> void:
	var hue = team / float(teams_number)
	print("team_id=", team, " hue=", hue, " color=", Color.from_hsv(hue, 0.75, 1.0))
	material.set_shader_parameter("team_color", Color.from_hsv(hue, 0.75, 1))

func deactivate() -> void:
	if is_moving:
		return
	play("Idle")
	if get_reachable_cells().size() > 1:
		play("IdleCanMove")

func can_move_to(target_cell: Vector2i) -> bool:
	if is_moving or current_movement <= 0:
		return false
	if _is_cell_occupied(target_cell):
		return false
	var from_cell := grid_position
	if from_cell == target_cell:
		return false
	var path := _find_path(from_cell, target_cell)
	if path.is_empty():
		return false
	var cost := _path_cost(path)
	if cost > current_movement:
		return false
	return true

func move_to(target_cell: Vector2i) -> void:
	if !can_move_to(target_cell):
		return
	
	var from_cell := grid_position
	var path := _find_path(from_cell, target_cell)
	var cost := _path_cost(path)
	
	current_movement -= cost
	await _move_along_path(path)
	grid_position = target_cell
	movement_finished.emit()

func _find_path(origin: Vector2i, target: Vector2i) -> Array[Vector2i]:
	var costs := {origin: 0}
	var prev := {}
	var open: Array[Vector2i] = [origin]
	
	while !open.is_empty():
		var current := open[0]
		for c in open:
			if costs[c] < costs[current]:
				current = c
		open.erase(current)
		
		if current == target:
			return _reconstruct(prev, origin, target)
		
		for dir in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = current + dir
			var step_cost := _get_move_cost(next)
			if step_cost < 0:
				continue
			if _is_cell_occupied(next):
				continue
			
			var new_cost: int = costs[current] + step_cost
			if not costs.has(next) or new_cost < costs[next]:
				costs[next] = new_cost
				prev[next] = current
				if not open.has(next):
					open.append(next)
	
	return []

func _reconstruct(prev: Dictionary, origin: Vector2i, target: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	var c := target
	while  prev.has(c):
		path.push_front(c)
		c = prev[c]
	path.push_front(origin)
	return path

func _path_cost(path: Array[Vector2i]) -> int:
	var total := 0
	for i in range(1, path.size()):
		total += _get_move_cost(path[i])
	return total

func _get_move_cost(cell: Vector2i) -> int:
	var data := tilemap.get_cell_tile_data(cell)
	if data == null:
		return -1
	return int(data.get_custom_data("movement_cost"))

func _move_along_path(path: Array[Vector2i]) -> void:
	is_moving = true
	play("Running")
	for i in range(1, path.size()):
		var target_pos := tilemap.map_to_local(path[i])
		var tween := create_tween()
		tween.tween_property(self, "global_position", tilemap.to_global(target_pos), move_duration_per_cell)
		await tween.finished
	is_moving = false
	deactivate()

func get_reachable_cells() -> Dictionary:
	var from := grid_position
	var costs := {from: 0}
	var open: Array[Vector2i] = [from]
	
	while !open.is_empty():
		var current := open[0]
		for c in open:
			if costs[c] < costs[current]:
				current = c
		open.erase(current)
		
		for dir in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = current + dir
			var step_cost := _get_move_cost(next)
			if step_cost < 0:
				continue
			if _is_cell_occupied(next):
				continue
			
			var new_cost: int = costs[current] + step_cost
			if not costs.has(next) or new_cost < costs[next]:
				costs[next] = new_cost
				if not open.has(next):
					open.append(next)
	
	for cell in costs.keys():
		if costs[cell] > current_movement:
			costs.erase(cell)
	
	return costs

func _is_cell_occupied(cell: Vector2i) -> bool:
	for unit in get_tree().get_nodes_in_group("Units"):
		if unit == self:
			continue
		if cell == unit.grid_position:
			return true
	return false
