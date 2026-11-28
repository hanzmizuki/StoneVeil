class_name Items
extends RefCounted
## Everything a monster can drop (content only, team rule 2). Drop chances live in data/monsters.gd.
## Items lie on the floor until the player walks up, reads them and presses E. Nothing is auto-picked.
##
## kind      material = kept in the stash if you escape, spent on race upgrades (traits) later
##           potion   = used on the spot when picked up (so leave it if you're at full HP)
##           essence  = an unknown Essence for the Altar (CP7), kept in the stash if you escape
##           consumable = bought at the Trading Post; pack it in your bag (Tab in town) and use it in the cave
##                      use: {"heal": HP} and/or {"buff": {stat: amount}, "time": seconds}
## rarity    common / uncommon / rare / epic: sets the glow colour on the floor
## weight    bag slots it takes. The bag holds BAG_SIZE; a full bag means choosing what to leave.

const BAG_SIZE := 8

const RARITY_COLORS := {
	"common": Color("d8d8d8"),
	"uncommon": Color("6fe08a"),
	"rare": Color("5fb4ff"),
	"epic": Color("c27bff"),
}

const ITEMS := {
	"goblin_ear": {
		"name": "Goblin Ear", "kind": "material", "rarity": "common", "weight": 1,
		"desc": "A trophy. Camps trade it for upgrades.",
		"color": Color("6fa84a"),
	},
	"orc_tusk": {
		"name": "Orc Tusk", "kind": "material", "rarity": "rare", "weight": 2,
		"desc": "Heavy and sharp. Worth a lot to a tattoo artist.",
		"color": Color("efe2c4"),
	},
	"wolf_pelt": {
		"name": "Werewolf Pelt", "kind": "material", "rarity": "rare", "weight": 2,
		"desc": "Torn from a rift beast. Still warm.",
		"color": Color("6e6488"),
	},
	"healing_herb": {
		"name": "Healing Herb", "kind": "potion", "rarity": "uncommon", "weight": 0,
		"desc": "Eat it: +20 HP (on the floor you eat it at once; from the bag, press Use).", "heal": 20,
		"color": Color("4fd17a"),
	},
	"healing_potion": {
		"name": "Healing Potion", "kind": "consumable", "rarity": "uncommon", "weight": 1,
		"desc": "Drink in the cave: +40 HP.", "use": {"heal": 40},
		"color": Color("ff6b6b"),
	},
	"swift_tonic": {
		"name": "Swift Tonic", "kind": "consumable", "rarity": "uncommon", "weight": 1,
		"desc": "Drink in the cave: +25% speed for 30 s.", "use": {"buff": {"speed": 0.25}, "time": 30.0},
		"color": Color("7dffb2"),
	},
	"iron_draught": {
		"name": "Iron Draught", "kind": "consumable", "rarity": "rare", "weight": 1,
		"desc": "Drink in the cave: take 25% less damage for 30 s.", "use": {"buff": {"damage_taken": 0.25}, "time": 30.0},
		"color": Color("9fb4d8"),
	},
	"shadow_claw": {
		"name": "Shadow Claw", "kind": "material", "rarity": "rare", "weight": 1,
		"desc": "A stalker's claw. It leaves a faint purple smear.",
		"color": Color("8a5cff"),
	},
	"behemoth_horn": {
		"name": "Behemoth Horn", "kind": "material", "rarity": "epic", "weight": 2,
		"desc": "Trophy of the Whispering Ruins. Proof you beat it.",
		"color": Color("2b2533"),
	},
	"essence_orb": {
		"name": "Essence Orb", "kind": "essence", "rarity": "epic", "weight": 1,
		"desc": "An unknown Essence. Bring it home to the Altar.",
		"color": Color("b06bff"),
	},
}


static func get_item(id: String) -> Dictionary:
	return ITEMS.get(id, {})


## How many bag slots a bag dictionary (id -> count) uses.
static func bag_used(bag: Dictionary) -> int:
	var used := 0
	for id in bag:
		used += int(get_item(id).get("weight", 1)) * int(bag[id])
	return used
