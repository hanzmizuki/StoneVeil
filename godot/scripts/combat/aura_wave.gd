class_name AuraWave
extends Node2D
## Human "Aura Blade": a crescent of aura thrown along the sword swing. Pierces: hits every enemy once.

const SPEED := 420.0
const RANGE := 170.0
const HIT_RADIUS := 18.0

var _dir := Vector2.RIGHT
var _damage := 5.0
var _left := RANGE
var _origin := Vector2.ZERO
var _hit: Array = []


static func fire(parent: Node, from: Vector2, dir: Vector2, damage: float) -> void:
	var w := AuraWave.new()
	w._dir = dir.normalized()
	w._damage = damage
	w._origin = from
	w.global_position = from + w._dir * 22.0
	w.rotation = w._dir.angle()
	w.z_index = 2
	parent.add_child(w)


func _physics_process(delta: float) -> void:
	var step := SPEED * delta
	# walls only: characters (enemies, the player) are CharacterBody2D, walls are StaticBody2D
	var q := PhysicsRayQueryParameters2D.create(global_position, global_position + _dir * step)
	q.collide_with_bodies = true
	var space := get_world_2d().direct_space_state
	var wall := space.intersect_ray(q)
	# an enemy in front of a wall would hide it from the ray, so skip characters until a wall (or nothing) is found
	var skip: Array[RID] = []
	while not wall.is_empty() and not (wall.get("collider") is StaticBody2D) and skip.size() < 8:
		skip.append(wall["rid"])
		q.exclude = skip
		wall = space.intersect_ray(q)
	if not wall.is_empty():
		queue_free()
		return
	global_position += _dir * step
	_left -= step
	modulate.a = clampf(_left / RANGE + 0.2, 0.0, 1.0)
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Node2D
		if enemy != null and not _hit.has(enemy) and enemy.global_position.distance_to(global_position) <= HIT_RADIUS:
			_hit.append(enemy)
			enemy.apply_hit(_damage, _origin, 90.0)
			AudioManager.play("aura_wave", -6.0)
	if _left <= 0.0:
		queue_free()


func _draw() -> void:
	draw_arc(Vector2.ZERO, 14.0, -1.0, 1.0, 14, Color(0.62, 0.85, 1.0, 0.9), 3.0)
	draw_arc(Vector2.ZERO, 14.0, -0.8, 0.8, 12, Color(1.0, 1.0, 1.0, 0.9), 1.5)
