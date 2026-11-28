class_name LootItem
extends Node2D
## One dropped item lying on the floor (data/items.gd). It glows in its rarity colour and bobs.
## When LootManager marks it as `focused` (the player is close and it is the nearest), it shows a
## label with the name, rarity and what it does. It is only picked up when the player presses E.
## In group "fogged", so the fog hides it outside the torch, and "loot_items" for LootManager.

const LABEL_SCALE := 0.5          # 16 px font at 0.5 = 16 screen px under the 2x camera

var id := "goblin_ear"
var count := 1
var focused := false:
	set(v):
		focused = v
		if _label != null:
			_label.visible = v
		queue_redraw()

var _t := 0.0
var _label: Label


func _ready() -> void:
	add_to_group("loot_items")
	add_to_group("fogged")
	z_index = 1
	var item := Items.get_item(id)
	_label = Label.new()
	_label.visible = false
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.scale = Vector2(LABEL_SCALE, LABEL_SCALE)
	var ls := LabelSettings.new()
	ls.font_size = 16
	ls.font_color = Items.RARITY_COLORS.get(item.get("rarity", "common"), Color.WHITE)
	ls.outline_size = 6
	ls.outline_color = Color(0, 0, 0, 0.9)
	_label.label_settings = ls
	var verb := "eat" if item.get("kind", "") == "potion" else "pick up"
	var name_line := str(item.get("name", id)) + (" x%d" % count if count > 1 else "")
	_label.text = "%s  (%s)\n%s\n[%s] %s" % [name_line, item.get("rarity", ""), item.get("desc", ""), Keys.label(KEY_F), verb]
	add_child(_label)
	await get_tree().process_frame               # size is known after one frame
	# above the player's head (the player stands on the item to read it; characters are ~50 px tall)
	_label.position = Vector2(-_label.size.x * LABEL_SCALE / 2.0, -58.0 - _label.size.y * LABEL_SCALE)


## Fly out of a dead monster to `to`, then land.
func pop_to(to: Vector2) -> void:
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "position:x", to.x, 0.35)
	tw.tween_property(self, "position:y", to.y, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var item := Items.get_item(id)
	var rc: Color = Items.RARITY_COLORS.get(item.get("rarity", "common"), Color.WHITE)
	var c: Color = item.get("color", Color.WHITE)
	var bob := sin(_t * 3.0) * 1.5
	# glow on the floor (stays still) + ring, brighter when focused
	draw_circle(Vector2(0, 3), 9.0, Color(rc, 0.16 + 0.06 * sin(_t * 4.0) + (0.15 if focused else 0.0)))
	draw_arc(Vector2(0, 3), 7.0, 0.0, TAU, 20, Color(rc, 0.8 if focused else 0.45), 1.0)
	draw_set_transform(Vector2(0, bob - 2.0))
	match id:
		"goblin_ear":
			draw_colored_polygon(PackedVector2Array([Vector2(-5, 2), Vector2(-1, -4), Vector2(6, -6), Vector2(3, 0), Vector2(-2, 3)]), c)
			draw_polyline(PackedVector2Array([Vector2(-3, 1), Vector2(4, -4)]), c.darkened(0.4), 1.0)
		"orc_tusk":
			draw_colored_polygon(PackedVector2Array([Vector2(-5, 3), Vector2(-2, -1), Vector2(3, -5), Vector2(6, -6), Vector2(2, 0), Vector2(-3, 4)]), c)
		"shadow_claw":
			for k in 3:   # three curved purple talons
				var o := Vector2(-3 + k * 3, 0)
				draw_colored_polygon(PackedVector2Array([o + Vector2(-1, 4), o + Vector2(1, 4), o + Vector2(2, -2), o + Vector2(0, -5)]), c)
			draw_circle(Vector2(0, 4), 2.5, Color(c, 0.35))
		"behemoth_horn":
			draw_colored_polygon(PackedVector2Array([Vector2(-6, 4), Vector2(-3, -1), Vector2(2, -5), Vector2(7, -7), Vector2(3, -1), Vector2(-2, 5)]), c)
			draw_polyline(PackedVector2Array([Vector2(-4, 3), Vector2(1, -2), Vector2(6, -6)]), Color("ff5533"), 1.0)   # ember vein
		"wolf_pelt":
			draw_circle(Vector2(0, 0), 4.5, c)
			draw_circle(Vector2(-4, -2), 2.5, c)
			draw_circle(Vector2(4, -2), 2.5, c)
			draw_circle(Vector2(0, 0), 2.0, c.lightened(0.25))
		"healing_herb":
			draw_colored_polygon(PackedVector2Array([Vector2(0, 3), Vector2(-5, -2), Vector2(-1, -1)]), c)
			draw_colored_polygon(PackedVector2Array([Vector2(0, 3), Vector2(5, -3), Vector2(1, -1)]), c)
			draw_circle(Vector2(0, -3), 1.6, Color("e0445a"))
		"essence_orb":
			draw_circle(Vector2.ZERO, 5.0 + 0.8 * sin(_t * 5.0), Color(c, 0.45))
			draw_circle(Vector2.ZERO, 3.5, c)
			draw_circle(Vector2(-1, -1), 1.3, Color.WHITE)
		_:
			draw_circle(Vector2.ZERO, 4.0, c)
	draw_set_transform(Vector2.ZERO)
