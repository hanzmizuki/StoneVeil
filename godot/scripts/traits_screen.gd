extends Control
## Racial trait shop (opened from the Hub). Shows the race's identity and its 3 traits (data/traits.gd).
## Buying a level costs gold, so every trait competes with the tax: grow stronger or stay solvent.

const COL_W := 380.0
const COL_H := 360.0
const GAP := 30.0
const TOP := 215.0

var _gold_label: Label
var _msg: Label
var _cards: Array[Dictionary] = []   # {id, level_label, desc, button}


func _ready() -> void:
	AudioManager.play_music("town")
	UI.background(self)
	var info := Traits.racial(GameState.race)
	var title := str(info["name"]).to_upper()
	UI.label(self, title, 28, 48, info["color"])
	UI.label(self, str(info["blurb"]), 92, 20, Color("c8d6ee"))
	_gold_label = UI.label(self, "", 130, 26, Color("ffe28a"))
	_msg = UI.label(self, "", 585, 20, Color("ff9b9b"))

	var traits := Traits.for_race(GameState.race)
	var total := traits.size() * COL_W + (traits.size() - 1) * GAP
	var x := (1280.0 - total) / 2.0
	for t: Dictionary in traits:
		_build_card(t, x)
		x += COL_W + GAP
	UI.button(self, "Back to Raphdonia", 635, _back, 320.0)
	_refresh()


func _build_card(t: Dictionary, x: float) -> void:
	var color: Color = Traits.racial(GameState.race)["color"]
	var panel := Panel.new()
	panel.position = Vector2(x, TOP)
	panel.size = Vector2(COL_W, COL_H)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("12306a")
	sb.set_border_width_all(2)
	sb.border_color = color
	sb.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	_label(panel, str(t["name"]), 14.0, 26, color)
	var lvl := _label(panel, "", 56.0, 20, Color("ffe28a"))
	var desc := _label(panel, str(t["desc"]), 92.0, 16, Color("c8d6ee"))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(COL_W - 36.0, 130.0)
	desc.size = Vector2(COL_W - 36.0, 130.0)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	desc.position.x = 18.0
	var buy := Button.new()
	buy.position = Vector2(18.0, COL_H - 66.0)
	buy.size = Vector2(COL_W - 36.0, 48.0)
	buy.add_theme_font_size_override("font_size", 20)
	buy.pressed.connect(func() -> void: _buy(str(t["id"])))
	panel.add_child(buy)
	_cards.append({"id": t["id"], "level": lvl, "button": buy})


func _label(parent: Control, s: String, y: float, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.position = Vector2(0.0, y)
	l.size = Vector2(COL_W, 0.0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _refresh() -> void:
	_gold_label.text = "Gold: %d     Tax due: %d     Max HP: %d" % [GameState.gold, GameState.tax(), GameState.max_hp]
	for c: Dictionary in _cards:
		var id := str(c["id"])
		var t := Traits.get_trait(GameState.race, id)
		var lvl := GameState.trait_level(id)
		var pips := ""
		for i in int(t["max"]):
			pips += "● " if i < lvl else "○ "
		(c["level"] as Label).text = "%sLevel %d / %d" % [pips, lvl, int(t["max"])]
		var cost := Traits.next_cost(GameState.race, id, lvl)
		var b := c["button"] as Button
		if cost < 0:
			b.text = "MAXED"
			b.disabled = true
		else:
			b.text = "%s (%dg)" % ["Unlock" if lvl == 0 else "Upgrade", cost]
			b.disabled = false
	GameState.save()


func _buy(id: String) -> void:
	var err := GameState.buy_trait(id)
	if err != "":
		_msg.text = err
		AudioManager.play("purchase_denied", -4.0)
	else:
		_msg.text = ""
		AudioManager.play("upgrade", -2.0)
	_refresh()


func _back() -> void:
	get_tree().change_scene_to_file("res://scenes/hub.tscn")
