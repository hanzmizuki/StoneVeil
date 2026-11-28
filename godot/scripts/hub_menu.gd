extends Control
## Raphdonia as a plain MENU: the fallback if the explore map (hub.gd) ever breaks. Same rules, no walking.
## To use it, point the "hub.tscn" scene at this script or load hub_menu.tscn instead.
##   - A month is HubData.EXPEDITIONS_PER_MONTH trips into the cave; each trip is counted when you walk in.
##   - After the last one the Cave Mouth is locked and the tax is due. Pay it to start the next month.
##   - Arriving on tax day without enough gold brings the collector at once (Game Over): with no trips left
##     you cannot earn more, so walking to the office would only drag it out.
##   - Healing and the torch warn before a purchase would leave you short of the tax.

var _info: Label
var _msg: Label
var _tax_btn: Button
var _heal_btn: Button
var _torch_btn: Button
var _enter_btn: Button
var _pending := ""          # a purchase waiting for a second click because it would leave you short of the tax


func _ready() -> void:
	if GameState.collector_waiting():
		_collector_comes()
		return
	AudioManager.play_music("town")          # warm and quiet: the one calm place
	UI.background(self)
	UI.label(self, "RAPHDONIA", 40, 56, Color("9fd8ff"))
	_info = UI.label(self, "", 125, 26, Color.WHITE)
	_msg = UI.label(self, "", 600, 22, Color("ffe28a"))
	_tax_btn = UI.button(self, "", 235, _pay_tax)
	_heal_btn = UI.button(self, "", 295, _heal)
	_torch_btn = UI.button(self, "", 355, _upgrade_torch)
	UI.button(self, "%s Traits" % str(Traits.racial(GameState.race)["name"]), 415, _open_traits)
	_enter_btn = UI.button(self, "", 495, _enter_labyrinth)
	_refresh()


func _refresh() -> void:
	var due := GameState.tax_is_due()
	var short := GameState.gold < GameState.tax()
	_info.text = "%s   Month %d   HP %d/%d   Gold %d\nTax due: %d%s   Trips left: %d / %d   Torch: %d" % [
		str(Races.get_race(GameState.race)["name"]), GameState.month, GameState.hp, GameState.max_hp,
		GameState.gold, GameState.tax(), "  !" if short else "", GameState.expeditions_left,
		HubData.EXPEDITIONS_PER_MONTH, GameState.torch_radius]
	_info.add_theme_color_override("font_color", Color("ff7a7a") if short and due else Color.WHITE)
	_tax_btn.text = "Pay Tax (%dg)" % GameState.tax() if due else "Pay Tax (after your last trip)"
	_tax_btn.disabled = not due
	_heal_btn.text = "Heal (+%d HP, %dg)" % [HubData.HEAL_AMOUNT, HubData.HEAL_COST]
	_heal_btn.disabled = GameState.hp >= GameState.max_hp
	_torch_btn.text = "Upgrade Torch (%dg)" % HubData.TORCH_COST if GameState.torch_radius < HubData.TORCH_MAX else "Torch (maxed)"
	_torch_btn.disabled = GameState.torch_radius >= HubData.TORCH_MAX
	_enter_btn.text = "Enter Labyrinth" if not due else "The collector is waiting."
	_enter_btn.disabled = due
	GameState.save()


func _say(s: String) -> void:
	_msg.text = s


func _collector_comes() -> void:
	GameState.game_over_reason = "The collector was waiting. You owed %d gold and had only %d." % [GameState.tax(), GameState.gold]
	AudioManager.play("collector")
	get_tree().change_scene_to_file("res://scenes/game_over.tscn")


func _open_traits() -> void:
	get_tree().change_scene_to_file("res://scenes/traits_screen.tscn")


func _enter_labyrinth() -> void:
	if GameState.tax_is_due():
		_say("The collector is waiting.")
		return
	if GameState.hp <= 0:
		_say("You are too hurt to go in. Heal first.")
		return
	if not GameState.use_expedition():
		return
	PlayerVisual.character = GameState.race
	get_tree().change_scene_to_file("res://scenes/floor.tscn")


func _pay_tax() -> void:
	var err := GameState.pay_tax()
	if err != "":
		_say(err)
		return
	_say("Tax paid. Month %d begins. %d trips again." % [GameState.month, GameState.expeditions_left])
	AudioManager.play("tax_paid")
	_refresh()


## True when buying something for `cost` would leave you unable to pay a tax you could pay now. The first click
## only warns; the second click on the SAME item goes ahead.
func _confirm_if_risky(key: String, cost: int) -> bool:
	var risky := GameState.tax_is_due() or GameState.expeditions_left <= 1
	if risky and GameState.gold >= GameState.tax() and GameState.gold - cost < GameState.tax() and _pending != key:
		_pending = key
		_say("That would leave you short of the tax (%d). Click again to buy anyway." % GameState.tax())
		return false
	_pending = ""
	return true


func _heal() -> void:
	if GameState.gold < HubData.HEAL_COST:
		AudioManager.play("purchase_denied", -4.0)
		_say("Not enough gold.")
		return
	if GameState.hp >= GameState.max_hp:
		_say("Already at full health.")
		return
	if not _confirm_if_risky("heal", HubData.HEAL_COST):
		return
	GameState.gold -= HubData.HEAL_COST
	GameState.hp = mini(GameState.max_hp, GameState.hp + HubData.HEAL_AMOUNT)
	AudioManager.play("heal")
	_refresh()


func _upgrade_torch() -> void:
	if GameState.gold < HubData.TORCH_COST:
		_say("Not enough gold.")
		return
	if GameState.torch_radius >= HubData.TORCH_MAX:
		_say("Torch is at maximum.")
		return
	if not _confirm_if_risky("torch", HubData.TORCH_COST):
		return
	GameState.gold -= HubData.TORCH_COST
	GameState.torch_radius = mini(HubData.TORCH_MAX, GameState.torch_radius + HubData.TORCH_STEP)
	AudioManager.play("torch_upgrade")
	_refresh()
