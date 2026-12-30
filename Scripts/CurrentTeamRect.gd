extends ColorRect

@export var game_manager: GameManager

func _ready() -> void:
	if game_manager:
		game_manager.turn_started.connect(_on_turn_started)

func _on_turn_started(team: int, teams: int) -> void:
	var hue = team / float(teams)
	color = Color.from_hsv(hue, 0.75, 1.0)
