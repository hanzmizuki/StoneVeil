class_name Player
extends CharacterBody2D
## Top-down player. WASD moves, collides with walls via CharacterBody2D.

const BASE_SPEED := 180.0          # RUNNING speed (hold Shift). The whole game was balanced around this pace.
const WALK_FACTOR := 0.6           # walking (WASD alone) is this share of the run speed: 108 px/s
const RADIUS := 10.0

var speed_mult := 1.0
var running := false            # true while Shift is held AND the player is moving (read by PlayerVisual for the run animation)
var facing := Vector2.DOWN
var visual: PlayerVisual  # animations: visual.play_attack(dir), play_hurt(), play_death()
var combat: PlayerCombat  # LMB slash, RMB roar (scripts/combat/player_combat.gd)
var racial: PlayerRacial  # Q ultimate, buffs, tattoo/aura/spirit visuals (scripts/racial/player_racial.gd)
var skills: PlayerSkills  # E and R skills + the skill bar (scripts/racial/player_skills.gd, data/skills.gd)
var essence_skills: EssenceSkills  # 1/2/3 active essence skills & passives (scripts/combat/essence_skills.gd)
var dead := false
var _invuln := 0.0

signal damaged(amount: int)
signal died


func _ready() -> void:
	speed_mult = float(Races.get_race(GameState.race)["speed"])  # race decides how fast you are
	PlayerVisual.character = GameState.race                       # ...and what you look like
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	add_to_group("player")
	racial = PlayerRacial.new()  # drawn under the sprite, so it is added first
	add_child(racial)
	visual = PlayerVisual.new()  # sprite, shadow, animations, footsteps
	add_child(visual)
	combat = PlayerCombat.new()  # needs visual and racial
	add_child(combat)
	skills = PlayerSkills.new()  # E / R skills; reads combat, so it comes after it
	add_child(skills)
	essence_skills = EssenceSkills.new()  # 1/2/3 essence skills
	add_child(essence_skills)


## Death: plays the death animation and emits `died` when it finishes. Used by lethal hits and by the
## cave collapse (which ignores armour, guard and dodge). Safe to call twice.
func die_now() -> void:
	if dead:
		return
	dead = true
	GameState.hp = 0
	velocity = Vector2.ZERO
	racial.stealthed = false
	visual.modulate = Color.WHITE
	visual.play_death()
	visual.died.connect(func() -> void: died.emit(), CONNECT_ONE_SHOT)


## Called by arrows when they leave the bow: shooting ends Shadow Veil.
func on_shot() -> void:
	racial.drop_stealth()


## Enemies call this. Honours the Roar guard, a short invulnerability after a hit, and death.
func take_damage(amount: float, from := Vector2.ZERO) -> void:
	if dead or _invuln > 0.0 or racial.is_immune():   # Unbreakable (barbarian ultimate) ignores every hit
		return
	if racial.dodge():                      # Elven Agility: slip the blow completely
		_invuln = 0.3
		var tw0 := create_tween()
		tw0.tween_property(visual, "modulate:a", 0.3, 0.06)
		tw0.tween_property(visual, "modulate:a", 1.0, 0.15)
		AudioManager.play("dodge", -4.0)
		return
	if essence_skills != null and essence_skills.is_iron_stance_active():
		amount *= 0.25
	amount = maxf(1.0, amount - GameState.get_essence_passive("flat_damage_reduction", 0.0))
	var dmg := maxi(1, roundi(amount * combat.damage_multiplier()))
	GameState.hp = maxi(0, GameState.hp - dmg)
	_invuln = 0.5
	damaged.emit(dmg)
	if GameState.hp <= 0:
		die_now()
		return
	visual.play_hurt()
	if from != Vector2.ZERO:
		velocity = (global_position - from).normalized() * 220.0
	var tw := create_tween()
	tw.tween_property(visual, "modulate", Color(1.0, 0.5, 0.5), 0.05)
	tw.tween_property(visual, "modulate", Color.WHITE, 0.25)


func _physics_process(delta: float) -> void:
	_invuln = maxf(0.0, _invuln - delta)
	if dead:
		return
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	running = dir != Vector2.ZERO and Input.is_physical_key_pressed(KEY_SHIFT)
	var pace := 1.0 if running else WALK_FACTOR
	velocity = dir * BASE_SPEED * pace * speed_mult * (1.0 + racial.speed_bonus() + GameState.get_essence_passive("speed", 0.0))
	move_and_slide()
	var to_mouse := get_global_mouse_position() - global_position
	if to_mouse.length() > 1.0:
		facing = to_mouse.normalized()
