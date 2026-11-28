extends Control
## Title screen: the key art (assets/ui/title_art.jpg) fills the screen; title and buttons sit inside
## the dark archway in its middle, so the three heroes stay visible on both sides.
## Life on top of the still image: slow push-in, flickering torch light, rising embers, a fade-in.
## Positions are in the 1280x720 base resolution (the window stretches with canvas_items).

const ART := preload("res://assets/ui/title_art.jpg")
const TITLE_COLOR := Color("aee3ff")
const GLOW := Color(0.35, 0.8, 1.0, 0.22)
const GOLD := Color("ffe3a3")
const OUTLINE := Color("05060d")
const BTN_FILL := Color(0.03, 0.05, 0.12, 0.82)
const BTN_FILL_HOVER := Color(0.06, 0.1, 0.22, 0.9)
const BTN_EDGE := Color("6fb8e8")
const BTN_EDGE_HOVER := Color("ffe28a")
const BTN_WIDTH := 300.0   # the archway is about 310 px wide at 1280x720
# torch flames and the brazier in the art (1280x720 coordinates)
const FLAMES := [Vector2(98, 150), Vector2(318, 248), Vector2(1186, 150), Vector2(958, 248), Vector2(890, 505)]

var _glows: Array[Sprite2D] = []
var _t := 0.0


func _ready() -> void:
	AudioManager.play_music("menu")  # starts after the first click/key (browser audio unlock)
	_add_art()
	_add_torch_light()
	_add_embers()
	_add_vignette()

	var intro: Array[Control] = []
	intro.append(_glow_title())
	intro.append(_divider(306))
	intro.append(_outlined(UI.label(self, "Survive the labyrinth.  Pay the tax.  Stay alive.", 318, 19, GOLD), 6))
	intro.append(_style(UI.button(self, "New Game", 400, _new_game, BTN_WIDTH)))
	if GameState.has_save():
		intro.append(_style(UI.button(self, "Continue", 466, _continue, BTN_WIDTH)))
	# A browser tab cannot be closed by the game (quit() there just freezes the page), so the button is desktop-only.
	if not OS.has_feature("web"):
		var exit_y := 532.0 if GameState.has_save() else 466.0
		intro.append(_style(UI.button(self, "Exit Game", exit_y, _exit_game, BTN_WIDTH)))
	intro.append(_outlined(UI.label(self, "WASD move    Mouse aim    LMB attack    RMB roar    Esc menu", 688, 15, Color("b9c7e6")), 4))
	# In a browser nothing can play until the first click, so say so. It disappears the moment sound is on.
	if OS.has_feature("web") and not AudioManager.is_unlocked():
		var hint := _outlined(UI.label(self, "Click anywhere to turn the sound on", 598, 19, Color("ffe28a")), 5)
		AudioManager.unlocked.connect(hint.queue_free, CONNECT_ONE_SHOT)
		intro.append(hint)
	_play_intro(intro)


func _process(delta: float) -> void:
	_t += delta
	for i in _glows.size():
		var g := _glows[i]
		var flicker := 0.78 + 0.12 * sin(_t * (7.0 + i)) + 0.1 * sin(_t * (13.0 + 2.0 * i) + i)
		g.modulate.a = flicker
		g.scale = Vector2.ONE * (0.95 + 0.06 * flicker)


# ---------------------------------------------------------------- background

func _add_art() -> void:
	var bg := ColorRect.new()                 # shows only if the art is ever missing
	bg.color = OUTLINE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var art := TextureRect.new()
	art.texture = ART
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED   # fills any window, crops the edges
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR        # painted art, not pixel art
	art.pivot_offset = Vector2(640, 330)                         # zoom toward the archway
	add_child(art)
	# very slow push-in and back, so the still image breathes
	var zoom := create_tween().set_loops()
	zoom.tween_property(art, "scale", Vector2(1.045, 1.045), 18.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	zoom.tween_property(art, "scale", Vector2.ONE, 18.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _add_torch_light() -> void:
	var tex := _radial(Color(1.0, 0.62, 0.25, 0.42), Color(1.0, 0.4, 0.1, 0.0), 256)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for p: Vector2 in FLAMES:
		var s := Sprite2D.new()
		s.texture = tex
		s.position = p
		s.material = add
		add_child(s)
		_glows.append(s)


func _add_embers() -> void:
	var e := CPUParticles2D.new()
	e.position = Vector2(640, 735)
	e.amount = 46
	e.lifetime = 7.0
	e.preprocess = 7.0                         # already floating when the screen appears
	e.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	e.emission_rect_extents = Vector2(660, 8)
	e.direction = Vector2(0, -1)
	e.spread = 22.0
	e.gravity = Vector2(6, -10)
	e.initial_velocity_min = 18.0
	e.initial_velocity_max = 55.0
	e.angular_velocity_min = -40.0
	e.angular_velocity_max = 40.0
	e.scale_amount_min = 1.5
	e.scale_amount_max = 3.5
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.75, 0.35, 0.0))
	ramp.add_point(0.15, Color(1.0, 0.7, 0.3, 0.95))
	ramp.set_color(1, Color(1.0, 0.3, 0.1, 0.0))
	e.color_ramp = ramp
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	e.material = add
	add_child(e)


func _add_vignette() -> void:
	# dark edges and a darker floor, so the eye goes to the archway and the bottom text stays readable
	var radial := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_offset(0, 0.55)
	g.set_color(1, Color(0.01, 0.015, 0.04, 0.6))
	radial.gradient = g
	radial.fill = GradientTexture2D.FILL_RADIAL
	radial.fill_from = Vector2(0.5, 0.45)
	radial.fill_to = Vector2(1.05, 0.45)
	_overlay(radial)
	var floor_tex := GradientTexture2D.new()
	var f := Gradient.new()
	f.set_color(0, Color(0, 0, 0, 0))
	f.set_offset(0, 0.78)
	f.set_color(1, Color(0.01, 0.015, 0.04, 0.8))
	floor_tex.gradient = f
	floor_tex.fill_from = Vector2(0, 0)
	floor_tex.fill_to = Vector2(0, 1)
	_overlay(floor_tex)


func _overlay(tex: Texture2D) -> void:
	var r := TextureRect.new()
	r.texture = tex
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)


func _radial(inner: Color, outer: Color, size: int) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, inner)
	g.set_color(1, outer)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = size
	t.height = size
	return t


# ---------------------------------------------------------------- title block

func _glow_title() -> Control:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var spaced := FontVariation.new()
	spaced.base_font = ThemeDB.fallback_font
	spaced.spacing_glyph = 6
	spaced.variation_embolden = 0.5
	# soft cyan halo: the same word with a huge, see-through outline, drawn first
	for layer in [[GLOW, 34], [Color(0.35, 0.8, 1.0, 0.35), 16]]:
		var halo := UI.label(box, "STONEVEIL", 192, 88, Color(0, 0, 0, 0))
		halo.add_theme_font_override("font", spaced)
		halo.add_theme_color_override("font_outline_color", layer[0])
		halo.add_theme_constant_override("outline_size", layer[1])
	var title := _outlined(UI.label(box, "STONEVEIL", 192, 88, TITLE_COLOR), 10)
	title.add_theme_font_override("font", spaced)
	return box


func _divider(y: float) -> Control:
	# a thin line - diamond - line under the title, like a rune seal
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	for side in [-1, 1]:
		var line := ColorRect.new()
		line.color = Color(0.43, 0.72, 0.91, 0.85)
		line.size = Vector2(120, 2)
		line.position = Vector2(640 + (14 if side > 0 else -134), y)
		box.add_child(line)
	var gem := ColorRect.new()
	gem.color = GOLD
	gem.size = Vector2(9, 9)
	gem.pivot_offset = Vector2(4.5, 4.5)
	gem.position = Vector2(635.5, y - 3.5)
	gem.rotation_degrees = 45
	box.add_child(gem)
	return box


func _outlined(l: Label, size: int) -> Label:
	l.add_theme_color_override("font_outline_color", OUTLINE)
	l.add_theme_constant_override("outline_size", size)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 3)
	return l


# ---------------------------------------------------------------- buttons

func _style(b: Button) -> Button:
	for state in ["normal", "hover", "pressed", "focus"]:
		var hot: bool = state != "normal"
		var sb := StyleBoxFlat.new()
		sb.bg_color = BTN_FILL_HOVER if hot else BTN_FILL
		sb.border_color = BTN_EDGE_HOVER if hot else BTN_EDGE
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(4)
		sb.shadow_color = Color(1.0, 0.85, 0.45, 0.35) if hot else Color(0.35, 0.75, 1.0, 0.18)
		sb.shadow_size = 10 if hot else 6
		sb.content_margin_top = 9
		sb.content_margin_bottom = 9
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_color_override("font_color", Color("e6f2ff"))
	b.add_theme_color_override("font_outline_color", OUTLINE)
	b.add_theme_constant_override("outline_size", 4)
	b.pivot_offset = Vector2(BTN_WIDTH / 2.0, 24)
	b.mouse_entered.connect(_grow.bind(b, 1.05))
	b.mouse_exited.connect(_grow.bind(b, 1.0))
	b.focus_entered.connect(_grow.bind(b, 1.05))
	b.focus_exited.connect(_grow.bind(b, 1.0))
	return b


func _grow(b: Button, to: float) -> void:
	create_tween().tween_property(b, "scale", Vector2(to, to), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- intro

func _play_intro(items: Array[Control]) -> void:
	var fade := ColorRect.new()
	fade.color = Color.BLACK
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	create_tween().tween_property(fade, "modulate:a", 0.0, 0.9)
	var delay := 0.35
	for c in items:
		var end_y := c.position.y
		c.modulate.a = 0.0
		c.position.y = end_y + 12.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(c, "modulate:a", 1.0, 0.5).set_delay(delay)
		tw.tween_property(c, "position:y", end_y, 0.5).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		delay += 0.12
	get_tree().create_timer(1.0).timeout.connect(fade.queue_free)


func _exit_game() -> void:
	get_tree().quit()


func _new_game() -> void:
	get_tree().change_scene_to_file("res://scenes/race_select.tscn")


func _continue() -> void:
	GameState.load_save()
	get_tree().change_scene_to_file("res://scenes/hub.tscn")
