class_name PlayerRacial
extends Node2D
## One child of Player. Owns everything racial that happens on the player:
##   - the Q ultimate (root of the trait tree): Barbarian "Unbreakable" (immune), Human "Aura Release"
##     (+30% damage, max speed, 120 HP), Elf "Spirit Bloom" (100 HP); temporary HP ends full at your normal max
##   - timed buffs from items (add_item_buff: Swift Tonic, Iron Draught)
##   - timed buffs (damage / speed / damage_taken) and the Elf's stealth + next-arrow crit
##   - passive regeneration (Iron Will) and evasion (Elven Agility)
##   - the racial visuals: tattoo glow, aura, spirit glow (drawn in code, under the sprite)
## Combat and movement only read buff(), speed_bonus() and `stealthed`; they never know which race this is.

signal skill_used(label: String)

const AURA_LEVEL_COLORS := [Color("9fd8ff"), Color("ffe28a"), Color("ff9be8")]   # Human mastery: blue -> gold -> violet

var stealthed := false                  # Shadow Veil: enemies lose the player
var _cd_left := 0.0
var _buff_left := 0.0
var _buffs := {}                        # stat -> amount while a buff runs
var _crit_ready := 1.0                  # multiplier for the next arrow (Shadow Veil)
var _veil_alpha := 1.0
var _regen_acc := 0.0
var _t := 0.0
var _burst_ring := 0.0
var _burst_radius := 0.0
var _player: Player
var _immune_left := 0.0                 # Unbreakable
var _temp_left := 0.0                   # Spirit Bloom / Aura Release raised max HP until this runs out
var _item_buffs := {}                   # stat -> [amount, seconds left], from potions and tonics


func _ready() -> void:
	_player = get_parent() as Player
	# The floor is drawn by its own node at z 0, so a negative z would put the glow UNDER the floor tiles.
	# Keep z 0 and rely on child order: this node is added before the sprite, so it paints behind it.
	z_index = 0
	RacialSystem.apply_to_state()


func cooldown_left() -> float:
	return _cd_left


func cooldown_total() -> float:
	var a := RacialSystem.active()
	return 0.0 if a.is_empty() else float(a["cooldown"])


## Current value of an active buff stat (0 when none): the ultimate's buff plus any item buff.
func buff(stat: String) -> float:
	var v := float(_buffs.get(stat, 0.0)) if _buff_left > 0.0 else 0.0
	if _item_buffs.has(stat):
		v += float(_item_buffs[stat][0])
	return v


func speed_bonus() -> float:
	var penalty: float = _player.skills.speed_penalty() if _player.skills != null else 0.0
	return RacialSystem.stat("speed") + buff("speed") - penalty


func is_immune() -> bool:
	return _immune_left > 0.0


## A potion or tonic: these stats for this many seconds (a second dose refreshes the time).
func add_item_buff(stats: Dictionary, secs: float) -> void:
	for k in stats:
		_item_buffs[k] = [float(stats[k]), secs]


## Elf evasion: true when an incoming hit should be dodged.
func dodge() -> bool:
	return randf() < RacialSystem.stat("evasion")


func consume_crit() -> float:
	var c := _crit_ready
	_crit_ready = 1.0
	return c


## Press Q. Returns false when locked, on cooldown or dead.
func use_active() -> bool:
	var a := RacialSystem.active()
	if a.is_empty() or _cd_left > 0.0 or _player.dead:
		return false
	_cd_left = float(a["cooldown"])
	var dur := float(a["duration"])
	match GameState.race:
		"barbarian":                                  # Unbreakable: nothing can hurt you, and you hit harder
			_immune_left = dur
			_buffs = {"damage": 0.3}
			_buff_left = dur
			AudioManager.play("surge", -1.0)
		"human":                                      # Aura Release: attack 130%, max speed, 120 HP
			_buffs = {"damage": 0.3, "speed": 0.5}
			_buff_left = dur
			_raise_max_hp(maxi(120, GameState.max_hp + 20), dur)
			AudioManager.play("aura_burst", -2.0)
		"elf":                                        # Spirit Bloom: 100 HP for a few seconds
			_raise_max_hp(maxi(100, GameState.max_hp + 30), dur)
			AudioManager.play("heal", -1.0)
	_burst_radius = 70.0
	_burst_ring = 1.0
	skill_used.emit(str(a["label"]))
	return true


## Temporary max HP, filled at once. When it ends you are full again at your normal max (see _end_temp_hp).
func _raise_max_hp(to: int, dur: float) -> void:
	GameState.max_hp = to
	GameState.hp = to
	_temp_left = dur


func _end_temp_hp(full: bool) -> void:
	_temp_left = 0.0
	RacialSystem.apply_to_state()                     # back to race + traits max HP
	GameState.hp = GameState.max_hp if full else mini(GameState.hp, GameState.max_hp)


func _exit_tree() -> void:
	if _temp_left > 0.0:                              # leaving the cave mid-ultimate never keeps the bonus
		_end_temp_hp(false)


func _process(delta: float) -> void:
	_t += delta
	_cd_left = maxf(0.0, _cd_left - delta)
	_immune_left = maxf(0.0, _immune_left - delta)
	if _temp_left > 0.0:
		_temp_left -= delta
		if _temp_left <= 0.0:
			_end_temp_hp(not _player.dead)
	for k in _item_buffs.keys():
		_item_buffs[k][1] -= delta
		if _item_buffs[k][1] <= 0.0:
			_item_buffs.erase(k)
	if _buff_left > 0.0:
		_buff_left -= delta
		if _buff_left <= 0.0:
			_buff_left = 0.0
			_buffs = {}
			stealthed = false              # the Veil ends (an arrow shot also ends it, see drop_stealth)
	_burst_ring = maxf(0.0, _burst_ring - delta * 2.5)
	# Iron Will regeneration
	var regen := RacialSystem.stat("regen")
	if regen > 0.0 and not _player.dead and GameState.hp < GameState.max_hp:
		_regen_acc += regen * delta
		if _regen_acc >= 1.0:
			GameState.hp = mini(GameState.max_hp, GameState.hp + int(_regen_acc))
			_regen_acc -= int(_regen_acc)
	# Shadow Veil: the sprite fades while hidden
	_veil_alpha = move_toward(_veil_alpha, 0.35 if stealthed else 1.0, delta * 4.0)
	if _player.visual != null and not _player.dead:
		var m := _player.visual.modulate
		if GameState.race == "barbarian" and _buff_left <= 0.0 and Traits.learned_nodes("barbarian", GameState.trait_levels) == 0:
			m = Color(1, 1, 1, 1)
		m.a = _veil_alpha      # modulate cascades to the sprite child, self_modulate does not
		_player.visual.modulate = m
	queue_redraw()


## Shooting breaks the Veil (the crit arrow is still the reward for the opener).
func drop_stealth() -> void:
	if stealthed:
		stealthed = false
		_buff_left = minf(_buff_left, 0.4)


func _draw() -> void:
	match GameState.race:
		"barbarian": _draw_tattoos()
		"human": _draw_aura()
		"elf": _draw_spirit()
	if _burst_ring > 0.0:
		var r := _burst_radius * (1.0 - _burst_ring) + 10.0
		draw_arc(Vector2(0, 2), r, 0.0, TAU, 40, Color(0.62, 0.85, 1.0, _burst_ring), 4.0)
		draw_arc(Vector2(0, 2), r * 0.7, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, _burst_ring * 0.8), 2.0)


## Barbarian: his sprite already carries dark tribal marks, so the power shows as the marks GLOWING: an ember-orange
## tint on the whole body that pulses, a hot rim of embers around him, and (during Ancestral Surge) flames licking
## up from the shoulders. Level 0 = no glow. Each tattoo level adds a steadier smoulder; Surge blazes.
func _draw_tattoos() -> void:
	var lvl := Traits.learned_nodes("barbarian", GameState.trait_levels)      # 0-6 tree nodes
	var surging := _buff_left > 0.0
	var vis := _player.visual
	if lvl == 0 and not surging:
		return
	var pulse := 0.5 + 0.5 * sin(_t * (11.0 if surging else 2.4))
	# ember tint on the sprite itself (multiplied, so the dark marks and skin both warm up)
	var heat := (0.35 + 0.4 * pulse) if surging else (0.08 + 0.03 * lvl + 0.05 * pulse)
	if vis != null and not _player.dead:
		var tint := Color(1.0, 1.0 - 0.45 * heat, 1.0 - 0.8 * heat, vis.modulate.a)
		vis.modulate = tint
	var centre := Vector2(0, -16)
	var strength := 1.0 if surging else 0.35 + 0.1 * lvl
	for i in 3:                                                  # ember halo, thin rings not a disc
		draw_arc(centre, 17.0 + i * 3.5 + pulse * 2.0, 0.0, TAU, 40,
				Color(1.0, 0.45 - i * 0.1, 0.1, (0.55 - i * 0.15) * strength), 2.0)
	var embers := 6 + lvl * 2 + (8 if surging else 0)
	for i in embers:                                              # rising embers
		var seed_t := fmod(_t * (0.6 + (i % 3) * 0.25) + float(i) * 0.37, 1.0)
		var x := sin(float(i) * 2.3 + _t * 0.8) * 13.0
		var y := -4.0 - seed_t * 32.0
		var a := (1.0 - seed_t) * (0.9 if surging else 0.6)
		draw_circle(Vector2(x, y), 1.6 if surging else 1.2, Color(1.0, 0.7, 0.25, a))
	if surging:                                                   # flames from the shoulders
		for sx in [-1.0, 1.0]:
			for k in 3:
				var base := Vector2(sx * 10.0 + sx * k * 2.0, -24.0)
				var h := 9.0 + 6.0 * sin(_t * 14.0 + k * 1.9 + sx) + 4.0 * k
				draw_line(base, base + Vector2(sx * 2.0 * sin(_t * 9.0 + k), -h), Color(1.0, 0.35, 0.05, 0.85), 3.0)
				draw_line(base, base + Vector2(sx * 2.0 * sin(_t * 9.0 + k), -h * 0.65), Color(1.0, 0.85, 0.4, 0.95), 1.5)


## Human: an aura that wraps the body. Colour shows mastery (blue -> gold -> violet). It is drawn as thin bright
## flame-like arcs plus a faint soft body, never a solid disc, and flares outward on an Aura Burst.
func _draw_aura() -> void:
	var lvl := Traits.learned_nodes("human", GameState.trait_levels) + GameState.trait_level("aura_burst")   # 0-9
	var tier := clampi(lvl / 3, 0, 2)
	var col: Color = AURA_LEVEL_COLORS[tier]
	var pulse := 0.5 + 0.5 * sin(_t * 2.2)
	var centre := Vector2(0, -13)
	var strength := 0.10 + 0.035 * lvl + _burst_ring * 0.25
	for i in 2:                                                # faint soft body, two thin layers only
		draw_circle(centre, 17.0 + i * 5.0 + pulse * 1.5 + _burst_ring * 10.0, Color(col.r, col.g, col.b, strength * (0.5 - i * 0.2)))
	var flames := 5 + tier * 2                                 # more flames at higher mastery
	for i in flames:
		var base := TAU * float(i) / flames + _t * 0.7
		var wob := 0.5 + 0.5 * sin(_t * 3.0 + i * 1.7)
		var r0 := 15.0 + _burst_ring * 8.0
		var r1 := r0 + 6.0 + wob * 6.0 + tier * 2.0
		var dir := Vector2(cos(base), sin(base) * 1.15)
		draw_line(centre + dir * r0, centre + dir * r1, Color(col.r, col.g, col.b, 0.55 + 0.35 * wob), 2.0)
		draw_line(centre + dir * r0, centre + dir * (r0 + (r1 - r0) * 0.6), Color(1, 1, 1, 0.5 * wob), 1.0)


## Elf: drifting spirit motes and a pale ring that gently breathes. While hidden (Shadow Veil) she fades and a thin
## dark ring marks where she is.
func _draw_spirit() -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 1.8)
	var col := Color(0.49, 1.0, 0.7)
	var lvl := ceili(Traits.learned_nodes("elf", GameState.trait_levels) / 2.0)   # 0-3
	var centre := Vector2(0, -13)
	if stealthed:
		draw_arc(centre, 20.0 + 2.0 * pulse, 0.0, TAU, 32, Color(0.25, 0.35, 0.5, 0.7), 1.5)
		for i in 6:
			var a := _t * 0.8 + TAU * float(i) / 6.0
			draw_circle(centre + Vector2(cos(a), sin(a) * 1.2) * 19.0, 1.2, Color(0.3, 0.45, 0.65, 0.6))
		return
	draw_arc(centre, 17.0 + pulse * 2.0, 0.0, TAU, 32, Color(col.r, col.g, col.b, 0.18 + 0.05 * lvl + 0.1 * pulse), 1.5)
	var motes := 4 + lvl * 2
	for i in motes:                                            # more motes as Spirit Arrow levels up
		var ang := _t * (0.9 + (i % 3) * 0.35) + i * 2.4
		var rad := 12.0 + (i % 4) * 3.0 + sin(_t * 1.3 + i) * 2.0
		var pos := centre + Vector2(cos(ang) * rad, sin(ang * 1.2) * rad * 0.9)
		draw_circle(pos, 3.0, Color(col.r, col.g, col.b, 0.12))
		draw_circle(pos, 1.4, Color(0.85, 1.0, 0.92, 0.65 + 0.3 * pulse))
