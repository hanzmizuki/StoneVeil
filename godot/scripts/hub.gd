extends Control

const HEAL_COST := 10
const HEAL_AMOUNT := 25
const TORCH_COST := 40
const TORCH_STEP := 30
const TORCH_MAX := 400

var _info: Label
var _msg: Label


func _ready() -> void:
	UI.background(self)
	UI.label(self, "RAPHDONIA", 40, 56, Color("9fd8ff"))
	_info = UI.label(self, "", 160, 28, Color.WHITE)
	_msg = UI.label(self, "", 590, 22, Color("ffe28a"))
	UI.button(self, "Pay Tax", 255, _pay_tax)
	UI.button(self, "Heal (+%d HP, %dg)" % [HEAL_AMOUNT, HEAL_COST], 315, _heal)
	UI.button(self, "Upgrade Torch (%dg)" % TORCH_COST, 375, _upgrade_torch)
	UI.button(self, "%s Traits" % str(Traits.racial(GameState.race)["name"]), 435, _open_traits)
	UI.button(self, "Enter Labyrinth", 515, _enter_labyrinth)
	_refresh()


func _refresh() -> void:
	_info.text = "%s   Month %d   HP %d/%d   Gold %d\nTax due: %d   Torch radius: %d" % [
		str(Races.get_race(GameState.race)["name"]), GameState.month, GameState.hp, GameState.max_hp,
		GameState.gold, GameState.tax(), GameState.torch_radius]
	GameState.save()


func _say(s: String) -> void:
	_msg.text = s


func _open_traits() -> void:
	get_tree().change_scene_to_file("res://scenes/traits_screen.tscn")


func _enter_labyrinth() -> void:
	if GameState.hp <= 0:
		_say("You are too hurt to go in. Heal first.")
		return
	PlayerVisual.character = GameState.race
	get_tree().change_scene_to_file("res://scenes/floor.tscn")


func _pay_tax() -> void:
	if GameState.gold < GameState.tax():
		GameState.game_over_reason = "You owed %d gold but had only %d." % [GameState.tax(), GameState.gold]
		get_tree().change_scene_to_file("res://scenes/game_over.tscn")
		return
	GameState.gold -= GameState.tax()
	GameState.month += 1
	_say("Tax paid. Month %d begins." % GameState.month)
	_refresh()


func _heal() -> void:
	if GameState.gold < HEAL_COST:
		_say("Not enough gold.")
		return
	if GameState.hp >= GameState.max_hp:
		_say("Already at full health.")
		return
	GameState.gold -= HEAL_COST
	GameState.hp = mini(GameState.max_hp, GameState.hp + HEAL_AMOUNT)
	_refresh()


func _upgrade_torch() -> void:
	if GameState.gold < TORCH_COST:
		_say("Not enough gold.")
		return
	if GameState.torch_radius >= TORCH_MAX:
		_say("Torch is at maximum.")
		return
	GameState.gold -= TORCH_COST
	GameState.torch_radius += TORCH_STEP
	_refresh()
