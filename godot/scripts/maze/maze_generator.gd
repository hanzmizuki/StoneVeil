class_name MazeGenerator
extends RefCounted
## Seeded maze for Floor 1: recursive backtracker inside CrossMask, plus a few loop openings.
## Same seed -> same maze. Output is tile data only; drawing and collision live in floor.tscn.
##
## Tile layout: each cell is 3x3 floor tiles, cells sit on a 4-tile stride, so there is a
## 1-tile wall between neighbours. An open passage removes that wall (a 3-tile gap).

const CELL_TILES := 3
const STRIDE := CELL_TILES + 1
const GRID_TILES := CrossMask.SIZE * STRIDE + 1   # 61
const DEFAULT_LOOPS := 8                           # tuning knob, later in data/floors.gd

const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]

var floor_tiles := {}   # Vector2i -> true : walkable tiles
var wall_tiles := {}    # Vector2i -> true : wall tiles inside the mask footprint
var passages := {}      # Vector3i(x, y, 0=east | 1=south) -> true, keyed on the lower cell
var loop_count := 0
var seed_used := 0

var _rng := RandomNumberGenerator.new()
var _cells: Array[Vector2i] = []


func generate(seed_value: int, loops: int = DEFAULT_LOOPS) -> void:
	seed_used = seed_value
	_rng.seed = seed_value
	floor_tiles.clear()
	wall_tiles.clear()
	passages.clear()
	_cells = CrossMask.cells()

	_carve_backtracker()
	_open_chamber()
	loop_count = _add_loops(loops)
	_build_tiles()


## Tile at the centre of a cell (where the player spawns / the portal sits).
static func cell_center_tile(cell: Vector2i) -> Vector2i:
	return Vector2i(1 + STRIDE * cell.x + 1, 1 + STRIDE * cell.y + 1)


func has_passage(a: Vector2i, b: Vector2i) -> bool:
	return passages.has(_key(a, b))


## True when every mask cell can be reached from the entrance through open passages.
func is_fully_connected() -> bool:
	var seen := {CrossMask.ENTRANCE: true}
	var queue: Array[Vector2i] = [CrossMask.ENTRANCE]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d in DIRS:
			var n := c + d
			if CrossMask.contains(n) and not seen.has(n) and has_passage(c, n):
				seen[n] = true
				queue.append(n)
	return seen.size() == _cells.size()


## Cells with exactly one open passage, excluding the entrance and the boss chamber.
## Sorted (y, x) so the result is stable for a given seed.
func dead_ends() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in _cells:
		if c == CrossMask.ENTRANCE or CrossMask.in_chamber(c):
			continue
		var n := 0
		for d in DIRS:
			if CrossMask.contains(c + d) and has_passage(c, c + d):
				n += 1
		if n == 1:
			out.append(c)
	return out


func _key(a: Vector2i, b: Vector2i) -> Vector3i:
	var low := Vector2i(mini(a.x, b.x), mini(a.y, b.y))
	return Vector3i(low.x, low.y, 0 if a.y == b.y else 1)


func _carve_backtracker() -> void:
	var visited := {CrossMask.ENTRANCE: true}
	var stack: Array[Vector2i] = [CrossMask.ENTRANCE]
	while not stack.is_empty():
		var c: Vector2i = stack[stack.size() - 1]
		var options: Array[Vector2i] = []
		for d in DIRS:
			var n := c + d
			if CrossMask.contains(n) and not visited.has(n):
				options.append(n)
		if options.is_empty():
			stack.pop_back()
			continue
		var pick: Vector2i = options[_rng.randi_range(0, options.size() - 1)]
		passages[_key(c, pick)] = true
		visited[pick] = true
		stack.append(pick)


## The boss chamber is one open room: every wall between its cells is removed.
func _open_chamber() -> void:
	for y in range(CrossMask.CHAMBER_FIRST, CrossMask.CHAMBER_LAST + 1):
		for x in range(CrossMask.CHAMBER_FIRST, CrossMask.CHAMBER_LAST + 1):
			var c := Vector2i(x, y)
			for d in [Vector2i.RIGHT, Vector2i.DOWN]:
				if CrossMask.in_chamber(c + d):
					passages[_key(c, c + d)] = true


## Knock out `loops` extra walls so the maze is not a pure tree. Returns how many were opened.
func _add_loops(loops: int) -> int:
	var closed: Array[Vector3i] = []
	for c in _cells:   # fixed order, so the shuffle below is the only source of randomness
		for d in [Vector2i.RIGHT, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if CrossMask.contains(n) and not passages.has(_key(c, n)):
				closed.append(_key(c, n))
	for i in range(closed.size() - 1, 0, -1):   # Fisher-Yates
		var j := _rng.randi_range(0, i)
		var tmp := closed[i]
		closed[i] = closed[j]
		closed[j] = tmp
	var opened := mini(loops, closed.size())
	for i in opened:
		passages[closed[i]] = true
	return opened


func _build_tiles() -> void:
	for c in _cells:
		for dy in CELL_TILES:
			for dx in CELL_TILES:
				floor_tiles[Vector2i(1 + STRIDE * c.x + dx, 1 + STRIDE * c.y + dy)] = true
	for k in passages:
		var p: Vector3i = k
		for i in CELL_TILES:
			if p.z == 0:   # east: gap column between (x,y) and (x+1,y)
				floor_tiles[Vector2i(STRIDE + STRIDE * p.x, 1 + STRIDE * p.y + i)] = true
			else:          # south: gap row between (x,y) and (x,y+1)
				floor_tiles[Vector2i(1 + STRIDE * p.x + i, STRIDE + STRIDE * p.y)] = true
	# Chamber interior has no junction pillars.
	var lo := 1 + STRIDE * CrossMask.CHAMBER_FIRST
	var hi := STRIDE * (CrossMask.CHAMBER_LAST + 1) - 1
	for y in range(lo, hi + 1):
		for x in range(lo, hi + 1):
			floor_tiles[Vector2i(x, y)] = true
	# Walls: every tile in a mask cell's 4x4 block (plus its far edge) that is not floor.
	for c in _cells:
		for dy in range(STRIDE + 1):
			for dx in range(STRIDE + 1):
				var t := Vector2i(STRIDE * c.x + dx, STRIDE * c.y + dy)
				if not floor_tiles.has(t):
					wall_tiles[t] = true
