class_name UI
extends RefCounted
## Tiny helpers so scenes can build their UI in code (keeps .tscn files minimal).

const BTN_BG := Color("12306a")
const HOVER := Color("ffe28a")


static func background(parent: Control) -> void:
	var bg := ColorRect.new()
	bg.color = Color("05060d")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(bg)


static func label(parent: Control, text: String, y: float, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, y)
	l.size = Vector2(1280, 0)
	parent.add_child(l)
	return l


static func button(parent: Control, text: String, y: float, on_press: Callable, width := 420.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 0)
	b.position = Vector2(640.0 - width / 2.0, y)
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_color_override("font_hover_color", HOVER)
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = BTN_BG
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		b.add_theme_stylebox_override(state, sb)
	b.pressed.connect(func() -> void: AudioManager.play("click"))
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b
