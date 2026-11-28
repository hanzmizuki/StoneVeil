class_name Floor2
extends Floor
## Level 2: the Whispering Ruins. A hand-made map (data/level2_map.gd) instead of a random maze; everything
## else (player, teammate, fog, timer, HUD, loot, ending the run) is Floor 1's code.
##
## The run: spawn courtyard -> the only stone bridge over the river -> the clearing -> up the stairs into the
## sanctum, where the exit gate is. Boss floor rule (instead of Level 1's cave collapse):
##   - Before the clock runs out the sanctum is empty and the gate is OPEN: leave whenever you like.
##   - At 0:00 the Shadow Behemoth AWAKENS on the rune circle and the gate SEALS. There is no collapse and no
##     time limit any more, but also no way out: you have to kill it.
##   - When it dies the gate opens again and you can walk out safely.
## So the whole run is one greedy choice: grab more loot and risk the fight, or leave before it wakes.
## Chests and crystals off the main route pay gold, so every detour is a gamble against the clock.
## Art: godot/assets/tiles/ruins_tiles.png and godot/assets/props/game/ (tools/make_ruins_level.py).

const TILES := preload("res://assets/tiles/ruins_tiles.png")
const PROP_DIR := "res://assets/props/game/"
const PROP_SCALE := 0.5                 # props are drawn at 2x their world size: 1 texture px = 1 screen px
const WATER_FRAME_TIME := 0.6
const CHEST_GOLD := 25
const CHEST_RADIUS := 30.0
const SAFE_RADIUS_L2 := 9              # tiles around the spawn portal with no monsters
const L2_MONSTERS := 11
const SOLID := "~T,W#"

# ruins_tiles.png index (tools/make_ruins_level.py ID list)
enum Tile { GRASS, GRASS2, GRASS3, DIRT, PATH, PATH2, WATER, WATER2, CLIFF, RUIN_WALL, BRIDGE, RUNE, STAIRS, GRASS_DARK }

var rows: Array = Level2Map.ROWS
var map_w := 0
var map_h := 0
var boss: Enemy
var _boss_awake := false
var _boss_dead := false
var _rng := RandomNumberGenerator.new()
var _gate_sprite: Sprite2D
var _water_frame := 0
var _water_t := 0.0
var _chests: Array[Sprite2D] = []


func _ready() -> void:
	y_sort_enabled = true                # the player walks behind trees, pillars and crates
	map_h = rows.size()
	map_w = str(rows[0]).length()
	var s := fixed_seed if fixed_seed != 0 else int(Time.get_ticks_usec() & 0x7fffffff)
	print("Floor 2 seed: ", s)
	GameState.run_gold = 0
	_build_collision()
	_spawn_player()
	_build_fog()
	_build_timer_and_hud()
	_spawn_portal()
	_spawn_monsters(s)
	queue_redraw()


func ch(x: int, y: int) -> String:
	if x < 0 or y < 0 or y >= map_h or x >= map_w:
		return "T"
	return str(rows[y])[x]


func _find(c: String) -> Vector2i:
	for y in map_h:
		var x := str(rows[y]).find(c)
		if x >= 0:
			return Vector2i(x, y)
	return Vector2i(map_w / 2, map_h / 2)


func entrance_position() -> Vector2:
	return tile_to_world(_find("P")) + Vector2(TILE * 1.2, 0.0)   # beside the portal, not inside it


func portal_position() -> Vector2:
	return tile_to_world(_find("G") + Vector2i(0, 1))             # the exit sits just inside the gate


# ---- drawing ----

func _tile_for(c: String, x: int, y: int) -> int:
	var h := (x * 73856093) ^ (y * 19349663)
	match c:
		".":
			return [Tile.GRASS, Tile.GRASS, Tile.GRASS2, Tile.GRASS3][absi(h) % 4]
		":":
			return Tile.DIRT
		"=", "P", "G":
			return Tile.PATH if absi(h) % 3 else Tile.PATH2
		"~":
			return Tile.WATER2 if _water_frame == 1 else Tile.WATER
		"b":
			return Tile.BRIDGE
		"s":
			return Tile.STAIRS
		"R", "X":
			return Tile.RUNE
		"W":
			return Tile.RUIN_WALL
		"#":
			return Tile.CLIFF
		_:                                     # trees and undergrowth stand on dark grass
			return Tile.GRASS_DARK


func _draw() -> void:
	for y in map_h:
		for x in map_w:
			var c := ch(x, y)
			var src := Rect2(_tile_for(c, x, y) * 16, 0, 16, 16)
			draw_texture_rect_region(TILES, Rect2(x * TILE, y * TILE, TILE, TILE), src)
	# soft shadows where walls and cliffs meet the ground below them
	for y in map_h:
		for x in map_w:
			if ch(x, y) in "W#" and not (ch(x, y + 1) in SOLID):
				draw_rect(Rect2(x * TILE, (y + 1) * TILE, TILE, 7), Color(0, 0, 0.05, 0.28))


func _process(delta: float) -> void:
	_water_t += delta
	if _water_t >= WATER_FRAME_TIME:            # the river ripples: two frames
		_water_t = 0.0
		_water_frame = 1 - _water_frame
		queue_redraw()
	if timer == null or _ended:
		return
	_update_hud()
	var open_now := _exits_open()
	for p in portals:
		p.set_open(open_now)
		if p.check_enter(player.global_position):
			break
	_collect_crystals()
	if player != null:
		_open_chests()


## Replaces Floor's _process (that one shows the cave collapse): the clock counts down to the boss instead.
func _update_hud() -> void:
	var carried := "   Loot %dg" % GameState.run_gold
	var hp := "HP %d/%d" % [GameState.hp, GameState.max_hp]
	if _boss_dead:
		_clock.text = "Behemoth slain   %s%s   Gate %s" % [hp, carried, _portal_status()]
		_tint.color.a = 0.0
	elif _boss_awake:
		_clock.text = "THE BEHEMOTH HAS AWOKEN   %s%s   Gate %s" % [hp, carried, _portal_status()]
		_tint.color = Color(0.45, 0.1, 0.8, 0.10 + 0.05 * sin(Time.get_ticks_msec() / 220.0))   # a purple dread pulse
	else:
		_clock.text = "Boss wakes in %s   %s%s   Gate %s" % [timer.clock_text(), hp, carried, _portal_status()]
		if timer.warning:
			_tint.color.a = 0.10 + 0.06 * sin(Time.get_ticks_msec() / 160.0)
			var sec := int(ceil(timer.time_left))
			if sec != _last_beep:
				_last_beep = sec
				AudioManager.play("skill_ready", -4.0)


# ---- collision ----

func _build_collision() -> void:
	for y in map_h:
		var x := 0
		while x < map_w:
			if not (ch(x, y) in SOLID):
				x += 1
				continue
			var start := x
			while x < map_w and ch(x, y) in SOLID:
				x += 1
			_add_wall_rect(Rect2i(start, y, x - start, 1))
	# the map edge: nothing leaves the ruins
	_add_wall_rect(Rect2i(-1, -1, map_w + 2, 1))
	_add_wall_rect(Rect2i(-1, map_h, map_w + 2, 1))
	_add_wall_rect(Rect2i(-1, 0, 1, map_h))
	_add_wall_rect(Rect2i(map_w, 0, 1, map_h))


func _spawn_player() -> void:
	player = Player.new()
	player.position = entrance_position()
	add_child(player)
	var cam := Camera2D.new()
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = map_w * TILE
	cam.limit_bottom = map_h * TILE
	cam.zoom = Vector2(CAMERA_ZOOM, CAMERA_ZOOM)
	player.add_child(cam)
	_spawn_teammate()


# ---- props, fog, trees ----

func _build_fog() -> void:
	fog = Fog.new()
	add_child(fog)
	fog.setup(player)
	_place_props()
	_place_trees()


func _prop(name: String, tile: Vector2i) -> Sprite2D:
	var tex := load(PROP_DIR + name + ".png") as Texture2D
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.scale = Vector2(PROP_SCALE, PROP_SCALE)
	sp.offset = Vector2(0.0, -tex.get_height() / 2.0)          # origin at the base, so y-sort works
	sp.position = tile_to_world(tile) + Vector2(0.0, TILE * 0.4)
	add_child(sp)
	return sp


func _place_props() -> void:
	for p: Array in Level2Map.PROPS:
		var name := str(p[0])
		var tile := Vector2i(int(p[1]), int(p[2]))
		var sp := _prop(name, tile)
		if name in Level2Map.SOLID_PROPS:
			_solid_circle(sp.position + Vector2(0.0, -4.0), 10.0)
		if Level2Map.GLOW_PROPS.has(name):
			# a crystal glows from exactly where it stands, so Fog.remove_glow(crystal.position) clears it when
			# it is mined (Floor._collect_crystals); flames glow a little higher, at the fire
			var lift := Vector2.ZERO if name == "crystal" else Vector2(0.0, -8.0)
			fog.add_glow(sp.position + lift, float(Level2Map.GLOW_PROPS[name]))
		match name:
			"crystal":
				_crystals.append(sp)            # Floor's _collect_crystals: walk into it for gold
			"chest":
				_chests.append(sp)
			"gate":
				_gate_sprite = sp
				sp.position.y -= TILE * 0.3
				sp.modulate.a = 0.25             # raised while the boss sleeps: the way out is open


## Trees on the forest tiles: not on every one (they are big), the rest is dark undergrowth.
func _place_trees() -> void:
	for y in map_h:
		for x in map_w:
			if ch(x, y) == "T" and (x * 7 + y * 3) % 3 == 0:
				var sp := _prop("tree_a" if (x + y) % 2 else "tree_b", Vector2i(x, y))
				sp.flip_h = (x * 5 + y) % 2 == 0


func _solid_circle(pos: Vector2, r: float) -> void:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = r
	shape.shape = c
	body.position = pos
	body.add_child(shape)
	add_child(body)


func _open_chests() -> void:
	for c in _chests.duplicate():
		if player.global_position.distance_to(c.position) <= CHEST_RADIUS:
			_chests.erase(c)
			c.texture = load(PROP_DIR + "chest_open.png")
			c.offset = Vector2(0.0, -c.texture.get_height() / 2.0)
			GameState.run_gold += CHEST_GOLD
			AudioManager.play("stone_pickup")
			AudioManager.play("essence_pickup", -8.0)


# ---- the gate (exit) and the boss ----

func _spawn_portal() -> void:
	var p := ExitPortal.new()
	p.position = portal_position()
	add_child(p)
	p.entered.connect(func() -> void: _end_run(true))
	portals.append(p)
	portal_positions = [p.position]
	fog.add_glow(p.position, 70.0)


func _exits_open() -> bool:
	return _boss_dead or not _boss_awake


func _portal_status() -> String:
	if _boss_dead:
		return "OPEN, you are safe"
	if _boss_awake:
		return "SEALED: kill the Shadow Behemoth"
	return "OPEN (leave before it wakes)"


func _spawn_monsters(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 1
	_rng.seed = rng.randi()                      # the boss is spawned later, when it wakes
	var spawn := _find("P")
	var spots: Array[Vector2] = []
	for y in map_h:
		for x in map_w:
			var c := ch(x, y)
			if not (c in ".:="):
				continue
			if Vector2(x - spawn.x, y - spawn.y).length() <= SAFE_RADIUS_L2:
				continue
			if y <= 11 and x >= 30:               # the sanctum belongs to the boss
				continue
			spots.append(tile_to_world(Vector2i(x, y)))
	for i in L2_MONSTERS:
		if spots.is_empty():
			break
		var idx := rng.randi_range(0, spots.size() - 1)
		var pos := spots[idx]
		spots.remove_at(idx)
		for j in range(spots.size() - 1, -1, -1):  # keep packs apart: nothing else within 3 tiles
			if spots[j].distance_to(pos) < 3 * TILE:
				spots.remove_at(j)
		Enemy.spawn(self, MonsterData.pick("ruins", rng), pos, player, rng)


## Last 10 s: red clock and a rumble from the sanctum.
func _on_warning_started() -> void:
	_clock.add_theme_color_override("font_color", Color("ff4455"))
	AudioManager.play("collapse_tick", -2.0)
	if player != null and player.combat != null:
		player.combat._shake(2.0, 0.6)


## 0:00 on the boss floor: no collapse. The Behemoth wakes on the rune circle and the gate seals until it dies.
func _on_collapse_started() -> void:
	timer.stop()                                 # no doom, no time limit: now it is just you and the boss
	_boss_awake = true
	_clock.add_theme_color_override("font_color", Color("d6a6ff"))
	for p in portals:
		p.set_open(false)
	var at := tile_to_world(_find("X"))
	boss = Enemy.spawn(self, "shadow_behemoth", at, player, _rng)
	boss.died.connect(_on_boss_died)
	RoarRing.spawn(self, at, 140.0)
	AudioManager.play("boss_intro")
	AudioManager.play("boss_slam", -2.0)
	if _gate_sprite != null:
		_gate_sprite.modulate.a = 1.0
	if player != null and player.combat != null:
		player.combat._shake(7.0, 0.9)


## The boss floor never kills you by the clock.
func _on_doom() -> void:
	pass


func _on_boss_died(_e: Enemy) -> void:
	_boss_dead = true
	AudioManager.play("boss_slam", -4.0)
	if _gate_sprite != null:                      # the portcullis fades: the way out is open
		create_tween().tween_property(_gate_sprite, "modulate:a", 0.25, 1.2)
	if player != null and player.combat != null:
		player.combat._shake(5.0, 0.6)
