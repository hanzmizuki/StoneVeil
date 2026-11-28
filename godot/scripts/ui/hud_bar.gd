class_name HudBar
extends Control
## Top bar on the explore map: month, gold, HP, tax due, trips left. Tax turns red with a "!" when gold < tax.
## Call refresh() after anything changes. Pure display: it never changes game state.

var _label: Label
var _warn: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# a plain top-left box of a fixed size (anchoring to the top edge and setting a size fight each other)
	position = Vector2.ZERO
	custom_minimum_size = Vector2(1280, 44)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.08, 0.78)
	bg.size = Vector2(1280, 44)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_label = Label.new()
	_label.position = Vector2(16, 6)
	_label.add_theme_font_size_override("font_size", 22)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_warn = Label.new()
	_warn.position = Vector2(930, 6)
	_warn.add_theme_font_size_override("font_size", 22)
	_warn.add_theme_color_override("font_color", Color("ff5555"))
	_warn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_warn)
	refresh()


func refresh() -> void:
	var short := GameState.gold < GameState.tax()
	_label.text = "%s   Month %d   HP %d/%d   Gold %d   Tax %d   Trips %d/%d" % [
		str(Races.get_race(GameState.race)["name"]), GameState.month, GameState.hp, GameState.max_hp,
		GameState.gold, GameState.tax(), GameState.expeditions_left, HubData.EXPEDITIONS_PER_MONTH]
	_label.add_theme_color_override("font_color", Color("ffe28a"))
	_warn.text = "! TAX > GOLD" if short else ""
