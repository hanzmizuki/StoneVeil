extends Node
## Single global state (autoload "GameState"). Everything mutable about a run lives here.

const SAVE_PATH := "user://stoneveil_save_v1.json"

var month := 1
var gold := 20
var hp := 100
var max_hp := 100
var torch_radius := 150
var equipped_essences: Array = [null, null, null]
var floors_cleared := 0
var muted := false
var game_over_reason := ""  # not saved; passed to the GameOver scene


func tax() -> int:
	return 50 * int(pow(2, month - 1))


func reset() -> void:
	month = 1
	gold = 20
	hp = 100
	max_hp = 100
	torch_radius = 150
	equipped_essences = [null, null, null]
	floors_cleared = 0
	save()


func save() -> void:
	var data := {
		"month": month, "gold": gold, "hp": hp, "max_hp": max_hp,
		"torch_radius": torch_radius, "equipped_essences": equipped_essences,
		"floors_cleared": floors_cleared,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func load_save() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = parsed
	month = int(d.get("month", month))
	gold = int(d.get("gold", gold))
	hp = int(d.get("hp", hp))
	max_hp = int(d.get("max_hp", max_hp))
	torch_radius = int(d.get("torch_radius", torch_radius))
	equipped_essences = d.get("equipped_essences", equipped_essences)
	floors_cleared = int(d.get("floors_cleared", floors_cleared))
	return true
