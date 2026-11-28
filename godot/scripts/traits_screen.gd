extends Control
## Racial trait tree as its own screen (opened from the old menu Hub, scripts/hub_menu.gd). The explore map opens
## the same TraitTree window at your camp; this screen only hosts it and goes back when it closes.


func _ready() -> void:
	AudioManager.play_music("town")
	UI.background(self)
	var tree := TraitTree.new()
	add_child(tree)
	tree.closed.connect(_back)
	tree.open("Your camp")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()


func _back() -> void:
	get_tree().change_scene_to_file("res://scenes/hub.tscn")
