class_name FollowCamera
extends Camera2D
## Camera that follows its parent (the player), zoomed in, and stops at the map edges.
## Add it as a child of the player. Call set_bounds() with the map rectangle in world pixels.

const DEFAULT_ZOOM := 2.0   # 1280x720 window shows 640x360 world px (20x11 tiles of 32 px)
const SMOOTH_SPEED := 8.0


func _ready() -> void:
	zoom = Vector2(DEFAULT_ZOOM, DEFAULT_ZOOM)
	position_smoothing_enabled = true
	position_smoothing_speed = SMOOTH_SPEED
	make_current()
	reset_smoothing()  # start on the player instead of gliding in from the origin


func set_bounds(rect: Rect2i) -> void:
	limit_left = rect.position.x
	limit_top = rect.position.y
	limit_right = rect.end.x
	limit_bottom = rect.end.y
