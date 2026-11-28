extends Control
## Shown after every expedition: escaped through the portal (loot kept) or died (loot lost).

func _ready() -> void:
	UI.background(self)
	var r := GameState.last_run
	var survived: bool = r.get("survived", false)
	if survived:
		AudioManager.play("stone_pickup")
		UI.label(self, "YOU ESCAPED", 150, 64, Color("9fd8ff"))
		UI.label(self, "+%d gold kept" % int(r.get("gold", 0)), 260, 34, Color("ffe28a"))
		UI.label(self, "Gold in your purse: %d   |   Tax due: %d" % [GameState.gold, GameState.tax()], 330, 24, Color.WHITE)
	else:
		UI.label(self, "YOU FELL", 150, 64, Color("ff5555"))
		var lost := int(r.get("lost", 0))
		UI.label(self, "The labyrinth keeps what you carried (%d gold lost)." % lost, 260, 26, Color("ffb0b0"))
		UI.label(self, "You wake up back in Raphdonia.", 320, 22, Color.WHITE)
		# dying costs half your health, not your game: you can still pay the tax
		GameState.hp = maxi(GameState.hp, int(GameState.max_hp * HubData.REVIVE_FRACTION))
		GameState.save()
	UI.button(self, "Return to Raphdonia", 460, _to_hub)


func _to_hub() -> void:
	get_tree().change_scene_to_file("res://scenes/hub.tscn")
