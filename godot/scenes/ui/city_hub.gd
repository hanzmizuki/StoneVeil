class_name CityHub
extends Control
## Raphdonia City Hub UI (Dungeon & Stone: Surviving the Game as a Barbarian).
## High-stakes progression: Month, Living Tax, Essence Slots & Soul Strain, Bestiary Meta-Progression.

const BG_COLOR := Color("0b0d14")
const PANEL_BG := Color("121826")
const BORDER_GOLD := Color("ffe28a")
const BORDER_NORMAL := Color("2a3b5c")
const TEXT_LIGHT := Color("e6ecf8")
const TEXT_MUTED := Color("9aa6bd")

var _title: Label
var _stats_label: Label
var _slots_label: Label
var _strain_label: Label
var _bestiary_label: Label
var _btn_container: VBoxContainer
var _bankruptcy_panel: Panel
var _bestiary_list_panel: Panel


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_refresh()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = BG_COLOR
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var main_panel := Panel.new()
	main_panel.position = Vector2(240, 40)
	main_panel.size = Vector2(800, 640)
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_BG
	sb.border_color = BORDER_GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	main_panel.add_theme_stylebox_override("panel", sb)
	add_child(main_panel)

	_title = Label.new()
	_title.text = "RAPHDONIA — CITY OF SURVIVORS"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.position = Vector2(0, 24)
	_title.size = Vector2(800, 36)
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", BORDER_GOLD)
	main_panel.add_child(_title)

	_stats_label = Label.new()
	_stats_label.position = Vector2(40, 75)
	_stats_label.size = Vector2(720, 40)
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_label.add_theme_font_size_override("font_size", 18)
	_stats_label.add_theme_color_override("font_color", TEXT_LIGHT)
	main_panel.add_child(_stats_label)

	var div1 := ColorRect.new()
	div1.position = Vector2(40, 125)
	div1.size = Vector2(720, 2)
	div1.color = BORDER_NORMAL
	main_panel.add_child(div1)

	_slots_label = Label.new()
	_slots_label.position = Vector2(40, 140)
	_slots_label.size = Vector2(720, 60)
	_slots_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slots_label.add_theme_font_size_override("font_size", 15)
	_slots_label.add_theme_color_override("font_color", TEXT_LIGHT)
	main_panel.add_child(_slots_label)

	_strain_label = Label.new()
	_strain_label.position = Vector2(40, 205)
	_strain_label.size = Vector2(720, 30)
	_strain_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_strain_label.add_theme_font_size_override("font_size", 15)
	_strain_label.add_theme_color_override("font_color", Color("ff6b6b"))
	main_panel.add_child(_strain_label)

	_bestiary_label = Label.new()
	_bestiary_label.position = Vector2(40, 240)
	_bestiary_label.size = Vector2(720, 25)
	_bestiary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bestiary_label.add_theme_font_size_override("font_size", 14)
	_bestiary_label.add_theme_color_override("font_color", Color("7dffb2"))
	main_panel.add_child(_bestiary_label)

	var div2 := ColorRect.new()
	div2.position = Vector2(40, 275)
	div2.size = Vector2(720, 2)
	div2.color = BORDER_NORMAL
	main_panel.add_child(div2)

	_btn_container = VBoxContainer.new()
	_btn_container.position = Vector2(180, 295)
	_btn_container.size = Vector2(440, 310)
	_btn_container.add_theme_constant_override("separation", 10)
	main_panel.add_child(_btn_container)

	_build_bankruptcy_panel()
	_build_bestiary_modal()


func _refresh() -> void:
	var tax := GameState.get_monthly_tax()
	_stats_label.text = "Month %d    HP %d/%d    Magic Stones (Gold): %d    Living Tax: %dg" % [
		GameState.month, GameState.hp, GameState.max_hp, GameState.gold, tax
	]

	# Slots string
	var slot_texts: Array[String] = []
	for i in range(3):
		var ess_id: Variant = GameState.equipped_essences[i] if i < GameState.equipped_essences.size() else null
		if ess_id == null or str(ess_id) == "":
			slot_texts.append("Slot %d: [Empty]" % (i + 1))
		else:
			var res: EssenceData = GameState.get_essence_resource(ess_id)
			if res != null:
				slot_texts.append("Slot %d: %s (%s Aura)" % [i + 1, res.display_name, res.synergy_tag])
			else:
				slot_texts.append("Slot %d: %s" % [i + 1, str(ess_id).capitalize()])
	_slots_label.text = "Equipped Monster Essences:\n" + "   |   ".join(slot_texts)

	# Soul Strain
	if GameState.soul_strain_level > 0:
		_strain_label.visible = true
		_strain_label.text = "Soul Strain Level %d! (-%d%% Healing, +%d%% Skill Cooldowns)" % [
			GameState.soul_strain_level,
			roundi(GameState.get_soul_strain_healing_penalty() * 100),
			roundi(GameState.get_soul_strain_cooldown_penalty() * 100)
		]
	else:
		_strain_label.visible = true
		_strain_label.text = "Soul Strain: None (Essence tags harmonious)"
		_strain_label.add_theme_color_override("font_color", Color("9aa6bd"))

	# Bestiary discovered count
	var disc_count := 0
	for id: String in GameState.ESSENCE_PATHS:
		if GameState.is_essence_discovered(id):
			disc_count += 1
	_bestiary_label.text = "Blind Bestiary: %d / 6 Monster Essences Unlocked" % disc_count

	# Buttons
	for c in _btn_container.get_children():
		c.queue_free()

	# 1. Pay Monthly Living Tax
	var can_pay := GameState.gold >= tax
	var pay_btn := _make_btn("Pay Monthly Living Tax (%d Gold)" % tax, _on_pay_tax, can_pay)
	_btn_container.add_child(pay_btn)

	# 2. Patch Wounds (+30 HP for 25g)
	var can_heal := GameState.gold >= 25 and GameState.hp < GameState.max_hp
	var heal_btn := _make_btn("Patch Wounds (+30 HP for 25g)", _on_patch_wounds, can_heal)
	_btn_container.add_child(heal_btn)

	# 3. Refined Torch Oil (+15% Light Radius for 40g)
	var can_torch := GameState.gold >= 40 and GameState.torch_radius_mult < 2.5
	var torch_btn := _make_btn("Refined Torch Oil (+15%% Radius for 40g)", _on_upgrade_torch, can_torch)
	_btn_container.add_child(torch_btn)

	# 4. View Bestiary
	var best_btn := _make_btn("Inspect Bestiary & Soul Runes", _open_bestiary_modal, true)
	_btn_container.add_child(best_btn)

	# 5. Enter Labyrinth
	var enter_btn := _make_btn("Enter Labyrinth", _on_enter_labyrinth, true)
	enter_btn.add_theme_color_override("font_color", Color("7dffb2"))
	_btn_container.add_child(enter_btn)


func _make_btn(text: String, on_press: Callable, enabled := true) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = not enabled
	b.custom_minimum_size = Vector2(440, 48)
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(on_press)
	return b


func _on_pay_tax() -> void:
	var tax := GameState.get_monthly_tax()
	if GameState.gold < tax:
		_show_bankruptcy()
		return
	GameState.gold -= tax
	GameState.month += 1
	GameState.expeditions_left = HubData.EXPEDITIONS_PER_MONTH
	GameState.save()
	AudioManager.play("tax_paid")
	_refresh()


func _on_patch_wounds() -> void:
	if GameState.gold < 25 or GameState.hp >= GameState.max_hp:
		return
	GameState.gold -= 25
	var heal_amt := maxi(1, roundi(30.0 * (1.0 - GameState.get_soul_strain_healing_penalty())))
	GameState.hp = mini(GameState.max_hp, GameState.hp + heal_amt)
	GameState.save()
	AudioManager.play("heal")
	_refresh()


func _on_upgrade_torch() -> void:
	if GameState.gold < 40:
		return
	GameState.gold -= 40
	GameState.torch_radius_mult += 0.15
	GameState.torch_radius = roundi(150.0 * GameState.torch_radius_mult)
	GameState.save()
	AudioManager.play("stone_pickup")
	_refresh()


func _on_enter_labyrinth() -> void:
	AudioManager.play("door")
	get_tree().change_scene_to_file("res://scenes/floor.tscn")


# ---------------------------------------------------------------- bankruptcy

func _build_bankruptcy_panel() -> void:
	_bankruptcy_panel = Panel.new()
	_bankruptcy_panel.position = Vector2(340, 180)
	_bankruptcy_panel.size = Vector2(600, 360)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("1a0505")
	sb.border_color = Color("ff4444")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	_bankruptcy_panel.add_theme_stylebox_override("panel", sb)
	_bankruptcy_panel.visible = false
	add_child(_bankruptcy_panel)

	var title := Label.new()
	title.text = "BANKRUPTCY & EXECUTION"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 30)
	title.size = Vector2(600, 40)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("ff5555"))
	_bankruptcy_panel.add_child(title)

	var sub := Label.new()
	sub.text = "You cannot pay the Living Tax.\nThe City Guard executes you on the town square.\n\nYour run ends here. Your Bestiary meta-progression endures."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.position = Vector2(30, 90)
	sub.size = Vector2(540, 120)
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", TEXT_LIGHT)
	_bankruptcy_panel.add_child(sub)

	var reset_btn := Button.new()
	reset_btn.text = "New Barbarian (Reset Run Stats)"
	reset_btn.position = Vector2(150, 260)
	reset_btn.size = Vector2(300, 50)
	reset_btn.add_theme_font_size_override("font_size", 18)
	reset_btn.pressed.connect(_on_new_barbarian)
	_bankruptcy_panel.add_child(reset_btn)


func _show_bankruptcy() -> void:
	_bankruptcy_panel.visible = true
	AudioManager.play("death")


func _on_new_barbarian() -> void:
	# Resets run stats while preserving user://bestiary_save.json
	GameState.reset()
	_bankruptcy_panel.visible = false
	_refresh()


# ---------------------------------------------------------------- bestiary modal

func _build_bestiary_modal() -> void:
	_bestiary_list_panel = Panel.new()
	_bestiary_list_panel.position = Vector2(200, 60)
	_bestiary_list_panel.size = Vector2(880, 600)
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_BG
	sb.border_color = BORDER_GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	_bestiary_list_panel.add_theme_stylebox_override("panel", sb)
	_bestiary_list_panel.visible = false
	add_child(_bestiary_list_panel)

	var title := Label.new()
	title.text = "BLIND BESTIARY & MONSTER ESSENCES"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 20)
	title.size = Vector2(880, 35)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", BORDER_GOLD)
	_bestiary_list_panel.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(40, 70)
	scroll.size = Vector2(800, 460)
	_bestiary_list_panel.add_child(scroll)

	var list_box := VBoxContainer.new()
	list_box.name = "ListBox"
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 10)
	scroll.add_child(list_box)

	var close_btn := Button.new()
	close_btn.text = "Back to Town"
	close_btn.position = Vector2(340, 545)
	close_btn.size = Vector2(200, 40)
	close_btn.pressed.connect(func(): _bestiary_list_panel.visible = false)
	_bestiary_list_panel.add_child(close_btn)


func _open_bestiary_modal() -> void:
	var list_box: VBoxContainer = _bestiary_list_panel.get_node("ScrollContainer/ListBox")
	for c in list_box.get_children():
		c.queue_free()

	for ess_id: String in GameState.ESSENCE_PATHS:
		var card := PanelContainer.new()
		var card_sb := StyleBoxFlat.new()
		card_sb.bg_color = Color(0.08, 0.11, 0.18, 0.9)
		card_sb.set_border_width_all(1)
		card_sb.border_color = BORDER_NORMAL
		card_sb.set_corner_radius_all(6)
		card.add_theme_stylebox_override("panel", card_sb)

		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", 14)
		pad.add_theme_constant_override("margin_right", 14)
		pad.add_theme_constant_override("margin_top", 10)
		pad.add_theme_constant_override("margin_bottom", 10)
		card.add_child(pad)

		var lbl := Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

		var res: EssenceData = GameState.get_essence_resource(ess_id)
		var is_known: bool = GameState.is_essence_discovered(ess_id)
		var kills: int = int(GameState.discovered_monsters.get(ess_id, 0))

		if res == null:
			lbl.text = "Unknown Essence"
		elif is_known:
			lbl.text = "%s [%s Aura] — Kills: %d\nPassive: %s | Active Skill: %s (CD %.1fs)\nConflicts with: %s Aura\n%s" % [
				res.display_name, res.synergy_tag, kills,
				res.passive_type, res.active_skill_id, res.cooldown,
				res.conflict_tag, res.description
			]
			lbl.add_theme_color_override("font_color", TEXT_LIGHT)
		else:
			lbl.text = "%s Orb [%s Aura] — Threat: %s (Kills: %d)\nEffects: Unknown — Absorb in the labyrinth to unveil." % [
				res.get_color_name(), res.synergy_tag,
				"Identified" if kills > 0 else "Unknown Threat", kills
			]
			lbl.add_theme_color_override("font_color", TEXT_MUTED)

		pad.add_child(lbl)
		list_box.add_child(card)

	_bestiary_list_panel.visible = true
