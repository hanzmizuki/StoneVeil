class_name Fog
extends CanvasLayer
## Fog of war + torch light. Add as a child of any scene with a Camera2D, then call setup().
## Works with a scrolling/zoomed camera: the torch position and radius go through the
## viewport canvas transform, so nothing is tied to fixed screen coordinates.
##
## - Torch radius comes from GameState.torch_radius (world pixels).
## - add_glow() places permanent small lights (crystals) that stay visible in the fog.
## - Nodes in group "fogged" (enemies, pickups) are hidden outside the torch each frame.

const MAX_GLOWS := 16
const FOG_COLOR := Color(0.01, 0.015, 0.04)
const FOG_ALPHA := 0.97          # tuning knob
const INNER_FRACTION := 0.55     # fully clear inside radius * this; fades to fog at radius

const SHADER_CODE := """
shader_type canvas_item;
uniform vec2 center = vec2(640.0, 360.0);
uniform float radius = 150.0;
uniform float inner = 0.55;
uniform float fog_alpha = 0.97;
uniform vec4 fog_color : source_color = vec4(0.01, 0.015, 0.04, 1.0);
uniform vec2 view_size = vec2(1280.0, 720.0);
uniform int glow_count = 0;
uniform vec3 glows[16]; // xy = screen position, z = screen radius
void fragment() {
	vec2 p = UV * view_size;
	float a = smoothstep(radius * inner, radius, distance(p, center));
	for (int i = 0; i < 16; i++) {
		if (i >= glow_count) { break; }
		a = min(a, smoothstep(glows[i].z * 0.25, glows[i].z, distance(p, glows[i].xy)));
	}
	COLOR = vec4(fog_color.rgb, a * fog_alpha);
}
"""

var target: Node2D
var _mat := ShaderMaterial.new()
var _rect := ColorRect.new()
var _glows: Array[Vector3] = []   # world x, world y, world radius


func _ready() -> void:
	layer = 10
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = SHADER_CODE
	_mat.shader = shader
	_mat.set_shader_parameter("inner", INNER_FRACTION)
	_mat.set_shader_parameter("fog_alpha", FOG_ALPHA)
	_mat.set_shader_parameter("fog_color", FOG_COLOR)
	_rect.material = _mat
	add_child(_rect)


func setup(follow: Node2D) -> void:
	target = follow


## Permanent glow in world coordinates. Ignored beyond MAX_GLOWS.
func add_glow(world_pos: Vector2, world_radius: float = 60.0) -> void:
	if _glows.size() >= MAX_GLOWS:
		push_warning("Fog: MAX_GLOWS reached, glow ignored")
		return
	_glows.append(Vector3(world_pos.x, world_pos.y, world_radius))


## Remove the glow at (or within a few pixels of) this world position, e.g. a crystal that was mined, so it
## stops lighting the fog. Returns true if one was removed; positions are matched, so the other glows are kept.
func remove_glow(world_pos: Vector2) -> bool:
	for i in _glows.size():
		if Vector2(_glows[i].x, _glows[i].y).distance_to(world_pos) < 4.0:
			_glows.remove_at(i)
			return true
	return false


func clear_glows() -> void:
	_glows.clear()


## True when a world position is inside the torch light (used to reveal enemies/pickups).
func is_lit(world_pos: Vector2) -> bool:
	if target == null:
		return true
	return target.global_position.distance_to(world_pos) <= float(GameState.torch_radius)


func _process(_delta: float) -> void:
	if target == null:
		return
	var xf := get_viewport().get_canvas_transform()
	var zoom := xf.get_scale().x
	var view := get_viewport().get_visible_rect().size
	_mat.set_shader_parameter("view_size", view)
	_mat.set_shader_parameter("center", xf * target.global_position)
	_mat.set_shader_parameter("radius", float(GameState.torch_radius) * zoom)
	var packed := PackedVector3Array()
	packed.resize(MAX_GLOWS)
	for i in _glows.size():
		var g := _glows[i]
		var sp := xf * Vector2(g.x, g.y)
		packed[i] = Vector3(sp.x, sp.y, g.z * zoom)
	_mat.set_shader_parameter("glows", packed)
	_mat.set_shader_parameter("glow_count", _glows.size())
	for n in get_tree().get_nodes_in_group("fogged"):
		if n is CanvasItem:
			n.visible = is_lit(n.global_position)
