class_name BagPanel
extends Control
## The bag window, opened with Tab (added by LootManager on the town and cave scenes).
##   town: two lists, Stash (kept at home) and Bag (carried into the cave). Pack / Unpack moves one item.
##         The player stands still while it is open.
##   cave: the bag only. Use drinks a potion or tonic; Drop leaves the item on the floor. The game keeps running.
## Items in the bag are lost if you die or give up, and go to the stash when you escape (LootManager).

const W := 760.0
const H := 470.0
const BG := Color("161b27")
const FRAME := Color("b8894a")
const TEXT := Color("e6ecf8")
const MUTED := Color("9aa6bd")

var in_town := false
var _panel: Panel
var _msg: Label
var _lists: Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func is_open() -> bool:
	return visible


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func open() -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("_any_open") and scene._any_open():
		return                                     # a building panel is already open in town
	visible = true
	_freeze(true)
	_rebuild()
	AudioManager.play("item_pickup", -10.0)


func close() -> void:
	if not visible:
		return
	visible = false
	_freeze(false)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		toggle()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_cancel"):
		close()                                    # Esc closes the bag, never gives up the run
		get_viewport().set_input_as_handled()


func _freeze(on: bool) -> void:
	if not in_town:
		return
	var p := get_tree().get_first_node_in_group("player") as Player
	if p != null:
		p.set_physics_process(not on)
		p.velocity = Vector2.ZERO


# ---------------------------------------------------------------- layout

func _rebuild() -> void:
	for c in get_children():
		c.queue_free()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var w := W if in_town else 430.0
	_panel = Panel.new()
	_panel.position = Vector2((1280.0 - w) / 2.0, (720.0 - H) / 2.0)
	_panel.size = Vector2(w, H)
	_panel.add_theme_stylebox_override("panel", _box(BG, FRAME, 3, 10))
	add_child(_panel)
	var title := "BAG  &  STASH" if in_town else "BAG"
	_lbl(_panel, title, 24, Color("ffe28a"), Vector2(0, 14), w, true)
	var sub := "Pack what you want to carry into the cave. Lose it if you fall." if in_town \
		else "Use potions and tonics. Drop what you don't need. (Tab / Esc to close)"
	_lbl(_panel, sub, 14, MUTED, Vector2(0, 48), w, true)
	_lists = Control.new()
	_lists.position = Vector2(20, 80)
	_lists.size = Vector2(w - 40, H - 130)
	_panel.add_child(_lists)
	if in_town:
		_column("STASH  (at home)", GameState.stash, Vector2(0, 0), (w - 60) / 2.0, "pack")
		_column("BAG  %d/%d" % [Items.bag_used(GameState.bag), Items.BAG_SIZE], GameState.bag, Vector2((w - 60) / 2.0 + 20, 0), (w - 60) / 2.0, "unpack")
	else:
		_column("BAG  %d/%d" % [Items.bag_used(GameState.bag), Items.BAG_SIZE], GameState.bag, Vector2.ZERO, w - 40, "use")
	_msg = _lbl(_panel, "", 15, Color("ff9b9b"), Vector2(0, H - 40), w, true)
	var close_b := _button("Close  [Tab]", Vector2(w - 150, H - 46), Vector2(130, 32))
	close_b.pressed.connect(close)
	_panel.add_child(close_b)


func _column(header: String, items: Dictionary, pos: Vector2, width: float, mode: String) -> void:
	var col := Control.new()
	col.position = pos
	col.size = Vector2(width, _lists.size.y)
	_lists.add_child(col)
	var bg := Panel.new()
	bg.size = col.size
	bg.add_theme_stylebox_override("panel", _box(Color(0.05, 0.07, 0.11, 0.9), Color("4a3a24"), 1, 6))
	col.add_child(bg)
	_lbl(col, header, 16, Color("c9a15a"), Vector2(12, 8), width - 24, false)
	var box := VBoxContainer.new()
	box.position = Vector2(10, 38)
	box.size = Vector2(width - 20, col.size.y - 46)
	box.add_theme_constant_override("separation", 6)
	col.add_child(box)
	if items.is_empty():
		_lbl(box, "empty", 15, MUTED, Vector2.ZERO, width - 20, false)
		return
	for id in items:
		var key := str(id)
		var it := Items.get_item(key)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		box.add_child(row)
		var dot := ColorRect.new()
		dot.color = it.get("color", Color.WHITE)
		dot.custom_minimum_size = Vector2(10, 10)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)
		var name_l := Label.new()
		name_l.text = "%s  x%d" % [str(it.get("name", key)), int(items[id])]
		name_l.tooltip_text = str(it.get("desc", ""))
		name_l.mouse_filter = Control.MOUSE_FILTER_PASS
		name_l.add_theme_font_size_override("font_size", 15)
		name_l.add_theme_color_override("font_color", Items.RARITY_COLORS.get(str(it.get("rarity", "common")), TEXT))
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.clip_text = true
		row.add_child(name_l)
		match mode:
			"pack":
				row.add_child(_small("Pack >", _act.bind("pack", key)))
			"unpack":
				row.add_child(_small("< Unpack", _act.bind("unpack", key)))
			"use":
				var kind := str(it.get("kind", ""))
				if kind == "consumable" or kind == "potion":
					row.add_child(_small("Use", _act.bind("use", key)))
				row.add_child(_small("Drop", _act.bind("drop", key)))


# ---------------------------------------------------------------- actions

func _act(what: String, id: String) -> void:
	var err := ""
	match what:
		"pack":
			err = GameState.pack(id)
		"unpack":
			GameState.unpack(id)
		"use":
			err = _use(id)
		"drop":
			_drop(id)
	if err != "":
		AudioManager.play("purchase_denied", -4.0)
	else:
		AudioManager.play("click", -6.0)
	_rebuild()
	_msg.text = err


func _use(id: String) -> String:
	var it := Items.get_item(id)
	var p := get_tree().get_first_node_in_group("player") as Player
	if p == null or p.dead:
		return "You can't use that now."
	var use: Dictionary = it.get("use", {})
	var heal := int(use.get("heal", it.get("heal", 0)))
	if heal > 0 and not use.has("buff") and GameState.hp >= GameState.max_hp:
		return "Full HP. Keep it for later."
	if heal > 0:
		GameState.hp = mini(GameState.max_hp, GameState.hp + heal)
		AudioManager.play("potion", -3.0)
	if use.has("buff"):
		p.racial.add_item_buff(use["buff"], float(use.get("time", 20.0)))
		AudioManager.play("skill_ready", -4.0)
	_take_one(id)
	return ""


func _drop(id: String) -> void:
	var p := get_tree().get_first_node_in_group("player") as Player
	if p != null:
		var item := LootItem.new()
		item.id = id
		item.count = 1
		item.position = p.position + Vector2(18, 10)
		p.get_parent().add_child(item)
	_take_one(id)
	AudioManager.play("item_drop", -4.0)


func _take_one(id: String) -> void:
	GameState.bag[id] = int(GameState.bag.get(id, 0)) - 1
	if int(GameState.bag[id]) <= 0:
		GameState.bag.erase(id)


# ---------------------------------------------------------------- widgets

func _lbl(parent: Control, text: String, size_px: int, col: Color, pos: Vector2, width: float, centred: bool) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = Vector2(width, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centred else HORIZONTAL_ALIGNMENT_LEFT
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _small(text: String, cb: Callable) -> Button:
	var b := _button(text, Vector2.ZERO, Vector2(0, 28))
	b.custom_minimum_size = Vector2(76, 28)
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(cb)
	return b


func _button(text: String, pos: Vector2, sz: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", Color("ffe28a"))
	b.add_theme_stylebox_override("normal", _box(Color(0.1, 0.12, 0.18), FRAME, 1, 5))
	b.add_theme_stylebox_override("hover", _box(Color(0.16, 0.18, 0.26), Color("ffe28a"), 1, 5))
	b.add_theme_stylebox_override("pressed", _box(Color(0.2, 0.22, 0.3), Color("ffe28a"), 1, 5))
	return b


func _box(bg: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	return sb
