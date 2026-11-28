class_name ExpeditionTimer
extends Node
## 120 s expedition clock. After 0:00 the cave collapses: COLLAPSE_DAMAGE every COLLAPSE_INTERVAL
## seconds until stop() is called (exit portal) or the player dies. Damage goes straight to
## GameState.hp; what happens at 0 HP is owned by combat (CP4), so we only emit `player_died`.

signal collapse_started
signal collapse_hit(damage: int)
signal player_died

const DURATION := 120.0           # tuning knobs, later in data/floors.gd
const COLLAPSE_DAMAGE := 5
const COLLAPSE_INTERVAL := 2.0

var time_left := DURATION
var collapsing := false
var running := false
var _hit_clock := 0.0


func start() -> void:
	time_left = DURATION
	collapsing = false
	_hit_clock = 0.0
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
		if time_left > 0.0:
			return
		collapsing = true
		_hit_clock = 0.0
		collapse_started.emit()
		return
	_hit_clock += delta
	while _hit_clock >= COLLAPSE_INTERVAL and running:
		_hit_clock -= COLLAPSE_INTERVAL
		GameState.hp = maxi(0, GameState.hp - COLLAPSE_DAMAGE)
		collapse_hit.emit(COLLAPSE_DAMAGE)
		if GameState.hp <= 0:
			running = false
			player_died.emit()


func clock_text() -> String:
	var s := int(ceil(time_left))
	return "%d:%02d" % [s / 60, s % 60]
