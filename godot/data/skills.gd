class_name Skills
extends RefCounted
## The two free active skills of each race (content only, team rule 2). Keys: E and R.
## The ultimate on Q is the root of the trait tree (data/traits.gd "active"), bought at your camp.
## scripts/racial/player_skills.gd runs them; balance by editing numbers here.
##
## kind      guard   = take less damage for `dur` seconds (`guard` = share removed), move at `slow` speed
##           wave    = shockwave around you: `dmg` x your damage multiplier, `radius` px, `knockback`
##           heal    = restore `heal` HP at once
##           arrow   = a charged arrow (plays the elf's charge animation): `mult` x damage, pierces `pierce`
##                     enemies, element rotates through ELEMENTS
## riposte   (guard only) your next swing after guarding deals this many times damage

const SKILLS := {
	"barbarian": {
		"E": {"id": "iron_guard", "name": "Iron Guard", "kind": "guard", "cd": 10.0, "dur": 2.5, "guard": 0.7, "slow": 0.5,
			"desc": "Brace behind the axe: 70% less damage for 2.5 s, moving at half speed."},
		"R": {"id": "earthshaker", "name": "Earthshaker", "kind": "wave", "cd": 9.0, "radius": 110.0, "dmg": 22.0, "knockback": 340.0,
			"color": Color("ff8a3d"), "desc": "Slam the ground: hurts and throws back everything around you."},
	},
	"human": {
		"E": {"id": "aura_wave_e", "name": "Aura Burst", "kind": "wave", "cd": 10.0, "radius": 110.0, "dmg": 20.0, "knockback": 360.0,
			"color": Color("9fd8ff"), "desc": "Release a ring of aura: hurts and shoves back everything nearby."},
		"R": {"id": "shield_guard", "name": "Shield Guard", "kind": "guard", "cd": 9.0, "dur": 2.0, "guard": 0.6, "slow": 0.7, "riposte": 2.0,
			"desc": "Raise the shield: 60% less damage for 2 s, and your next swing hits twice as hard."},
	},
	"elf": {
		"E": {"id": "spirit_mend", "name": "Spirit Mend", "kind": "heal", "cd": 14.0, "heal": 25,
			"desc": "The forest knits you back together: heal 25 HP."},
		"R": {"id": "elemental_arrow", "name": "Elemental Arrow", "kind": "arrow", "cd": 7.0, "mult": 2.5, "pierce": 3,
			"desc": "A charged arrow: 250% damage, pierces 3 enemies. Its element rotates Venom, Storm, Flame."},
	},
}

## Elemental Arrow elements, in the order they rotate.
## poison: damage per second for 4 s   knockback: px/s push   bonus: extra damage multiplier
const ELEMENTS := [
	{"name": "Venom", "color": Color("7dffb2"), "poison": 5.0, "knockback": 140.0, "bonus": 1.0},
	{"name": "Storm", "color": Color("9fd8ff"), "poison": 0.0, "knockback": 460.0, "bonus": 1.0},
	{"name": "Flame", "color": Color("ff8a3d"), "poison": 0.0, "knockback": 160.0, "bonus": 1.3},
]

## Elf auto-aim: an enemy this close to the mouse, or inside this cone of the aim, becomes the target.
const AIM_MOUSE_RADIUS := 70.0
const AIM_CONE_DEG := 28.0


## Skill / trait id -> icon file in assets/ui/skills/. Covers E, R, the Q ultimates (trait ids) and the free passives.
const ICONS := {
	"iron_guard": "iron_guard", "earthshaker": "earthshaker", "tat_surge": "unbreakable",
	"aura_wave_e": "aura_burst", "shield_guard": "shield_guard", "aura_burst": "aura_release",
	"spirit_mend": "spirit_mend", "elemental_arrow": "elemental_arrow", "shadow_veil": "spirit_bloom",
}
## Free racial passive icons, by race.
const PASSIVE_ICONS := {"barbarian": "tattoos", "elf": "essence", "human": "aura"}


static func for_race(race: String) -> Dictionary:
	return SKILLS.get(race, SKILLS["human"])


## The icon texture for a skill or trait id, or null when there is none.
static func icon(id: String) -> Texture2D:
	var file: String = ICONS.get(id, "")
	return _load_icon(file)


static func passive_icon(race: String) -> Texture2D:
	return _load_icon(PASSIVE_ICONS.get(race, ""))


static func _load_icon(file: String) -> Texture2D:
	var path := "res://assets/ui/skills/%s.png" % file
	if file == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D
