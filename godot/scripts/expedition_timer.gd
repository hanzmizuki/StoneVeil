class_name ExpeditionTimer
extends Node
## 120 s expedition clock, in three beats:
##   1. WARNING  the last WARNING_AT seconds: the clock and screen turn red (`warning` is true, `warning_started`).
##   2. COLLAPSE at 0:00 the cave collapses and every exit seals (`collapse_started`).
##   3. DOOM     DOOM_DELAY seconds later the collapse kills the player (`doom` signal; the floor plays the
##               real death animation). Reaching an open exit before 0:00 is the only way out.
## `doom_left` counts the grace seconds down for the HUD. stop() freezes everything (exit taken).

signal warning_started
signal collapse_started
signal doom                       # the grace period ran out: kill the player now

const DURATION := 120.0           # tuning knobs, later in data/floors.gd
const WARNING_AT := 10.0          # the last 10 s are red
const DOOM_DELAY := 5.0           # seconds between the collapse and the death

var time_left := DURATION
var collapsing := false
var warning := false
var doom_left := DOOM_DELAY
var running := false
var _doomed := false


func start() -> void:
	time_left = DURATION
	collapsing = false
	warning = false
	doom_left = DOOM_DELAY
	_doomed = false
	running = true


func stop() -> void:
	running = false


func _process(delta: float) -> void:
	advance(delta)


## Separate from _process so tests can step time without waiting.
func advance(delta: float) -> void:
	if not running:
		return
	if not collapsing:
		time_left = maxf(0.0, time_left - delta)
		if not warning and time_left <= WARNING_AT:
			warning = true
			warning_started.emit()
		if time_left > 0.0:
			return
		collapsing = true
		collapse_started.emit()
		return
	if _doomed:
		return
	doom_left = maxf(0.0, doom_left - delta)
	if doom_left <= 0.0:
		_doomed = true
		running = false
		doom.emit()


func clock_text() -> String:
	var s := int(ceil(time_left))
	return "%d:%02d" % [s / 60, s % 60]
