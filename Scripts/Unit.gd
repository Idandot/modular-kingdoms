extends AnimatedSprite2D
class_name Unit

const DIR: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]

@export var team: int
@export var movement_points: int = 5
@export var damage: int = 3
@export var health: int = 10
@export var tilemap: TileMapLayer
@export var move_duration_per_cell: float = 0.15
@export var corpse_scene: PackedScene

var grid_position: Vector2i:
	set(value):
		grid_position = value
		if !tilemap:
			push_error("No tilemap")
			return
		global_position = tilemap.to_global(tilemap.map_to_local(value))
var current_movement: int
var is_moving: bool = false
var attacked: bool = false

signal movement_finished

func _ready() -> void:
	current_movement = movement_points
	add_to_group("Units")
	deactivate()
	
	if !tilemap:
		return
	grid_position = tilemap.local_to_map(tilemap.to_local(position))

func start_turn() -> void:
	current_movement = movement_points
	attacked = false
	deactivate()

func end_turn() -> void:
	current_movement = 0
	deactivate()

func activate() -> void:
	play(&"Active")

func set_team_color(team_color: Color) -> void:
	material.set_shader_parameter("team_color", team_color)

func deactivate() -> void:
	if is_moving:
		return
	play("Idle")
	if get_reachable_cells().size() > 1:
		play("IdleCanMove")

func can_attack(target_cell: Vector2i) -> bool:
	if is_moving or current_movement <= 0:
		return false
	if attacked:
		return false
	var enemy := _get_enemy_at(target_cell)
	if enemy == null:
		return false
	var dist := grid_position.distance_to(target_cell)
	return dist == 1

func attack(target_cell: Vector2i) -> void:
	if is_moving or attacked:
		return 
	var enemy := _get_enemy_at(target_cell)
	if enemy == null:
		return
	
	var dist := grid_position.distance_to(target_cell)
	if dist > 1:
		var approach := _find_adjacent_cell(target_cell)
		if approach == Vector2i.MAX:
			return
		if !can_move_to(approach):
			return
		await move_to(approach)
		enemy = _get_enemy_at(target_cell)
		if enemy == null:
			return
	
	flip_h = grid_position.x < enemy.grid_position.x
	play("Attack")
	enemy.take_damage(damage)
	attacked = true
	await animation_finished
	play("Idle")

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

func take_damage(amount: int) -> void:
	play("Damaged")
	await animation_finished
	play("Idle")
	health -= amount
	if health <= 0:
		die()

func die() -> void:
	if is_moving:
		return
	is_moving = true
	remove_from_group("Units")
	
	var corpse: RigidBody2D = corpse_scene.instantiate()
	get_tree().root.add_child(corpse)
	corpse.global_position = global_position
	corpse.apply_impulse(Vector2(randf_range(-200, 200), -600))
	corpse.apply_torque(randf_range(-30, 30))
	visible = false
	grid_position = Vector2i.MAX
	
	await get_tree().create_timer(4).timeout
	corpse.queue_free()

func _get_enemy_at(cell: Vector2i) -> Unit:
	for unit in get_tree().get_nodes_in_group("Units"):
		if unit == self:
			continue
		if unit.grid_position == cell and unit.team != team:
			return unit
	return null

func _find_adjacent_cell(target: Vector2i) -> Vector2i:
	var nearest: Vector2i = Vector2i.MAX
	var minimum_cost: int = INT32_MAX
	for cell in _get_adjacent_cells(target):
		if _get_move_cost(cell) < 0:
			continue
		if _is_cell_occupied(cell):
			continue
		var path: Array[Vector2i] = _find_path(grid_position, cell)
		var cost: int = _path_cost(path)
		if minimum_cost > cost:
			minimum_cost = cost
			nearest = cell
	return nearest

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
		
		for next in _get_adjacent_cells(current):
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
	if !tilemap:
		return 0
	var data := tilemap.get_cell_tile_data(cell)
	if data == null:
		return -1
	return int(data.get_custom_data("movement_cost"))

func _move_along_path(path: Array[Vector2i]) -> void:
	if !tilemap:
		return
	is_moving = true
	play("Running")
	for i in range(1, path.size()):
		var target_pos := tilemap.map_to_local(path[i])
		var tween := create_tween()
		tween.tween_property(self, "global_position", tilemap.to_global(target_pos), move_duration_per_cell)
		await tween.finished
	is_moving = false
	deactivate()

func get_reachable_cells() -> Dictionary[Vector2i, int]:
	var from: Vector2i = grid_position
	var costs: Dictionary[Vector2i, int]= {from: 0}
	var open: Array[Vector2i] = [from]
	
	while !open.is_empty():
		var current := open[0]
		for c in open:
			if costs[c] < costs[current]:
				current = c
		open.erase(current)
		
		for next in _get_adjacent_cells(current):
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

func get_possible_attacks() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	
	for cell in _get_adjacent_cells(grid_position):
		if _get_enemy_at(cell) != null:
			if not result.has(cell):
				result.append(cell)
	
	var reachable: Dictionary[Vector2i, int] = get_reachable_cells()
	for r_cell in reachable.keys():
		if r_cell == grid_position:
			continue
		for cell in _get_adjacent_cells(r_cell):
			if _get_enemy_at(cell) != null:
				if result.has(cell):
					continue
				result.append(cell)
	
	return result

func _is_cell_occupied(cell: Vector2i) -> bool:
	for unit in get_tree().get_nodes_in_group("Units"):
		if unit == self:
			continue
		if cell == unit.grid_position:
			return true
	return false

func _get_adjacent_cells(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i]
	for dir in DIR:
		result.append(cell + dir)
	return result
