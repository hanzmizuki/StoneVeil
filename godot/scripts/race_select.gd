extends Control
## New-game screen: pick a race (data/races.gd). Each card is the hero's painted art (assets/ui/hero_<race>.jpg)
## with its stats as bars, a race-colour frame, and the in-game sprite in a corner badge.
## Choosing one calls GameState.start_as(id) and goes to the Hub.

const ART := preload("res://assets/ui/title_art.jpg")
const CARD_W := 340.0
const CARD_H := 500.0
const GAP := 36.0
const CARD_Y := 128.0
const IMG_H := 330.0                    # the painting fills the top of the card; text sits on a dark band below
const OUTLINE := Color("05060d")
const GOLD := Color("ffe28a")
# stat bars: value / this = full bar (the best race in each stat fills it)
const BAR_MAX := {"hp": 140.0, "speed": 1.2, "damage": 1.5}

var _cards := {}                        # id -> {button, frame, base_y}


func _ready() -> void:
	_background()
	_title("CHOOSE YOUR RACE", 34, 50)
	_outlined(UI.label(self, "Survive the labyrinth.  Pay the tax.  Stay alive.", 92, 19, Color("ffe3a3")), 6)
	var total := Races.ORDER.size() * CARD_W + (Races.ORDER.size() - 1) * GAP
	var x := (1280.0 - total) / 2.0
	var delay := 0.1
	for id: String in Races.ORDER:
		_card(id, x, delay)
		x += CARD_W + GAP
		delay += 0.1
	var back := UI.button(self, "Back", 652, _back, 180.0)
	back.add_theme_font_size_override("font_size", 20)
	for state in ["normal", "hover", "pressed", "focus"]:
		back.add_theme_stylebox_override(state, _box(Color(0.03, 0.05, 0.12, 0.85), GOLD if state != "normal" else Color("6fb8e8"), 2, 4))


func _background() -> void:
	var bg := ColorRect.new()
	bg.color = OUTLINE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var art := TextureRect.new()
	art.texture = ART
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.modulate = Color(0.32, 0.34, 0.42)          # darkened: the cards are the stars here
	add_child(art)


func _title(text: String, y: float, size_px: int) -> void:
	var halo := UI.label(self, text, y, size_px, Color(0, 0, 0, 0))
	halo.add_theme_color_override("font_outline_color", Color(0.35, 0.8, 1.0, 0.25))
	halo.add_theme_constant_override("outline_size", 22)
	_outlined(UI.label(self, text, y, size_px, Color("aee3ff")), 9)


func _card(id: String, x: float, delay: float) -> void:
	var r := Races.get_race(id)
	var col: Color = Traits.racial(id)["color"]
	var card := Button.new()
	card.position = Vector2(x, CARD_Y)
	card.size = Vector2(CARD_W, CARD_H)
	card.pivot_offset = Vector2(CARD_W / 2.0, CARD_H / 2.0)
	card.clip_contents = true
	card.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "focus"]:
		card.add_theme_stylebox_override(state, _box(Color("0b0e16"), Color(0, 0, 0, 0), 0, 10))
	card.pressed.connect(_choose.bind(id))
	card.mouse_entered.connect(_hover.bind(id, true))
	card.mouse_exited.connect(_hover.bind(id, false))
	add_child(card)

	var path := "res://assets/ui/hero_%s.jpg" % id
	if ResourceLoader.exists(path):
		var img := TextureRect.new()
		img.texture = load(path)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE        # before size, or the picture keeps its own size
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img.position = Vector2.ZERO
		img.size = Vector2(CARD_W, IMG_H + 60)
		img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(img)
	# fade the painting into the dark text band
	var g := Gradient.new()
	g.set_color(0, Color(0.04, 0.05, 0.08, 0.0))
	g.set_offset(0, 0.45)
	g.set_color(1, Color(0.04, 0.05, 0.08, 1.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	var fade := TextureRect.new()
	fade.texture = gt
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.position = Vector2(0, 0)
	fade.size = Vector2(CARD_W, IMG_H + 62)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(fade)
	var band := ColorRect.new()
	band.color = Color(0.04, 0.05, 0.08, 1.0)
	band.position = Vector2(0, IMG_H + 60)
	band.size = Vector2(CARD_W, CARD_H - IMG_H - 60)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(band)

	# in-game sprite badge, top-left
	var badge := Panel.new()
	badge.position = Vector2(12, 12)
	badge.size = Vector2(64, 64)
	badge.add_theme_stylebox_override("panel", _box(Color(0.03, 0.04, 0.07, 0.8), Color(col, 0.7), 2, 32))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(badge)
	var holder := Node2D.new()
	holder.position = Vector2(44, 58)
	holder.scale = Vector2(1.1, 1.1)
	card.add_child(holder)
	var vis := PlayerVisual.new()
	holder.add_child(vis)
	vis.set_character(id)

	var name_l := _text(card, str(r["name"]).to_upper(), IMG_H - 18.0, 32, col.lightened(0.25))
	_outlined(name_l, 7)
	var tag := "Ranged archer" if r["attack"] == "ranged" else "Melee fighter"
	_outlined(_text(card, tag, IMG_H + 22.0, 15, Color("c8d6ee")), 4)
	var y := IMG_H + 52.0
	_bar(card, "HP", float(r["hp"]) / BAR_MAX["hp"], str(int(r["hp"])), y, Color("ff6b6b"))
	_bar(card, "Speed", float(r["speed"]) / BAR_MAX["speed"], "%d%%" % roundi(float(r["speed"]) * 100.0), y + 24.0, Color("7dffb2"))
	_bar(card, "Damage", float(r["damage"]) / BAR_MAX["damage"], "%d%%" % roundi(float(r["damage"]) * 100.0), y + 48.0, Color("ffb347"))
	var blurb := _text(card, str(r["blurb"]), y + 76.0, 14, Color("aab6cc"))
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.custom_minimum_size = Vector2(CARD_W - 40.0, 40.0)
	blurb.size = Vector2(CARD_W - 40.0, 40.0)
	blurb.position.x = 20.0

	# frame on top of everything (border only)
	var frame := Panel.new()
	frame.size = Vector2(CARD_W, CARD_H)
	frame.add_theme_stylebox_override("panel", _frame_box(col, false))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(frame)
	_cards[id] = {"button": card, "frame": frame, "col": col}

	# arrive: fade and rise, one after another
	card.modulate.a = 0.0
	card.position.y = CARD_Y + 24.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(card, "modulate:a", 1.0, 0.45).set_delay(delay)
	tw.tween_property(card, "position:y", CARD_Y, 0.45).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _bar(parent: Control, label: String, frac: float, value: String, y: float, col: Color) -> void:
	var x0 := 24.0
	var lbl := _text(parent, label, y - 2.0, 14, Color("c8d6ee"))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lbl.position.x = x0
	var track := ColorRect.new()
	track.color = Color(1, 1, 1, 0.08)
	track.position = Vector2(x0 + 70.0, y + 6.0)
	track.size = Vector2(CARD_W - 160.0, 8.0)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(track)
	var fill := ColorRect.new()
	fill.color = col
	fill.position = track.position
	fill.size = Vector2(track.size.x * clampf(frac, 0.05, 1.0), 8.0)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(fill)
	var v := _text(parent, value, y - 2.0, 14, Color.WHITE)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.size.x = CARD_W - 24.0


func _hover(id: String, on: bool) -> void:
	var c: Dictionary = _cards[id]
	var card: Button = c["button"]
	(c["frame"] as Panel).add_theme_stylebox_override("panel", _frame_box(c["col"], on))
	var tw := create_tween().set_parallel(true)
	tw.tween_property(card, "scale", Vector2.ONE * (1.03 if on else 1.0), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "position:y", CARD_Y - (10.0 if on else 0.0), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if on:
		AudioManager.play("click", -12.0)


func _frame_box(col: Color, hot: bool) -> StyleBoxFlat:
	var sb := _box(Color(0, 0, 0, 0), GOLD if hot else Color(col, 0.75), 3 if hot else 2, 10)
	sb.draw_center = false
	sb.shadow_color = Color(1.0, 0.85, 0.45, 0.35) if hot else Color(col, 0.15)
	sb.shadow_size = 14 if hot else 6
	return sb


func _box(bg: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	return sb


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


func _outlined(l: Label, size: int) -> Label:
	l.add_theme_color_override("font_outline_color", OUTLINE)
	l.add_theme_constant_override("outline_size", size)
	return l


func _choose(id: String) -> void:
	AudioManager.play("upgrade", -4.0)
	PlayerVisual.character = id
	GameState.start_as(id)
	# a race with an intro video plays it first (Cutscene skips itself if the file is not there yet)
	Cutscene.play_then(str(Races.get_race(id).get("intro", "")), "res://scenes/hub.tscn")


func _back() -> void:
	get_tree().change_scene_to_file("res://scenes/title.tscn")
