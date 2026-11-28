class_name TraitTree
extends Control
## The trait tree window opened at your own race's camp (and from the old menu's traits screen).
## Root = the racial Q skill (levels 1-3); two branches of 3 nodes below it (data/traits.gd).
## Click a node to see it on the right; Learn buys it (GameState.buy_trait checks gold and order).
## API: open(npc_name), close(), is_open(); signals closed and changed (something was bought).

signal closed
signal changed

const PANEL := Rect2(110, 40, 1060, 640)
const TREE_X := 470.0                   # centre of the tree inside the 1280x720 screen
const ROOT_Y := 222.0
const TIER_Y := [0.0, 330.0, 440.0, 550.0]
const BRANCH_DX := 165.0
const NODE_R := 34.0
const BG := Color("161b27")
const FRAME := Color("b8894a")
const BRONZE := Color("c9a15a")
const DIM := Color("4b5264")
const TEXT := Color("e6ecf8")
const MUTED := Color("9aa6bd")

var _race := ""
var _col := Color.WHITE
var _npc := ""
var _selected := ""
var _t := 0.0
var _canvas: Control
var _title: Label
var _sub: Label
var _gold: Label
var _card_icon: TextureRect
var _card_name: Label
var _card_meta: Label
var _card_desc: Label
var _card_cost: Label
var _learn: Button
var _msg: Label
var _node_pos := {}                     # id -> Vector2 (screen)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func is_open() -> bool:
	return visible


func open(npc_name: String) -> void:
	_race = GameState.race
	_npc = npc_name
	_col = Traits.racial(_race)["color"]
	for c in get_children():
		c.queue_free()
	_build()
	_select_default()
	_refresh()
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _process(delta: float) -> void:
	if visible:
		_t += delta
		_canvas.queue_redraw()


# ---------------------------------------------------------------- build

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var frame := Panel.new()
	frame.position = PANEL.position
	frame.size = PANEL.size
	frame.add_theme_stylebox_override("panel", _box(BG, FRAME, 3, 10))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	var inner := Panel.new()
	inner.position = PANEL.position + Vector2(8, 8)
	inner.size = PANEL.size - Vector2(16, 16)
	inner.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0), Color("4a3a24"), 1, 6))
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(inner)
	_add_sparks()

	_canvas = Control.new()                        # lines, glows, nodes and ornaments are drawn here
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_tree)
	add_child(_canvas)

	var portrait := TextureRect.new()
	var ppath := "res://assets/ui/portrait_%s.png" % _race
	if ResourceLoader.exists(ppath):
		portrait.texture = load(ppath)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.position = Vector2(TREE_X - 62, 58)
	portrait.size = Vector2(124, 124)
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(portrait)

	_card_icon = TextureRect.new()                 # skill art on the details card (set in _refresh)
	_card_icon.position = Vector2(PANEL.end.x - 330 + 300 - 22 - 64, 160 + 16)
	_card_icon.size = Vector2(64, 64)
	_card_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_card_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_card_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_icon.z_index = 1
	add_child(_card_icon)

	var info := Traits.racial(_race)
	_title =_label(str(info["name"]).to_upper(), 24, _col, Vector2(PANEL.position.x + 30, 64), 250)
	_sub = _wrapped("%s\n%s" % [_npc, str(info["blurb"])], 15, MUTED, Vector2(PANEL.position.x + 30, 100), 240)
	_gold = _label("", 22, Color("ffe28a"), Vector2(PANEL.end.x - 300, 62), 270)
	_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	var close_btn := _button("Close  [Esc]", Vector2(PANEL.end.x - 170, 98), Vector2(140, 34), 15)
	close_btn.pressed.connect(close)

	# one invisible button over every node, for hover and click
	_node_pos.clear()
	var root := Traits.root(_race)
	_node_pos[root["id"]] = Vector2(TREE_X, ROOT_Y)
	for b in 2:
		for n: Dictionary in Traits.branch(_race, b):
			_node_pos[n["id"]] = Vector2(TREE_X + (-BRANCH_DX if b == 0 else BRANCH_DX), TIER_Y[int(n["tier"])])
	for id: String in _node_pos:
		var hit := Button.new()
		hit.flat = true
		hit.focus_mode = Control.FOCUS_NONE
		hit.position = _node_pos[id] - Vector2(NODE_R + 4, NODE_R + 4)
		hit.size = Vector2(NODE_R * 2 + 8, NODE_R * 2 + 8)
		hit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		hit.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		hit.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		hit.mouse_entered.connect(_select.bind(id))
		hit.pressed.connect(_select.bind(id))
		hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		add_child(hit)

	# details card on the right
	var card := Rect2(PANEL.end.x - 330, 160, 300, 470)
	var cardp := Panel.new()
	cardp.position = card.position
	cardp.size = card.size
	cardp.add_theme_stylebox_override("panel", _box(Color(0.05, 0.07, 0.11, 0.92), Color(_col, 0.6), 2, 8))
	cardp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cardp)
	var x := card.position.x + 22
	var w := card.size.x - 44
	_card_name = _label("", 24, _col, Vector2(x, card.position.y + 20), w)
	_card_meta = _label("", 14, MUTED, Vector2(x, card.position.y + 58), w)
	_card_desc = _label("", 17, TEXT, Vector2(x, card.position.y + 92), w)
	_card_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_cost = _label("", 18, Color("ffe28a"), Vector2(x, card.position.y + 300), w)
	_learn = _button("Learn", Vector2(x, card.position.y + 340), Vector2(w, 48), 22)
	_learn.pressed.connect(_buy)
	_msg = _label("", 15, Color("ff9b9b"), Vector2(x, card.position.y + 400), w)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _add_sparks() -> void:
	var e := CPUParticles2D.new()
	e.position = Vector2(TREE_X, PANEL.end.y - 20)
	e.amount = 26
	e.lifetime = 5.0
	e.preprocess = 5.0
	e.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	e.emission_rect_extents = Vector2(330, 6)
	e.direction = Vector2(0, -1)
	e.spread = 18.0
	e.gravity = Vector2(0, -6)
	e.initial_velocity_min = 14.0
	e.initial_velocity_max = 40.0
	e.scale_amount_min = 1.5
	e.scale_amount_max = 3.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(_col, 0.0))
	ramp.add_point(0.2, Color(_col.lightened(0.3), 0.8))
	ramp.set_color(1, Color(_col, 0.0))
	e.color_ramp = ramp
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	e.material = add
	add_child(e)


# ---------------------------------------------------------------- state

func _level(id: String) -> int:
	return GameState.trait_level(id)


## "learned", "available" (can be bought now, maybe not affordable), "locked" (needs the node above)
func _state(id: String) -> String:
	var t := Traits.get_trait(_race, id)
	if _level(id) >= int(t["max"]):
		return "learned"
	var need := Traits.requirement(_race, id)
	if not need.is_empty() and _level(need["id"]) <= 0:
		return "locked"
	return "available"


func _select_default() -> void:
	_selected = Traits.root(_race)["id"]
	for b in 2:
		for n: Dictionary in Traits.branch(_race, b):
			if _state(n["id"]) == "available":
				_selected = n["id"]
				return


func _select(id: String) -> void:
	if _selected == id:
		return
	_selected = id
	_msg.text = ""
	AudioManager.play("click", -12.0)
	_refresh()


func _refresh() -> void:
	_gold.text = "Gold: %d" % GameState.gold
	var t := Traits.get_trait(_race, _selected)
	var lvl := _level(_selected)
	var root := int(t.get("branch", -1)) == -1
	_card_name.text = str(t["name"])
	_card_icon.texture = Skills.icon(_selected) if root else null
	_card_icon.visible = _card_icon.texture != null
	if root:
		_card_meta.text = "Ultimate  -  key %s  -  Lv %d/%d" % [Keys.label(KEY_Q), lvl, int(t["max"])]
	else:
		var br: Dictionary = Traits.BRANCHES[_race][int(t["branch"])]
		_card_meta.text = "%s  -  Tier %s" % [str(br["name"]), ["", "I", "II", "III"][int(t["tier"])]]
	_card_desc.text = str(t["desc"]).replace("[Q]", "[%s]" % Keys.label(KEY_Q))   # data says [Q]; show the player's own key
	var cost := Traits.next_cost(_race, _selected, lvl)
	var state := _state(_selected)
	if cost < 0:
		_card_cost.text = "Learned" if not root else "Mastered"
		_learn.text = "Learned"
		_learn.disabled = true
	elif state == "locked":
		_card_cost.text = "%dg" % cost
		_learn.text = "Needs %s" % str(Traits.requirement(_race, _selected)["name"])
		_learn.disabled = true
	else:
		_card_cost.text = "%dg%s" % [cost, "" if GameState.gold >= cost else "   (you have %d)" % GameState.gold]
		_learn.text = ("Upgrade to Lv %d" % (lvl + 1)) if (root and lvl > 0) else "Learn"
		_learn.disabled = GameState.gold < cost


func _buy() -> void:
	var err := GameState.buy_trait(_selected)
	if err != "":
		AudioManager.play("purchase_denied", -4.0)
		_msg.text = err
		return
	AudioManager.play("upgrade", -2.0)
	_msg.text = ""
	_flash(_node_pos[_selected])
	changed.emit()
	_refresh()


func _flash(at: Vector2) -> void:
	var ring := Control.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	var r := {"v": 0.0}
	ring.draw.connect(func() -> void:
		var k: float = r["v"]
		ring.draw_arc(at, NODE_R + 6.0 + 40.0 * k, 0.0, TAU, 40, Color(_col, 1.0 - k), 4.0))
	add_child(ring)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void:
		r["v"] = v
		ring.queue_redraw(), 0.0, 1.0, 0.45)
	tw.tween_callback(ring.queue_free)


# ---------------------------------------------------------------- drawing

func _draw_tree() -> void:
	var c := _canvas
	# corner ornaments on the frame
	for p in [PANEL.position, Vector2(PANEL.end.x, PANEL.position.y), PANEL.end, Vector2(PANEL.position.x, PANEL.end.y)]:
		_diamond(c, p, 11.0, BRONZE)
		_diamond(c, p, 5.0, Color("3a2a14"))
	# branch titles
	var f := ThemeDB.fallback_font
	for b in 2:
		var br: Dictionary = Traits.BRANCHES[_race][b]
		var x := TREE_X + (-BRANCH_DX if b == 0 else BRANCH_DX)
		_text(c, str(br["name"]).to_upper(), Vector2(x, 278), 17, _col.lightened(0.2), true)
	# connections: root -> each tier 1, then down each branch
	var root_id: String = Traits.root(_race)["id"]
	for b in 2:
		var prev := root_id
		for n: Dictionary in Traits.branch(_race, b):
			_link(c, _node_pos[prev], _node_pos[n["id"]], _level(n["id"]) > 0)
			prev = n["id"]
	# nodes
	for id: String in _node_pos:
		_node(c, id)


func _link(c: Control, a: Vector2, b: Vector2, lit: bool) -> void:
	var dir := (b - a).normalized()
	var p0 := a + dir * NODE_R
	var p1 := b - dir * NODE_R
	if lit:
		c.draw_line(p0, p1, Color(_col, 0.18), 14.0, true)
		c.draw_line(p0, p1, Color(_col, 0.45), 7.0, true)
		c.draw_line(p0, p1, _col.lightened(0.35), 3.0, true)
	else:
		c.draw_line(p0, p1, Color(DIM, 0.8), 3.0, true)


func _node(c: Control, id: String) -> void:
	var p: Vector2 = _node_pos[id]
	var t := Traits.get_trait(_race, id)
	var state := _state(id)
	var lvl := _level(id)
	var root := int(t.get("branch", -1)) == -1
	var learned := lvl > 0
	var pulse := 0.5 + 0.5 * sin(_t * 3.0)
	var r := NODE_R + (6.0 if root else 0.0)
	if learned:
		c.draw_circle(p, r + 12.0, Color(_col, 0.10 + 0.05 * pulse))
		c.draw_circle(p, r + 5.0, Color(_col, 0.22))
	elif state == "available" and GameState.gold >= Traits.next_cost(_race, id, lvl):
		c.draw_circle(p, r + 8.0, Color(1.0, 0.85, 0.4, 0.08 + 0.1 * pulse))
	var fill := _col.darkened(0.55) if learned else (Color("23293a") if state == "available" else Color("1a1e29"))
	c.draw_circle(p, r, fill)
	var ring := BRONZE if state != "locked" else Color("5a4a32")
	c.draw_arc(p, r, 0.0, TAU, 48, ring, 4.0, true)
	c.draw_arc(p, r - 5.0, 0.0, TAU, 48, Color(_col if learned else DIM, 0.9 if learned else 0.5), 2.0, true)
	if id == _selected:
		c.draw_arc(p, r + 7.0, 0.0, TAU, 48, Color(1.0, 0.9, 0.55, 0.85), 2.0, true)
	var glyph: String = Keys.label(KEY_Q) if root else ["", "I", "II", "III"][int(t["tier"])]
	var gcol := _col.lightened(0.5) if learned else (TEXT if state == "available" else Color("6b7387"))
	_text(c, glyph, p + Vector2(0, 9), 26 if root else 22, gcol, true)
	if root:
		_text(c, "Lv %d/%d" % [lvl, int(t["max"])], p + Vector2(0, r + 22), 14, Color("ffe28a"), true)
	else:
		_text(c, str(t["name"]), p + Vector2(0, r + 22), 14, TEXT if state != "locked" else MUTED, true)


func _diamond(c: Control, at: Vector2, s: float, col: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -s), at + Vector2(s, 0), at + Vector2(0, s), at + Vector2(-s, 0)]), col)


func _text(c: Control, s: String, at: Vector2, size_px: int, col: Color, centred: bool) -> void:
	var f := ThemeDB.fallback_font
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var pos := at - Vector2(w / 2.0 if centred else 0.0, 0)
	c.draw_string_outline(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 5, Color(0, 0, 0, 0.85))
	c.draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)


# ---------------------------------------------------------------- widgets

func _label(text: String, size_px: int, col: Color, pos: Vector2, width: float) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = Vector2(width, 0)
	l.custom_minimum_size = Vector2(width, 0)
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


## A label that wraps inside a fixed width (wrapping must be on before the text, or the label keeps its one-line width).
func _wrapped(text: String, size_px: int, col: Color, pos: Vector2, width: float) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	l.size = Vector2(width, 0)
	l.position = pos
	l.text = text
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _button(text: String, pos: Vector2, sz: Vector2, size_px: int) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = sz
	b.add_theme_font_size_override("font_size", size_px)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", Color("ffe28a"))
	b.add_theme_color_override("font_disabled_color", Color("7d8699"))
	b.add_theme_stylebox_override("normal", _box(Color(0.1, 0.12, 0.18), FRAME, 2, 6))
	b.add_theme_stylebox_override("hover", _box(Color(0.16, 0.18, 0.26), Color("ffe28a"), 2, 6))
	b.add_theme_stylebox_override("pressed", _box(Color(0.2, 0.22, 0.3), Color("ffe28a"), 2, 6))
	b.add_theme_stylebox_override("disabled", _box(Color(0.08, 0.09, 0.12), Color("4a4f5c"), 2, 6))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	add_child(b)
	return b


func _box(bg: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	return sb
