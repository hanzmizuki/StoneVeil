class_name Floor
extends Node2D
## Floor 1: generates a MazeGenerator layout, draws it, builds wall collision, spawns the player.
## Owner: Person 1 (World). Run scenes/floor.tscn directly (F6) until the Hub links to it (CP8).
## CP6: Fog (scripts/fog/fog.gd), ExpeditionTimer, HUD clock and the collapse tint live here.

const TILE := 32  # source tiles are 16x16, drawn at 2x
const SHEET := preload("res://assets/PNG/walls_floor.png")
const WALL_SRC := Rect2(16, 256, 16, 16)
const FLOOR_SRC := Rect2(0, 336, 16, 16)

## 0 = random seed every run. Set a value to reproduce a layout.
@export var fixed_seed := 0

var maze := MazeGenerator.new()
var player: Player
const CRYSTAL_TEX := preload("res://assets/sprites/crystal.svg")
const CRYSTAL_COUNT := 8          # tuning knob; Fog.MAX_GLOWS caps the total at 16
const CRYSTAL_SCALE := 0.6
const CRYSTAL_GLOW_RADIUS := 70.0
const CAMERA_ZOOM := 2.0   # 1280x720 shows 20x11 tiles. Keep 2.0: character sprites are drawn at 0.5x for a 2x camera
                           # (1 sprite pixel = 1 screen pixel); other zooms make them blurry/uneven

var wall_body_count := 0
var fog: Fog
var timer: ExpeditionTimer
var _clock: Label
var _tint: ColorRect


func _ready() -> void:
	var s := fixed_seed if fixed_seed != 0 else int(Time.get_ticks_usec() & 0x7fffffff)
	maze.generate(s)
	print("Floor 1 seed: ", s)
	_build_collision()
	_spawn_player()
	_build_fog()
	_build_timer_and_hud()
	queue_redraw()


func tile_to_world(tile: Vector2i) -> Vector2:
	return Vector2(tile * TILE) + Vector2(TILE, TILE) / 2.0


func entrance_position() -> Vector2:
	return tile_to_world(MazeGenerator.cell_center_tile(CrossMask.ENTRANCE))


func portal_position() -> Vector2:
	return tile_to_world(MazeGenerator.cell_center_tile(CrossMask.CENTER))


func _draw() -> void:
	for t: Vector2i in maze.floor_tiles:
		draw_texture_rect_region(SHEET, Rect2(t * TILE, Vector2(TILE, TILE)), FLOOR_SRC)
	for t: Vector2i in maze.wall_tiles:
		draw_texture_rect_region(SHEET, Rect2(t * TILE, Vector2(TILE, TILE)), WALL_SRC)
	_draw_wall_edges()
	# Placeholder Exit Portal marker (the real portal appears after the boss, CP9).
	draw_circle(portal_position(), 14.0, Color("7a4dff"))
	draw_circle(portal_position(), 6.0, Color("d6c4ff"))


## Wall edge auto-tiling: every wall side that touches floor gets a dark outline plus a lighter rim
## (colours sampled from walls_floor.png's own wall block), inner corners get a notch, and the floor
## below a wall gets a soft shadow. Drawn once (queue_redraw), so it costs nothing per frame.
const EDGE_OUTLINE := Color("13121c")
const EDGE_RIM := Color("34344a")
const EDGE_OUTLINE_W := 2.0
const EDGE_RIM_W := 3.0
const WALL_SHADOW := Color(0.0, 0.0, 0.05, 0.30)
const WALL_SHADOW_H := 10.0
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]


func _draw_wall_edges() -> void:
	var f := float(TILE)
	for t: Vector2i in maze.wall_tiles:
		var o := Vector2(t * TILE)
		for d in SIDES:
			if not maze.floor_tiles.has(t + d):
				continue
			var outline: Rect2
			var rim: Rect2
			match d:
				Vector2i.UP:
					outline = Rect2(o.x, o.y, f, EDGE_OUTLINE_W)
					rim = Rect2(o.x, o.y + EDGE_OUTLINE_W, f, EDGE_RIM_W)
				Vector2i.DOWN:
					outline = Rect2(o.x, o.y + f - EDGE_OUTLINE_W, f, EDGE_OUTLINE_W)
					rim = Rect2(o.x, o.y + f - EDGE_OUTLINE_W - EDGE_RIM_W, f, EDGE_RIM_W)
				Vector2i.LEFT:
					outline = Rect2(o.x, o.y, EDGE_OUTLINE_W, f)
					rim = Rect2(o.x + EDGE_OUTLINE_W, o.y, EDGE_RIM_W, f)
				_:
					outline = Rect2(o.x + f - EDGE_OUTLINE_W, o.y, EDGE_OUTLINE_W, f)
					rim = Rect2(o.x + f - EDGE_OUTLINE_W - EDGE_RIM_W, o.y, EDGE_RIM_W, f)
			draw_rect(rim, EDGE_RIM)
			draw_rect(outline, EDGE_OUTLINE)
		# inner corner notch: wall on both sides but floor on the diagonal
		for dx in [-1, 1]:
			for dy in [-1, 1]:
				var diag := t + Vector2i(dx, dy)
				if maze.floor_tiles.has(diag) and maze.wall_tiles.has(t + Vector2i(dx, 0)) and maze.wall_tiles.has(t + Vector2i(0, dy)):
					var cx := o.x if dx < 0 else o.x + f - EDGE_OUTLINE_W
					var cy := o.y if dy < 0 else o.y + f - EDGE_OUTLINE_W
					draw_rect(Rect2(cx, cy, EDGE_OUTLINE_W, EDGE_OUTLINE_W), EDGE_OUTLINE)
	# soft shadow on the floor directly below a wall (light comes from the torch above)
	for t: Vector2i in maze.floor_tiles:
		if maze.wall_tiles.has(t + Vector2i.UP):
			var o := Vector2(t * TILE)
			for i in 3:
				var h := WALL_SHADOW_H * (3 - i) / 3.0
				draw_rect(Rect2(o.x, o.y, f, h), Color(WALL_SHADOW.r, WALL_SHADOW.g, WALL_SHADOW.b, WALL_SHADOW.a / 3.0))


## Merge each horizontal run of wall tiles into one rectangle, so the web build
## gets a few hundred bodies instead of one per tile.
func _build_collision() -> void:
	var size := MazeGenerator.GRID_TILES
	for y in size:
		var x := 0
		while x < size:
			if not maze.wall_tiles.has(Vector2i(x, y)):
				x += 1
				continue
			var start := x
			while x < size and maze.wall_tiles.has(Vector2i(x, y)):
				x += 1
			_add_wall_rect(Rect2i(start, y, x - start, 1))


func _add_wall_rect(r: Rect2i) -> void:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(r.size * TILE)
	shape.shape = rect
	body.position = Vector2(r.position * TILE) + rect.size / 2.0
	body.add_child(shape)
	add_child(body)
	wall_body_count += 1


func _spawn_player() -> void:
	player = Player.new()
	player.position = entrance_position()
	add_child(player)
	var cam := Camera2D.new()
	var extent := MazeGenerator.GRID_TILES * TILE
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = extent
	cam.limit_bottom = extent
	cam.zoom = Vector2(CAMERA_ZOOM, CAMERA_ZOOM)
	player.add_child(cam)


func _build_fog() -> void:
	fog = Fog.new()
	add_child(fog)
	fog.setup(player)
	fog.add_glow(portal_position(), 90.0)
	_place_crystals()


## Crystals sit in dead ends: each one is a sprite plus a permanent Fog glow, so the player
## can spot them through the fog. Evenly spread over the sorted dead ends, same seed = same spots.
func _place_crystals() -> void:
	var ends := maze.dead_ends()
	if ends.is_empty():
		return
	var count := mini(CRYSTAL_COUNT, ends.size())
	for i in count:
		var cell: Vector2i = ends[int(float(i) * ends.size() / count)]
		var pos := tile_to_world(MazeGenerator.cell_center_tile(cell))
		var sprite := Sprite2D.new()
		sprite.texture = CRYSTAL_TEX
		sprite.position = pos
		sprite.scale = Vector2(CRYSTAL_SCALE, CRYSTAL_SCALE)
		add_child(sprite)
		fog.add_glow(pos, CRYSTAL_GLOW_RADIUS)


func _build_timer_and_hud() -> void:
	timer = ExpeditionTimer.new()
	add_child(timer)
	timer.collapse_started.connect(_on_collapse_started)
	timer.collapse_hit.connect(func(_dmg: int) -> void: AudioManager.play("collapse_tick"))
	timer.player_died.connect(_on_player_died)
	AudioManager.start_ambient()
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	_tint = ColorRect.new()
	_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.color = Color(0.8, 0.05, 0.1, 0.0)
	layer.add_child(_tint)
	_clock = Label.new()
	_clock.position = Vector2(16, 8)
	_clock.add_theme_font_size_override("font_size", 24)
	_clock.add_theme_color_override("font_color", Color("ffe28a"))
	layer.add_child(_clock)
	timer.start()


func _process(_delta: float) -> void:
	if timer == null:
		return
	if timer.collapsing:
		_clock.text = "COLLAPSE!   HP %d/%d" % [GameState.hp, GameState.max_hp]
		_tint.color.a = 0.18 + 0.07 * sin(Time.get_ticks_msec() / 150.0)
	else:
		_clock.text = "%s   HP %d/%d   Torch %d" % [
			timer.clock_text(), GameState.hp, GameState.max_hp, GameState.torch_radius]


func _on_collapse_started() -> void:
	_clock.add_theme_color_override("font_color", Color("ff4455"))


## Provisional: CP4 (combat) owns real death handling. Until then, death returns to the Hub.
func _on_player_died() -> void:
	get_tree().change_scene_to_file("res://scenes/hub.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().change_scene_to_file("res://scenes/hub.tscn")
