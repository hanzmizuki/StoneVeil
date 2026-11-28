extends Control


func _ready() -> void:
	AudioManager.stop_ambient()
	AudioManager.play("death", -2.0)
	UI.background(self)
	UI.label(self, "GAME OVER", 200, 72, Color("ff5555"))
	var reason := GameState.game_over_reason
	if reason == "":
		reason = "You could not pay the tax."
	UI.label(self, reason, 320, 24, Color.WHITE)
	UI.button(self, "Try Again", 440, _retry)


func _retry() -> void:
	GameState.reset()
	GameState.game_over_reason = ""
	get_tree().change_scene_to_file("res://scenes/title.tscn")
