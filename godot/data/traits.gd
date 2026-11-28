class_name Traits
extends RefCounted
## Racial traits (content only, team rule 2). Each race has a racial identity and 3 upgradeable traits,
## bought in the Hub with gold (so they compete with the tax: the manhwa "grow stronger or stay solvent" tension).
## Add a trait = add one entry here. Effects are summed by scripts/racial/racial_system.gd.
##
## per_level   stat -> amount added per level. Stats the game understands:
##   max_hp (+HP)  damage (+x melee/ranged damage)  damage_taken (-x incoming)  lifesteal (x of damage dealt)
##   regen (HP/s)  speed (+x move speed)  evasion (dodge chance)  cooldown (-x light-attack cooldown)
##   aura_wave (x of damage as a piercing aura slash)  arrow_damage (+x)  pierce (extra enemies)  poison (dps)
## active      the racial skill on key Q. base_cd / cd_per_level (negative = faster), power, duration.

const RACIAL := {
	"barbarian": {
		"name": "Ancestral Tattoos",
		"blurb": "Tribal marks of inherited strength. They glow as the power wakes.",
		"color": Color("ff6a2b"),
	},
	"human": {
		"name": "Aura",
		"blurb": "Willpower made visible. The more you train, the brighter it burns.",
		"color": Color("9fd8ff"),
	},
	"elf": {
		"name": "Spirit Essence",
		"blurb": "A bond with nature. Elves hear the forest: quieter steps, sharper sight.",
		"color": Color("7dffb2"),
	},
}

# Free racial passives (no purchase needed)
const PASSIVE := {
	"barbarian": {"max_hp": 0},
	"human": {"gold_bonus": 0.10},                 # adaptable: +10% gold from every source
	"elf": {"noise": 0.6, "sight": 1.3},           # Silent Movement (enemies notice at 60% range), Spirit Sight (see 30% farther)
}

const TRAITS := {
	"barbarian": [
		{
			"id": "tat_blood", "name": "Blood Tattoo", "max": 3, "cost": [40, 90, 160],
			"desc": "Tattoo of the Bear. +25 max HP and 5% less damage taken per level.",
			"per_level": {"max_hp": 25, "damage_taken": 0.05},
		},
		{
			"id": "tat_war", "name": "War Tattoo", "max": 3, "cost": [40, 90, 160],
			"desc": "Tattoo of the Wolf. +15% damage and 4% life steal per level.",
			"per_level": {"damage": 0.15, "lifesteal": 0.04},
		},
		{
			"id": "tat_surge", "name": "Ancestral Surge", "max": 3, "cost": [60, 120, 200],
			"desc": "[Q] The tattoos blaze: +50% damage, +20% speed, -30% damage taken for a few seconds.",
			"active": {"label": "Surge", "base_cd": 24.0, "cd_per_level": -3.0, "base_dur": 3.5, "dur_per_level": 1.5},
		},
	],
	"human": [
		{
			"id": "aura_blade", "name": "Aura Blade", "max": 3, "cost": [40, 90, 160],
			"desc": "Each swing also throws a piercing aura slash worth 40% of your damage per level.",
			"per_level": {"aura_wave": 0.4},
		},
		{
			"id": "aura_will", "name": "Iron Will", "max": 3, "cost": [40, 90, 160],
			"desc": "Fighting spirit. +15 max HP, 4% less damage taken and 0.5 HP/s regeneration per level.",
			"per_level": {"max_hp": 15, "damage_taken": 0.04, "regen": 0.5},
		},
		{
			"id": "aura_burst", "name": "Aura Burst", "max": 3, "cost": [60, 120, 200],
			"desc": "[Q] Release your aura: a shockwave that damages and shoves back everything nearby.",
			"active": {"label": "Burst", "base_cd": 14.0, "cd_per_level": -2.0, "radius": 90.0, "radius_per_level": 20.0, "dmg": 18.0, "dmg_per_level": 14.0},
		},
	],
	"elf": [
		{
			"id": "shadow_veil", "name": "Shadow Veil", "max": 3, "cost": [60, 120, 200],
			"desc": "[Q] Vanish. Enemies lose you, you move faster, and your next arrow strikes for double or more.",
			"active": {"label": "Veil", "base_cd": 18.0, "cd_per_level": -2.0, "base_dur": 3.0, "dur_per_level": 1.0, "crit": 2.0, "crit_per_level": 0.5},
		},
		{
			"id": "spirit_arrow", "name": "Venom Spirit Arrow", "max": 3, "cost": [40, 90, 160],
			"desc": "Arrows carry Spirit Essence: +12% damage, natural venom (2.5 damage/s for 4 s) and piercing from level 2.",
			"per_level": {"arrow_damage": 0.12, "poison": 2.5},
		},
		{
			"id": "agility", "name": "Elven Agility", "max": 3, "cost": [40, 90, 160],
			"desc": "+6% speed, 7% evasion and 7% faster shooting per level.",
			"per_level": {"speed": 0.06, "evasion": 0.07, "cooldown": 0.07},
		},
	],
}


static func for_race(race: String) -> Array:
	return TRAITS.get(race, TRAITS["human"])


static func racial(race: String) -> Dictionary:
	return RACIAL.get(race, RACIAL["human"])


static func get_trait(race: String, id: String) -> Dictionary:
	for t: Dictionary in for_race(race):
		if t["id"] == id:
			return t
	return {}


## Gold needed for the NEXT level of a trait (-1 when maxed).
static func next_cost(race: String, id: String, level: int) -> int:
	var t := get_trait(race, id)
	if t.is_empty() or level >= int(t["max"]):
		return -1
	return int(t["cost"][level])
