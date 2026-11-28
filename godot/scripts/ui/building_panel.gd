class_name BuildingPanel
extends Control
## The small window that opens when you press F at a building. One class for every building: the owner
## (scripts/hub.gd) calls open(title, subtitle, rows) with a list of buttons and closes it with close().
## rows = [{"text": String, "enabled": bool, "on_press": Callable, "note": String (optional, small text under it)}]
## Esc or walking out of the zone closes it (the owner handles both). While it is open, movement is frozen.

signal closed

const W := 560.0
const FADE := 0.12

var _title: Label
var _sub: Label
var _rows_box: VBoxContainer
var _msg: Label
var _panel: Panel


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP         # clicks must not fall through to the map
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_panel = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("12306a")
	sb.set_border_width_all(2)
	sb.border_color = Color("ffe28a")
	sb.set_corner_radius_all(8)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.position = Vector2((1280.0 - W) / 2.0, 150.0)
	_panel.size = Vector2(W, 420.0)
	add_child(_panel)
	_title = _lbl(26, Color("ffe28a"), 16.0)
	_sub = _lbl(17, Color("c8d6ee"), 54.0)
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART      # long subtitles wrap inside the panel instead of spilling out
	_sub.custom_minimum_size = Vector2(W - 48.0, 0.0)
	_sub.size = Vector2(W - 48.0, 0.0)
	_sub.position.x = 24.0
	_rows_box = VBoxContainer.new()
	_rows_box.position = Vector2(24, 96)
	_rows_box.size = Vector2(W - 48.0, 240)
	_rows_box.add_theme_constant_override("separation", 8)
	_panel.add_child(_rows_box)
	_msg = _lbl(17, Color("ff9b9b"), 372.0)


func _lbl(size_px: int, col: Color, y: float) -> Label:
	var l := Label.new()
	l.position = Vector2(0, y)
	l.size = Vector2(W, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	_panel.add_child(l)
	return l


func is_open() -> bool:
	return visible


func open(title: String, subtitle: String, rows: Array) -> void:
	_title.text = title
	_sub.text = subtitle
	# the subtitle may wrap to 2 lines: start the buttons below it, not at a fixed height
	var sub_lines := 1 if subtitle.length() < 62 else 2
	_rows_box.position.y = 80.0 + 24.0 * sub_lines
	set_rows(rows)
	_msg.text = ""
	if not visible:
		modulate.a = 0.0
		visible = true
		create_tween().tween_property(self, "modulate:a", 1.0, FADE)


## Replace the buttons (after a purchase the numbers change, so the owner calls this again).
func set_rows(rows: Array) -> void:
	for c in _rows_box.get_children():
		c.queue_free()
	for r: Dictionary in rows:
		var b := Button.new()
		b.text = str(r.get("text", ""))
		b.disabled = not bool(r.get("enabled", true))
		b.custom_minimum_size = Vector2(W - 48.0, 46)
		b.add_theme_font_size_override("font_size", 20)
		var cb: Callable = r.get("on_press", Callable())
		if cb.is_valid():
			b.pressed.connect(cb)
		_rows_box.add_child(b)
		var note := str(r.get("note", ""))
		if note != "":
			var n := Label.new()
			n.text = note
			n.add_theme_font_size_override("font_size", 14)
			n.add_theme_color_override("font_color", Color("9fb3d9"))
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # long notes wrap inside the panel instead of
			n.custom_minimum_size = Vector2(W - 48.0, 0.0)     # stretching every button past its right edge
			_rows_box.add_child(n)
	_fit(rows)


## Grow the window to fit its rows (a long shop list used to spill out of the bottom), centred on screen.
func _fit(rows: Array) -> void:
	var h := 0.0
	for r: Dictionary in rows:
		h += 46.0 + 8.0
		var note := str(r.get("note", ""))
		if note != "":
			h += 19.0 * _note_lines(note) + 8.0
	var total := clampf(_rows_box.position.y + h + 56.0, 420.0, 680.0)
	_panel.size.y = total
	_panel.position.y = maxf(20.0, (720.0 - total) / 2.0)
	_rows_box.size.y = h
	_msg.position.y = total - 44.0


## Rough line count of a wrapped note (14 px font, about 7 px per character across the button width).
func _note_lines(note: String) -> int:
	return maxi(1, ceili(note.length() * 7.0 / (W - 48.0)))


func say(s: String) -> void:
	_msg.text = s
	var tw := create_tween()          # a short shake for "cannot", nothing for good news
	if s != "":
		tw.tween_property(_panel, "position:x", _panel.position.x + 4.0, 0.04)
		tw.tween_property(_panel, "position:x", _panel.position.x - 4.0, 0.06)
		tw.tween_property(_panel, "position:x", (1280.0 - W) / 2.0, 0.04)


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()
