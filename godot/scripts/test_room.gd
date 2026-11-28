extends Node2D
## Temporary tiled room to preview the look: tileset art, collision, fog of war, HUD.
## Esc returns to the Hub. Replaced later by the generated cross-shaped maze.

const TILE := 32  # source tiles are 16x16, drawn at 2x
const COLS := 40
const ROWS := 22
const SHEET := preload("res://assets/PNG/walls_floor.png")
const WALL_SRC := Rect2(16, 256, 16, 16)
const FLOOR_SRC := Rect2(0, 336, 16, 16)

# Interior wall blocks in tile coords: x, y, w, h
const BLOCKS := [
	Rect2i(8, 5, 2, 8), Rect2i(14, 2, 8, 2), Rect2i(14, 12, 2, 6),
	Rect2i(22, 8, 2, 8), Rect2i(28, 4, 6, 2), Rect2i(30, 14, 2, 6),
]

var _walls := {}  # Vector2i -> true
var _fog_mat: ShaderMaterial
var _player: Player
var _hud: Label


func _ready() -> void:
	_build_walls()
	_player = Player.new()
	_player.position = Vector2(TILE * 4, TILE * 11)
	add_child(_player)
	var cam := FollowCamera.new()
	_player.add_child(cam)
	cam.set_bounds(Rect2i(0, 0, COLS * TILE, ROWS * TILE))
	AudioManager.start_ambient()
	_build_fog()
	_build_hud()
	queue_redraw()


func _build_walls() -> void:
	for x in COLS:
		_walls[Vector2i(x, 0)] = true
		_walls[Vector2i(x, ROWS - 1)] = true
	for y in ROWS:
		_walls[Vector2i(0, y)] = true
		_walls[Vector2i(COLS - 1, y)] = true
	var rects: Array[Rect2i] = [
		Rect2i(0, 0, COLS, 1), Rect2i(0, ROWS - 1, COLS, 1),
		Rect2i(0, 0, 1, ROWS), Rect2i(COLS - 1, 0, 1, ROWS),
	]
	for b in BLOCKS:
		rects.append(b)
		for x in range(b.position.x, b.end.x):
			for y in range(b.position.y, b.end.y):
				_walls[Vector2i(x, y)] = true
	for r in rects:
		var body := StaticBody2D.new()
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(r.size * TILE)
		shape.shape = rect
		body.position = Vector2(r.position * TILE) + rect.size / 2.0
		body.add_child(shape)
		add_child(body)


func _draw() -> void:
	for x in COLS:
		for y in ROWS:
			var dst := Rect2(x * TILE, y * TILE, TILE, TILE)
			var src := WALL_SRC if _walls.has(Vector2i(x, y)) else FLOOR_SRC
			draw_texture_rect_region(SHEET, dst, src)


func _build_fog() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform vec2 center = vec2(640.0, 360.0);
uniform float radius = 150.0;
void fragment() {
	float d = distance(UV * vec2(1280.0, 720.0), center);
	float edge = smoothstep(radius * 0.55, radius, d);
	COLOR = vec4(0.01, 0.015, 0.04, mix(0.0, 0.97, edge));
}
"""
	_fog_mat = ShaderMaterial.new()
	_fog_mat.shader = shader
	rect.material = _fog_mat
	layer.add_child(rect)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(16, 8)
	_hud.add_theme_font_size_override("font_size", 20)
	_hud.add_theme_color_override("font_color", Color("ffe28a"))
	layer.add_child(_hud)


func _process(_delta: float) -> void:
	# The camera scrolls and zooms, so convert the player's world position to screen pixels,
	# and scale the torch radius by the zoom so it matches what is drawn.
	var zoom := _player.get_viewport().get_canvas_transform().get_scale().x
	_fog_mat.set_shader_parameter("center", _player.get_global_transform_with_canvas().origin)
	_fog_mat.set_shader_parameter("radius", float(GameState.torch_radius) * zoom)
	_hud.text = "Month %d    HP %d/%d    Gold %d    Torch %d    [Esc] Hub\n[LMB] attack  [H] hurt  [K] die  [R] revive  [1]human [2]elf [3]barbarian  preview [4]goblin [5]orc [6]werewolf  [M] mute" % [
		GameState.month, GameState.hp, GameState.max_hp, GameState.gold, GameState.torch_radius]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().change_scene_to_file("res://scenes/hub.tscn")
	# Animation preview keys. Real combat (CP4) replaces these with proper input actions.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_player.visual.play_attack(_player.facing)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_H: _player.visual.play_hurt()
			KEY_K: _player.visual.play_death()
			KEY_R: _player.visual.revive()
			KEY_1: _player.visual.set_character("human")
			KEY_2: _player.visual.set_character("elf")
			KEY_3: _player.visual.set_character("barbarian")
			KEY_4: _player.visual.set_character("goblin")     # monster previews: same controls
			KEY_5: _player.visual.set_character("orc")
			KEY_6: _player.visual.set_character("werewolf")
