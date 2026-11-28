extends Control


func _ready() -> void:
	AudioManager.start_ambient()  # starts after the first click/key (browser audio unlock)
	UI.background(self)
	UI.label(self, "STONEVEIL", 130, 84, Color("9fd8ff"))
	UI.label(self, "Surviving the labyrinth as a Barbarian", 240, 22, Color("6fb8e8"))
	UI.button(self, "New Game", 380, _new_game)
	if GameState.has_save():
		UI.button(self, "Continue", 450, _continue)
	UI.label(self, 'Player sprite: xzany "Top-Down Adventurer" (placeholder until added)', 680, 14, Color("5577aa"))


func _new_game() -> void:
	GameState.reset()
	get_tree().change_scene_to_file("res://scenes/hub.tscn")


func _continue() -> void:
	GameState.load_save()
	get_tree().change_scene_to_file("res://scenes/hub.tscn")
