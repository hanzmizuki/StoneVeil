class_name ExitPortal
extends Node2D
## The way out of the labyrinth (manhwa-survival style): it is CLOSED at first, opens when the
## expedition clock reaches OPEN_AT_LEFT seconds remaining, and stays open until the collapse
## starts (clock 0:00). Walk into it while open to leave with your loot.
##
## Tuning knobs: OPEN_AT_LEFT (seconds left on the clock when it opens), RADIUS (trigger size).

signal opened
signal entered

const OPEN_AT_LEFT := 75.0     # opens when 75 s remain, i.e. 45 s into the 120 s run
const RADIUS := 26.0

## How many exits a run has: weights (not percentages). More exits = easier to escape, fewer = riskier.
const COUNT_WEIGHTS := {1: 35, 2: 30, 3: 20, 4: 15}


## Roll the number of exits for a run with the floor's seeded generator (same seed = same count).
static func roll_count(rng: RandomNumberGenerator) -> int:
	var total := 0
	for n: int in COUNT_WEIGHTS:
		total += int(COUNT_WEIGHTS[n])
	var roll := rng.randi_range(1, total)
	for n: int in COUNT_WEIGHTS:
		roll -= int(COUNT_WEIGHTS[n])
		if roll <= 0:
			return n
	return 1

var is_open := false
var _t := 0.0


func _ready() -> void:
	z_index = 0


func set_open(v: bool) -> void:
	if v == is_open:
		return
	is_open = v
	if v:
		AudioManager.play("portal_open", -3.0)
		opened.emit()
	queue_redraw()


func check_enter(player_pos: Vector2) -> bool:
	if is_open and player_pos.distance_to(global_position) <= RADIUS:
		AudioManager.play("portal_enter", -2.0)
		entered.emit()
		return true
	return false


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 3.0)
	if is_open:
		draw_circle(Vector2.ZERO, RADIUS + 6.0 + pulse * 4.0, Color(0.48, 0.30, 1.0, 0.18))
		draw_circle(Vector2.ZERO, RADIUS, Color(0.48, 0.30, 1.0, 0.55))
		draw_circle(Vector2.ZERO, RADIUS * 0.6, Color(0.84, 0.77, 1.0, 0.85))
		draw_circle(Vector2.ZERO, RADIUS * 0.25 + pulse * 3.0, Color.WHITE)
	else:
		# sealed: dark ring with a dim core, so the player sees where it will open
		draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 32, Color(0.35, 0.22, 0.6, 0.8), 3.0)
		draw_circle(Vector2.ZERO, RADIUS * 0.7, Color(0.08, 0.05, 0.14, 0.8))
