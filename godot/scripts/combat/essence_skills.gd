class_name EssenceSkills
extends Node
## Manages active skills and passives from equipped Monster Essences (Dungeon & Stone core loop).
## Slots 0, 1, 2 are triggered by actions skill_1, skill_2, skill_3 (keys 1, 2, 3).
## Cooldowns are penalized by +15% per Soul Strain stack.
## Healing is penalized by -25% per Soul Strain stack.

signal skill_fired(slot_idx: int, skill_id: String)

var player: Player
var cooldowns: Array[float] = [0.0, 0.0, 0.0]
var max_cooldowns: Array[float] = [1.0, 1.0, 1.0]

var _regen_timer := 0.0
var _iron_stance_timer := 0.0
var _stealth_timer := 0.0
var first_hit_ready := true


func _ready() -> void:
	player = get_parent() as Player


func _process(delta: float) -> void:
	for i in range(3):
		if cooldowns[i] > 0.0:
			cooldowns[i] = maxf(0.0, cooldowns[i] - delta)

	# Essence Passive: Regen (+1 HP per 2 seconds if Cave Troll essence equipped)
	var regen_val := GameState.get_essence_passive("regen", 0.0)
	if regen_val > 0.0 and player != null and not player.dead:
		_regen_timer += delta
		if _regen_timer >= 2.0:
			_regen_timer = 0.0
			var heal_amount := maxi(1, roundi(1.0 * (1.0 - GameState.get_soul_strain_healing_penalty())))
			GameState.hp = mini(GameState.max_hp, GameState.hp + heal_amount)

	if _iron_stance_timer > 0.0:
		_iron_stance_timer = maxf(0.0, _iron_stance_timer - delta)

	if _stealth_timer > 0.0:
		_stealth_timer = maxf(0.0, _stealth_timer - delta)
		if _stealth_timer <= 0.0 and player != null and player.racial != null:
			player.racial.drop_stealth()


func _unhandled_input(event: InputEvent) -> void:
	if player == null or player.dead or (player.combat != null and not player.combat.enabled):
		return

	if event.is_action_pressed("skill_1") or Keys.pressed(event, KEY_1):
		_trigger_slot(0)
	elif event.is_action_pressed("skill_2") or Keys.pressed(event, KEY_2):
		_trigger_slot(1)
	elif event.is_action_pressed("skill_3") or Keys.pressed(event, KEY_3):
		_trigger_slot(2)


func _trigger_slot(slot_idx: int) -> void:
	if slot_idx < 0 or slot_idx >= GameState.equipped_essences.size():
		return
	var ess_id: Variant = GameState.equipped_essences[slot_idx]
	if ess_id == null or str(ess_id) == "":
		return
	var ess: EssenceData = GameState.get_essence_resource(ess_id)
	if ess == null or ess.active_skill_id == "":
		return

	if cooldowns[slot_idx] > 0.0:
		AudioManager.play("purchase_denied", -6.0)
		return

	# Apply Soul Strain cooldown penalty (+15% per stack)
	var penalty_mult := 1.0 + GameState.get_soul_strain_cooldown_penalty()
	var cd := ess.cooldown * penalty_mult
	cooldowns[slot_idx] = cd
	max_cooldowns[slot_idx] = cd

	_execute_skill(ess.active_skill_id, ess)
	skill_fired.emit(slot_idx, ess.active_skill_id)


func _execute_skill(skill_id: String, ess: EssenceData) -> void:
	match skill_id:
		"dash":
			# Quick lunge / dash forward in facing direction
			var dir: Vector2 = player.facing.normalized()
			player.velocity = dir * 480.0
			player.move_and_slide()
			AudioManager.play("dodge", -2.0)
			var tw := create_tween()
			tw.tween_property(player.visual, "modulate:a", 0.35, 0.08)
			tw.tween_property(player.visual, "modulate:a", 1.0, 0.12)

		"iron_stance":
			# -75% damage taken for 3.0 seconds
			_iron_stance_timer = 3.0
			AudioManager.play("armor_hit", -1.0)
			var tw := create_tween()
			tw.tween_property(player.visual, "modulate", Color(0.6, 0.8, 1.2), 0.2)
			tw.tween_interval(2.6)
			tw.tween_property(player.visual, "modulate", Color.WHITE, 0.2)

		"lifesteal_bite":
			# Deal 15 damage in 60px radius and leech up to 15 HP
			AudioManager.play("cleave", -1.0)
			var hit_any := false
			for e in get_tree().get_nodes_in_group("enemies"):
				var enemy := e as Node2D
				if enemy != null and enemy.global_position.distance_to(player.global_position) <= 64.0:
					if enemy.has_method("apply_hit"):
						enemy.apply_hit(15.0, player.global_position, 120.0)
						hit_any = true
			if hit_any:
				var heal_val := maxi(1, roundi(15.0 * (1.0 - GameState.get_soul_strain_healing_penalty())))
				GameState.hp = mini(GameState.max_hp, GameState.hp + heal_val)
				AudioManager.play("heal", -2.0)

		"stun_slam":
			# AoE Stun Slam: 18 damage and 340 knockback in 100px radius
			AudioManager.play("boss_slam", -2.0)
			RoarRing.spawn(player.get_parent(), player.global_position, 100.0)
			if player.combat != null:
				player.combat.shake(6.0, 0.3)
			for e in get_tree().get_nodes_in_group("enemies"):
				var enemy := e as Node2D
				if enemy != null and enemy.global_position.distance_to(player.global_position) <= 100.0:
					if enemy.has_method("apply_hit"):
						enemy.apply_hit(18.0, player.global_position, 340.0)

		"stealth":
			# Vanish into shadows for 4 seconds (next hit deals 2x damage)
			_stealth_timer = 4.0
			if player.racial != null:
				player.racial.stealthed = true
			AudioManager.play("shadow_veil", -2.0)

		"shockwave":
			# Slow shockwave: 140px radius knocking back all enemies
			AudioManager.play("roar", -1.0)
			RoarRing.spawn(player.get_parent(), player.global_position, 140.0)
			if player.combat != null:
				player.combat.shake(7.0, 0.35)
			for e in get_tree().get_nodes_in_group("enemies"):
				var enemy := e as Node2D
				if enemy != null and enemy.global_position.distance_to(player.global_position) <= 140.0:
					if enemy.has_method("apply_hit"):
						enemy.apply_hit(12.0, player.global_position, 280.0)


func is_iron_stance_active() -> bool:
	return _iron_stance_timer > 0.0


func get_slot_essence(slot_idx: int) -> EssenceData:
	if slot_idx < 0 or slot_idx >= GameState.equipped_essences.size():
		return null
	var id: Variant = GameState.equipped_essences[slot_idx]
	if id == null or str(id) == "":
		return null
	return GameState.get_essence_resource(id)


func get_cooldown_left(slot_idx: int) -> float:
	if slot_idx >= 0 and slot_idx < cooldowns.size():
		return cooldowns[slot_idx]
	return 0.0


func get_cooldown_ratio(slot_idx: int) -> float:
	if slot_idx >= 0 and slot_idx < cooldowns.size() and max_cooldowns[slot_idx] > 0.0:
		return cooldowns[slot_idx] / max_cooldowns[slot_idx]
	return 0.0
