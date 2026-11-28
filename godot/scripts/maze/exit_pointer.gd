class_name ExitPointer
extends Control
## HUD arrow on the screen edge pointing to the nearest OPEN exit that is off screen.
## With 1-4 exits at random spots, the player needs a hint once they open. Hidden while no exit is open
## or the nearest one is already on screen. Needs `floor_ref` set by Floor.

const MARGIN := 44.0
const COLOR := Color(0.84, 0.77, 1.0, 0.95)

var floor_ref: Floor


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if floor_ref == null or floor_ref.player == null:
		return
	var best: ExitPortal = null
	var best_d := INF
	for p: ExitPortal in floor_ref.portals:
		if not p.is_open:
			continue
		var d := p.global_position.distance_to(floor_ref.player.global_position)
		if d < best_d:
			best_d = d
			best = p
	if best == null:
		return
	var view := get_viewport_rect().size
	var sp := get_viewport().get_canvas_transform() * best.global_position
	var area := Rect2(Vector2(MARGIN, MARGIN), view - Vector2(MARGIN, MARGIN) * 2.0)
	if area.has_point(sp):
		return                                   # already visible, no arrow needed
	var centre := view / 2.0
	var dir := (sp - centre).normalized()
	var t := INF                                 # distance along dir to reach the edge of `area`
	if absf(dir.x) > 0.001:
		t = minf(t, area.size.x / 2.0 / absf(dir.x))
	if absf(dir.y) > 0.001:
		t = minf(t, area.size.y / 2.0 / absf(dir.y))
	var pos := centre + dir * t
	var a := dir.angle()
	var tri := PackedVector2Array([
		pos + Vector2(15, 0).rotated(a), pos + Vector2(-9, -10).rotated(a), pos + Vector2(-9, 10).rotated(a)])
	draw_colored_polygon(tri, COLOR)
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0.2, 0.1, 0.4, 0.9), 2.0)
