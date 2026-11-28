class_name RacialSystem
extends RefCounted
## Turns bought trait levels (GameState.trait_levels, data/traits.gd) into numbers the rest of the game uses.
## Combat, movement and enemies only call stat("damage"), never look at traits themselves, so adding a
## trait is a data change in data/traits.gd.

## Sum of one stat over every trait the player owns (levels x per_level), plus free race passives.
static func stat(name: String) -> float:
	var total := 0.0
	for t: Dictionary in Traits.for_race(GameState.race):
		var lvl := GameState.trait_level(t["id"])
		if lvl > 0 and t.has("per_level"):
			total += float(t["per_level"].get(name, 0.0)) * lvl
	return total


## Free passives of the race (gold bonus, elf noise and sight).
static func passive(name: String, default_value := 0.0) -> float:
	return float(Traits.PASSIVE.get(GameState.race, {}).get(name, default_value))


## Recompute max HP from the race base plus traits; any HP gained is also healed (a reward, not a trap).
static func apply_to_state() -> void:
	# the ONE max HP formula: race base + trait bonuses + Essence bonuses (GameState._apply_essence_passives calls this)
	var new_max := GameState.base_max_hp + roundi(stat("max_hp")) + roundi(GameState.get_essence_passive("max_hp", 0.0))
	var gained := new_max - GameState.max_hp
	GameState.max_hp = new_max
	if gained > 0:
		GameState.hp = mini(new_max, GameState.hp + gained)
	GameState.hp = mini(GameState.hp, GameState.max_hp)


## Racial active skill (key Q): its level-scaled numbers, or an empty dictionary when not unlocked.
static func active() -> Dictionary:
	for t: Dictionary in Traits.for_race(GameState.race):
		if t.has("active"):
			var lvl := GameState.trait_level(t["id"])
			if lvl <= 0:
				return {}
			var a: Dictionary = t["active"]
			var out := {"id": t["id"], "label": a["label"], "level": lvl}
			out["cooldown"] = maxf(4.0, float(a.get("base_cd", 15.0)) + float(a.get("cd_per_level", 0.0)) * (lvl - 1))
			out["duration"] = float(a.get("base_dur", 0.0)) + float(a.get("dur_per_level", 0.0)) * (lvl - 1)
			out["radius"] = float(a.get("radius", 0.0)) + float(a.get("radius_per_level", 0.0)) * (lvl - 1)
			out["damage"] = float(a.get("dmg", 0.0)) + float(a.get("dmg_per_level", 0.0)) * (lvl - 1)
			out["crit"] = float(a.get("crit", 1.0)) + float(a.get("crit_per_level", 0.0)) * (lvl - 1)
			return out
	return {}


## Short text for HUD/tooltips: "Surge Lv2".
static func active_label() -> String:
	var a := active()
	return "" if a.is_empty() else "%s Lv%d" % [a["label"], a["level"]]
