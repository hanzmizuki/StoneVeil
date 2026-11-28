class_name Floor
extends Node2D
## Floor 1: generates a MazeGenerator layout, draws it, builds wall collision, spawns the player.
## Owner: Person 1 (World). Run scenes/floor.tscn directly (F6) until the Hub links to it (CP8).
## CP6: Fog (scripts/fog/fog.gd), ExpeditionTimer, HUD clock and the collapse tint live here.

const TILE := 32  # source tiles are 16x16, drawn at 2x
const SHEET := preload("res://assets/PNG/walls_floor.png")
const WALL_SRC := Rect2(16, 256, 16, 16)
const FLOOR_SRC := Rect2(0, 336, 16, 16)

## 0 = random seed every run. Set a value to reproduce a layout.
@export var fixed_seed := 0

var maze := MazeGenerator.new()
var player: Player
const CRYSTAL_TEX := preload("res://assets/sprites/crystal.svg")
const CRYSTAL_COUNT := 8          # tuning knob; Fog.MAX_GLOWS caps the total at 16
const CRYSTAL_SCALE := 0.6
const CRYSTAL_GLOW_RADIUS := 70.0
const CAMERA_ZOOM := 2.0   # 1280x720 shows 20x11 tiles. Keep 2.0: character sprites are drawn at 0.5x for a 2x camera
                           # (1 sprite pixel = 1 screen pixel); other zooms make them blurry/uneven

var wall_body_count := 0
var fog: Fog
var timer: ExpeditionTimer
var _clock: Label
var _tint: ColorRect


func _ready() -> void:
	var s := fixed_seed if fixed_seed != 0 else int(Time.get_ticks_usec() & 0x7fffffff)
	maze.generate(s)
	print("Floor 1 seed: ", s)
	GameState.run_gold = 0
	_build_collision()
	_spawn_player()
	_build_fog()
	_build_timer_and_hud()
	_pick_portal_spots(s)
	_spawn_portal()
	_spawn_monsters(s)
	queue_redraw()


func tile_to_world(tile: Vector2i) -> Vector2:
	return Vector2(tile * TILE) + Vector2(TILE, TILE) / 2.0


func entrance_position() -> Vector2:
	return tile_to_world(MazeGenerator.cell_center_tile(CrossMask.ENTRANCE))


func portal_position() -> Vector2:
	return tile_to_world(MazeGenerator.cell_center_tile(CrossMask.CENTER))


func _draw() -> void:
	for t: Vector2i in maze.floor_tiles:
		draw_texture_rect_region(SHEET, Rect2(t * TILE, Vector2(TILE, TILE)), FLOOR_SRC)
	for t: Vector2i in maze.wall_tiles:
		draw_texture_rect_region(SHEET, Rect2(t * TILE, Vector2(TILE, TILE)), WALL_SRC)
	_draw_wall_edges()


## Wall edge auto-tiling: every wall side that touches floor gets a dark outline plus a lighter rim
## (colours sampled from walls_floor.png's own wall block), inner corners get a notch, and the floor
## below a wall gets a soft shadow. Drawn once (queue_redraw), so it costs nothing per frame.
const EDGE_OUTLINE := Color("13121c")
const EDGE_RIM := Color("34344a")
const EDGE_OUTLINE_W := 2.0
const EDGE_RIM_W := 3.0
const WALL_SHADOW := Color(0.0, 0.0, 0.05, 0.30)
const WALL_SHADOW_H := 10.0
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]


func _draw_wall_edges() -> void:
	var f := float(TILE)
	for t: Vector2i in maze.wall_tiles:
		var o := Vector2(t * TILE)
		for d in SIDES:
			if not maze.floor_tiles.has(t + d):
				continue
			var outline: Rect2
			var rim: Rect2
			match d:
				Vector2i.UP:
					outline = Rect2(o.x, o.y, f, EDGE_OUTLINE_W)
					rim = Rect2(o.x, o.y + EDGE_OUTLINE_W, f, EDGE_RIM_W)
				Vector2i.DOWN:
					outline = Rect2(o.x, o.y + f - EDGE_OUTLINE_W, f, EDGE_OUTLINE_W)
					rim = Rect2(o.x, o.y + f - EDGE_OUTLINE_W - EDGE_RIM_W, f, EDGE_RIM_W)
				Vector2i.LEFT:
					outline = Rect2(o.x, o.y, EDGE_OUTLINE_W, f)
					rim = Rect2(o.x + EDGE_OUTLINE_W, o.y, EDGE_RIM_W, f)
				_:
					outline = Rect2(o.x + f - EDGE_OUTLINE_W, o.y, EDGE_OUTLINE_W, f)
					rim = Rect2(o.x + f - EDGE_OUTLINE_W - EDGE_RIM_W, o.y, EDGE_RIM_W, f)
			draw_rect(rim, EDGE_RIM)
			draw_rect(outline, EDGE_OUTLINE)
		# inner corner notch: wall on both sides but floor on the diagonal
		for dx in [-1, 1]:
			for dy in [-1, 1]:
				var diag := t + Vector2i(dx, dy)
				if maze.floor_tiles.has(diag) and maze.wall_tiles.has(t + Vector2i(dx, 0)) and maze.wall_tiles.has(t + Vector2i(0, dy)):
					var cx := o.x if dx < 0 else o.x + f - EDGE_OUTLINE_W
					var cy := o.y if dy < 0 else o.y + f - EDGE_OUTLINE_W
					draw_rect(Rect2(cx, cy, EDGE_OUTLINE_W, EDGE_OUTLINE_W), EDGE_OUTLINE)
	# soft shadow on the floor directly below a wall (light comes from the torch above)
	for t: Vector2i in maze.floor_tiles:
		if maze.wall_tiles.has(t + Vector2i.UP):
			var o := Vector2(t * TILE)
			for i in 3:
				var h := WALL_SHADOW_H * (3 - i) / 3.0
				draw_rect(Rect2(o.x, o.y, f, h), Color(WALL_SHADOW.r, WALL_SHADOW.g, WALL_SHADOW.b, WALL_SHADOW.a / 3.0))


## Merge each horizontal run of wall tiles into one rectangle, so the web build
## gets a few hundred bodies instead of one per tile.
func _build_collision() -> void:
	var size := MazeGenerator.GRID_TILES
	for y in size:
		var x := 0
		while x < size:
			if not maze.wall_tiles.has(Vector2i(x, y)):
				x += 1
				continue
			var start := x
			while x < size and maze.wall_tiles.has(Vector2i(x, y)):
				x += 1
			_add_wall_rect(Rect2i(start, y, x - start, 1))


func _add_wall_rect(r: Rect2i) -> void:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(r.size * TILE)
	shape.shape = rect
	body.position = Vector2(r.position * TILE) + rect.size / 2.0
	body.add_child(shape)
	add_child(body)
	wall_body_count += 1


func _spawn_player() -> void:
	player = Player.new()
	player.position = entrance_position()
	add_child(player)
	var cam := Camera2D.new()
	var extent := MazeGenerator.GRID_TILES * TILE
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = extent
	cam.limit_bottom = extent
	cam.zoom = Vector2(CAMERA_ZOOM, CAMERA_ZOOM)
	player.add_child(cam)
	_spawn_teammate()


## The companion picked at the Cave Mouth (GameState.teammate, "" = alone). It starts beside the player.
func _spawn_teammate() -> void:
	if GameState.teammate == "" or not TeammateData.TEAMMATES.has(GameState.teammate):
		return
	Teammate.spawn(self, GameState.teammate, player, player.position + Vector2(-TILE, 0.0))


func _build_fog() -> void:
	fog = Fog.new()
	add_child(fog)
	fog.setup(player)
	_place_crystals()


## Crystals sit in dead ends: each one is a sprite plus a permanent Fog glow, so the player
## can spot them through the fog. Evenly spread over the sorted dead ends, same seed = same spots.
func _place_crystals() -> void:
	var ends := maze.dead_ends()
	if ends.is_empty():
		return
	var count := mini(CRYSTAL_COUNT, ends.size())
	for i in count:
		var cell: Vector2i = ends[int(float(i) * ends.size() / count)]
		var pos := tile_to_world(MazeGenerator.cell_center_tile(cell))
		var sprite := Sprite2D.new()
		sprite.texture = CRYSTAL_TEX
		sprite.position = pos
		sprite.scale = Vector2(CRYSTAL_SCALE, CRYSTAL_SCALE)
		add_child(sprite)
		fog.add_glow(pos, CRYSTAL_GLOW_RADIUS)
		_crystals.append(sprite)


func _build_timer_and_hud() -> void:
	timer = ExpeditionTimer.new()
	add_child(timer)
	timer.warning_started.connect(_on_warning_started)
	timer.collapse_started.connect(_on_collapse_started)
	timer.doom.connect(_on_doom)
	player.died.connect(_on_player_died)     # the death animation finished (monster kill or the collapse)
	AudioManager.play_music("cave")
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	_tint = ColorRect.new()
	_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.color = Color(0.8, 0.05, 0.1, 0.0)
	layer.add_child(_tint)
	var pointer := ExitPointer.new()           # arrow to the nearest open exit that is off screen
	pointer.floor_ref = self
	layer.add_child(pointer)
	_clock = Label.new()
	_clock.position = Vector2(16, 8)
	_clock.add_theme_font_size_override("font_size", 24)
	_clock.add_theme_color_override("font_color", Color("ffe28a"))
	layer.add_child(_clock)
	timer.start()


## ---- Exit portal (opens late in the run, closes when the cave collapses) ----
var _ended := false
var _crystals: Array[Sprite2D] = []

## Crystals are loot: walk into one to mine it. Dead ends are the gamble against the clock.
const CRYSTAL_GOLD := 10
const CRYSTAL_PICKUP_RADIUS := 22.0


func _collect_crystals() -> void:
	for c in _crystals.duplicate():
		if player.global_position.distance_to(c.position) <= CRYSTAL_PICKUP_RADIUS:
			_crystals.erase(c)
			fog.remove_glow(c.position)          # a mined crystal stops glowing: no empty light left in the fog
			GameState.run_gold += CRYSTAL_GOLD
			AudioManager.play("stone_pickup")
			var tw := create_tween()
			tw.tween_property(c, "modulate:a", 0.0, 0.25)
			tw.tween_callback(c.queue_free)


var portals: Array[ExitPortal] = []
var portal_positions: Array[Vector2] = []      # world positions, decided in _pick_portal_spots()

const PORTAL_MIN_FROM_ENTRANCE := 14 * TILE    # exits are never right next to where you start
const PORTAL_MIN_APART := 12 * TILE            # ...nor next to each other, so more exits = more places to run to


## Each run rolls 1-4 exits (weights in ExitPortal.COUNT_WEIGHTS) and puts them on random floor tiles that
## are far from the entrance and far from each other. Same seed = same exits. If the maze is too tight to
## fit them all at the full spacing, the spacing relaxes step by step, so there is always at least one exit.
func _pick_portal_spots(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 7919                # its own stream, so changing exits never changes monster spawns
	var want := ExitPortal.roll_count(rng)
	var entrance := entrance_position()
	var tiles: Array[Vector2] = []
	for t: Vector2i in maze.floor_tiles:
		tiles.append(tile_to_world(t))
	portal_positions.clear()
	var apart := float(PORTAL_MIN_APART)
	while portal_positions.size() < want and apart >= float(2 * TILE):
		var pool: Array[Vector2] = []
		for p in tiles:
			if p.distance_to(entrance) < PORTAL_MIN_FROM_ENTRANCE:
				continue
			var ok := true
			for q in portal_positions:
				if p.distance_to(q) < apart:
					ok = false
					break
			if ok:
				pool.append(p)
		if pool.is_empty():
			apart *= 0.75                        # too tight: relax the spacing and try again
			continue
		portal_positions.append(pool[rng.randi_range(0, pool.size() - 1)])
	if portal_positions.is_empty():             # last resort (cannot normally happen): the old centre portal
		portal_positions.append(portal_position())


func _spawn_portal() -> void:
	for pos in portal_positions:
		var p := ExitPortal.new()
		p.position = pos
		add_child(p)
		p.entered.connect(func() -> void: _end_run(true))
		portals.append(p)
		fog.add_glow(pos, 80.0)                  # an exit glows through the fog (the shared glow budget is 16)
	print("Floor 1 exits: ", portals.size())


## ---- Monsters: goblins everywhere, orcs rarely (data/monsters.gd weights), werewolves only in rifts ----
const MONSTER_COUNT := 12           # tuning knob: about 12 for a medium first run
const SAFE_RADIUS_TILES := 8        # nothing spawns this close to the entrance
const ORC_CAP := 2


func _spawn_monsters(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 1       # same seed = same spawns
	var spots: Array[Vector2] = []
	var entrance := entrance_position()
	for t: Vector2i in maze.floor_tiles:
		var p := tile_to_world(t)
		if p.distance_to(entrance) <= SAFE_RADIUS_TILES * TILE:
			continue
		var near_exit := false
		for q in portal_positions:                  # keep monsters off the exits so they are not camped
			if p.distance_to(q) <= 3 * TILE:
				near_exit = true
		if not near_exit:
			spots.append(p)
	var orcs := 0
	for i in MONSTER_COUNT:
		if spots.is_empty():
			break
		var kind := MonsterData.pick("maze", rng)
		if kind == "orc":
			orcs += 1
			if orcs > ORC_CAP:
				kind = "goblin"
		var idx := rng.randi_range(0, spots.size() - 1)
		var pos := spots[idx]
		spots.remove_at(idx)
		Enemy.spawn(self, kind, pos, player, rng)


func _process(_delta: float) -> void:
	if timer == null:
		return
	var carried := "   Loot %dg" % GameState.run_gold
	if timer.collapsing:
		_clock.text = "THE CAVE COLLAPSES   %d   HP %d/%d%s" % [
			int(ceil(timer.doom_left)), GameState.hp, GameState.max_hp, carried]
		# the panic grows as the last seconds run out: the red gets stronger and pulses faster
		var urgency := 1.0 - timer.doom_left / ExpeditionTimer.DOOM_DELAY
		_tint.color.a = (0.26 + 0.14 * urgency) + (0.07 + 0.05 * urgency) * sin(Time.get_ticks_msec() / (140.0 - 70.0 * urgency))   # tops out near 0.5 so the death animation stays visible
	elif timer.warning:
		# the last 10 s: red clock, and a red edge that pulses once per second
		_clock.text = "%s   HP %d/%d%s   Exit %s" % [
			timer.clock_text(), GameState.hp, GameState.max_hp, carried, _portal_status()]
		_tint.color.a = 0.10 + 0.06 * sin(Time.get_ticks_msec() / 160.0)
		var s := int(ceil(timer.time_left))
		if s != _last_beep:                                    # one tick per second while the clock is red
			_last_beep = s
			AudioManager.play("skill_ready", -4.0)
	else:
		_clock.text = "%s   HP %d/%d%s   Exit %s" % [
			timer.clock_text(), GameState.hp, GameState.max_hp, carried, _portal_status()]
	if not portals.is_empty() and not _ended:
		var open_now := _exits_open()
		for p in portals:
			p.set_open(open_now)
			if p.check_enter(player.global_position):
				break
		_collect_crystals()


## Whether the exits are open right now. Level 1: late in the run, until the collapse. Floor2 overrides it.
func _exits_open() -> bool:
	return not timer.collapsing and timer.time_left <= ExitPortal.OPEN_AT_LEFT


func _portal_status() -> String:
	var n := portals.size()
	var label := "%d exit%s" % [n, "" if n == 1 else "s"]
	if not portals.is_empty() and portals[0].is_open:
		return "OPEN (%s)" % label
	var wait := int(ceil(timer.time_left - ExitPortal.OPEN_AT_LEFT))
	return "%s, open in %ds" % [label, maxi(0, wait)]


var _last_beep := -1


## 10 s left: the clock turns red (the screen edge starts pulsing in _process).
func _on_warning_started() -> void:
	_clock.add_theme_color_override("font_color", Color("ff4455"))
	AudioManager.play("collapse_tick", -2.0)


## 0:00: the roof comes down. Every exit seals, the screen shakes and rumbles. The player has DOOM_DELAY seconds
## left, and can still fight, but there is no way out any more.
func _on_collapse_started() -> void:
	_clock.add_theme_color_override("font_color", Color("ff4455"))
	for p in portals:
		p.set_open(false)          # every way out seals when the cave collapses
	AudioManager.play("boss_slam", -2.0)
	AudioManager.play("collapse_tick")
	if player != null and player.combat != null:
		player.combat._shake(7.0, ExpeditionTimer.DOOM_DELAY)   # rumble for the whole grace period


## Grace period over: the cave kills the player through the normal death, so the death animation plays.
## It overrides everything (Roar guard, dodge, even full HP): the collapse is not an enemy hit.
func _on_doom() -> void:
	if _ended or player == null or player.dead:
		return
	player.die_now()


## Left through the portal (survived) or died. Survivors keep what they carried; the dead lose it.
func _end_run(survived: bool) -> void:
	if _ended:
		return
	_ended = true
	timer.stop()
	var carried := GameState.run_gold
	if survived:
		GameState.gold += carried
		GameState.floors_cleared += 1
	GameState.last_run = {"survived": survived, "gold": carried if survived else 0, "lost": 0 if survived else carried}
	GameState.run_gold = 0
	GameState.save()
	await get_tree().create_timer(0.6 if survived else 1.4).timeout
	get_tree().change_scene_to_file("res://scenes/run_result.tscn")


func _on_player_died() -> void:
	_end_run(false)


## Esc is the pause menu now (scripts/autoload/pause_menu.gd). It used to give up the run and go straight to the Hub.
## Leave through an exit portal, or die trying.
