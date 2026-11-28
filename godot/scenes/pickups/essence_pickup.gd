class_name EssencePickup
extends Node2D
## World-space dropped Essence Orb from an enemy.
## [F] Absorb into open slot (max 3), unlocks in Bestiary, checks Soul Strain.
## [Q] Shatter for +35 Gold.

const ORB_TEX := preload("res://assets/sprites/essence_orb.png")
const PICKUP_RADIUS := 48.0

@export var essence_data: EssenceData

var _sprite: Sprite2D
var _prompt: Label
var _player: Player
var _t := 0.0
var _near_player := false
var _err_msg := ""
var _err_t := 0.0


func _ready() -> void:
	z_index = 3
	add_to_group("essence_pickups")
	_sprite = Sprite2D.new()
	_sprite.texture = ORB_TEX
	_sprite.scale = Vector2(0.5, 0.5)
	if essence_data != null:
		_sprite.modulate = essence_data.orb_color
	add_child(_sprite)

	_prompt = Label.new()
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.position = Vector2(-160, -68)
	_prompt.size = Vector2(320, 50)
	_prompt.add_theme_font_size_override("font_size", 13)
	_prompt.add_theme_color_override("font_color", Color("ffe28a"))
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_prompt.add_theme_constant_override("outline_size", 4)
	_prompt.visible = false
	add_child(_prompt)


func set_essence(data: EssenceData) -> void:
	essence_data = data
	if _sprite != null:
		_sprite.modulate = data.orb_color


func _process(delta: float) -> void:
	_t += delta
	_sprite.position.y = sin(_t * 3.5) * 4.0
	queue_redraw()

	if _err_t > 0.0:
		_err_t -= delta
		if _err_t <= 0.0:
			_err_msg = ""

	if _player == null or not is_instance_valid(_player):
		var players := get_tree().get_nodes_in_group("player")
		if not players.is_empty():
			_player = players[0] as Player
		return

	var dist := global_position.distance_to(_player.global_position)
	_near_player = dist <= PICKUP_RADIUS
	_prompt.visible = _near_player

	if _near_player:
		_update_prompt_text()


func _update_prompt_text() -> void:
	if _err_msg != "":
		_prompt.text = _err_msg
		_prompt.add_theme_color_override("font_color", Color("ff6b6b"))
		return

	_prompt.add_theme_color_override("font_color", Color("ffe28a"))
	if essence_data == null:
		_prompt.text = "Essence Orb\n[F] Absorb   [Q] Shatter (+35g)"
		return

	var is_known: bool = GameState.is_essence_discovered(essence_data.id)
	var f_key := Keys.label(KEY_F)
	var q_key := Keys.label(KEY_Q)

	if is_known:
		_prompt.text = "%s  [%s Aura]\n%s\n[%s] Absorb (Permanent)   [%s] Shatter (+35g)" % [
			essence_data.display_name, essence_data.synergy_tag,
			essence_data.description, f_key, q_key
		]
	else:
		_prompt.text = "%s Orb  [%s Aura] — Unknown\nUnlocks in Bestiary upon absorption\n[%s] Absorb (Permanent)   [%s] Shatter (+35g)" % [
			essence_data.get_color_name(), essence_data.synergy_tag, f_key, q_key
		]


func _unhandled_input(event: InputEvent) -> void:
	if not _near_player or essence_data == null or _player == null:
		return

	if Keys.pressed(event, KEY_F) or event.is_action_pressed("absorb_essence"):
		get_viewport().set_input_as_handled()
		_absorb()
	elif Keys.pressed(event, KEY_Q) or event.is_action_pressed("shatter_essence"):
		get_viewport().set_input_as_handled()
		_shatter()


func _absorb() -> void:
	if not GameState.can_equip_essence():
		_err_msg = "Essence Slots Full (3/3)!\nShatter with [%s] for +35g" % Keys.label(KEY_Q)
		_err_t = 2.0
		AudioManager.play("purchase_denied", -2.0)
		return

	var old_strain := GameState.soul_strain_level
	GameState.equip_essence(essence_data)
	AudioManager.play("essence_pickup")
	if GameState.soul_strain_level > old_strain:
		AudioManager.play("armor_hit", -1.0)
	queue_free()


func _shatter() -> void:
	GameState.run_gold += 35
	AudioManager.play("shatter")
	queue_free()


func _draw() -> void:
	if essence_data == null:
		return
	var col := essence_data.orb_color
	var pulse := 0.5 + 0.5 * sin(_t * 4.0)
	draw_circle(Vector2(0, _sprite.position.y), 16.0 + pulse * 4.0, Color(col.r, col.g, col.b, 0.22))
	draw_arc(Vector2(0, _sprite.position.y), 20.0 + pulse * 2.0, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.5), 1.5)
