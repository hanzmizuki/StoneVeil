extends Control
## New-game screen: pick a race (data/races.gd). Each card shows the animated character and its stats.
## Choosing one calls GameState.start_as(id) and goes to the Hub.

const CARD_W := 330.0
const CARD_H := 400.0
const GAP := 40.0
const CARD_Y := 170.0
const BG := Color("12306a")
const BG_HOVER := Color("1b4694")
const BORDER := Color("ffe28a")


func _ready() -> void:
	UI.background(self)
	UI.label(self, "CHOOSE YOUR RACE", 50, 48, Color("9fd8ff"))
	UI.label(self, "Survive the labyrinth, pay the tax, stay alive.", 112, 20, Color("6fb8e8"))
	var total := Races.ORDER.size() * CARD_W + (Races.ORDER.size() - 1) * GAP
	var x := (1280.0 - total) / 2.0
	for id: String in Races.ORDER:
		_card(id, x)
		x += CARD_W + GAP
	UI.button(self, "Back", 630, _back, 200.0)


func _card(id: String, x: float) -> void:
	var r := Races.get_race(id)
	var panel := Button.new()
	panel.position = Vector2(x, CARD_Y)
	panel.custom_minimum_size = Vector2(CARD_W, CARD_H)
	panel.size = Vector2(CARD_W, CARD_H)
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = BG_HOVER if state == "hover" else BG
		sb.set_border_width_all(3 if state == "hover" else 1)
		sb.border_color = BORDER if state == "hover" else Color("2a5aa8")
		sb.set_corner_radius_all(8)
		panel.add_theme_stylebox_override(state, sb)
	panel.pressed.connect(func() -> void: _choose(id))
	panel.mouse_entered.connect(func() -> void: AudioManager.play("click", -12.0))
	add_child(panel)

	# animated preview (a real PlayerVisual, so it uses the same sprites as the game)
	var holder := Node2D.new()
	holder.position = Vector2(CARD_W / 2.0, 150.0)
	holder.scale = Vector2(2.2, 2.2)
	panel.add_child(holder)
	var vis := PlayerVisual.new()
	holder.add_child(vis)
	vis.set_character(id)

	_text(panel, str(r["name"]).to_upper(), 190.0, 30, Color("ffe28a"))
	_text(panel, "HP %d    Speed %d%%    Damage %d%%" % [
		int(r["hp"]), roundi(float(r["speed"]) * 100.0), roundi(float(r["damage"]) * 100.0)], 238.0, 17, Color.WHITE)
	_text(panel, "Attack: %s" % ("ranged arrow" if r["attack"] == "ranged" else "melee swing"), 268.0, 17, Color("9fd8ff"))
	var blurb := _text(panel, str(r["blurb"]), 305.0, 16, Color("c8d6ee"))
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.custom_minimum_size = Vector2(CARD_W - 40.0, 70.0)   # a fixed width is what makes wrapping work
	blurb.size = Vector2(CARD_W - 40.0, 70.0)
	blurb.position.x = 20.0


func _text(parent: Control, s: String, y: float, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0.0, y)
	l.size = Vector2(CARD_W, 0.0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _choose(id: String) -> void:
	AudioManager.play("upgrade", -4.0)
	PlayerVisual.character = id
	GameState.start_as(id)
	get_tree().change_scene_to_file("res://scenes/hub.tscn")


func _back() -> void:
	get_tree().change_scene_to_file("res://scenes/title.tscn")
