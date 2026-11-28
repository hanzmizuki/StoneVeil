class_name MonsterData
extends RefCounted
## Monster list: who spawns where and how often. Content only, no game logic (team rule 2).
## Visuals: PlayerVisual.set_character(<id>) (sprites cut by tools/slice_monster_sheets.py).
##
## Rarity:  common = most spawns, rare = a few per floor.
## Zone:    "maze" = Level 1 labyrinth, "rift" = rift areas (werewolf only), "ruins" = Level 2 (Whispering Ruins),
##          "boss" = placed by hand by its level, never rolled. A list means several zones.
## role:    which CP5 enemy type it plays (swarmer = fast and weak, brute = slow, long telegraph).
## Stats are starting values for Track B (CP5 enemies) to tune; balancing only changes this file.
## drops: items rolled on death (data/items.gd), each on its own chance; essence_chance adds an essence_orb.
## Gold is separate: Enemy adds it straight to GameState.run_gold.
##
## Optional combat fields (missing = the Enemy defaults, so goblin/orc/werewolf play as before):
##   radius        body size in px            attack_range  starts the telegraph this close
##   telegraph     red warning before a hit   aggro         notices the player this far away
##   recover       pause after an attack      lunge_mult    lunge speed x walk speed
##   attacks       list of moves, picked by weight among those in range:
##                 {"kind": "lunge", "anim": <strip>, "weight": w}                    dash into the player
##                 {"kind": "slam",  "anim": <strip>, "weight": w, "radius": px,      ground hit: hurts everyone
##                  "damage_mult": x, "telegraph": s, "range": px}                    inside a ring, can't be dodged by
##                                                                                    standing still, only by leaving it
##   boss          true = big HP bar-free fight, the level opens its gate when it dies

const MONSTERS := {
	"goblin": {
		"name": "Goblin",
		"rarity": "common",
		"zone": ["maze", "ruins"],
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
	"shadow_stalker": {
		"name": "Shadow Stalker",
		"rarity": "common",
		"zone": "ruins",
		"weight": 160,         # Level 2: about 2 stalkers for every goblin
		"role": "swarmer",
		"hp": 38,
		"damage": 10,
		"speed": 175.0,
		"gold": [3, 6],
		"essence_chance": 0.06,
		"drops": [{"id": "shadow_claw", "chance": 0.5, "count": [1, 1]}, {"id": "healing_herb", "chance": 0.12, "count": [1, 1]}],
		"radius": 12.0,
		"aggro": 260.0,        # a hunter: notices you from farther away than a goblin
		"attack_range": 70.0,  # pounces from a distance
		"telegraph": 0.5,
		"lunge_mult": 3.6,
		"attacks": [
			{"kind": "lunge", "anim": "attack", "weight": 2},     # pounce leap
			{"kind": "lunge", "anim": "attack2", "weight": 1, "range": 40.0},   # claw swipe when already close
		],
	},
	"shadow_behemoth": {
		"name": "Shadow Behemoth",
		"rarity": "boss",
		"zone": "boss",
		"weight": 0,
		"role": "boss",
		"boss": true,
		"hp": 420,
		"damage": 16,
		"speed": 70.0,
		"gold": [60, 90],
		"essence_chance": 1.0, # always drops an Essence (CP9 rule for bosses)
		"drops": [{"id": "behemoth_horn", "chance": 1.0, "count": [1, 1]}, {"id": "shadow_claw", "chance": 1.0, "count": [2, 3]}],
		"radius": 22.0,
		"aggro": 300.0,
		"attack_range": 64.0,
		"telegraph": 0.8,
		"recover": 1.0,
		"lunge_mult": 2.2,
		"attacks": [
			{"kind": "lunge", "anim": "attack", "weight": 3},                                 # heavy claw swipe
			{"kind": "slam", "anim": "slam", "weight": 2, "radius": 96.0, "damage_mult": 1.6,  # ground slam AoE
			 "telegraph": 1.1, "range": 110.0},
		],
	},
}


## Monster ids that can spawn in a zone ("zone" may be one zone or a list).
static func in_zone(zone: String) -> Array:
	return MONSTERS.keys().filter(func(id: String) -> bool:
		var z: Variant = MONSTERS[id]["zone"]
		return zone in z if z is Array else z == zone)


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
