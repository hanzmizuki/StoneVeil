class_name Player
extends CharacterBody2D
## Top-down player. WASD moves, collides with walls via CharacterBody2D.

const BASE_SPEED := 180.0
const RADIUS := 10.0

var speed_mult := 1.0
var facing := Vector2.DOWN
var visual: PlayerVisual  # animations: visual.play_attack(dir), play_hurt(), play_death()
var combat: PlayerCombat  # LMB slash, RMB roar (scripts/combat/player_combat.gd)


func _ready() -> void:
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	visual = PlayerVisual.new()  # sprite, shadow, animations, footsteps
	add_child(visual)
	combat = PlayerCombat.new()  # needs visual, so it is added after it
	add_child(combat)


func _physics_process(_delta: float) -> void:
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = dir * BASE_SPEED * speed_mult
	move_and_slide()
	var to_mouse := get_global_mouse_position() - global_position
	if to_mouse.length() > 1.0:
		facing = to_mouse.normalized()
