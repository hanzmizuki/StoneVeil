class_name TeammateData
extends RefCounted
## Companions you can bring into the cave. Content only (team rule 2): balance by editing numbers here.
## Behaviour lives in scripts/teammate/teammate.gd. Looks come from PlayerVisual (same sheets as the races).
##
## Who can come: every race except the one you play (see available()).
## How many:     MAX_TEAMMATES. The Cave Mouth pick screen and the Floor both read it. Raise it later for a bigger party.
##
## attack     "melee" = arc in front of it, "ranged" = arrow toward the target
## damage     per hit (before any other bonus; companions are support, not the main damage dealer)
## cooldown   seconds between attacks;  swing = seconds it stands still while the attack animation plays
## reach      melee arc reach / arrow range in px;  arc = melee arc width in degrees
## speed      walking speed in px/s (it speeds up when it falls behind you)
## aggro      it attacks the nearest enemy inside this many px of itself
## Companions cannot be hurt in this first version: enemies still only hunt the player.

const MAX_TEAMMATES := 1
const LEASH := 320.0              # it will not chase an enemy that is farther than this from you

const TEAMMATES := {
	"human": {
		"name": "Human Knight", "blurb": "Steady sword. Fights up close.",
		"attack": "melee", "damage": 8.0, "cooldown": 0.8, "swing": 0.35,
		"reach": 52.0, "arc": 110.0, "knockback": 120.0, "speed": 170.0, "aggro": 190.0,
	},
	"elf": {
		"name": "Elf Archer", "blurb": "Shoots from range and keeps its distance.",
		"attack": "ranged", "damage": 6.0, "cooldown": 0.9, "swing": 0.5,
		"reach": 230.0, "arc": 0.0, "knockback": 90.0, "speed": 185.0, "aggro": 230.0,
	},
	"barbarian": {
		"name": "Barbarian", "blurb": "Slow and heavy. Every axe swing hurts.",
		"attack": "melee", "damage": 14.0, "cooldown": 1.3, "swing": 0.9,
		"reach": 62.0, "arc": 120.0, "knockback": 180.0, "speed": 140.0, "aggro": 170.0,
	},
}


static func get_teammate(id: String) -> Dictionary:
	return TEAMMATES.get(id, TEAMMATES["human"])


## Teammate ids the player may bring, in the races' display order (never the player's own race).
static func available(player_race: String) -> Array:
	return Races.ORDER.filter(func(id: String) -> bool: return id != player_race and TEAMMATES.has(id))
