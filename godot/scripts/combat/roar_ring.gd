class_name RoarRing
extends Node2D
## Expanding shockwave ring for the Roar. Drawn in code, so it needs no art. Frees itself when done.

const DURATION := 0.45

var max_radius := 120.0
var _t := 0.0


static func spawn(parent: Node, pos: Vector2, radius: float) -> void:
	var ring := RoarRing.new()
	ring.max_radius = radius
	ring.position = pos
	ring.z_index = 5
	parent.add_child(ring)


func _process(delta: float) -> void:
	_t += delta
	if _t >= DURATION:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := _t / DURATION
	var eased := 1.0 - pow(1.0 - k, 3.0)       # fast start, soft stop
	var r := max_radius * eased
	var alpha := 1.0 - k
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 64, Color(1.0, 0.85, 0.55, alpha), 4.0 * (1.0 - k) + 1.0)
	draw_arc(Vector2.ZERO, r * 0.8, 0.0, TAU, 64, Color(1.0, 0.6, 0.3, alpha * 0.5), 2.0)
