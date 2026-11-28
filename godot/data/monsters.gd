class_name MonsterData
extends RefCounted
## Monster list: who spawns where and how often. Content only, no game logic (team rule 2).
## Visuals: PlayerVisual.set_character(<id>) (sprites cut by tools/slice_monster_sheets.py).
##
## Rarity:  common = most spawns, rare = a few per floor.
## Zone:    "maze" = the normal labyrinth floors, "rift" = rift areas (werewolf only spawns there).
## role:    which CP5 enemy type it plays (swarmer = fast and weak, brute = slow, long telegraph).
## Stats are starting values for Track B (CP5 enemies) to tune; balancing only changes this file.
## drops: items rolled on death (data/items.gd), each on its own chance; essence_chance adds an essence_orb.
## Gold is separate: Enemy adds it straight to GameState.run_gold.

const MONSTERS := {
	"goblin": {
		"name": "Goblin",
		"rarity": "common",
		"zone": "maze",
		"weight": 80,          # chance relative to the other monsters of the same zone
		"role": "swarmer",
		"hp": 20,
		"damage": 6,
		"speed": 150.0,
		"gold": [1, 3],        # magic stones dropped, min..max
		"essence_chance": 0.03,
		"drops": [{"id": "goblin_ear", "chance": 0.45, "count": [1, 1]}, {"id": "healing_herb", "chance": 0.12, "count": [1, 1]}],
	},
	"orc": {
		"name": "Orc",
		"rarity": "rare",
		"zone": "maze",
		"weight": 12,
		"role": "brute",
		"hp": 90,
		"damage": 18,
		"speed": 80.0,
		"gold": [6, 12],
		"essence_chance": 0.25,
		"drops": [{"id": "orc_tusk", "chance": 0.8, "count": [1, 2]}, {"id": "healing_herb", "chance": 0.3, "count": [1, 1]}],
	},
	"werewolf": {
		"name": "Werewolf",
		"rarity": "common",
		"zone": "rift",
		"weight": 80,
		"role": "swarmer",
		"hp": 45,
		"damage": 12,
		"speed": 170.0,
		"gold": [3, 6],
		"essence_chance": 0.08,
		"drops": [{"id": "wolf_pelt", "chance": 0.6, "count": [1, 1]}, {"id": "healing_herb", "chance": 0.15, "count": [1, 1]}],
	},
}


## Monster ids that can spawn in a zone.
static func in_zone(zone: String) -> Array:
	return MONSTERS.keys().filter(func(id: String) -> bool: return MONSTERS[id]["zone"] == zone)


## Pick one monster id for a zone by weight ("" if the zone has none). Pass the floor's seeded rng
## so the same seed gives the same spawns.
static func pick(zone: String, rng: RandomNumberGenerator) -> String:
	var ids := in_zone(zone)
	var total := 0
	for id in ids:
		total += int(MONSTERS[id]["weight"])
	if total <= 0:
		return ""
	var roll := rng.randi_range(1, total)
	for id in ids:
		roll -= int(MONSTERS[id]["weight"])
		if roll <= 0:
			return id
	return ids[-1]
