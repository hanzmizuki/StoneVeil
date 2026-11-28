class_name CrossMask
extends RefCounted
## Hand-made cross-shaped mask for Floor 1. The maze is carved only inside it.
## All values are in CELLS (not tiles). Provisional until docs/design/maze-floor1.md is approved.

const SIZE := 15                 # cells per side
const ARM_FIRST := 5             # arm spans cells 5..9 (5 wide)
const ARM_LAST := 9
const CHAMBER_FIRST := 6         # center chamber spans cells 6..8 (3x3)
const CHAMBER_LAST := 8
const ENTRANCE := Vector2i(7, 0) # top of the vertical arm
const CENTER := Vector2i(7, 7)   # Exit Portal spot


static func contains(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= SIZE or cell.y >= SIZE:
		return false
	var in_col := cell.x >= ARM_FIRST and cell.x <= ARM_LAST
	var in_row := cell.y >= ARM_FIRST and cell.y <= ARM_LAST
	return in_col or in_row


static func in_chamber(cell: Vector2i) -> bool:
	return cell.x >= CHAMBER_FIRST and cell.x <= CHAMBER_LAST \
		and cell.y >= CHAMBER_FIRST and cell.y <= CHAMBER_LAST


static func cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in SIZE:
		for x in SIZE:
			var c := Vector2i(x, y)
			if contains(c):
				out.append(c)
	return out
