extends CanvasLayer
## The Esc menu (autoload "PauseMenu"). Two buttons for now: Resume and Exit to Main Menu.
##
## Esc opens it in the Hub and in the cave (ALLOWED below) and pauses the whole game: enemies, the 120 s clock,
## cooldowns and tweens all stop. Esc again, or Resume, closes it. Add a button by adding one line in _build().
##
## Order matters: this listens in _unhandled_input, so anything that already uses Esc gets it first and the menu only
## opens when nobody else wanted it: a shop/trait window or the bag closes first (the hub and BagPanel mark Esc as
## handled), and the next Esc opens the menu.
##
## "Exit to Main Menu" goes back to the title screen (where the Exit Game button quits the program).
## It exists in the Hub only. In the cave there is no way out of a run from this menu: you leave through an exit
## portal or you die. The menu there is just a pause (Resume only), so a bad run cannot be abandoned for free.

const ALLOWED := ["hub.tscn", "floor.tscn", "floor2.tscn"]
const TITLE_SCENE := "res://scenes/title.tscn"
const PANEL_SIZE := Vector2(400.0, 290.0)          # Hub: Resume + Exit to Main Menu
const PANEL_SIZE_CAVE := Vector2(400.0, 230.0)     # cave: Resume + the "no way out" line
const BTN_SIZE := Vector2(320.0, 56.0)

var _root: Control
var _panel: Panel
var _resume_btn: Button
var _exit_btn: Button
var _note: Label
var _open := false
var _scene: Node            # the scene that was running when the menu opened


func _ready() -> void:
	layer = 100                                    # above every HUD and panel
	process_mode = Node.PROCESS_MODE_ALWAYS        # keeps working while the game is paused
	_build()
	_root.visible = false


func is_open() -> bool:
	return _open


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _open:
		close()
	elif _can_open():
		open()
	else:
		return
	get_viewport().set_input_as_handled()


func open() -> void:
	if _open:
		return
	_open = true
	_scene = get_tree().current_scene
	var cave := _in_cave()
	_exit_btn.visible = not cave                   # no leaving a run from the menu
	_note.visible = cave
	_panel.size = PANEL_SIZE_CAVE if cave else PANEL_SIZE
	_panel.position = (Vector2(1280.0, 720.0) - _panel.size) / 2.0
	_root.visible = true
	get_tree().paused = true
	_resume_btn.grab_focus()                       # Enter / Space work right away
	AudioManager.play("click")


func close() -> void:
	if not _open:
		return
	_open = false
	_root.visible = false
	get_tree().paused = false
	_scene = null


func _process(_delta: float) -> void:
	# Safety: if the scene changed under an open menu, do not leave the game paused.
	if _open and get_tree().current_scene != _scene:
		close()


## Only in the Hub and the cave, and not while a scene is already leaving (fade-out, results screen).
func _can_open() -> bool:
	var scene := get_tree().current_scene
	if scene == null or not (scene.scene_file_path.get_file() in ALLOWED):
		return false
	return scene.get("_ended") != true and scene.get("_leaving") != true


## Back to the title screen. Hub only: nothing is lost there. The button is hidden in the cave, and this refuses
## anyway if something ever calls it there (Enter/Space on a hidden button cannot, but the guard costs nothing).
func _on_exit() -> void:
	if _in_cave():
		return
	close()                                        # unpause BEFORE the scene changes
	get_tree().change_scene_to_file(TITLE_SCENE)


func _in_cave() -> bool:
	return _scene != null and _scene.scene_file_path.get_file() in ["floor.tscn", "floor2.tscn"]


# ------------------------------------------------------------------ look

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP            # clicks must not reach the game underneath
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	var panel := Panel.new()
	_panel = panel
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("12306a")
	sb.set_border_width_all(2)
	sb.border_color = Color("ffe28a")
	sb.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", sb)
	panel.size = PANEL_SIZE
	panel.position = (Vector2(1280.0, 720.0) - PANEL_SIZE) / 2.0
	_root.add_child(panel)
	var title := Label.new()
	title.text = "PAUSED"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color("ffe28a"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = Vector2(PANEL_SIZE.x, 50.0)
	title.position = Vector2(0.0, 28.0)
	panel.add_child(title)
	var x := (PANEL_SIZE.x - BTN_SIZE.x) / 2.0
	_resume_btn = _button(panel, "Resume", Vector2(x, 110.0), close)
	_exit_btn = _button(panel, "Exit to Main Menu", Vector2(x, 184.0), _on_exit)
	_note = Label.new()                            # shown only in the cave, in the exit button's place
	_note.text = "There is no way out but an exit, or death."
	_note.add_theme_font_size_override("font_size", 16)
	_note.add_theme_color_override("font_color", Color("ff9b9b"))
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.size = Vector2(PANEL_SIZE.x, 24.0)
	_note.position = Vector2(0.0, 184.0)
	panel.add_child(_note)


func _button(parent: Control, text: String, pos: Vector2, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.size = BTN_SIZE
	b.position = pos
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_hover_color", Color("ffe28a"))
	b.add_theme_color_override("font_focus_color", Color("ffe28a"))
	for state in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color("0b1d44") if state == "pressed" else (Color("2a5cc0") if state == "hover" else Color("1a3f86"))
		s.set_corner_radius_all(6)
		if state == "focus":
			s.set_border_width_all(2)
			s.border_color = Color("ffe28a")
		b.add_theme_stylebox_override(state, s)
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b
