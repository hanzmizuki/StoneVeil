extends Node2D
## Raphdonia: the walkable explore map (docs/design/hub.md). The calm place between expeditions.
##   - One map of TownData.COLS x ROWS tiles, dusk colours, warm lamplight in town, cold blue at the Cave Mouth.
##   - Walk with WASD; walk up to a door and press F. No attacking, no fog, no timer, no enemies.
##   - A month is HubData.EXPEDITIONS_PER_MONTH trips; the Cave Mouth locks after the last one and the tax is due.
##   - Arriving on tax day with less gold than the tax brings the collector at once (Game Over).
## The old button menu is kept as scenes/hub_menu.tscn (same rules) in case this scene ever breaks.
## Everything drawn here is a code placeholder; real art comes from docs/MAP_PROMPTS.md section 4.

const TILE := TownData.TILE

var player: Player
var _hud: HudBar
var _panel: BuildingPanel
var _tree: TraitTree                # your own race's camp: the trait tree window
var _prompt: Label
var _hint: Label                    # bottom-left key hints, kept so they can follow the player's keyboard layout
var _near: Dictionary = {}          # the building whose zone the player stands in ({} = none)
var _open_building: Dictionary = {}
var _trade_mode := "buy"            # Trading Post panel: "buy" (today's stock) or "sell"
var _pending := ""                  # a purchase waiting for a second click (it would leave you short of the tax)
var _banner: Label
var _t := 0.0
var _leaving := false
var _talk := ""                    # a line an NPC just said; shown for a moment instead of the [F] prompt
var _talk_left := 0.0
var _blocked := {}                  # Vector2i -> true: tiles you cannot walk onto (buildings, trees)
var _decor: Array = []              # [{pos: Vector2, kind: "tree" | "lamp" | "rock" | "flower"}]
var _art := {}                      # building id -> Texture2D, for buildings that have a picture


func _ready() -> void:
	if GameState.collector_waiting():          # arriving on tax day without the gold
		_collector_comes()
		return
	AudioManager.play_music("town")            # warm and quiet: the one calm place
	_build_world()
	_spawn_player()
	_build_ui()
	_fade_in()
	queue_redraw()


# ------------------------------------------------------------------ world
func _build_world() -> void:
	for b: Dictionary in TownData.BUILDINGS:
		var path := str(b.get("art", ""))
		if path != "" and ResourceLoader.exists(path):
			_art[b["id"]] = load(path)
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242                          # the same trees every visit
	var keep_clear := {}                       # tiles near doors and paths that decorations must not cover
	for b: Dictionary in TownData.BUILDINGS:
		var r := TownData.footprint(b)
		for x in range(r.position.x, r.end.x):
			for y in range(r.position.y, r.end.y):
				_blocked[Vector2i(x, y)] = true
		var d: Vector2i = b["door"]
		for x in range(d.x - 2, d.x + 3):
			for y in range(d.y - 1, d.y + 4):
				keep_clear[Vector2i(x, y)] = true
	for x in range(TownData.START_TOWN.x - 6, TownData.START_TOWN.x + 7):
		for y in range(TownData.START_TOWN.y - 4, TownData.START_TOWN.y + 6):
			keep_clear[Vector2i(x, y)] = true
	for x in range(TownData.START_CAVE.x - 3, TownData.START_CAVE.x + 4):
		for y in range(1, 8):
			keep_clear[Vector2i(x, y)] = true
	# trees on the edges and scattered; rocks and flowers are walk-through
	for i in 140:
		var t := Vector2i(rng.randi_range(1, TownData.COLS - 2), rng.randi_range(1, TownData.ROWS - 2))
		if keep_clear.has(t) or _blocked.has(t):
			continue
		var edge := t.x < 3 or t.x > TownData.COLS - 4 or t.y < 3 or t.y > TownData.ROWS - 4
		var kind := "tree" if (edge or rng.randf() < 0.35) else ("rock" if rng.randf() < 0.4 else "flower")
		if kind == "tree":
			_blocked[t] = true
		_decor.append({"pos": Vector2(t * TILE) + Vector2(TILE, TILE) / 2.0, "kind": kind})
	# lamps beside every door
	for b: Dictionary in TownData.BUILDINGS:
		var d: Vector2i = b["door"]
		_decor.append({"pos": Vector2((d.x + 2) * TILE, d.y * TILE) + Vector2(16, 16), "kind": "lamp", "glow": b["glow"]})
	# collision: the map edge and every blocked tile
	for x in TownData.COLS:
		_blocked[Vector2i(x, 0)] = true
		_blocked[Vector2i(x, TownData.ROWS - 1)] = true
	for y in TownData.ROWS:
		_blocked[Vector2i(0, y)] = true
		_blocked[Vector2i(TownData.COLS - 1, y)] = true
	_build_collision()


## Collision for the whole map in ONE body. Buildings block where their picture is actually drawn (the picture can
## be offset from its tile footprint), minus a strip at the bottom so you can stand at the door. Trees and the map edge
## are tile boxes merged into long rectangles, so the player slides along them instead of snagging on the seams
## between one-tile boxes (the old "stuck at the building base" bug).
func _build_collision() -> void:
	var body := StaticBody2D.new()
	add_child(body)
	var building_tiles := {}
	for b: Dictionary in TownData.BUILDINGS:
		var r := TownData.footprint(b)
		for x in range(r.position.x, r.end.x):
			for y in range(r.position.y, r.end.y):
				building_tiles[Vector2i(x, y)] = true
		_add_box(body, _building_block_rect(b))
	# remaining blocked tiles: merge each row into runs, then stack equal runs downwards
	var runs := {}                                   # Vector2i(x_start, x_end) per row -> rows
	var open := {}                                   # run key -> [first_row, last_row]
	var rects: Array[Rect2i] = []
	for y in TownData.ROWS:
		var row_runs := []
		var x := 0
		while x < TownData.COLS:
			var t := Vector2i(x, y)
			if _blocked.has(t) and not building_tiles.has(t):
				var x0 := x
				while x < TownData.COLS and _blocked.has(Vector2i(x, y)) and not building_tiles.has(Vector2i(x, y)):
					x += 1
				row_runs.append(Vector2i(x0, x))
			else:
				x += 1
		var next_open := {}
		for run: Vector2i in row_runs:
			next_open[run] = [open[run][0], y] if open.has(run) else [y, y]
		for run: Vector2i in open:
			if not next_open.has(run):
				rects.append(Rect2i(run.x, open[run][0], run.y - run.x, open[run][1] - open[run][0] + 1))
		open = next_open
	for run: Vector2i in open:
		rects.append(Rect2i(run.x, open[run][0], run.y - run.x, open[run][1] - open[run][0] + 1))
	for r: Rect2i in rects:
		_add_box(body, Rect2(Vector2(r.position * TILE), Vector2(r.size * TILE)))


## Where a building really stops the player, in world pixels.
func _building_block_rect(b: Dictionary) -> Rect2:
	const DOOR_STRIP := 30.0                        # bottom of the wall you can stand on, in front of the door
	if _art.has(b["id"]):
		var sz: Vector2 = (_art[b["id"]] as Texture2D).get_size()
		var door := TownData.door_world(b)
		var pos := Vector2(door.x - sz.x / 2.0, door.y + TILE / 2.0 - sz.y)   # same as _draw_building_art
		return Rect2(pos.x + 4.0, pos.y + 6.0, sz.x - 8.0, sz.y - 6.0 - DOOR_STRIP)
	var r := TownData.footprint(b)
	return Rect2(Vector2(r.position * TILE), Vector2(r.size * TILE))


func _add_box(body: StaticBody2D, rect: Rect2) -> void:
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	shape.position = rect.get_center()
	body.add_child(shape)


func _spawn_player() -> void:
	player = Player.new()
	var from_cave := not GameState.last_run.is_empty()
	var tile := TownData.START_CAVE if from_cave else TownData.START_TOWN
	player.position = Vector2(tile * TILE) + Vector2(TILE, TILE) / 2.0
	add_child(player)
	player.combat.enabled = false                # no fighting in town
	player.racial.visible = false                # the calm place: no aura, tattoo glow or spirit motes
	var cam := FollowCamera.new()
	player.add_child(cam)
	cam.set_bounds(Rect2i(0, 0, TownData.COLS * TILE, TownData.ROWS * TILE))
	GameState.last_run = {}                      # the next visit from New Game starts in the square again


# ------------------------------------------------------------------ UI
func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	_hud = HudBar.new()
	layer.add_child(_hud)
	_prompt = Label.new()
	_prompt.add_theme_font_size_override("font_size", 24)
	_prompt.add_theme_color_override("font_color", Color("ffe28a"))
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_prompt.add_theme_constant_override("outline_size", 6)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.size = Vector2(700, 36)
	_prompt.position = Vector2(290, 600)
	layer.add_child(_prompt)
	_banner = Label.new()
	_banner.add_theme_font_size_override("font_size", 56)
	_banner.add_theme_color_override("font_color", Color("ffe28a"))
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_banner.add_theme_constant_override("outline_size", 10)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.size = Vector2(1280, 80)
	_banner.position = Vector2(0, 220)
	_banner.modulate.a = 0.0
	layer.add_child(_banner)
	_panel = BuildingPanel.new()
	layer.add_child(_panel)
	_panel.closed.connect(_on_panel_closed)
	_tree = TraitTree.new()
	layer.add_child(_tree)
	_tree.closed.connect(_on_panel_closed)
	_tree.changed.connect(func() -> void: _hud.refresh())
	var hint := Label.new()
	_hint = hint
	_refresh_hint()
	Keys.labels_changed.connect(_refresh_hint)   # a method, not a lambda: Godot drops it when this scene is freed
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.7, 0.78, 0.95, 0.7))
	hint.position = Vector2(16, 690)
	layer.add_child(hint)


func _refresh_hint() -> void:
	if _hint != null and is_instance_valid(_hint):
		_hint.text = "%s walk    %s interact    Tab bag    Esc menu    %s mute" % [Keys.movement_label(), Keys.label(KEY_F), Keys.label(KEY_M)]


func _fade_in() -> void:
	var cover := ColorRect.new()
	cover.color = Color.BLACK
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.add_child(cover)
	add_child(layer)
	var tw := create_tween()
	tw.tween_property(cover, "color:a", 0.0, 0.4)
	tw.tween_callback(layer.queue_free)


func _banner_show(text: String, secs := 1.2) -> void:
	_banner.text = text
	var tw := create_tween()
	tw.tween_property(_banner, "modulate:a", 1.0, 0.15)
	tw.tween_interval(secs)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.4)


# ------------------------------------------------------------------ drawing
func _draw() -> void:
	var w := TownData.COLS * TILE
	var h := TownData.ROWS * TILE
	# dusk grass with a slow top-to-bottom shade (cool near the cave, warm toward town)
	for y in TownData.ROWS:
		var k := float(y) / TownData.ROWS
		var col := Color("1c2a2a").lerp(Color("2b3320"), k)
		draw_rect(Rect2(0, y * TILE, w, TILE), col)
	for x in TownData.COLS:                                    # faint tile grid so the ground reads as tiles
		for y in TownData.ROWS:
			if (x + y) % 2 == 0:
				draw_rect(Rect2(x * TILE, y * TILE, TILE, TILE), Color(1, 1, 1, 0.012))
	_draw_paths()
	for d in _decor:
		_draw_decor(d)
	for b: Dictionary in TownData.BUILDINGS:
		_draw_building(b)
	# map edge fade so the world feels enclosed
	draw_rect(Rect2(0, 0, w, 2 * TILE), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(0, h - 2 * TILE, w, 2 * TILE), Color(0, 0, 0, 0.35))


func _draw_paths() -> void:
	var path := Color("4a3a28")
	var edge := Color("3a2e20")
	var c := TownData.START_TOWN
	# the main road: cave mouth south through the square to the barbarian camp, and west-east across it
	# Roads follow the building doors (data/town.gd), so moving a building moves its road with it:
	# a north-south main road from the Cave Mouth to the south camp, an east-west road across the square
	# to both side camps, and a short spur from each town building and the Trading Post to the main roads.
	var door := {}
	for b: Dictionary in TownData.BUILDINGS:
		door[b["id"]] = b["door"]
	var mid_y: int = TownData.START_TOWN.y
	var segs := [
		[Vector2i(c.x, door["cave"].y), Vector2i(c.x, door["camp_barbarian"].y)],
		[Vector2i(door["camp_human"].x, mid_y), Vector2i(door["camp_elf"].x, mid_y)],
		[Vector2i(door["camp_human"].x, door["camp_human"].y), Vector2i(door["camp_human"].x, mid_y)],
		[Vector2i(door["camp_elf"].x, door["camp_elf"].y), Vector2i(door["camp_elf"].x, mid_y)],
		[Vector2i(door["tax"].x, door["tax"].y), Vector2i(door["tax"].x, mid_y)],
		[Vector2i(door["healer"].x, door["healer"].y), Vector2i(door["healer"].x, mid_y)],
		[Vector2i(door["torch"].x, mid_y), Vector2i(door["torch"].x, door["torch"].y)],
		[Vector2i(door["altar"].x, mid_y), Vector2i(door["altar"].x, door["altar"].y)],
		[Vector2i(door["altar"].x, door["altar"].y), Vector2i(door["trader"].x, door["trader"].y)],
	]
	for s: Array in segs:
		var a: Vector2i = s[0]
		var b: Vector2i = s[1]
		var r := Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)) * TILE, Vector2(absf(b.x - a.x) + 1, absf(b.y - a.y) + 1) * TILE)
		r = r.grow_individual(TILE * 0.4 if a.y == b.y else TILE * 0.9, TILE * 0.4 if a.x == b.x else TILE * 0.9, TILE * 0.4 if a.y == b.y else TILE * 0.9, TILE * 0.4 if a.x == b.x else TILE * 0.9)
		draw_rect(r.grow(3), edge)
		draw_rect(r, path)
	# town square
	var sq := Rect2(Vector2(c.x - 3, c.y - 2) * TILE, Vector2(7, 5) * TILE)
	draw_rect(sq.grow(3), edge)
	draw_rect(sq, Color("55442f"))
	draw_circle(Vector2(c * TILE) + Vector2(16, 16), 22, Color("3a2e20"))      # a well in the middle
	draw_circle(Vector2(c * TILE) + Vector2(16, 16), 15, Color("1a2a44"))
	draw_circle(Vector2(c * TILE) + Vector2(16, 16), 9, Color("3a6a9a"))


func _draw_decor(d: Dictionary) -> void:
	var p: Vector2 = d["pos"]
	match d["kind"]:
		"tree":
			draw_circle(p + Vector2(0, 4), 15, Color(0, 0, 0, 0.3))
			draw_rect(Rect2(p + Vector2(-3, 0), Vector2(6, 14)), Color("3a2a1a"))
			draw_circle(p + Vector2(0, -6), 15, Color("17321f"))
			draw_circle(p + Vector2(-5, -9), 10, Color("1f4228"))
			draw_circle(p + Vector2(5, -3), 9, Color("1b3a24"))
		"rock":
			draw_circle(p + Vector2(0, 3), 9, Color(0, 0, 0, 0.25))
			draw_circle(p, 8, Color("4a4f5a"))
			draw_circle(p + Vector2(-2, -2), 5, Color("626878"))
		"flower":
			for i in 3:
				var o := Vector2(cos(i * 2.1), sin(i * 2.1)) * 6.0
				draw_circle(p + o, 2.2, [Color("d86a8a"), Color("e8c85a"), Color("8ab0e8")][i])
		"lamp":
			var glow: Color = d.get("glow", Color("ffb347"))
			var flick := 0.85 + 0.15 * sin(_t * 5.0 + p.x)
			draw_circle(p, 38.0 * flick, Color(glow.r, glow.g, glow.b, 0.08))
			draw_circle(p, 22.0 * flick, Color(glow.r, glow.g, glow.b, 0.12))
			draw_rect(Rect2(p + Vector2(-2, -4), Vector2(4, 18)), Color("2a2118"))
			draw_circle(p + Vector2(0, -6), 4.5, Color(glow.r, glow.g, glow.b, 0.95))


func _draw_building(b: Dictionary) -> void:
	var r := TownData.footprint(b)
	var rect := Rect2(Vector2(r.position) * TILE, Vector2(r.size) * TILE)
	var glow: Color = b["glow"]
	var near: bool = not _near.is_empty() and _near["id"] == b["id"]
	if _art.has(b["id"]):
		_draw_building_art(b, rect, glow, near)
		return
	draw_rect(Rect2(rect.position + Vector2(5, 7), rect.size), Color(0, 0, 0, 0.3))              # shadow
	if b["id"] == "cave":
		# a dark stone arch with a cold blue glow inside: the colour you just escaped
		draw_rect(rect, b["wall"])
		draw_rect(rect.grow(-6), b["roof"])
		var mouth := Rect2(rect.position + Vector2(rect.size.x * 0.28, 22), Vector2(rect.size.x * 0.44, rect.size.y - 22))
		draw_rect(mouth, Color("05060d"))
		for i in 4:
			draw_rect(mouth.grow(-i * 7), Color(glow.r, glow.g, glow.b, 0.06 + 0.02 * i + 0.03 * sin(_t * 2.0)))
		draw_rect(Rect2(rect.position, Vector2(rect.size.x, 14)), Color("38476e"))
		return
	var camp := str(b["kind"]) == "traits"
	if camp:
		# camps read by colour AND silhouette: a tent-like triangle roof
		var apex := rect.position + Vector2(rect.size.x / 2.0, -22)
		draw_rect(Rect2(rect.position + Vector2(8, 26), rect.size - Vector2(16, 26)), b["wall"])
		draw_colored_polygon(PackedVector2Array([apex, rect.position + Vector2(-6, 30), rect.position + Vector2(rect.size.x + 6, 30)]), b["roof"])
		draw_rect(Rect2(rect.position + Vector2(rect.size.x / 2.0 - 12, rect.size.y - 34), Vector2(24, 34)), Color("0c0a10"))
	else:
		draw_rect(Rect2(rect.position + Vector2(0, 22), rect.size - Vector2(0, 22)), b["wall"])
		draw_rect(Rect2(rect.position + Vector2(-5, 0), Vector2(rect.size.x + 10, 26)), b["roof"])
		draw_rect(Rect2(rect.position + Vector2(rect.size.x / 2.0 - 12, rect.size.y - 34), Vector2(24, 34)), Color("3a2412"))
		for wx in [0.2, 0.74]:                              # lit windows
			draw_rect(Rect2(rect.position + Vector2(rect.size.x * wx, 38), Vector2(16, 14)), Color(glow.r, glow.g, glow.b, 0.9))
	draw_circle(rect.position + Vector2(rect.size.x / 2.0, rect.size.y), 46.0 if near else 30.0, Color(glow.r, glow.g, glow.b, 0.10 if near else 0.05))
	# the name floats over the roof
	var f := ThemeDB.fallback_font
	var nm := str(b["name"])
	var sz := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
	draw_string(f, rect.position + Vector2((rect.size.x - sz.x) / 2.0, -(30.0 if camp else 8.0)), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.92))


## A building drawn from its picture: the picture's bottom edge sits on the door row, centred on the door tile, so the
## door in the art lines up with the E prompt. It is drawn at its own size (the footprint is only used for collision).
func _draw_building_art(b: Dictionary, rect: Rect2, glow: Color, near: bool) -> void:
	var tex: Texture2D = _art[b["id"]]
	var sz := tex.get_size()
	var door := TownData.door_world(b)
	var pos := Vector2(door.x - sz.x / 2.0, door.y + TILE / 2.0 - sz.y)
	draw_rect(Rect2(pos + Vector2(6, sz.y - 10), Vector2(sz.x - 6, 14)), Color(0, 0, 0, 0.28))     # ground shadow
	draw_texture(tex, pos)
	draw_circle(Vector2(door.x, door.y + 10), 46.0 if near else 30.0, Color(glow.r, glow.g, glow.b, 0.10 if near else 0.05))
	var f := ThemeDB.fallback_font
	var nm := str(b["name"])
	var ts := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
	draw_string(f, Vector2(door.x - ts.x / 2.0, pos.y - 6.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.92))


# ------------------------------------------------------------------ interaction
func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _leaving or player == null:
		return
	if _any_open():
		_prompt.text = ""                      # the [F] hint is pointless (and ugly) under an open panel
		player.velocity = Vector2.ZERO
		# walking away closes the panel (movement is frozen, so this only triggers on a teleport or push)
		if not _open_building.is_empty() and player.global_position.distance_to(TownData.door_world(_open_building)) > TownData.ZONE_RADIUS * 1.8:
			_close_any()
		return
	var best := {}
	var best_d := TownData.ZONE_RADIUS
	for b: Dictionary in TownData.BUILDINGS:
		var d := player.global_position.distance_to(TownData.door_world(b))
		if d < best_d:
			best_d = d
			best = b
	if best != _near:
		_near = best
	if _talk_left > 0.0:
		_talk_left -= delta
		_prompt.text = _talk
	else:
		_prompt.text = "[%s]  %s" % [Keys.label(KEY_F), _near["name"]] if not _near.is_empty() else ""


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or player == null:
		return
	if event.is_action_pressed("ui_cancel"):
		if _any_open():
			_close_any()
			get_viewport().set_input_as_handled()
		return                                                      # nothing open: not handled, so the pause menu (autoload) opens
	if Keys.pressed(event, KEY_F):
		if _any_open() or _near.is_empty():
			return
		_interact(_near)


## Freeze the player and let `_process` stop the footstep sounds while a panel is up.
func _set_frozen(v: bool) -> void:
	player.set_physics_process(not v)
	player.velocity = Vector2.ZERO


func _interact(b: Dictionary) -> void:
	_pending = ""
	_open_building = b
	match str(b["kind"]):
		"cave":
			_open_cave(b)
		"tax":
			_show_tax(b)
		"heal":
			_show_heal(b)
		"torch":
			_show_torch(b)
		"altar":
			_show_altar(b)
		"traits":
			_open_camp(b)
		"trade":
			_show_trade(b)


func _any_open() -> bool:
	return _panel.is_open() or _tree.is_open()


func _close_any() -> void:
	_panel.close()
	_tree.close()


func _on_panel_closed() -> void:
	_open_building = {}
	_pending = ""
	_set_frozen(false)
	_hud.refresh()


func _show(b: Dictionary, subtitle: String, rows: Array) -> void:
	AudioManager.play("click")
	_set_frozen(true)
	_panel.open(str(b["name"]), subtitle, rows)


func _spent(msg := "") -> void:
	GameState.save()
	_hud.refresh()
	if msg != "":
		_panel.say(msg)


# -- Cave Mouth
func _open_cave(b: Dictionary) -> void:
	var due := GameState.tax_is_due()
	var rows := []
	if due:
		rows.append({"text": "The collector is waiting.", "enabled": false})
	else:
		rows.append({"text": "Level 1: Crystal Caverns", "enabled": GameState.hp > 0, "on_press": _enter_cave.bind(1)})
		var unlocked := GameState.floors_cleared >= 1
		rows.append({"text": "Level 2: Whispering Ruins" if unlocked else "Level 2: Whispering Ruins (escape Level 1 first)",
				"enabled": unlocked and GameState.hp > 0, "on_press": _enter_cave.bind(2),
				"note": "Boss floor. Leave through the gate before the clock runs out, or the Shadow Behemoth wakes, seals it, and you must kill it to get out."})
	_show(b, "Trips left this month: %d / %d.   Giving up or dying also uses a trip." % [
		GameState.expeditions_left, HubData.EXPEDITIONS_PER_MONTH], rows)


## Step 1: "Enter the labyrinth" does not leave yet. First pick who comes along (TeammateData.MAX_TEAMMATES of them).
func _enter_cave(level := 1) -> void:
	GameState.next_level = level
	if GameState.tax_is_due():
		_panel.say("The collector is waiting.")
		return
	if GameState.hp <= 0:
		_panel.say("You are too hurt to go in. Heal first.")
		return
	var rows := []
	for id: String in TeammateData.available(GameState.race):
		var t := TeammateData.get_teammate(id)
		rows.append({"text": "Bring the %s" % str(t["name"]), "enabled": true, "note": str(t["blurb"]),
				"on_press": _go_in.bind(id)})
	rows.append({"text": "Go alone", "enabled": true, "on_press": _go_in.bind("")})
	_show(_open_building, "Who comes into the labyrinth with you? (up to %d)   Trips left: %d" % [
		TeammateData.MAX_TEAMMATES, GameState.expeditions_left], rows)


## Step 2: the trip is only used up now, after the choice.
func _go_in(teammate_id: String) -> void:
	if GameState.tax_is_due() or GameState.hp <= 0:
		return
	if not GameState.use_expedition():
		return
	GameState.teammate = teammate_id
	_leaving = true
	AudioManager.play("door")
	PlayerVisual.character = GameState.race
	_fade_out_then("res://scenes/floor2.tscn" if GameState.next_level == 2 else "res://scenes/floor.tscn")


# -- Tax Office
func _show_tax(b: Dictionary) -> void:
	var due := GameState.tax_is_due()
	var rows := [{
		"text": "Pay the tax (%dg)" % GameState.tax() if due else "Pay the tax (after your last trip)",
		"enabled": due, "on_press": _pay_tax,
		"note": "Tax due: %d    Your gold: %d" % [GameState.tax(), GameState.gold]}]
	_show(b, "Month %d.   Trips left: %d / %d." % [GameState.month, GameState.expeditions_left, HubData.EXPEDITIONS_PER_MONTH], rows)


func _pay_tax() -> void:
	var err := GameState.pay_tax()
	if err != "":
		AudioManager.play("purchase_denied", -4.0)
		_panel.say(err)
		return
	AudioManager.play("tax_paid")
	_hud.refresh()
	_show_tax(_open_building)
	_banner_show("MONTH %d" % GameState.month)


# -- Healer
func _show_heal(b: Dictionary) -> void:
	var full := GameState.hp >= GameState.max_hp
	var rows := [
		{"text": "Full health" if full else "Heal  +%d HP  (%dg)" % [HubData.HEAL_AMOUNT, HubData.HEAL_COST],
		 "enabled": not full, "on_press": _heal},
		{"text": "Patch Wounds  +30 HP  (25g)",
		 "enabled": GameState.gold >= 25 and not full, "on_press": _patch_wounds,
		 "note": "Quicker field dressing for when funds are tight."}
	]
	_show(b, "HP %d / %d    Gold %d" % [GameState.hp, GameState.max_hp, GameState.gold], rows)


func _heal() -> void:
	if GameState.gold < HubData.HEAL_COST:
		AudioManager.play("purchase_denied", -4.0)
		_panel.say("Not enough gold.")
		return
	if not _confirm_if_risky("heal", HubData.HEAL_COST):
		return
	GameState.gold -= HubData.HEAL_COST
	GameState.hp = mini(GameState.max_hp, GameState.hp + HubData.HEAL_AMOUNT)
	AudioManager.play("heal")
	_spent()
	_show_heal(_open_building)


func _patch_wounds() -> void:
	if GameState.gold < 25 or GameState.hp >= GameState.max_hp:
		return
	GameState.gold -= 25
	var heal_amt := maxi(1, roundi(30.0 * (1.0 - GameState.get_soul_strain_healing_penalty())))
	GameState.hp = mini(GameState.max_hp, GameState.hp + heal_amt)
	AudioManager.play("heal")
	_spent()
	_show_heal(_open_building)


# -- Torch Smith
func _show_torch(b: Dictionary) -> void:
	var maxed := GameState.torch_radius >= HubData.TORCH_MAX
	var rows := [
		{"text": "Torch is at its maximum" if maxed else "Upgrade torch  +%d  (%dg)" % [HubData.TORCH_STEP, HubData.TORCH_COST],
		 "enabled": not maxed, "on_press": _upgrade_torch},
		{"text": "Refined Torch Oil  +15%% Radius  (40g)",
		 "enabled": GameState.gold >= 40 and GameState.torch_radius_mult < 2.5 and not maxed, "on_press": _torch_oil,
		 "note": "Current radius multiplier: x%.2f" % GameState.torch_radius_mult}
	]
	_show(b, "Torch radius %d / %d    Gold %d" % [GameState.torch_radius, HubData.TORCH_MAX, GameState.gold], rows)


func _upgrade_torch() -> void:
	if GameState.gold < HubData.TORCH_COST:
		AudioManager.play("purchase_denied", -4.0)
		_panel.say("Not enough gold.")
		return
	if not _confirm_if_risky("torch", HubData.TORCH_COST):
		return
	GameState.gold -= HubData.TORCH_COST
	GameState.torch_radius = mini(HubData.TORCH_MAX, GameState.torch_radius + HubData.TORCH_STEP)
	AudioManager.play("torch_upgrade")
	_spent()
	_show_torch(_open_building)


func _torch_oil() -> void:
	if GameState.gold < 40:
		return
	GameState.gold -= 40
	# scale the torch you already have (upgrades included) by the new oil multiplier; it used to reset the radius
	# to 150 x multiplier, so buying oil after torch upgrades made the torch SMALLER
	var old_mult := GameState.torch_radius_mult
	GameState.torch_radius_mult += 0.15
	GameState.torch_radius = mini(HubData.TORCH_MAX, roundi(GameState.torch_radius * GameState.torch_radius_mult / old_mult))
	AudioManager.play("torch_upgrade")
	_spent()
	_show_torch(_open_building)


## The first click only warns when the purchase would leave you short of a tax you could pay now.
func _confirm_if_risky(key: String, cost: int) -> bool:
	var risky := GameState.tax_is_due() or GameState.expeditions_left <= 1
	if risky and GameState.gold >= GameState.tax() and GameState.gold - cost < GameState.tax() and _pending != key:
		_pending = key
		AudioManager.play("purchase_denied", -8.0)
		_panel.say("That leaves you short of the tax (%d). Click again to buy anyway." % GameState.tax())
		return false
	_pending = ""
	return true


# -- Essence Altar: Slots, Soul Strain & Blind Bestiary
func _show_altar(b: Dictionary) -> void:
	var disc_count := 0
	for id: String in GameState.ESSENCE_PATHS:
		if GameState.is_essence_discovered(id):
			disc_count += 1
	var strain_str := "None" if GameState.soul_strain_level <= 0 else "Lv. %d (-%d%% Heal, +%d%% Skill CD)" % [
		GameState.soul_strain_level,
		roundi(GameState.get_soul_strain_healing_penalty() * 100),
		roundi(GameState.get_soul_strain_cooldown_penalty() * 100)
	]
	var sub := "Bestiary: %d/6 Unlocked   |   Soul Strain: %s" % [disc_count, strain_str]
	var rows := []
	for i in range(3):
		var ess_id: Variant = GameState.equipped_essences[i] if i < GameState.equipped_essences.size() else null
		if ess_id == null or str(ess_id) == "":
			rows.append({"text": "Slot %d: [Empty]" % (i + 1), "enabled": false, "note": "Absorb an Essence in the labyrinth with [F] to bind it here."})
		else:
			var res: EssenceData = GameState.get_essence_resource(ess_id)
			if res != null:
				rows.append({"text": "Slot %d: %s [%s Aura]" % [i + 1, res.display_name, res.synergy_tag], "enabled": false, "note": res.description})
			else:
				rows.append({"text": "Slot %d: %s" % [i + 1, str(ess_id).capitalize()], "enabled": false})
	rows.append({"text": "Inspect Blind Bestiary (%d/6 Unlocked)" % disc_count, "enabled": true, "on_press": _show_bestiary_altar.bind(b)})
	rows.append({"text": "Open Standalone City Hub Screen", "enabled": true, "on_press": func(): get_tree().change_scene_to_file("res://scenes/ui/CityHub.tscn")})
	_show(b, sub, rows)


func _show_bestiary_altar(b: Dictionary) -> void:
	var rows := [{"text": "< Back to Essence Altar", "enabled": true, "on_press": _show_altar.bind(b)}]
	for ess_id: String in GameState.ESSENCE_PATHS:
		var res: EssenceData = GameState.get_essence_resource(ess_id)
		var is_known: bool = GameState.is_essence_discovered(ess_id)
		var kills: int = int(GameState.discovered_monsters.get(ess_id, 0))
		if res != null and is_known:
			rows.append({
				"text": "%s [%s Aura] — Kills: %d" % [res.display_name, res.synergy_tag, kills],
				"enabled": false,
				"note": "Passive: %s | Active: %s (CD %.1fs) | Conflicts: %s Aura" % [res.passive_type, res.active_skill_id, res.cooldown, res.conflict_tag]
			})
		else:
			var col_name: String = res.get_color_name() if res != null else "Mystery"
			var tag: String = str(res.synergy_tag) if res != null else "Unknown"
			rows.append({
				"text": "%s Orb [%s Aura] — Kills: %d" % [col_name, tag, kills],
				"enabled": false,
				"note": "Threat: %s — Effects Unknown. Absorb in labyrinth to unlock." % ("Identified" if kills > 0 else "Unknown Threat")
			})
	_show(b, "BLIND BESTIARY: Monster Essences & Runes", rows)


# -- Trading Post: sell monster materials from the stash for gold
func _show_trade(b: Dictionary) -> void:
	if _trade_mode == "buy":
		_show_shop(b)
		return
	var rows := [{"text": "<  Back to today's stock (buy)", "enabled": true, "on_press": _trade_switch.bind("buy")}]
	var any := false
	for id in GameState.stash:
		var key := str(id)
		var have := int(GameState.stash[id])
		if not TradeData.can_sell(key) or have <= 0:
			continue
		any = true
		var price := TradeData.sell_price(key)
		var nm := str(Items.get_item(key).get("name", key))
		rows.append({"text": "Sell 1 %s   +%dg      (you have %d)" % [nm, price, have], "enabled": true,
			"on_press": _sell_one.bind(key), "note": "Sell all %d for %dg" % [have, price * have]})
	if any and TradeData.SELL_ALL_BUTTON:
		rows.append({"text": "Sell ALL materials   +%dg" % TradeData.stash_value(GameState.stash), "enabled": true, "on_press": _sell_all})
	if not any:
		rows.append({"text": "You have nothing to sell.", "enabled": false,
			"note": "Goblin ears, orc tusks and pelts you bring out of the cave can be sold here."})
	_show(b, "SELL: the Trader buys monster parts.   Gold: %d" % GameState.gold, rows)


## Buy side: today's shelf (a new one every expedition, GameState.shop_today()).
func _show_shop(b: Dictionary) -> void:
	var rows := []
	var stock := GameState.shop_today()
	for id in stock:
		var key := str(id)
		var it := Items.get_item(key)
		var left := int(stock[id])
		var price := TradeData.shop_price(key)
		if left <= 0:
			rows.append({"text": "%s   -   sold out" % str(it.get("name", key)), "enabled": false, "note": str(it.get("desc", ""))})
		else:
			rows.append({"text": "Buy %s   %dg      (%d left)" % [str(it.get("name", key)), price, left],
				"enabled": GameState.gold >= price, "on_press": _buy_shop.bind(key), "note": str(it.get("desc", ""))})
	rows.append({"text": "Sell monster parts  >", "enabled": true, "on_press": _trade_switch.bind("sell")})
	_show(b, "TODAY'S STOCK (new every expedition). Bought items go to your stash: pack them with Tab.   Gold: %d" % GameState.gold, rows)


func _trade_switch(mode: String) -> void:
	_trade_mode = mode
	_show_trade(_open_building)


func _buy_shop(id: String) -> void:
	var err := GameState.buy_from_shop(id)
	if err != "":
		AudioManager.play("purchase_denied", -4.0)
		_panel.say(err)
		return
	AudioManager.play("stone_pickup", -2.0)
	_hud.refresh()
	_show_trade(_open_building)


func _sell_one(id: String) -> void:
	var earned := GameState.sell_item(id, 1)
	if earned <= 0:
		return
	AudioManager.play("stone_pickup", -2.0)
	_hud.refresh()
	_show_trade(_open_building)


func _sell_all() -> void:
	var earned := GameState.sell_all()
	if earned <= 0:
		return
	AudioManager.play("tax_paid", -3.0)
	_hud.refresh()
	_show_trade(_open_building)


# -- Race camps: your own camp sells traits, the others only talk
func _open_camp(b: Dictionary) -> void:
	if str(b["race"]) != GameState.race:
		AudioManager.play("click", -6.0)
		_talk = "%s: \"%s\"" % [b["npc"], TownData.NOT_FOR_YOU]
		_talk_left = 2.2
		_prompt.text = _talk
		_open_building = {}
		return
	_show_camp(b)


func _show_camp(b: Dictionary) -> void:
	AudioManager.play("click")
	_set_frozen(true)
	_tree.open(str(b["npc"]))


# ------------------------------------------------------------------ leaving / ending
func _fade_out_then(path: String) -> void:
	var cover := ColorRect.new()
	cover.color = Color(0, 0, 0, 0)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.add_child(cover)
	add_child(layer)
	var tw := create_tween()
	tw.tween_property(cover, "color:a", 1.0, 0.4)
	tw.tween_callback(func() -> void: get_tree().change_scene_to_file(path))


## The collector: a short dark beat, then Game Over. Not skippable, so it reads as a punishment.
func _collector_comes() -> void:
	GameState.game_over_reason = "The collector was waiting. You owed %d gold and had only %d." % [GameState.tax(), GameState.gold]
	AudioManager.play("collector")
	var cover := ColorRect.new()
	cover.color = Color(0, 0, 0, 0)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.add_child(cover)
	add_child(layer)
	var tw := create_tween()
	tw.tween_property(cover, "color:a", 1.0, 0.8)
	tw.tween_callback(func() -> void: get_tree().change_scene_to_file("res://scenes/game_over.tscn"))
