class_name Teammate
extends CharacterBody2D
## A companion NPC. It follows the player through the cave and attacks the enemy NEAREST to it.
## Stats and the roster are in data/teammates.gd. The Hub's Cave Mouth picks who comes (GameState.teammate);
## Floor spawns it with Teammate.spawn(...).
##
##   FOLLOW  walks toward the player, keeping a short distance. A wall in the way? It follows the trail of
##           the player's recent steps instead (those are always walkable), and teleports if it gets lost.
##   FIGHT   picks the nearest enemy inside its aggro range (and inside the leash around the player), walks up
##           (melee) or stops at range (archer) and attacks. When the enemy is dead it goes back to following.
##
## It uses the enemy contract (group "enemies" + apply_hit), so it hurts anything the player can hurt, bosses too.
## It has no collision with the player or enemies (collision_layer 0): it can never block you, and enemies'
## sight lines pass through it.

const RADIUS := 10.0
const RETARGET_EVERY := 0.3        # seconds between "who is nearest?" checks
const SWITCH_MARGIN := 24.0        # another enemy must be this much nearer before it changes target
const TRAIL_STEP := 16.0           # a trail point every this many px the player moves
const TRAIL_MAX := 48
const FOLLOW_START := 72.0         # starts walking when you are farther than this...
const FOLLOW_STOP := 44.0          # ...and stops once it is this close (no jitter)
const CATCHUP_DIST := 140.0
const CATCHUP_MULT := 1.6          # speed-up when it has fallen behind
const TELEPORT_DIST := 420.0       # lost (stuck behind a corner): jump back to you
const GOAL_REFRESH := 0.12

var id := "human"
var player: Player
var visual: PlayerVisual
var facing := Vector2.RIGHT         # PlayerVisual turns the sprite toward this

var _cfg: Dictionary
var _target: Node2D
var _retarget_left := 0.0
var _cooldown_left := 0.0
var _swing_left := 0.0
var _swing_dir := Vector2.RIGHT
var _trail: Array[Vector2] = []
var _following := false
var _goal := Vector2.ZERO
var _goal_left := 0.0


static func spawn(parent: Node, teammate_id: String, target_player: Player, pos: Vector2) -> Teammate:
	var t := Teammate.new()
	t.id = teammate_id
	t.player = target_player
	t.position = pos
	parent.add_child(t)
	return t


func _ready() -> void:
	_cfg = TeammateData.get_teammate(id)
	add_to_group("teammates")
	collision_layer = 0                  # nothing collides with it, rays pass through it
	collision_mask = 1                   # it still stops at walls
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)
	visual = PlayerVisual.new()
	visual.look_id = id                  # NOT set_character(): that would change the player's own look
	add_child(visual)
	visual.attack_hit.connect(_on_swing_landed)
	if player != null:
		add_collision_exception_with(player)
		_trail.append(player.global_position)


func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	_swing_left = maxf(0.0, _swing_left - delta)
	_goal_left -= delta
	_record_trail()
	if player.dead:
		velocity = Vector2.ZERO
		return
	_retarget_left -= delta
	if _retarget_left <= 0.0:
		_retarget_left = RETARGET_EVERY
		_retarget()
	if _swing_left > 0.0:
		velocity = Vector2.ZERO          # planted while the attack animation plays
	elif _target != null:
		_fight()
	else:
		_follow()
	move_and_slide()


# ------------------------------------------------------------------ following

func _record_trail() -> void:
	var here := player.global_position
	if _trail.is_empty() or _trail[_trail.size() - 1].distance_to(here) >= TRAIL_STEP:
		_trail.append(here)
		if _trail.size() > TRAIL_MAX:
			_trail.pop_front()


func _follow() -> void:
	var to_player := player.global_position - global_position
	var dist := to_player.length()
	if dist > TELEPORT_DIST:
		_teleport_to_player()
		return
	if dist > FOLLOW_START:
		_following = true
	elif dist < FOLLOW_STOP:
		_following = false
	if not _following:
		velocity = Vector2.ZERO
		return
	if _goal_left <= 0.0:
		_goal_left = GOAL_REFRESH
		_goal = _follow_goal()
	var dir := (_goal - global_position).normalized()
	var speed := float(_cfg["speed"]) * (CATCHUP_MULT if dist > CATCHUP_DIST else 1.0)
	velocity = dir * speed
	if dir != Vector2.ZERO:
		facing = dir


## The player if there is a clear line to them, otherwise the newest trail point it can see (cuts corners,
## never retraces the whole path).
func _follow_goal() -> Vector2:
	var here := global_position
	if not _wall_between(here, player.global_position):
		return player.global_position
	for i in range(_trail.size() - 1, -1, -1):
		if not _wall_between(here, _trail[i]):
			return _trail[i]
	return _trail[0] if not _trail.is_empty() else player.global_position


func _teleport_to_player() -> void:
	global_position = _trail[maxi(0, _trail.size() - 3)] if _trail.size() > 2 else player.global_position
	velocity = Vector2.ZERO
	_target = null


# ------------------------------------------------------------------ fighting

## Choose the enemy nearest to THIS teammate (not to the player). Keeps the current target unless another is
## clearly nearer, so two enemies at the same distance do not make it flip back and forth.
func _retarget() -> void:
	if _target != null and (not is_instance_valid(_target) or not _target.is_in_group("enemies")):
		_target = null
	var aggro := float(_cfg["aggro"])
	var best: Node2D = null
	var best_d := INF
	var current_ok := false
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Node2D
		if enemy == null:
			continue
		var d := global_position.distance_to(enemy.global_position)
		var limit := aggro * (1.4 if enemy == _target else 1.0)       # a target it already fights is harder to lose
		if d > limit or enemy.global_position.distance_to(player.global_position) > TeammateData.LEASH:
			continue
		if _wall_between(global_position, enemy.global_position):
			continue
		if enemy == _target:
			current_ok = true
		if d < best_d:
			best_d = d
			best = enemy
	if not current_ok:
		_target = best
	elif best != _target and best_d + SWITCH_MARGIN < global_position.distance_to(_target.global_position):
		_target = best


func _fight() -> void:
	var to_target := _target.global_position - global_position
	var dist := to_target.length()
	var dir := to_target.normalized()
	var reach := float(_cfg["reach"])
	facing = dir
	if str(_cfg["attack"]) == "ranged":
		var can_shoot := dist <= reach and not _wall_between(global_position, _target.global_position)
		if not can_shoot:
			velocity = dir * float(_cfg["speed"])                          # close in until there is a clear shot
		elif dist < reach * 0.35:
			velocity = -dir * float(_cfg["speed"])                         # too close: back away
		else:
			velocity = Vector2.ZERO
		if can_shoot and _cooldown_left <= 0.0:
			_attack(dir)
	else:
		if dist <= reach - 8.0:
			velocity = Vector2.ZERO
			if _cooldown_left <= 0.0:
				_attack(dir)
		else:
			velocity = dir * float(_cfg["speed"])


func _attack(dir: Vector2) -> void:
	var race := Races.get_race(id)
	_cooldown_left = float(_cfg["cooldown"])
	_swing_left = float(_cfg["swing"])
	_swing_dir = dir
	visual.play_attack(dir, str(race["anim"]), int(race["hit_frame"]))


## The weapon lands (PlayerVisual emits this on the attack's hit frame).
func _on_swing_landed() -> void:
	var damage := float(_cfg["damage"])
	var knockback := float(_cfg["knockback"])
	var reach := float(_cfg["reach"])
	if str(_cfg["attack"]) == "ranged":
		# last argument false: a companion's arrow must not break the player's Shadow Veil
		Arrow.fire(get_parent(), global_position, _swing_dir, damage, knockback, reach * 1.2, 0.0, 0, false, false)
		AudioManager.play("spit", -6.0)
		return
	var half_arc := deg_to_rad(float(_cfg["arc"])) / 2.0
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Node2D
		if enemy == null or not enemy.has_method("apply_hit"):
			continue
		var to_enemy := enemy.global_position - global_position
		if to_enemy.length() <= reach and absf(_swing_dir.angle_to(to_enemy)) <= half_arc:
			enemy.apply_hit(damage, global_position, knockback)


# ------------------------------------------------------------------ helpers

## True when a WALL (not a character) is between a and b.
func _wall_between(a: Vector2, b: Vector2) -> bool:
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(a, b)
	q.collision_mask = 1
	var skip: Array[RID] = [get_rid()]
	for i in 8:
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return false
		if hit["collider"] is StaticBody2D:
			return true
		skip.append(hit["rid"])         # a character (the player, another enemy) does not block sight
	return false
