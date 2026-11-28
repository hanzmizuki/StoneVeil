class_name PlayerSkills
extends Node2D
## The player's E and R skills (data/skills.gd) plus the skill bar (E, R and the Q ultimate) at the bottom of the
## screen in the cave. Child of Player. Q itself lives in PlayerRacial (it is the trait tree's root).
## Combat asks this node: guard_multiplier(), speed_penalty(), take_riposte(), take_special_arrow().

const BAR_LAYER := 20
const _KEY_FOR := {
	"1": KEY_1, "2": KEY_2, "3": KEY_3,
	"E": KEY_E, "R": KEY_R, "Q": KEY_Q
}   # skill slot -> key position (see Keys)
const SLOT := 64.0

var _player: Player
var _skills: Dictionary
var _cd := {"E": 0.0, "R": 0.0}
var _guard_left := 0.0
var _guard: Dictionary = {}
var _riposte := 1.0                  # next swing multiplier (Shield Guard)
var _special: Dictionary = {}        # charged arrow waiting for the bow's release frame
var _element := 0
var _wave_t := 0.0                   # shockwave ring animation 1 -> 0
var _wave_r := 0.0
var _wave_col := Color.WHITE
var _t := 0.0
var _bar: CanvasLayer
var _strain_label: Label
var _slots := {}                     # key -> {panel, shade, cd_label, name_label, icon}


func _ready() -> void:
	_player = get_parent() as Player
	_skills = Skills.for_race(GameState.race)
	_build_bar()


# ---------------------------------------------------------------- casting

## Press E or R. Returns false when on cooldown, dead or in town.
func cast(key: String) -> bool:
	if not _player.combat.enabled or _player.dead or not _skills.has(key) or _cd[key] > 0.0:
		return false
	var s: Dictionary = _skills[key]
	match str(s["kind"]):
		"guard":
			_guard = s
			_guard_left = float(s["dur"])
			if s.has("riposte"):
				_riposte = float(s["riposte"])
			AudioManager.play("armor_hit", -3.0)
		"wave":
			_shockwave(s)
		"heal":
			if GameState.hp >= GameState.max_hp:
				return false                        # don't waste it at full HP
			GameState.hp = mini(GameState.max_hp, GameState.hp + int(s["heal"]))
			_wave_ring(60.0, Color("7dffb2"))
			AudioManager.play("heal", -3.0)
		"arrow":
			var el: Dictionary = Skills.ELEMENTS[_element]
			_element = (_element + 1) % Skills.ELEMENTS.size()
			_special = {"mult": float(s["mult"]), "pierce": int(s["pierce"]), "element": el}
			_player.combat.charge_shot()
			AudioManager.play("skill_ready", -4.0)
	_cd[key] = float(s["cd"])
	return true


func _shockwave(s: Dictionary) -> void:
	var dmg := float(s["dmg"]) * _player.combat.outgoing_multiplier()
	var radius := float(s["radius"])
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Node2D
		if enemy != null and enemy.global_position.distance_to(_player.global_position) <= radius and enemy.has_method("apply_hit"):
			enemy.apply_hit(dmg, _player.global_position, float(s["knockback"]))
	_wave_ring(radius, s.get("color", Color.WHITE))
	AudioManager.play("boss_slam" if GameState.race == "barbarian" else "aura_burst", -3.0)
	_player.combat.shake(6.0, 0.25)


func _wave_ring(radius: float, col: Color) -> void:
	_wave_r = radius
	_wave_col = col
	_wave_t = 1.0


# ---------------------------------------------------------------- read by combat / movement

## Incoming damage x this while a guard skill runs.
func guard_multiplier() -> float:
	return 1.0 - float(_guard.get("guard", 0.0)) if _guard_left > 0.0 else 1.0


## Subtracted from the speed bonus while guarding (Iron Guard moves at half speed).
func speed_penalty() -> float:
	return 1.0 - float(_guard.get("slow", 1.0)) if _guard_left > 0.0 else 0.0


## Shield Guard: the next swing's multiplier (1 when none). Consumed on read.
func take_riposte() -> float:
	var r := _riposte
	_riposte = 1.0
	return r


## Elemental Arrow: the waiting charged shot ({} when none). Consumed on read.
func take_special_arrow() -> Dictionary:
	var s := _special
	_special = {}
	return s


func cooldown(key: String) -> float:
	return float(_cd.get(key, 0.0))


# ---------------------------------------------------------------- loop and drawing

func _process(delta: float) -> void:
	_t += delta
	for k in _cd:
		_cd[k] = maxf(0.0, _cd[k] - delta)
	_guard_left = maxf(0.0, _guard_left - delta)
	if _guard_left <= 0.0:
		_guard = {}
	_wave_t = maxf(0.0, _wave_t - delta * 2.4)
	_update_bar()
	queue_redraw()


func _draw() -> void:
	if _guard_left > 0.0:
		var pulse := 0.5 + 0.5 * sin(_t * 10.0)
		var col := Color("ffd27a") if GameState.race == "barbarian" else Color("9fd8ff")
		draw_arc(Vector2(0, -12), 24.0 + 2.0 * pulse, 0.0, TAU, 40, Color(col, 0.75), 3.0)
		draw_arc(Vector2(0, -12), 30.0, -PI * 0.75, -PI * 0.25, 16, Color(col, 0.5 + 0.4 * pulse), 4.0)
	if _riposte > 1.0 and _guard_left <= 0.0:
		draw_arc(Vector2(0, -12), 20.0, 0.0, TAU, 32, Color(1.0, 0.9, 0.5, 0.35 + 0.25 * sin(_t * 6.0)), 2.0)
	if _wave_t > 0.0:
		var r := _wave_r * (1.0 - _wave_t) + 10.0
		draw_arc(Vector2(0, 2), r, 0.0, TAU, 48, Color(_wave_col, _wave_t), 5.0)
		draw_arc(Vector2(0, 2), r * 0.72, 0.0, TAU, 40, Color(1, 1, 1, _wave_t * 0.7), 2.0)


# ---------------------------------------------------------------- skill bar

func _build_bar() -> void:
	_bar = CanvasLayer.new()
	_bar.layer = BAR_LAYER
	add_child(_bar)

	_strain_label = Label.new()
	_strain_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_strain_label.position = Vector2(0, 720.0 - SLOT - 48.0)
	_strain_label.size = Vector2(1280, 22)
	_strain_label.add_theme_font_size_override("font_size", 14)
	_strain_label.add_theme_color_override("font_color", Color("ff6b6b"))
	_strain_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_strain_label.add_theme_constant_override("outline_size", 4)
	_strain_label.visible = false
	_bar.add_child(_strain_label)

	var keys := ["1", "2", "3", "E", "R", "Q"]
	var x := 640.0 - (keys.size() * SLOT + (keys.size() - 1) * 8.0) / 2.0
	for k: String in keys:
		var p := Panel.new()
		p.position = Vector2(x, 720.0 - SLOT - 22.0)
		p.size = Vector2(SLOT, SLOT)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.07, 0.11, 0.85)
		sb.set_border_width_all(2)
		sb.border_color = Color("b8894a")
		sb.set_corner_radius_all(8)
		p.add_theme_stylebox_override("panel", sb)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.add_child(p)
		var icon := TextureRect.new()               # skill art (data/skills.gd icon), under the cooldown curtain
		icon.position = Vector2(2, 2)
		icon.size = Vector2(SLOT - 4, SLOT - 4)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_SCALE
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(icon)
		var shade := ColorRect.new()                # cooldown: a dark curtain that shrinks
		shade.color = Color(0, 0, 0, 0.6)
		shade.position = Vector2(2, 2)
		shade.size = Vector2(SLOT - 4, 0)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(shade)
		var key_l := _lbl(p, Keys.label(_KEY_FOR[k]), 15, Color("ffe28a"), Vector2(7, 2))   # key in the corner (as printed on the player's keyboard)
		key_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var cd_l := _lbl(p, "", 22, Color.WHITE, Vector2(0, 12))             # cooldown big in the middle
		var name_l := _lbl(p, "", 9, Color("c8d6ee"), Vector2(0, 46))       # name along the bottom
		if k in ["E", "R", "Q"]:
			var icon_id: String = str(Traits.root(GameState.race)["id"]) if k == "Q" else str(_skills[k]["id"])
			icon.texture = Skills.icon(icon_id)
		_slots[k] = {"panel": p, "shade": shade, "cd": cd_l, "name": name_l, "key": key_l, "icon": icon}
		x += SLOT + 8.0


func _lbl(parent: Control, text: String, size_px: int, col: Color, pos: Vector2) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = Vector2(SLOT, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _update_bar() -> void:
	_bar.visible = _player.combat.enabled and not _player.dead
	if not _bar.visible:
		return
	if _strain_label != null:
		if GameState.soul_strain_level > 0:
			_strain_label.visible = true
			_strain_label.text = "Soul Strain Lv. %d  (-%d%% Heal, +%d%% Skill CD)" % [
				GameState.soul_strain_level,
				roundi(GameState.get_soul_strain_healing_penalty() * 100),
				roundi(GameState.get_soul_strain_cooldown_penalty() * 100)
			]
		else:
			_strain_label.visible = false

	for k: String in _slots:
		var s: Dictionary = _slots[k]
		var left := 0.0
		var total := 1.0
		var nm := ""
		var locked := false
		if k in ["1", "2", "3"]:
			var slot_idx: int = int(k) - 1
			var ess: EssenceData = _player.essence_skills.get_slot_essence(slot_idx) if _player.essence_skills != null else null
			var icon_rect: TextureRect = s["icon"]
			if ess == null:
				locked = true
				nm = "Empty"
				icon_rect.texture = null
			else:
				nm = ess.display_name
				left = _player.essence_skills.get_cooldown_left(slot_idx)
				total = maxf(0.01, _player.essence_skills.max_cooldowns[slot_idx])
				if icon_rect.texture == null:
					icon_rect.texture = preload("res://assets/sprites/essence_orb.png")
				icon_rect.modulate = ess.orb_color
		elif k == "Q":
			var a := RacialSystem.active()
			locked = a.is_empty()
			nm = Traits.root(GameState.race)["name"] if locked else str(a["label"])
			left = _player.racial.cooldown_left()
			total = maxf(0.01, _player.racial.cooldown_total())
		else:
			var sk: Dictionary = _skills[k]
			nm = str(sk["name"])
			left = _cd[k]
			total = float(sk["cd"])
		(s["name"] as Label).text = nm
		(s["cd"] as Label).text = "locked" if locked else ("%d" % ceili(left) if left > 0.0 else "")
		var shade: ColorRect = s["shade"]
		shade.size.y = (SLOT - 4) * (1.0 if locked else clampf(left / total, 0.0, 1.0))
		(s["panel"] as Panel).modulate = Color(1, 1, 1, 0.45 if locked else 1.0)
		var ready := left <= 0.0 and not locked
		(s["key"] as Label).modulate = Color(1, 1, 1, 1.0 if ready else 0.5)
		var sb := (s["panel"] as Panel).get_theme_stylebox("panel") as StyleBoxFlat
		sb.border_color = Color("ffe28a") if ready else Color("6b5a3a")
