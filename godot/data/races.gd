class_name Races
extends RefCounted
## The three playable races. Content only (team rule 2): balance by editing numbers here.
## Visuals: PlayerVisual.set_character(<id>). Combat reads "attack" below (scripts/combat/player_combat.gd).
##
## hp        starting max HP for a new game
## speed     multiplier on Player.BASE_SPEED
## damage    multiplier on the base light-attack damage
## attack    "melee" = arc in front of the player, "ranged" = arrow toward the mouse
## intro     optional cutscene video played once, right after choosing the race (scenes/cutscene.tscn)
## anim      attack strip to play, hit_frame = frame where the blow/arrow lands
## cooldown  seconds between light attacks, reach = melee arc reach in px

const ORDER := ["human", "elf", "barbarian"]

const RACES := {
	"human": {
		"name": "Human",
		"blurb": "Balanced knight. Reliable sword slash, decent HP and speed.",
		"intro": "res://assets/video/human_intro.ogv",   # motion-comic cutscene, made by tools/make_cutscene.py human
		"hp": 100, "speed": 1.0, "damage": 1.0,
		"attack": "melee", "anim": "attack", "hit_frame": 2, "cooldown": 0.40, "reach": 52.0,
	},
	"elf": {
		"name": "Elf",
		"blurb": "Fast and fragile archer. Shoots arrows from range, keep your distance.",
		"intro": "res://assets/video/elf_intro.ogv",   # motion-comic cutscene, made by tools/make_cutscene.py elf
		"hp": 70, "speed": 1.2, "damage": 0.8,
		"attack": "ranged", "anim": "attack", "hit_frame": 4, "cooldown": 0.55, "reach": 260.0,
	},
	"barbarian": {
		"name": "Barbarian",
		"blurb": "Slow tank with a heavy axe smash. Hits hard, takes a beating.",
		"intro": "res://assets/video/barbarian_intro.ogv",   # cutscene after picking this race (Ogg Theora); missing = no cutscene
		"hp": 140, "speed": 0.85, "damage": 1.5,
		# overhead smash (raise, hold, swing, axe hits the ground on frame 4); ~0.7 s, so the cooldown
		# is longer than the swing. "attack_sweep" is the forward push that looked like a spear jab.
		"attack": "melee", "anim": "attack", "hit_frame": 4, "cooldown": 0.8, "reach": 62.0,
	},
}


static func get_race(id: String) -> Dictionary:
	return RACES.get(id, RACES["human"])
