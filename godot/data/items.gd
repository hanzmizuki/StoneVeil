class_name Items
extends RefCounted
## Everything a monster can drop (content only, team rule 2). Drop chances live in data/monsters.gd.
## Items lie on the floor until the player walks up, reads them and presses E. Nothing is auto-picked.
##
## kind      material = kept in the stash if you escape, spent on race upgrades (traits) later
##           potion   = used on the spot when picked up (so leave it if you're at full HP)
##           essence  = an unknown Essence for the Altar (CP7), kept in the stash if you escape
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
		"desc": "Eat it now: +20 HP.", "heal": 20,
		"color": Color("4fd17a"),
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
