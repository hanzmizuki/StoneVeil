extends Control


func _ready() -> void:
	AudioManager.play_music("menu")  # starts after the first click/key (browser audio unlock)
	UI.background(self)
	UI.label(self, "STONEVEIL", 130, 84, Color("9fd8ff"))
	UI.label(self, "Survive the labyrinth. Pay the tax. Stay alive.", 240, 22, Color("6fb8e8"))
	UI.button(self, "New Game", 380, _new_game)
	if GameState.has_save():
		UI.button(self, "Continue", 450, _continue)
	UI.label(self, "WASD move   Mouse aim   LMB attack   RMB roar   Esc leave", 680, 16, Color("5577aa"))
	# In a browser nothing can play until the first click, so say so. It disappears the moment sound is on.
	if OS.has_feature("web") and not AudioManager.is_unlocked():
		var hint := UI.label(self, "Click anywhere to turn the sound on", 620, 20, Color("ffe28a"))
		AudioManager.unlocked.connect(hint.queue_free, CONNECT_ONE_SHOT)


func _new_game() -> void:
	get_tree().change_scene_to_file("res://scenes/race_select.tscn")


func _continue() -> void:
	GameState.load_save()
	get_tree().change_scene_to_file("res://scenes/hub.tscn")
