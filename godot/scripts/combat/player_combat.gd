class_name PlayerCombat
extends Node
## The player's two attacks. Child of Player (player.gd adds it), so combat work stays out of player.gd.
##   LMB  light attack, the slash: a short arc in front of the player toward the mouse.
##   RMB  heavy attack, the barbarian Roar: knocks back everything around the player and
##        halves damage taken for a moment. 3 s cooldown.
##
## Enemy contract (CP5): an enemy is in the group "enemies" and has
##   apply_hit(damage: float, from: Vector2, knockback: float)
## `from` is the attacker's position; knock the enemy away from it by `knockback` px/s.
## Player damage (CP5): multiply incoming damage by player.combat.damage_multiplier().

signal light_started
signal roar_used
signal hit_landed(enemy: Node)

# Light attack (slash)
const LIGHT_COOLDOWN := 0.4
const LIGHT_DAMAGE := 10.0
const LIGHT_REACH := 52.0        # px from the player's centre
const LIGHT_ARC_DEG := 110.0     # total width of the arc
const LIGHT_KNOCKBACK := 140.0
const LIGHT_ANIM := "attack_sweep"
const LIGHT_HIT_FRAME := 2       # frame of the sweep where the axe lands

# Heavy attack (Roar)
const ROAR_COOLDOWN := 3.0
const ROAR_RADIUS := 120.0
const ROAR_DAMAGE := 0.0         # the roar shoves; it does not hurt
const ROAR_KNOCKBACK := 340.0
const ROAR_GUARD_TIME := 1.5     # seconds of reduced damage after roaring
const ROAR_GUARD_MULT := 0.5     # incoming damage x0.5 while guarding

var _player: Player
var _light_left := 0.0
var _roar_left := 0.0
var _guard_left := 0.0
var _swing_dir := Vector2.RIGHT


func _ready() -> void:
	_player = get_parent() as Player
	_player.visual.attack_hit.connect(_on_swing_landed)


func _process(delta: float) -> void:
	_light_left = maxf(0.0, _light_left - delta)
	_roar_left = maxf(0.0, _roar_left - delta)
	_guard_left = maxf(0.0, _guard_left - delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			light_attack()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			roar()


## Returns false while the cooldown is running.
func light_attack() -> bool:
	if _light_left > 0.0:
		return false
	_light_left = LIGHT_COOLDOWN
	_swing_dir = _player.facing
	_player.visual.play_attack(_swing_dir, LIGHT_ANIM, LIGHT_HIT_FRAME)
	light_started.emit()
	return true


## Returns false while the cooldown is running.
func roar() -> bool:
	if _roar_left > 0.0:
		return false
	_roar_left = ROAR_COOLDOWN
	_guard_left = ROAR_GUARD_TIME
	AudioManager.play("roar")
	_player.visual.play_roar()
	RoarRing.spawn(_player.get_parent(), _player.global_position, ROAR_RADIUS)
	_shake(5.0, 0.3)
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Node2D
		if enemy != null and enemy.global_position.distance_to(_player.global_position) <= ROAR_RADIUS:
			_hit(enemy, ROAR_DAMAGE, ROAR_KNOCKBACK)
	roar_used.emit()
	return true


func roar_remaining() -> float:
	return _roar_left


func light_remaining() -> float:
	return _light_left


func is_guarding() -> bool:
	return _guard_left > 0.0


## Multiply incoming damage by this.
func damage_multiplier() -> float:
	return ROAR_GUARD_MULT if _guard_left > 0.0 else 1.0


func _on_swing_landed() -> void:
	var half_arc := deg_to_rad(LIGHT_ARC_DEG) / 2.0
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Node2D
		if enemy == null:
			continue
		var to_enemy := enemy.global_position - _player.global_position
		if to_enemy.length() <= LIGHT_REACH and absf(_swing_dir.angle_to(to_enemy)) <= half_arc:
			_hit(enemy, LIGHT_DAMAGE, LIGHT_KNOCKBACK)


## Quick camera shake (works with whichever Camera2D is active).
func _shake(strength: float, time: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var tween := create_tween()
	for i in 6:
		var amt := strength * (1.0 - float(i) / 6.0)
		tween.tween_property(cam, "offset", Vector2(randf_range(-amt, amt), randf_range(-amt, amt)), time / 7.0)
	tween.tween_property(cam, "offset", Vector2.ZERO, time / 7.0)


func _hit(enemy: Node2D, damage: float, knockback: float) -> void:
	if enemy.has_method("apply_hit"):
		enemy.apply_hit(damage, _player.global_position, knockback)
	hit_landed.emit(enemy)
