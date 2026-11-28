class_name Enemy
extends CharacterBody2D
## One monster (goblin, orc, werewolf...). Stats come from data/monsters.gd, looks from PlayerVisual.
## State machine: IDLE -> CHASE -> TELEGRAPH (0.6 s red warning) -> LUNGE or SLAM -> RECOVER -> CHASE. Any state -> DEAD.
## Size, reach, telegraph and the list of attacks can be set per monster in data/monsters.gd (missing = the
## constants below). A "slam" hits everyone inside a ring that is drawn on the floor during the telegraph.
## Bosses (data "boss": true) join group "bosses", shrug off knockback and are not interrupted by a hit.
## Combat contract (scripts/combat/player_combat.gd): group "enemies" + apply_hit(damage, from, knockback).
## HP is shown only as body tint (healthy -> dark red). No numbers, no bars. Group "fogged" hides it in the fog.

signal died(enemy: Enemy)

enum State { IDLE, CHASE, TELEGRAPH, LUNGE, SLAM, RECOVER, DEAD }

const RADIUS := 10.0
const AGGRO_RANGE := 220.0         # starts chasing inside this (and with a clear line of sight)
const LOSE_RANGE := 420.0
const ATTACK_RANGE := 46.0         # starts the telegraph this close
const TELEGRAPH_TIME := 0.6        # the readable warning, the fairness rule from CHECKPOINTS CP5
const LUNGE_TIME := 0.18
const LUNGE_SPEED_MULT := 3.2
const RECOVER_TIME := 0.7
const KNOCKBACK_DECAY := 900.0
const HIT_STOP := 0.04
const TINT_DEAD := Color(0.55, 0.05, 0.05)

var id := "goblin"
var max_hp := 20.0
var hp := 20.0
var damage := 6
var speed := 150.0
var gold_range := [1, 3]
var essence_chance := 0.0
var state := State.IDLE
var target: Player
var visual: PlayerVisual
var is_boss := false

# per-monster combat values (data/monsters.gd, defaults = the constants above)
var _radius := RADIUS
var _aggro := AGGRO_RANGE
var _attack_range := ATTACK_RANGE
var _telegraph := TELEGRAPH_TIME
var _recover := RECOVER_TIME
var _lunge_mult := LUNGE_SPEED_MULT
var _attacks: Array = [{"kind": "lunge", "anim": "attack", "weight": 1}]
var _attack: Dictionary = {}       # the move being telegraphed / done right now
var _kb_mult := 1.0

var _t := 0.0
var _kb := Vector2.ZERO
var _lunge_dir := Vector2.ZERO
var _hit_player := false
var _rng := RandomNumberGenerator.new()
var _freeze := 0.0
var _poison_dps := 0.0
var _poison_left := 0.0
var _poison_acc := 0.0


## Elf "Natural Venom": damage over time. A new dose refreshes the timer and keeps the stronger rate.
func add_poison(dps: float, seconds: float) -> void:
	if state == State.DEAD:
		return
	_poison_dps = maxf(_poison_dps, dps)
	_poison_left = maxf(_poison_left, seconds)


## Distance at which this enemy notices the player: Silent Movement (elf) shrinks it,
## and a hidden (Shadow Veil) player cannot be noticed at all.
func _noticed_range() -> float:
	if target != null and is_instance_valid(target) and target.racial.stealthed:
		return 0.0
	return _aggro * RacialSystem.passive("noise", 1.0) if GameState.race == "elf" else _aggro


## Build an enemy of this kind at a world position. `rng` is the floor's seeded generator.
static func spawn(parent: Node, monster_id: String, pos: Vector2, player: Player, rng: RandomNumberGenerator) -> Enemy:
	var e := Enemy.new()
	e.id = monster_id
	e.target = player
	e.position = pos
	e._rng.seed = rng.randi()
	parent.add_child(e)
	return e


func _ready() -> void:
	var data: Dictionary = MonsterData.MONSTERS.get(id, MonsterData.MONSTERS["goblin"])
	max_hp = float(data["hp"])
	hp = max_hp
	damage = int(data["damage"])
	speed = float(data["speed"])
	gold_range = data["gold"]
	essence_chance = float(data["essence_chance"])
	_radius = float(data.get("radius", RADIUS))
	_aggro = float(data.get("aggro", AGGRO_RANGE))
	_attack_range = float(data.get("attack_range", ATTACK_RANGE))
	_telegraph = float(data.get("telegraph", TELEGRAPH_TIME))
	_recover = float(data.get("recover", RECOVER_TIME))
	_lunge_mult = float(data.get("lunge_mult", LUNGE_SPEED_MULT))
	if data.has("attacks"):
		_attacks = data["attacks"]
	is_boss = bool(data.get("boss", false))
	if is_boss:
		add_to_group("bosses")
		_kb_mult = 0.15
	add_to_group("enemies")
	add_to_group("fogged")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = _radius
	shape.shape = circle
	add_child(shape)
	visual = PlayerVisual.new()
	add_child(visual)
	visual.set_character(id)
	state = State.IDLE


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	if _freeze > 0.0:
		_freeze -= delta
		if _freeze <= 0.0:
			_update_tint()
		return
	_t += delta
	_kb = _kb.move_toward(Vector2.ZERO, KNOCKBACK_DECAY * delta)
	if _poison_left > 0.0:
		_poison_left -= delta
		_poison_acc += _poison_dps * delta
		if _poison_acc >= 1.0:
			var tick := int(_poison_acc)
			_poison_acc -= tick
			hp -= tick
			_update_tint()
			if hp <= 0.0:
				_die()
				return
		if _poison_left <= 0.0:
			_poison_dps = 0.0
	var to_player := Vector2.ZERO
	var dist := INF
	if target != null and is_instance_valid(target) and not target.dead:
		to_player = target.global_position - global_position
		dist = to_player.length()
	var hidden := target != null and is_instance_valid(target) and target.racial.stealthed
	match state:
		State.IDLE:
			velocity = _kb
			if dist <= _noticed_range() and _can_see_player():
				_go(State.CHASE)
		State.CHASE:
			if dist > LOSE_RANGE or dist == INF or hidden:
				_go(State.IDLE)
			elif dist <= _reach():
				_attack = _pick_attack(dist)
				_go(State.TELEGRAPH)
			else:
				velocity = to_player.normalized() * speed + _kb
		State.TELEGRAPH:
			velocity = _kb
			if dist < INF:
				_lunge_dir = to_player.normalized()
			if _t >= float(_attack.get("telegraph", _telegraph)):
				_go(State.SLAM if _attack.get("kind", "lunge") == "slam" else State.LUNGE)
		State.SLAM:
			velocity = _kb
			if _t >= 0.25:
				_go(State.RECOVER)
		State.LUNGE:
			velocity = _lunge_dir * speed * _lunge_mult + _kb
			if not _hit_player and dist <= _radius + Player.RADIUS + 8.0:
				_hit_player = true
				target.take_damage(damage, global_position)
			if _t >= LUNGE_TIME:
				_go(State.RECOVER)
		State.RECOVER:
			velocity = _kb
			if _t >= _recover:
				_go(State.CHASE if dist <= LOSE_RANGE else State.IDLE)
	move_and_slide()
	if state == State.CHASE and visual != null:
		pass  # PlayerVisual turns toward our velocity by itself


func _go(next: State) -> void:
	state = next
	_t = 0.0
	match next:
		State.TELEGRAPH:
			_hit_player = false
			var anim := str(_attack.get("anim", "attack"))
			visual.play_attack(_lunge_dir if _lunge_dir != Vector2.ZERO else Vector2.RIGHT, anim)
			AudioManager.voice(id, "aggro", -4.0)                       # the monster announces its attack in its own voice
			AudioManager.play("telegraph", -6.0)
			_pulse_red()
			_show_threat_label()
			if _attack.get("kind", "lunge") == "slam":                  # show where it will land, so it can be escaped
				SlamWarning.spawn(get_parent(), global_position, float(_attack.get("radius", 96.0)),
					float(_attack.get("telegraph", _telegraph)))
		State.SLAM:
			_do_slam()
		State.LUNGE:
			AudioManager.voice(id, "attack", -3.0)
		State.CHASE:
			if visual != null:
				visual.revive()


## Player hits land here (combat contract).
func apply_hit(dmg: float, from: Vector2, knockback: float) -> void:
	if state == State.DEAD:
		return
	hp -= dmg
	_kb = (global_position - from).normalized() * knockback * 2.2 * _kb_mult
	AudioManager.play("hit", -2.0)
	if hp > 0.0:                                  # `hp` was already reduced above
		AudioManager.voice(id, "hurt", -4.0)       # (a killing blow plays the death cry instead)
	_update_tint()
	_hit_stop()
	if hp <= 0.0:
		_die()
		return
	if state == State.IDLE:
		_go(State.CHASE)
	elif state == State.TELEGRAPH and not is_boss:
		_go(State.RECOVER)        # a clean hit interrupts the wind-up (bosses keep going: you have to dodge)
	if visual != null and not (is_boss and state in [State.TELEGRAPH, State.LUNGE, State.SLAM]):
		visual.play_hurt()


## Longest reach of any attack: closer than this, the monster starts a telegraph.
func _reach() -> float:
	var r := _attack_range
	for a: Dictionary in _attacks:
		r = maxf(r, float(a.get("range", _attack_range)))
	return r


## Weighted pick among the attacks that can reach the player from here.
func _pick_attack(dist: float) -> Dictionary:
	var ok: Array = []
	var total := 0
	for a: Dictionary in _attacks:
		if dist <= float(a.get("range", _attack_range)):
			ok.append(a)
			total += int(a.get("weight", 1))
	if ok.is_empty():
		return _attacks[0]
	var roll := _rng.randi_range(1, maxi(1, total))
	for a: Dictionary in ok:
		roll -= int(a.get("weight", 1))
		if roll <= 0:
			return a
	return ok[-1]


## Ground slam: everyone inside the ring takes the hit, the camera shakes, debris ring.
func _do_slam() -> void:
	var r := float(_attack.get("radius", 96.0))
	RoarRing.spawn(get_parent(), global_position, r)
	AudioManager.play("boss_slam", -2.0)
	if target != null and is_instance_valid(target) and not target.dead:
		if target.global_position.distance_to(global_position) <= r + Player.RADIUS:
			target.take_damage(roundi(damage * float(_attack.get("damage_mult", 1.0))), global_position)
		if target.combat != null:
			target.combat._shake(6.0, 0.35)


var _name_label: Label


func _show_threat_label() -> void:
	if _name_label == null:
		_name_label = Label.new()
		_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name_label.position = Vector2(-75, -28)
		_name_label.size = Vector2(150, 20)
		_name_label.add_theme_font_size_override("font_size", 11)
		_name_label.add_theme_color_override("font_color", Color("ff7a7a"))
		_name_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_name_label.add_theme_constant_override("outline_size", 3)
		add_child(_name_label)
	_name_label.text = GameState.get_monster_display_name(id)
	_name_label.visible = true
	var tw := create_tween()
	tw.tween_interval(float(_attack.get("telegraph", _telegraph)))
	tw.tween_callback(func(): if _name_label != null: _name_label.visible = false)


func _update_tint() -> void:
	var k := clampf(hp / max_hp, 0.0, 1.0)
	visual.modulate = TINT_DEAD.lerp(Color.WHITE, k)


func _pulse_red() -> void:
	var tw := create_tween()
	tw.tween_property(visual, "modulate", Color(1.0, 0.35, 0.35), TELEGRAPH_TIME * 0.5)
	tw.tween_callback(_update_tint)


## Hit-stop: this enemy's update step freezes for ~40 ms on each hit (team rule: no global time scale).
func _hit_stop() -> void:
	_freeze = HIT_STOP
	if visual != null:
		visual.modulate = Color(2.0, 2.0, 2.0)   # white flash while frozen


func _die() -> void:
	state = State.DEAD
	velocity = Vector2.ZERO
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 0
	visual.modulate = Color.WHITE
	visual.play_death()
	AudioManager.voice(id, "death", -2.0)
	var gold := _rng.randi_range(int(gold_range[0]), int(gold_range[1]))
	GameState.record_monster_kill(id)
	died.emit(self)
	GameState.run_gold += roundi(gold * (1.0 + RacialSystem.passive("gold_bonus")))   # Human: adaptable, +10% gold
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(self, "modulate:a", 0.0, 0.6)
	tw.tween_callback(queue_free)


func _can_see_player() -> bool:
	if target == null:
		return false
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(global_position, target.global_position)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	return hit.is_empty() or hit.get("collider") == target
