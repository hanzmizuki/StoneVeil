class_name PlayerVisual
extends Node2D
## Everything the player looks like: shadow, animated sprite, slash effect, footsteps.
## player.gd only adds this node, so combat work in player.gd never conflicts with art work here.
##
## Public API (combat code calls these; nothing else needed):
##   play_attack(dir: Vector2)   swing animation + slash effect toward dir
##   play_hurt()                 recoil + white flash
##   play_death()                fall over, stays down (emits died when finished)
##   revive()                    back to idle
##   set_character("human"|"elf"|"barbarian")   player characters (remembered across scenes)
##   set_character("goblin"|"orc"|"werewolf")    monsters: same API (goblin: slice_char_sheets.py,
##                                               orc/werewolf: slice_monster_sheets.py)
##
## Works under any CharacterBody2D: it reads the parent's `velocity` for walk/idle and, if the parent has
## a `facing` Vector2 (the Player does), turns toward it; otherwise it turns toward where it's moving.
## Monsters: add one as a child of the enemy body, call set_character("goblin"), then call play_attack /
## play_hurt / play_death from the enemy's state machine. Stats and spawn rules are in data/monsters.gd.
## Sheets live in assets/sprites/<character>_<anim>.png, one row of equal frames each
## (frame size = sheet height x sheet width / frame count).
##   human:     cut from the knight sheets by tools/slice_knight_sheets.py (side view, extra moves)
##   barbarian: cut from his sprite sheet by tools/slice_char_sheets.py (heavy overhead axe smash)
##   elf:       cut from her sprite sheet by tools/slice_char_sheets.py (bow shot)
##
## 4 directions: the strips above are the side view (drawn facing east, mirrored for west). A character
## can also have <character>_<anim>_south.png (facing the camera) and <character>_<anim>_north.png (back),
## same frame size as its side strips. When the player faces mostly up/down and that strip exists it is
## used; otherwise the side view is shown, so a character without front/back art still works.

signal attack_finished
signal attack_hit   # the moment the weapon lands (later frame for the barbarian's slow smash)
signal died

const FEET_Y := 10.0            # feet sit at the collision radius
const STEP_EVERY := 0.32        # seconds between footstep sounds
const SLASH_DISTANCE := 20.0

# animation name -> [frames in the sheet, fps, loops, optional per-frame durations (1.0 = one tick)]
# Every character needs idle, walk, attack, hurt, death. The knight also has extra moves for later.
const KNIGHT_ANIMS := {
	"idle": [4, 5.0, true],
	"walk": [8, 12.0, true],
	"run": [7, 14.0, true],
	"attack": [5, 16.0, false],
	"attack2": [4, 14.0, false],
	"attack3": [4, 14.0, false],
	"run_attack": [6, 16.0, false],
	"jump": [6, 12.0, false],
	"protect": [1, 1.0, false],
	"defend": [5, 10.0, true],
	"hurt": [2, 10.0, false],
	"death": [6, 9.0, false],
}

# The elf is an archer: ready, draw, aim, aim, release. A glowing charged shot and a knockdown for later.
const ELF_ANIMS := {
	"idle": [4, 5.0, true],
	"walk": [10, 13.0, true],
	"run": [10, 15.0, true],
	"attack": [5, 12.0, false, [1.0, 1.2, 1.0, 1.2, 1.4]],
	"attack_charged": [4, 10.0, false, [1.4, 1.4, 1.0, 1.4]],
	"hurt": [2, 8.0, false],
	"knockdown": [5, 9.0, false],
	"death": [4, 6.0, false, [1.0, 1.0, 1.2, 1.5]],
}

# The barbarian is a tank: heavy overhead smash (held wind-up, fast drop), slower walk.
const BARBARIAN_ANIMS := {
	"idle": [4, 5.0, true],
	"walk": [7, 10.0, true],
	"run": [10, 14.0, true],
	"attack": [6, 10.0, false, [1.2, 1.8, 0.8, 0.6, 1.0, 1.6]],   # up, hold, swing, drop, ground, hold
	"attack_sweep": [4, 12.0, false],
	"attack2": [5, 12.0, false],
	"jump": [4, 10.0, false],
	"protect": [1, 1.0, false],
	"defend": [5, 10.0, false],
	"hurt": [2, 8.0, false],
	"death": [5, 7.0, false, [1.0, 1.0, 1.0, 1.0, 1.5]],
}

# character -> animations, sprite scale (sheet px -> world px). Under the 2x camera, 0.5 = one sprite pixel per
# screen pixel (all three: high detail), 1.0 = 2x2 blocks like the tiles. Anything else looks smeared.
# feet rows above the frame bottom,
# attack frame where the hit lands (slash effect + attack_hit), slash effect size (0 = none:
# the blue slash is the knight's; the barbarian's swing trail is drawn in his own frames)
# Monsters (same pack scale as the knight, drawn at 0.5x): goblin is small, orc and werewolf are big.
const GOBLIN_ANIMS := {
	"idle": [4, 6.0, true],
	"walk": [4, 9.0, true],
	"telegraph": [3, 5.0, false],    # wind-up before the stab: 3 frames over ~0.6 s (CP5 warning)
	"attack": [4, 14.0, false, [1.0, 1.2, 1.0, 1.4]],   # knife slash, lands on frame 1
	"hurt": [2, 8.0, false],
	"death": [4, 7.0, false, [1.0, 1.0, 1.0, 1.6]],
}
const ORC_ANIMS := {
	"idle": [7, 6.0, true],
	"walk": [8, 9.0, true],
	"run": [8, 11.0, true],
	"run_attack": [5, 10.0, false],
	"attack": [5, 10.0, false, [1.3, 1.3, 1.0, 1.0, 1.5]],   # slow brute punch, lands on frame 3
	"attack2": [4, 10.0, false],
	"attack3": [4, 10.0, false],
	"jump": [8, 10.0, false],
	"hurt": [3, 8.0, false],
	"death": [5, 7.0, false],
}
const WEREWOLF_ANIMS := {
	"idle": [8, 8.0, true],
	"walk": [8, 11.0, true],
	"run": [7, 14.0, true],
	"run_attack": [7, 14.0, false],  # pounce
	"attack": [6, 13.0, false],      # claw swipe, lands on frame 4
	"attack2": [4, 12.0, false],
	"attack3": [5, 12.0, false],
	"jump": [8, 12.0, false],
	"hurt": [2, 8.0, false],
	"death": [2, 4.0, false],
}
# Level 2 (Whispering Ruins), cut by tools/slice_level2_monsters.py. Painted art, drawn at 0.5x like the others.
const SHADOW_STALKER_ANIMS := {
	"idle": [2, 3.0, true],
	"walk": [8, 11.0, true],
	"attack": [8, 14.0, false],      # pounce leap: crouch, leap, slash on frame 4, land
	"attack2": [8, 13.0, false],     # shadow claw swipe, trail on frame 3
	"hurt": [2, 8.0, false],
	"death": [6, 8.0, false],        # collapses and dissolves into smoke
}
const SHADOW_BEHEMOTH_ANIMS := {
	"idle": [1, 1.0, true],
	"walk": [8, 8.0, true],
	"attack": [6, 10.0, false, [1.2, 1.2, 1.0, 0.8, 1.0, 1.3]],        # heavy claw swipe, lands on frame 3
	"slam": [7, 9.0, false, [3.0, 3.6, 2.0, 1.3, 1.2, 1.0, 1.3]],      # arms up for the 1.1 s telegraph, ground hit on frame 4
	"hurt": [2, 8.0, false],
	"death": [4, 5.0, false, [1.0, 1.2, 1.4, 2.0]],
}

const LOOKS := {
	"human": {"anims": KNIGHT_ANIMS, "scale": 0.5, "feet": 1.0, "hit_frame": 2, "slash": 1.0},  # ~48 px
	"elf": {"anims": ELF_ANIMS, "scale": 0.5, "feet": 1.0, "hit_frame": 4, "slash": 0.0},     # ~46 px, arrow leaves on frame 4
	"barbarian": {"anims": BARBARIAN_ANIMS, "scale": 0.5, "feet": 1.0, "hit_frame": 4, "slash": 0.0},   # ~56 px, bigger
	"goblin": {"anims": GOBLIN_ANIMS, "scale": 0.5, "feet": 1.0, "hit_frame": 1, "slash": 0.0, "steps": false},
	"orc": {"anims": ORC_ANIMS, "scale": 0.5, "feet": 1.0, "hit_frame": 3, "slash": 0.0, "steps": false},
	"werewolf": {"anims": WEREWOLF_ANIMS, "scale": 0.5, "feet": 1.0, "hit_frame": 4, "slash": 0.0, "steps": false},
	"shadow_stalker": {"anims": SHADOW_STALKER_ANIMS, "scale": 0.5, "feet": 2.0, "hit_frame": 4, "slash": 0.0, "steps": false},   # ~48 px long
	"shadow_behemoth": {"anims": SHADOW_BEHEMOTH_ANIMS, "scale": 0.5, "feet": 2.0, "hit_frame": 3, "slash": 0.0, "steps": false}, # ~81 px boss
}
const PLAYER_CHARACTERS := ["human", "elf", "barbarian"]
const REQUIRED := ["idle", "walk", "attack", "hurt", "death"]
const UPDOWN := ["south", "north"]

static var character := "human"   # the player's choice, remembered across scenes

var look_id := ""   # what this visual shows; "" = the player's choice above

var _sprite: AnimatedSprite2D
var _slash: AnimatedSprite2D
var _state := "idle"
var _locked := false     # attack/hurt/death are playing, so don't switch to walk/idle
var _dead := false
var _step_timer := 0.0
var _missing := false
var _attack_dir := Vector2.RIGHT
var _hit_done := true
var _hit_frame := 0      # frame of the current attack where the weapon lands
var _dir := "side"       # "side" (east/west, mirrored), "south" or "north"


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # keep the pixels crisp
	_build()


func set_character(c: String) -> void:
	look_id = c
	if c in PLAYER_CHARACTERS:
		character = c
	_dead = false
	_locked = false
	if _sprite != null:
		_sprite.queue_free()
		_sprite = null
	if _slash != null:
		_slash.queue_free()
		_slash = null
	_build()


func _build() -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var frame_h := 0.0
	var look := _look()
	var anims: Dictionary = look["anims"]
	for anim in anims:
		var path := "res://assets/sprites/%s_%s.png" % [_id(), anim]
		var sheet: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
		if sheet == null:
			if anim in REQUIRED:
				push_warning("PlayerVisual: missing %s (open the project in the editor once so it imports)" % path)
			continue
		var info: Array = anims[anim]
		var fw := float(sheet.get_width()) / int(info[0])
		frame_h = float(sheet.get_height())
		var durations: Array = info[3] if info.size() > 3 else []
		_add_strip(frames, anim, sheet, int(info[0]), info, durations)
		# optional front/back strips: same frame width as the side strip, any number of frames
		for d in UPDOWN:
			var dpath := "res://assets/sprites/%s_%s_%s.png" % [_id(), anim, d]
			if not ResourceLoader.exists(dpath):
				continue
			var dsheet := load(dpath) as Texture2D
			var n := maxi(1, roundi(dsheet.get_width() / fw))
			_add_strip(frames, "%s_%s" % [anim, d], dsheet, n, info, durations if n == int(info[0]) else [])
	_dir = "side"
	_missing = not frames.has_animation("idle")
	queue_redraw()
	if _missing:
		return
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = frames
	var sc: float = look["scale"]
	_sprite.scale = Vector2(sc, sc)
	# frame centre -> put the feet row on FEET_Y
	_sprite.position = Vector2(0.0, FEET_Y - (frame_h / 2.0 - float(look["feet"])) * sc)
	_sprite.animation_finished.connect(_on_anim_finished)
	_sprite.frame_changed.connect(_on_frame_changed)
	add_child(_sprite)
	_sprite.play("idle")
	_state = "idle"
	_build_slash()


func _add_strip(frames: SpriteFrames, name: String, sheet: Texture2D, count: int, info: Array, durations: Array) -> void:
	frames.add_animation(name)
	frames.set_animation_speed(name, info[1])
	frames.set_animation_loop(name, info[2])
	var fw := float(sheet.get_width()) / count
	var fh := float(sheet.get_height())
	for i in count:
		var tex := AtlasTexture.new()
		tex.atlas = sheet
		tex.region = Rect2(i * fw, 0, fw, fh)
		frames.add_frame(name, tex, float(durations[i]) if i < durations.size() else 1.0)


## Which way the character looks: "south"/"north" when the aim is mostly down/up, else "side".
## Sticks to the current choice near the diagonals so it doesn't flicker at 45 degrees.
func _face(v: Vector2) -> void:
	if v.length() < 0.1:
		return
	var vertical_now := _dir != "side"
	var go_vertical := absf(v.y) > absf(v.x) * (0.8 if vertical_now else 1.25)
	if go_vertical:
		_dir = "south" if v.y > 0.0 else "north"
	else:
		_dir = "side"
		_sprite.flip_h = v.x < 0.0


## Animation to play for an action in the current direction (side view when there's no front/back strip).
func _anim_name(base: String) -> String:
	if _dir != "side":
		var name := "%s_%s" % [base, _dir]
		if _sprite.sprite_frames.has_animation(name):
			return name
	return base


func _uses_side() -> bool:
	return not _sprite.animation.ends_with("_south") and not _sprite.animation.ends_with("_north")


func _build_slash() -> void:
	if float(_look()["slash"]) <= 0.0:
		return
	var path := "res://assets/sprites/slash.png"
	if not ResourceLoader.exists(path):
		return
	var sheet := load(path) as Texture2D
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation("slash")
	frames.set_animation_speed("slash", 24.0)
	frames.set_animation_loop("slash", false)
	for i in 4:
		var tex := AtlasTexture.new()
		tex.atlas = sheet
		tex.region = Rect2(i * 64, 0, 64, 64)
		frames.add_frame("slash", tex)
	_slash = AnimatedSprite2D.new()
	_slash.sprite_frames = frames
	_slash.visible = false
	_slash.z_index = 1
	var s: float = _look()["slash"]
	_slash.scale = Vector2(s, s)
	_slash.animation_finished.connect(func() -> void: _slash.visible = false)
	add_child(_slash)


## anim: which swing to play (falls back to "attack" if this character has no such strip).
## hit_frame: frame where the weapon lands; -1 = the character's default (LOOKS).
func play_attack(dir: Vector2, anim := "attack", hit_frame := -1) -> void:
	if _sprite == null or _dead:
		return
	_locked = true
	_state = "attack"
	_face(dir)
	var base := anim if _sprite.sprite_frames.has_animation(anim) else "attack"
	_hit_frame = hit_frame if hit_frame >= 0 and base == anim else int(_look()["hit_frame"])
	_sprite.play(_anim_name(base))
	if _uses_side() and absf(dir.x) > 0.25:
		_sprite.flip_h = dir.x < 0.0
	_attack_dir = dir
	_hit_done = false
	if _hit_frame <= 0:
		_land_hit()


func _look() -> Dictionary:
	return LOOKS.get(_id(), LOOKS["human"])


## True when this visual shows the player (human / elf / barbarian). Monsters reuse this class but have their own voices.
func _is_player_look() -> bool:
	return _id() in PLAYER_CHARACTERS


func _id() -> String:
	return look_id if look_id != "" else character


func _on_frame_changed() -> void:
	var hit := mini(_hit_frame, _sprite.sprite_frames.get_frame_count(_sprite.animation) - 1)
	if _state == "attack" and not _hit_done and _sprite.frame >= hit:
		_land_hit()


func _land_hit() -> void:
	_hit_done = true
	if _slash != null:
		var reach := SLASH_DISTANCE * float(_look()["slash"])
		_slash.position = _attack_dir.normalized() * reach
		_slash.rotation = _attack_dir.angle()
		_slash.visible = true
		_slash.play("slash")
	if _is_player_look():
		AudioManager.play("cleave")      # monsters make their own sound (AudioManager.voice), not the player's
	attack_hit.emit()


## The Roar pose. No roar strip exists, so this holds a frame of the attack strip (the barbarian's
## raised-axe "hold" frame) and pulses the sprite. Swap in a real strip here if one is ever added.
func play_roar(duration := 0.5) -> void:
	if _sprite == null or _dead:
		return
	_locked = true
	_state = "roar"
	var anim := _anim_name("attack")
	_sprite.play(anim)
	_sprite.pause()
	_sprite.set_frame_and_progress(mini(1, _sprite.sprite_frames.get_frame_count(anim) - 1), 0.0)
	var base := _sprite.scale
	var tween := create_tween()
	tween.tween_property(_sprite, "scale", base * 1.12, duration * 0.3)
	tween.tween_property(_sprite, "scale", base, duration * 0.7)
	tween.finished.connect(_end_roar)


func _end_roar() -> void:
	if _state != "roar" or _dead:
		return
	_locked = false
	_state = "idle"


func play_hurt() -> void:
	if _sprite == null or _dead:
		return
	_locked = true
	_state = "hurt"
	_sprite.play(_anim_name("hurt"))
	if _is_player_look():
		AudioManager.play("hurt")


func play_death() -> void:
	if _sprite == null or _dead:
		return
	_dead = true
	_locked = true
	_state = "death"
	_sprite.play(_anim_name("death"))
	if _is_player_look():
		AudioManager.play("death")


func revive() -> void:
	_dead = false
	_locked = false
	if _sprite != null:
		_sprite.play(_anim_name("idle"))
		_state = "idle"


func _on_anim_finished() -> void:
	match _state:
		"attack":
			_locked = false
			attack_finished.emit()
		"hurt":
			_locked = false
		"death":
			died.emit()  # stay on the last frame (lying down)


func _process(delta: float) -> void:
	var p := get_parent() as CharacterBody2D
	if p == null or _sprite == null or _locked:
		return
	# look toward the aim (player) or the movement (monsters): front/back strip when facing up/down
	# (if the character has one), else side view, mirrored
	var look_dir: Variant = p.get("facing")
	_face(look_dir if look_dir is Vector2 else p.velocity)
	var moving := p.velocity.length() > 10.0
	var want := "walk" if moving else "idle"
	# Shift = run: use the run strip when the character has one (the player does; monsters never set `running`)
	# p.get("running") is null on monsters, and bool(null) is an error, so compare instead of converting
	var sprinting: bool = moving and p.get("running") == true and _sprite.sprite_frames.has_animation("run")
	if sprinting:
		want = "run"
	var name := _anim_name(want)
	if want != _state:
		_state = want
		_sprite.play(name)
	elif _sprite.animation != name:
		# same action, new direction: keep the place in the cycle when the frame counts match
		var f := _sprite.frame
		var progress := _sprite.frame_progress
		var same := _sprite.sprite_frames.get_frame_count(name) == _sprite.sprite_frames.get_frame_count(_sprite.animation)
		_sprite.play(name)
		if same:
			_sprite.set_frame_and_progress(f, progress)
	if not _uses_side():
		_sprite.flip_h = false
	if moving and _look().get("steps", true):
		_step_timer -= delta
		if _step_timer <= 0.0:
			AudioManager.play("step", -8.0)
			_step_timer = STEP_EVERY * (0.62 if sprinting else 1.0)   # quicker steps when running
	else:
		_step_timer = 0.0


func _draw() -> void:
	# soft ground shadow (an ellipse made by squashing a circle)
	draw_set_transform(Vector2(0.0, FEET_Y), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 14.0, Color(0, 0, 0, 0.38))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _missing:
		draw_circle(Vector2.ZERO, 10.0, Color("e8c07a"))  # fallback so the player is never invisible
