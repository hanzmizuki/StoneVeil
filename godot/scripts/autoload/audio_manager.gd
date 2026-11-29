extends Node
## Autoload "AudioManager". Everyone else only calls:
##   AudioManager.play("hit")                one-shot SFX (pooled, slight pitch variation)
##   AudioManager.voice("goblin", "hurt")    a monster's OWN sound (goblin_hurt.wav), falls back to a generic one
##   AudioManager.play_music("town")         a looping track with a 1 s crossfade: cave, town, boss, menu
##   AudioManager.start_ambient()            = play_music("cave")   (kept so old calls still work)
##   AudioManager.stop_ambient()             fade the music out
##   AudioManager.set_muted(true)            mute everything (also bound to the M key)
##
## Files: res://assets/audio/sfx/<id>.wav and music/<track>.wav. Regenerate with
##   python tools/make_sfx.py && python tools/make_sfx2.py
## A new monster only needs <monster>_aggro / _hurt / _death / _attack .wav files: voice() finds them by name.

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const TRACKS := {                  # track name -> file, music volume in dB
	"cave": ["ambient_cave.wav", 0.0],
	"town": ["town_ambient.wav", 0.0],
	"boss": ["boss_music.wav", -1.0],
	"menu": ["menu_music.wav", 0.0],
}
const FADE_TIME := 1.0
const POOL_SIZE := 12
const MIN_REPEAT_MS := 40          # same id can't retrigger faster than this (stops stacking)
const DEFAULT_JITTER := 0.05       # +/-5% pitch
const NO_JITTER := ["telegraph", "skill_ready", "click", "low_hp", "boss_intro", "tax_paid", "collector", "upgrade",
		"portal_open", "purchase_denied"]
const VARIANTS := {"step": ["step_1", "step_2", "step_3"]}
const IDS := [
	"step_1", "step_2", "step_3", "cleave", "hit", "roar", "hurt", "armor_hit", "death",
	"aggro_swarmer", "aggro_brute", "telegraph", "lunge", "spit", "spit_hit", "enemy_death",
	"stone_pickup", "essence_pickup", "absorb", "shatter", "skill_ready", "torch_upgrade",
	"heal", "collapse_tick", "boss_intro", "boss_slam", "click", "low_hp",
	# monster voices (voice("goblin", "hurt") -> goblin_hurt)
	"goblin_aggro", "goblin_hurt", "goblin_death", "goblin_attack",
	"orc_aggro", "orc_hurt", "orc_death", "orc_attack",
	"werewolf_aggro", "werewolf_hurt", "werewolf_death", "werewolf_attack",
	# hub / town
	"upgrade", "tax_paid", "collector", "door", "purchase_denied",
	# loot
	"item_pickup", "item_drop", "potion", "bag_full",
	# racial skills and their effects
	"surge", "aura_burst", "shadow_veil", "arrow_hit", "poison_tick", "dodge", "aura_wave",
	# exits
	"portal_open", "portal_enter",
]

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_now: AudioStreamPlayer          # the player that is playing the current track
var _track_streams := {}
var _track := ""
var _want_track := ""
var _last_ms := {}
var _warned := {}
var _unlocked := false

## Emitted once, when the first click / key / touch lets the browser play sound.
signal unlocked


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keep working while the game is paused/hit-stopped
	_ensure_bus("SFX", 0.0)
	_ensure_bus("Music", -12.0)
	for id in IDS:
		var path: String = SFX_DIR + id + ".wav"
		if ResourceLoader.exists(path):
			_streams[id] = load(path)
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	_music_a = _make_music_player()
	_music_b = _make_music_player()
	_music_now = _music_a
	for name in TRACKS:
		var s := load(MUSIC_DIR + str(TRACKS[name][0])) as AudioStreamWAV
		if s != null:
			s = s.duplicate() as AudioStreamWAV  # don't change the shared resource
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			# Count frames from the length, not data bytes: the WAVs are imported QOA-compressed.
			s.loop_end = int(s.get_length() * s.mix_rate)
			_track_streams[name] = s
	set_muted(GameState.muted)


func _make_music_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Music"
	p.volume_db = -80.0
	add_child(p)
	return p


## Browsers block audio until the user interacts; the first click/key unlocks it.
func _input(event: InputEvent) -> void:
	if Keys.pressed(event, KEY_M):
		set_muted(not GameState.muted)
		return
	if _unlocked:
		return
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed) 			or (event is InputEventScreenTouch and event.pressed):
		_unlock()


## Browsers only let a page make sound after a user gesture. The first click, key or touch lands here INSIDE that
## gesture, so the Web Audio context is resumed first and then playback starts. Until then nothing is played (a
## play() before the unlock stays silent in a browser and, worse, can leave the context suspended).
func _unlock() -> void:
	if _unlocked:
		return
	_unlocked = true
	if OS.has_feature("web"):
		# Godot resumes the context on the first gesture; poking the bus makes sure it is awake and not muted.
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), GameState.muted)
	if _want_track != "":
		_switch_to(_want_track)
	unlocked.emit()


func is_unlocked() -> bool:
	return _unlocked


func play(id: String, volume_db := 0.0, pitch_jitter := -1.0) -> void:
	if OS.has_feature("web") and not _unlocked:
		return                      # a browser would play nothing before the first click; skip instead of piling up
	if VARIANTS.has(id):
		var list: Array = VARIANTS[id]
		id = list[randi() % list.size()]
	var stream: AudioStream = _streams.get(id)
	if stream == null:
		if not _warned.has(id):
			_warned[id] = true
			push_warning("AudioManager: unknown or missing sound '%s'" % id)
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_ms.get(id, -1000)) < MIN_REPEAT_MS:
		return
	_last_ms[id] = now
	var jitter := pitch_jitter
	if jitter < 0.0:
		jitter = 0.0 if NO_JITTER.has(id) else DEFAULT_JITTER
	var p := _free_player()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-jitter, jitter)
	p.play()


## A monster's own voice. kind = aggro / hurt / death / attack. Falls back to the generic sound when that monster has
## no file yet (so a new monster works before its voice exists). Pitch varies a little more than for other sounds so a
## pack of goblins does not sound like one goblin repeated.
func voice(monster: String, kind: String, volume_db := 0.0) -> void:
	var id := "%s_%s" % [monster, kind]
	if _streams.has(id):
		play(id, volume_db, 0.09)
		return
	var generic := {"aggro": "aggro_swarmer", "hurt": "hit", "death": "enemy_death", "attack": "lunge"}
	play(str(generic.get(kind, "hit")), volume_db)


## Play a music track by name (see TRACKS), crossfading from the current one. Safe to call every scene:
## asking for the track that is already playing does nothing. Waits for the first click in a browser.
func play_music(track: String) -> void:
	_want_track = track
	if _unlocked:
		_switch_to(track)


func start_ambient() -> void:
	play_music("cave")


func stop_ambient() -> void:
	_want_track = ""
	_track = ""
	_fade(_music_now, -80.0, FADE_TIME, true)


func current_track() -> String:
	return _track


func set_muted(m: bool) -> void:
	GameState.muted = m
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), m)


func _switch_to(track: String) -> void:
	if track == _track:
		return
	var s: AudioStream = _track_streams.get(track)
	if s == null:
		return
	var old := _music_now
	var nxt := _music_b if old == _music_a else _music_a
	nxt.stream = s
	nxt.volume_db = -80.0
	nxt.play()
	_fade(nxt, float(TRACKS[track][1]), FADE_TIME, false)
	if old.playing:
		_fade(old, -80.0, FADE_TIME, true)
	_music_now = nxt
	_track = track


func _fade(p: AudioStreamPlayer, to_db: float, secs: float, stop_after: bool) -> void:
	var tw := create_tween()
	tw.tween_property(p, "volume_db", to_db, secs)
	if stop_after:
		tw.tween_callback(func() -> void:
			if p != _music_now or _track == "":
				p.stop())


func _free_player() -> AudioStreamPlayer:
	for p in _pool:
		if not p.playing:
			return p
	var p := _pool[_next]  # all busy: steal the oldest
	_next = (_next + 1) % POOL_SIZE
	return p


func _ensure_bus(bus_name: String, db: float) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")
	AudioServer.set_bus_volume_db(idx, db)
