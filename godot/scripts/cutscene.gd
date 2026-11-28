class_name Cutscene
extends Control
## Plays one video full screen, then goes to the next scene. Space, Esc, Enter or a click skips it.
##
## Use:  Cutscene.play_then("res://assets/video/barbarian_intro.ogv", "res://scenes/hub.tscn")
## Godot only plays Ogg Theora (.ogv) video. If the file is missing (not converted yet), the cutscene is
## skipped and the game goes straight on, so it can never block the player.
## The music is stopped while it plays (the video has its own sound). The mute key still works: the video
## plays through the Master bus.

const SCENE := "res://scenes/cutscene.tscn"
const FADE_TIME := 0.6
const HINT_TIME := 4.0             # the "skip" hint fades out after this many seconds

static var video_path := ""
static var next_scene := "res://scenes/hub.tscn"

var _player: VideoStreamPlayer
var _black: ColorRect
var _hint: Label
var _leaving := false
var _t := 0.0


static func play_then(video: String, then_scene: String) -> void:
	video_path = video
	next_scene = then_scene
	var tree := Engine.get_main_loop() as SceneTree
	if video == "" or not ResourceLoader.exists(video):
		tree.change_scene_to_file(then_scene)     # no video yet: carry on as if there were none
		return
	tree.change_scene_to_file(SCENE)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var stream := load(video_path) as VideoStream if ResourceLoader.exists(video_path) else null
	if stream == null:
		_leave.call_deferred()            # opened with no video: move on once this scene has finished loading
		return
	AudioManager.stop_ambient()
	_player = VideoStreamPlayer.new()
	_player.stream = stream
	_player.expand = true
	_player.set_anchors_preset(Control.PRESET_FULL_RECT)
	_player.finished.connect(_leave)
	add_child(_player)
	_hint = Label.new()
	_hint.text = "Space / Esc / click: skip"
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.position = Vector2(-260, -44)
	add_child(_hint)
	_black = ColorRect.new()                     # fades in from black, and back to black at the end
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)
	create_tween().tween_property(_black, "color:a", 0.0, FADE_TIME)
	_player.play()


func _process(delta: float) -> void:
	_t += delta
	if _hint != null and _t > HINT_TIME:
		_hint.modulate.a = maxf(0.0, _hint.modulate.a - delta)


func _unhandled_input(event: InputEvent) -> void:
	if _leaving:
		return
	var skip := false
	if event is InputEventKey and event.pressed and not event.echo:
		skip = event.keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]
	elif event is InputEventMouseButton and event.pressed:
		skip = true
	if skip:
		get_viewport().set_input_as_handled()
		_leave()


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	if _black == null:
		get_tree().change_scene_to_file(next_scene)
		return
	var tw := create_tween()
	tw.tween_property(_black, "color:a", 1.0, FADE_TIME)
	if _player != null:
		tw.parallel().tween_property(_player, "volume_db", -40.0, FADE_TIME)
	tw.tween_callback(func() -> void: get_tree().change_scene_to_file(next_scene))
