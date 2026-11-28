class_name Level2Map
extends RefCounted
## Level 2: the Whispering Ruins (design sheet: godot/assets/design/level2_concept.jpg). Content only: edit the
## map here, scripts/maze/floor2.gd builds it. One character = one 32 px tile, row 0 at the top.
##
## Legend (walk = the player can walk there; solid tiles get collision)
##   .  grass (walk)          :  dirt (walk)             =  ruin stone path (walk)
##   ~  river (solid)         b  stone bridge (walk)     s  stairs up to the sanctum (walk)
##   T  tree (solid)          ,  thick undergrowth (solid, between trees)
##   W  ruin wall (solid)     #  cliff (solid)           R  rune floor of the sanctum (walk)
##   P  spawn portal: the player starts here
##   X  the Shadow Behemoth wakes here when the clock hits 0:00
##   G  the gate: the exit. Open until the boss wakes, sealed while it lives, open again once it is dead
## The route: spawn courtyard (bottom left) -> path -> the only bridge -> clearing (right) -> stairs -> sanctum.
## Greed detours: the ruins (top left) and the nook (bottom right) hold chests and crystals, away from the exit.

const ROWS := [
	"TTTTTTTTTTTTTTTT~~~TTTTTTTTTTTTTTTTTTTTTTTTTTTTT",
	"TT...............~~T,TT,TT,TT,#WWWWWWWGWWWWWWWTT",
	"TT...............~~~TT,TT,TT,T#======RRR======TT",
	"TT................~~T,TT,TT,TT#====RRRRRRR====TT",
	"TT..WWW:.WWWWT....~~~TT,TT,TT,#====RRRRRRR====TT",
	"TT..W:::::.........~~T,TT,TT,T#===RRRRXRRRR===TT",
	"TT..W:::::....T....~~~TT,TT,TT#===RRRRRRRRR===TT",
	"TT..:::::::.........~~~,TT,TT,#====RRRRRRR====TT",
	"TT..W:::::...........~~TT,TT,T#====RRRRRRR====TT",
	"TT..W::::WW:WWW......~~~,TT,TT#======RRR======TT",
	"TT.....:==::::........~~TT,TT,#======sss======TT",
	"TT...:..==::::........~~~,TT,T#######sss######TT",
	"TT..:::.==::::.........~~~...........===......TT",
	"TT.:::::==:::...........~~~..........===......TT",
	"TT..:::.==...........===bbb=======...===..T...TT",
	"TT...WW:==.........======bbb======.::===...T..TT",
	"TT.T....==.......=====...~~~......:::===......TT",
	"TT......==.....=====......~~~.....:::::.......TT",
	"TT.WWWWW..WWW=====........~~~.....:::::.:...T.TT",
	"TTW=============...........~~~.....:::.:::....TT",
	"TTW============.............~~~.:::...:::::...TT",
	"TTW============.............~~~.:::....:::....TT",
	"TT.============..............~~~:::.....:.....TT",
	"TT.============..............~~~..............TT",
	"TTW===P========...............~~~.....::::::T.TT",
	"TTW============......T........~~~~....::::::..TT",
	"TTW============...........T....~~~....::::::..TT",
	"TTW============..........T......~~~...::::::..TT",
	"TT..............................~~~...........TT",
	"TTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTTT~~~TTTTTTTTTTTT",
]

## [prop, x, y]: art in godot/assets/props/game/<prop>.png (made by tools/make_ruins_level.py), base on the tile.
## Solid props (see SOLID_PROPS) block movement; crystal = mine it for gold; chest = walk into it for gold.
const PROPS := [
	["portal", 6, 24],
	["gate", 38, 1],
	["brazier", 36, 2],
	["brazier", 40, 2],
	["brazier", 34, 9],
	["brazier", 42, 9],
	["pillar", 34, 3],
	["pillar", 42, 3],
	["pillar", 33, 6],
	["pillar", 43, 6],
	["torch", 36, 12],
	["torch", 40, 12],
	["torch", 20, 16],
	["torch", 29, 13],
	["torch", 12, 19],
	["crate", 4, 20],
	["crate", 5, 20],
	["crate_old", 13, 26],
	["barrel", 12, 27],
	["barrel", 13, 27],
	["urn", 4, 26],
	["vase", 10, 20],
	["pillar_broken", 6, 5],
	["pillar_broken", 11, 6],
	["crate_old", 5, 8],
	["barrel_old", 12, 10],
	["vase", 6, 12],
	["urn", 10, 13],
	["chest", 5, 6],
	["chest", 42, 26],
	["crystal", 12, 2],
	["crystal", 44, 26],
	["crystal", 45, 13],
	["crystal", 35, 23],
	["fern", 16, 22],
	["fern", 19, 10],
	["fern", 33, 19],
	["fern", 44, 21],
	["fern", 22, 27],
	["fern", 15, 13],
	["fern", 31, 17],
	["fern", 3, 2],
	["vines", 9, 4],
	["vines", 4, 8],
]

const SOLID_PROPS := ["pillar", "pillar_broken", "brazier", "crate", "crate_old", "barrel", "barrel_old", "urn", "vase", "chest"]
const GLOW_PROPS := {"brazier": 70.0, "torch": 55.0, "crystal": 60.0, "portal": 80.0}   # lit through the fog (radius px)
