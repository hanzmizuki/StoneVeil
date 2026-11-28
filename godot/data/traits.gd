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

## Each race has a TRAIT TREE (bought at your own race's camp on the explore map):
##   root      the racial Q skill, levels 1-3 (tier 0, needs nothing)
##   branch 0 / branch 1   three nodes each, tier 1 -> 2 -> 3, one level each; a node needs the tier before
##                         it in the SAME branch. Both branches can be learned; gold is the limit.
## Node fields: id, name, max, cost (gold per level), branch (-1 = root, 0 = left, 1 = right), tier,
## desc, per_level (stats) or active (the Q skill). The root keeps its old id so old saves keep their Q level.
const TIER_COST := [0, 50, 110, 200]

const BRANCHES := {
	"barbarian": [
		{"name": "Berserker", "blurb": "Hit harder, faster, louder."},
		{"name": "Juggernaut", "blurb": "Take the beating and keep swinging."},
	],
	"elf": [
		{"name": "Sharpshooter", "blurb": "Every arrow counts."},
		{"name": "Windrunner", "blurb": "Never where they swing."},
	],
	"human": [
		{"name": "Swordmaster", "blurb": "Discipline turned into a blade."},
		{"name": "Bulwark", "blurb": "The shield that does not break."},
	],
}

const TRAITS := {
	"barbarian": [
		{
			"id": "tat_surge", "name": "Unbreakable", "max": 3, "cost": [60, 120, 200], "branch": -1, "tier": 0,
			"desc": "[Q] Ultimate. The tattoos blaze: nothing can hurt you and you hit 30% harder for 3 s (+0.75 s per level). Cooldown 40 s, 5 s less per level.",
			"active": {"label": "Unbreakable", "base_cd": 40.0, "cd_per_level": -5.0, "base_dur": 3.0, "dur_per_level": 0.75},
		},
		{"id": "bb_cleave", "name": "Heavy Cleave", "max": 1, "branch": 0, "tier": 1,
		 "desc": "The axe bites deeper. +20% damage.", "per_level": {"damage": 0.20}},
		{"id": "bb_charge", "name": "Reckless Charge", "max": 1, "branch": 0, "tier": 2,
		 "desc": "Charge in without fear. +10% speed and +10% damage, but 5% more damage taken.",
		 "per_level": {"speed": 0.10, "damage": 0.10, "damage_taken": -0.05}},
		{"id": "bb_slam", "name": "Earthshatter Slam", "max": 1, "branch": 0, "tier": 3,
		 "desc": "Every swing cracks the ground: a shockwave worth 60% of your damage, and +10% damage.",
		 "per_level": {"aura_wave": 0.6, "damage": 0.10}},
		{"id": "bb_hide", "name": "Thick Hide", "max": 1, "branch": 1, "tier": 1,
		 "desc": "Skin like boiled leather. +30 max HP and 4% less damage taken.",
		 "per_level": {"max_hp": 30, "damage_taken": 0.04}},
		{"id": "bb_parry", "name": "Iron Haft Parry", "max": 1, "branch": 1, "tier": 2,
		 "desc": "Block with the axe handle. 8% chance to parry a hit completely, 5% less damage taken.",
		 "per_level": {"evasion": 0.08, "damage_taken": 0.05}},
		{"id": "bb_rage", "name": "Undying Rage", "max": 1, "branch": 1, "tier": 3,
		 "desc": "Pain only feeds you. Heal 8% of the damage you deal and regenerate 1 HP per second.",
		 "per_level": {"lifesteal": 0.08, "regen": 1.0}},
	],
	"elf": [
		{
			"id": "shadow_veil", "name": "Spirit Bloom", "max": 3, "cost": [60, 120, 200], "branch": -1, "tier": 0,
			"desc": "[Q] Ultimate. The forest floods you: full heal and 100 max HP for 5 s (+1 s per level). When it ends you are full again at your normal max. Cooldown 45 s, 5 s less per level.",
			"active": {"label": "Bloom", "base_cd": 45.0, "cd_per_level": -5.0, "base_dur": 5.0, "dur_per_level": 1.0},
		},
		{"id": "el_sight", "name": "Keen Sight", "max": 1, "branch": 0, "tier": 1,
		 "desc": "Aim for the gaps. +15% arrow damage.", "per_level": {"arrow_damage": 0.15}},
		{"id": "el_gale", "name": "Piercing Gale", "max": 1, "branch": 0, "tier": 2,
		 "desc": "Arrows ride the wind through one extra enemy, and +5% arrow damage.",
		 "per_level": {"pierce": 1, "arrow_damage": 0.05}},
		{"id": "el_starfall", "name": "Starfall Volley", "max": 1, "branch": 0, "tier": 3,
		 "desc": "Loose faster and deadlier: 15% faster shooting, +15% arrow damage, and venom (3 damage/s).",
		 "per_level": {"cooldown": 0.15, "arrow_damage": 0.15, "poison": 3.0}},
		{"id": "el_feet", "name": "Fleet Footwork", "max": 1, "branch": 1, "tier": 1,
		 "desc": "Light on your feet. +8% speed.", "per_level": {"speed": 0.08}},
		{"id": "el_leap", "name": "Evasive Leap", "max": 1, "branch": 1, "tier": 2,
		 "desc": "Twist away from blows. 12% chance to dodge a hit.", "per_level": {"evasion": 0.12}},
		{"id": "el_phantom", "name": "Phantom Step", "max": 1, "branch": 1, "tier": 3,
		 "desc": "Half here, half gone. +6% speed, 8% more dodge and 10% faster shooting.",
		 "per_level": {"speed": 0.06, "evasion": 0.08, "cooldown": 0.10}},
	],
	"human": [
		{
			"id": "aura_burst", "name": "Aura Release", "max": 3, "cost": [60, 120, 200], "branch": -1, "tier": 0,
			"desc": "[Q] Ultimate. Let the aura out: 130% attack, top speed and 120 max HP for 6 s (+1 s per level). Ends full at your normal max. Cooldown 45 s, 5 s less per level.",
			"active": {"label": "Release", "base_cd": 45.0, "cd_per_level": -5.0, "base_dur": 6.0, "dur_per_level": 1.0},
		},
		{"id": "hu_edge", "name": "Disciplined Edge", "max": 1, "branch": 0, "tier": 1,
		 "desc": "Clean, practised cuts. +15% damage.", "per_level": {"damage": 0.15}},
		{"id": "hu_lunge", "name": "Vanguard Lunge", "max": 1, "branch": 0, "tier": 2,
		 "desc": "Close the distance. 12% faster attacks and +5% speed.", "per_level": {"cooldown": 0.12, "speed": 0.05}},
		{"id": "hu_tempest", "name": "Blade Tempest", "max": 1, "branch": 0, "tier": 3,
		 "desc": "Your aura follows the blade: every swing throws a piercing slash worth 60% of your damage.",
		 "per_level": {"aura_wave": 0.6}},
		{"id": "hu_shield", "name": "Reinforced Shield", "max": 1, "branch": 1, "tier": 1,
		 "desc": "Iron-banded shield. +20 max HP and 5% less damage taken.",
		 "per_level": {"max_hp": 20, "damage_taken": 0.05}},
		{"id": "hu_riposte", "name": "Shield Riposte", "max": 1, "branch": 1, "tier": 2,
		 "desc": "Block and strike back. 6% chance to block a hit, 7% less damage taken, +5% damage.",
		 "per_level": {"evasion": 0.06, "damage_taken": 0.07, "damage": 0.05}},
		{"id": "hu_aegis", "name": "Aegis Bastion", "max": 1, "branch": 1, "tier": 3,
		 "desc": "A wall that walks. +15 max HP, 8% less damage taken and 1 HP per second regeneration.",
		 "per_level": {"max_hp": 15, "damage_taken": 0.08, "regen": 1.0}},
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


## Gold needed for the NEXT level of a trait (-1 when maxed). Branch nodes cost TIER_COST[tier].
static func next_cost(race: String, id: String, level: int) -> int:
	var t := get_trait(race, id)
	if t.is_empty() or level >= int(t["max"]):
		return -1
	if t.has("cost"):
		return int(t["cost"][level])
	return int(TIER_COST[int(t.get("tier", 1))])


static func root(race: String) -> Dictionary:
	for t: Dictionary in for_race(race):
		if int(t.get("branch", -1)) == -1:
			return t
	return {}


## The 3 nodes of one branch (0 = left, 1 = right), tier 1 first.
static func branch(race: String, b: int) -> Array:
	var out := for_race(race).filter(func(t: Dictionary) -> bool: return int(t.get("branch", -1)) == b)
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["tier"]) < int(y["tier"]))
	return out


## The node that must be learned first ({} = none: the root and tier-1 nodes).
static func requirement(race: String, id: String) -> Dictionary:
	var t := get_trait(race, id)
	var tier := int(t.get("tier", 0))
	if tier <= 1:
		return {}
	for n: Dictionary in branch(race, int(t["branch"])):
		if int(n["tier"]) == tier - 1:
			return n
	return {}


## How many branch nodes are learned (0-6), used for how strongly the racial glow shows.
static func learned_nodes(race: String, levels: Dictionary) -> int:
	var n := 0
	for t: Dictionary in for_race(race):
		if int(t.get("branch", -1)) >= 0 and int(levels.get(t["id"], 0)) > 0:
			n += 1
	return n
