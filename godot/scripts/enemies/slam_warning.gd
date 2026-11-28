class_name SlamWarning
extends Node2D
## The danger zone of a boss ground slam, drawn on the floor during the telegraph: a red ring that
## fills in until the hit lands. Standing inside it when it is full = getting hit. Frees itself.

var radius := 96.0
var duration := 1.0
var _t := 0.0


static func spawn(parent: Node, pos: Vector2, r: float, time: float) -> SlamWarning:
	var w := SlamWarning.new()
	w.radius = r
	w.duration = maxf(0.1, time)
	w.position = pos                   # on the y-sorted Level 2 floor it sorts with the boss's feet
	parent.add_child(w)
	return w


func _process(delta: float) -> void:
	_t += delta
	if _t >= duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := clampf(_t / duration, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(_t * 18.0)
	draw_circle(Vector2.ZERO, radius * k, Color(1.0, 0.15, 0.1, 0.10 + 0.12 * k))        # the fill grows to the edge
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(1.0, 0.25, 0.15, 0.45 + 0.4 * pulse), 2.0)
