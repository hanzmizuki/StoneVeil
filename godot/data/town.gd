class_name TownData
extends RefCounted
## The explore map of Raphdonia (content only, team rule 2). Coordinates are in TILES (1 tile = 32 px).
## The map is COLS x ROWS tiles. Each building has a `door` tile (where you stand) and a `size` (its footprint
## above the door). Walk into a building's zone and press E. See docs/design/hub.md.
##
## kind: what pressing E does (handled in scripts/hub.gd)
##   cave   start an expedition (needs trips left)        tax    pay the tax (only on tax day)
##   heal   Healer                                         torch  Torch Smith
##   traits the race camp where THAT race buys traits     altar  Essence Altar (placeholder until CP7)
##   trade  Trading Post: sell monster materials from your stash for gold
##
## art (optional): a PNG in res://assets/town/. When present the building is drawn from the picture (door at the bottom
## centre, sized to its footprint); without it the code-drawn box is used, so art can be added one building at a time.

const COLS := 40
const ROWS := 30
const TILE := 32
const START_TOWN := Vector2i(20, 17)       # New Game / Continue: the town square (between the four town buildings)
const START_CAVE := Vector2i(20, 8)        # coming out of the cave: just south of the Cave Mouth door

const BUILDINGS := [
	{"id": "cave", "name": "Cave Mouth", "kind": "cave", "door": Vector2i(20, 7), "size": Vector2i(6, 6),
	 "roof": Color("1d2a4a"), "wall": Color("2a3b66"), "glow": Color("5fb4ff"), "art": "res://assets/town/cave.png"},
	{"id": "tax", "name": "Tax Office", "kind": "tax", "door": Vector2i(17, 14), "size": Vector2i(5, 5),
	 "roof": Color("7a3b1e"), "wall": Color("a8623a"), "glow": Color("ffb347"), "art": "res://assets/town/tax.png"},
	{"id": "healer", "name": "Healer", "kind": "heal", "door": Vector2i(23, 14), "size": Vector2i(4, 5),
	 "roof": Color("2f6b3a"), "wall": Color("a8623a"), "glow": Color("8bff9a"), "art": "res://assets/town/healer.png"},
	{"id": "torch", "name": "Torch Smith", "kind": "torch", "door": Vector2i(17, 22), "size": Vector2i(5, 6),
	 "roof": Color("8a4a1a"), "wall": Color("a8623a"), "glow": Color("ff8a3a"), "art": "res://assets/town/torch.png"},
	{"id": "altar", "name": "Essence Altar", "kind": "altar", "door": Vector2i(23, 22), "size": Vector2i(4, 3),
	 "roof": Color("5a2f7a"), "wall": Color("6e6488"), "glow": Color("c27bff"), "art": "res://assets/town/altar.png"},
	{"id": "trader", "name": "Trading Post", "kind": "trade", "door": Vector2i(30, 22), "size": Vector2i(5, 5),
	 "roof": Color("6b4a1a"), "wall": Color("8a6a3a"), "glow": Color("ffd76a"), "npc": "Trader", "art": "res://assets/town/trader.png"},
	# race camps: only YOUR race's camp sells upgrades; the others just give a flavour line
	{"id": "camp_human", "name": "Human Oath Shrine", "kind": "traits", "race": "human", "door": Vector2i(7, 15), "size": Vector2i(5, 4),
	 "roof": Color("5d6270"), "wall": Color("8a909e"), "glow": Color("9fd8ff"), "npc": "Oath Keeper", "art": "res://assets/town/camp_human.png"},
	{"id": "camp_elf", "name": "Elf Rune Grove", "kind": "traits", "race": "elf", "door": Vector2i(33, 15), "size": Vector2i(5, 6),
	 "roof": Color("1f5a38"), "wall": Color("3a7a4a"), "glow": Color("7dffb2"), "npc": "Rune Carver", "art": "res://assets/town/camp_elf.png"},
	{"id": "camp_barbarian", "name": "Barbarian Ink Pit", "kind": "traits", "race": "barbarian", "door": Vector2i(20, 27), "size": Vector2i(6, 2),
	 "roof": Color("6b3a22"), "wall": Color("8a5a3a"), "glow": Color("ff6a2b"), "npc": "Tattoo Artist", "art": "res://assets/town/camp_barbarian.png"},
]

const NOT_FOR_YOU := "Not for your kind."
const ZONE_RADIUS := 56.0           # px from the door: standing this close shows the [E] prompt


static func door_world(b: Dictionary) -> Vector2:
	var d: Vector2i = b["door"]
	return Vector2(d * TILE) + Vector2(TILE, TILE) / 2.0


## The building rectangle in tiles (above the door), used for drawing and for collision.
static func footprint(b: Dictionary) -> Rect2i:
	var d: Vector2i = b["door"]
	var sz: Vector2i = b["size"]
	return Rect2i(d.x - sz.x / 2, d.y - sz.y, sz.x, sz.y)
