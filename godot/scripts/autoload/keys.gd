extends Node
## Keyboard layout helper (autoload "Keys"). Makes the game work on Dvorak, Colemak, AZERTY...
##
## Every gameplay key is bound by its POSITION on the keyboard (physical keycode), the same way the
## WASD movement actions in project.godot are. Code names a key by its QWERTY position, e.g. KEY_E is
## "the key where E sits on a QWERTY board". On Dvorak that key is labelled "." and the WASD block is ",AOE".
## Matching by position keeps the keys a hand-shaped cluster and stops a skill key from also moving you.
##
## Use:  Keys.pressed(event, KEY_E)   instead of   event.keycode == KEY_E
##       Keys.label(KEY_E)            for on-screen hints: shows what is printed on the player's key
## Hint text that must stay correct on the web connects to `labels_changed`.

signal labels_changed

var _learned := {}     # physical key -> label seen on a real key press (web builds cannot ask the OS)
var _can_ask_os := false


func _ready() -> void:
	# The layout query is not available headless or in browsers; there, labels are learned from key presses.
	_can_ask_os = DisplayServer.get_name() != "headless" and not OS.has_feature("web")


## True when `event` is a fresh press (not a key repeat) of the key at this position.
func pressed(event: InputEvent, key: Key) -> bool:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return false
	if k.physical_keycode != KEY_NONE:
		return k.physical_keycode == key
	return k.keycode == key                 # some platforms report no physical code: fall back to the label


## What is printed on the key at this position in the player's layout ("E" on QWERTY, "." on Dvorak).
func label(key: Key) -> String:
	if _learned.has(key):
		return _learned[key]
	if _can_ask_os:
		var layout_key := DisplayServer.keyboard_get_label_from_physical(key)
		if layout_key != KEY_NONE:
			return _name(layout_key)
	return _name(key)


## "WASD" on QWERTY, ",AOE" on Dvorak.
func movement_label() -> String:
	return label(KEY_W) + label(KEY_A) + label(KEY_S) + label(KEY_D)


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed:
		return
	if k.physical_keycode == KEY_NONE or k.key_label == KEY_NONE:
		return
	var seen := _name(k.key_label)
	if _learned.get(k.physical_keycode, "") != seen:
		var first := not _learned.has(k.physical_keycode)
		_learned[k.physical_keycode] = seen
		if seen != _name(k.physical_keycode) or not first:
			labels_changed.emit()


static func _name(key: Key) -> String:
	if key >= KEY_EXCLAM and key <= KEY_ASCIITILDE:     # printable: the key's own character (",", ".", "'", "A"...)
		return char(key)
	return OS.get_keycode_string(key)
