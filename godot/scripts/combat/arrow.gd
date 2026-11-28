class_name Arrow
extends Node2D
## The Elf's arrow. Flies straight, stops on walls, damages enemies it touches.
## Spirit Arrow traits: `poison` (damage per second applied for 4 s), `pierce` (extra enemies it passes through),
## `crit` (Shadow Veil opener: drawn bigger and brighter).
## Spawn with Arrow.fire(parent, from, direction, damage, knockback, max_distance, poison, pierce, crit).

const SPEED := 520.0
const HIT_RADIUS := 14.0
const POISON_TIME := 4.0

var _dir := Vector2.RIGHT
var _damage := 10.0
var _knockback := 140.0
var _left := 260.0
var _origin := Vector2.ZERO
var _poison := 0.0
var _pierce := 0
var _crit := false
var _hit: Array = []


static func fire(parent: Node, from: Vector2, dir: Vector2, damage: float, knockback: float, max_distance: float,
		poison := 0.0, pierce := 0, crit := false, reveals_player := true) -> void:
	var a := Arrow.new()
	a._dir = dir.normalized()
	a._damage = damage
	a._knockback = knockback
	a._left = max_distance
	a._origin = from
	a._poison = poison
	a._pierce = pierce
	a._crit = crit
	a.global_position = from + a._dir * 14.0
	a.rotation = a._dir.angle()
	a.z_index = 2
	parent.add_child(a)
	# shooting reveals the archer (a teammate's arrow passes reveals_player = false: it is not the player)
	if not reveals_player:
		return
	for p in parent.get_tree().get_nodes_in_group("player"):
		if p.has_method("on_shot"):
			p.on_shot()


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
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Node2D
		if enemy == null or _hit.has(enemy) or enemy.global_position.distance_to(global_position) > HIT_RADIUS:
			continue
		_hit.append(enemy)
		enemy.apply_hit(_damage, _origin, _knockback)
		AudioManager.play("arrow_hit", -4.0)
		if _poison > 0.0 and enemy.has_method("add_poison"):
			enemy.add_poison(_poison, POISON_TIME)
		if _hit.size() > _pierce:
			queue_free()
			return
	if _left <= 0.0:
		queue_free()


func _draw() -> void:
	var s := 1.5 if _crit else 1.0
	var head := Color("e8f4ff") if not _crit else Color("ffffff")
	var fletch := Color("7dffb2") if _poison > 0.0 or _crit else Color("9fd8ff")
	if _crit:
		draw_circle(Vector2(-2, 0), 9.0, Color(0.49, 1.0, 0.7, 0.28))
	draw_line(Vector2(-12, 0) * s, Vector2(4, 0) * s, Color("c8a46a"), 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(4, -3) * s, Vector2(10, 0) * s, Vector2(4, 3) * s]), head)
	draw_line(Vector2(-12, 0) * s, Vector2(-15, -3) * s, fletch, 1.5)
	draw_line(Vector2(-12, 0) * s, Vector2(-15, 3) * s, fletch, 1.5)
