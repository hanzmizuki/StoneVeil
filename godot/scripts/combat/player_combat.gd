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


var _race: Dictionary = {}
var enabled := true            # false in town (no fighting on the map): blocks LMB, RMB and the Q skill


func _ready() -> void:
	_player = get_parent() as Player
	_race = Races.get_race(GameState.race)   # light attack comes from data/races.gd
	_player.visual.attack_hit.connect(_on_swing_landed)


func _process(delta: float) -> void:
	_light_left = maxf(0.0, _light_left - delta)
	_roar_left = maxf(0.0, _roar_left - delta)
	_guard_left = maxf(0.0, _guard_left - delta)


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			light_attack()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			roar()
	elif event is InputEventKey:
		# Keys are matched by position (Keys autoload), so Dvorak/Colemak/AZERTY players get the same hand shape.
		if Keys.pressed(event, KEY_Q):
			_player.racial.use_active()     # the ultimate (root of the trait tree)
		elif Keys.pressed(event, KEY_E):
			_player.skills.cast("E")
		elif Keys.pressed(event, KEY_R):
			_player.skills.cast("R")


## Returns false while the cooldown is running.
func light_attack() -> bool:
	if not enabled or _light_left > 0.0 or _player.dead:
		return false
	var cd_mult := maxf(0.4, 1.0 - RacialSystem.stat("cooldown"))
	if GameState.hp < GameState.max_hp * 0.5:
		cd_mult *= maxf(0.4, 1.0 - GameState.get_essence_passive("frenzy", 0.0))
	_light_left = float(_race.get("cooldown", LIGHT_COOLDOWN)) * cd_mult
	_swing_dir = auto_aim(_player.facing)
	_player.visual.play_attack(_swing_dir, str(_race.get("anim", LIGHT_ANIM)), int(_race.get("hit_frame", LIGHT_HIT_FRAME)))
	light_started.emit()
	return true


## Ranged races lock on: an enemy near the mouse, or inside a narrow cone of the aim, becomes the target.
## Melee races keep the raw aim. Returns the direction to shoot.
func auto_aim(aim: Vector2) -> Vector2:
	if _race.get("attack", "melee") != "ranged":
		return aim
	var mouse := _player.get_global_mouse_position()
	var reach := float(_race.get("reach", 260.0))
	var best: Node2D = null
	var best_score := INF
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Node2D
		if enemy == null or not enemy.visible:
			continue
		var to_enemy := enemy.global_position - _player.global_position
		if to_enemy.length() > reach:
			continue
		var near_mouse := enemy.global_position.distance_to(mouse)
		var in_cone := absf(aim.angle_to(to_enemy)) <= deg_to_rad(Skills.AIM_CONE_DEG)
		if near_mouse > Skills.AIM_MOUSE_RADIUS and not in_cone:
			continue
		var score := near_mouse if near_mouse <= Skills.AIM_MOUSE_RADIUS else 1000.0 + to_enemy.length()
		if score < best_score:
			best_score = score
			best = enemy
	return aim if best == null else (best.global_position - _player.global_position).normalized()


## Elemental Arrow (elf R): play the charge animation; the arrow leaves on its release frame.
func charge_shot() -> void:
	_light_left = 0.6
	_swing_dir = auto_aim(_player.facing)
	_player.visual.play_attack(_swing_dir, "attack_charged", 2)


## Returns false while the cooldown is running.
func roar() -> bool:
	if not enabled or _roar_left > 0.0 or _player.dead:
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


## Multiply incoming damage by this: the Roar guard, tattoos / Iron Will, and the Surge buff.
func damage_multiplier() -> float:
	var m := ROAR_GUARD_MULT if _guard_left > 0.0 else 1.0
	m *= maxf(0.2, 1.0 - RacialSystem.stat("damage_taken") - _player.racial.buff("damage_taken"))
	if _player.skills != null:
		m *= _player.skills.guard_multiplier()      # Iron Guard / Shield Guard
	return m


## Outgoing damage multiplier: race x traits x active buff (Surge).
func outgoing_multiplier() -> float:
	var m := float(_race.get("damage", 1.0)) * (1.0 + RacialSystem.stat("damage") + _player.racial.buff("damage"))
	if _player.racial != null and _player.racial.stealthed:
		m *= maxf(1.0, GameState.get_essence_passive("first_hit", 1.0))
	return m


func _on_swing_landed() -> void:
	var dmg := LIGHT_DAMAGE * outgoing_multiplier()
	if _race.get("attack", "melee") == "ranged":
		var special: Dictionary = _player.skills.take_special_arrow() if _player.skills != null else {}
		if not special.is_empty():                                # Elemental Arrow (elf R)
			var el: Dictionary = special["element"]
			Arrow.fire(_player.get_parent(), _player.global_position, _swing_dir,
					dmg * (1.0 + RacialSystem.stat("arrow_damage")) * float(special["mult"]) * float(el["bonus"]),
					float(el["knockback"]), float(_race.get("reach", 260.0)) * 1.3,
					maxf(float(el["poison"]), RacialSystem.stat("poison")), int(special["pierce"]), true)
			AudioManager.play("spit", -1.0)
			return
		var crit: float = _player.racial.consume_crit()          # Shadow Veil: the next arrow hits harder
		var arrow_mult := 1.0 + RacialSystem.stat("arrow_damage")
		var pierce := roundi(RacialSystem.stat("pierce"))           # Piercing Gale (trait tree)
		Arrow.fire(_player.get_parent(), _player.global_position, _swing_dir, dmg * arrow_mult * crit,
				LIGHT_KNOCKBACK, float(_race.get("reach", 260.0)), RacialSystem.stat("poison"), pierce, crit > 1.0)
		AudioManager.play("spit", -4.0)
		return
	if _player.skills != null:
		dmg *= _player.skills.take_riposte()                       # Shield Guard: the swing after a block hits harder
	var half_arc := deg_to_rad(LIGHT_ARC_DEG) / 2.0
	var reach := float(_race.get("reach", LIGHT_REACH))
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Node2D
		if enemy == null:
			continue
		var to_enemy := enemy.global_position - _player.global_position
		if to_enemy.length() <= reach and absf(_swing_dir.angle_to(to_enemy)) <= half_arc:
			_hit(enemy, dmg, LIGHT_KNOCKBACK)
	# Human: Aura Blade throws a piercing slash of aura along the swing
	var aura := RacialSystem.stat("aura_wave")
	if aura > 0.0:
		AuraWave.fire(_player.get_parent(), _player.global_position, _swing_dir, dmg * aura)


## Quick camera shake (works with whichever Camera2D is active).
func shake(strength: float, time: float) -> void:
	_shake(strength, time)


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
	# Barbarian: War Tattoo life steal (only from damage actually dealt, never from the Roar's zero damage)
	var steal := RacialSystem.stat("lifesteal")
	if steal > 0.0 and damage > 0.0:
		GameState.hp = mini(GameState.max_hp, GameState.hp + maxi(1, roundi(damage * steal)))
	hit_landed.emit(enemy)
