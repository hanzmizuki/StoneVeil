extends Node2D
## Temporary room to test movement and wall collision. Esc returns to the Hub.

const ROOM := Rect2(60, 60, 1160, 600)


func _ready() -> void:
	_add_wall(Rect2(ROOM.position.x, ROOM.position.y - 20, ROOM.size.x, 20))
	_add_wall(Rect2(ROOM.position.x, ROOM.end.y, ROOM.size.x, 20))
	_add_wall(Rect2(ROOM.position.x - 20, ROOM.position.y, 20, ROOM.size.y))
	_add_wall(Rect2(ROOM.end.x, ROOM.position.y, 20, ROOM.size.y))
	_add_wall(Rect2(400, 250, 60, 220))  # an obstacle to slide around
	var p := Player.new()
	p.position = ROOM.get_center()
	add_child(p)


func _add_wall(r: Rect2) -> void:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = r.size
	shape.shape = rect
	body.position = r.get_center()
	body.add_child(shape)
	add_child(body)
	var vis := Polygon2D.new()
	vis.color = Color("1b2a5c")
	vis.polygon = PackedVector2Array([-r.size / 2, Vector2(r.size.x, -r.size.y) / 2, r.size / 2, Vector2(-r.size.x, r.size.y) / 2])
	body.add_child(vis)


func _draw() -> void:
	draw_rect(ROOM, Color("0c1430"))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().change_scene_to_file("res://scenes/hub.tscn")
