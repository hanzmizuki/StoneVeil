extends Node
## Autoload "AudioManager". Everyone else only calls:
##   AudioManager.play("hit")            one-shot SFX (pooled, slight pitch variation)
##   AudioManager.start_ambient()        looping cave ambience
##   AudioManager.set_muted(true)        mute everything (also bound to the M key)
##
## SFX ids (files in res://assets/audio/sfx/, regenerate with tools/make_sfx.py):
##   step (random of step_1..3), cleave, hit, roar, hurt, armor_hit, death,
##   aggro_swarmer, aggro_brute, telegraph, lunge, spit, spit_hit, enemy_death,
##   stone_pickup, essence_pickup, absorb, shatter, skill_ready, torch_upgrade,
##   heal, collapse_tick, boss_intro, boss_slam, click, low_hp

const SFX_DIR := "res://assets/audio/sfx/"
const AMBIENT_PATH := "res://assets/audio/music/ambient_cave.wav"
const POOL_SIZE := 12
const MIN_REPEAT_MS := 40          # same id can't retrigger faster than this (stops stacking)
const DEFAULT_JITTER := 0.05       # +/-5% pitch
const NO_JITTER := ["telegraph", "skill_ready", "click", "low_hp", "boss_intro"]
const VARIANTS := {"step": ["step_1", "step_2", "step_3"]}
const IDS := [
	"step_1", "step_2", "step_3", "cleave", "hit", "roar", "hurt", "armor_hit", "death",
	"aggro_swarmer", "aggro_brute", "telegraph", "lunge", "spit", "spit_hit", "enemy_death",
	"stone_pickup", "essence_pickup", "absorb", "shatter", "skill_ready", "torch_upgrade",
	"heal", "collapse_tick", "boss_intro", "boss_slam", "click", "low_hp",
]

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _last_ms := {}
var _warned := {}
var _unlocked := false
var _want_ambient := false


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
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	var ambient := load(AMBIENT_PATH) as AudioStreamWAV
	if ambient != null:
		ambient = ambient.duplicate() as AudioStreamWAV  # don't change the shared resource
		ambient.loop_mode = AudioStreamWAV.LOOP_FORWARD
		ambient.loop_begin = 0
		ambient.loop_end = ambient.data.size() / 2  # mono 16-bit: 2 bytes per sample
		_music.stream = ambient
	set_muted(GameState.muted)


## Browsers block audio until the user interacts; the first click/key unlocks it.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		set_muted(not GameState.muted)
		return
	if _unlocked:
		return
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed):
		_unlocked = true
		if _want_ambient:
			_play_music()


func play(id: String, volume_db := 0.0, pitch_jitter := -1.0) -> void:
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


func start_ambient() -> void:
	_want_ambient = true
	if _unlocked:
		_play_music()


func stop_ambient() -> void:
	_want_ambient = false
	_music.stop()


func set_muted(m: bool) -> void:
	GameState.muted = m
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), m)


func _play_music() -> void:
	if _music.stream != null and not _music.playing:
		_music.play()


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
