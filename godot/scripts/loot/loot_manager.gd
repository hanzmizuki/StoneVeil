extends Node
## Autoload "LootManager": monster drops you can read and choose to pick up.
##
## - Every Enemy that enters the tree gets its `died` signal connected; on death the drops in
##   data/monsters.gd are rolled and LootItems fly out onto the floor. Gold stays as it was
##   (Enemy adds it to GameState.run_gold).
## - Walk up to an item: the nearest one in PICK_RANGE shows its name, rarity and effect.
##   E (action "interact") picks it up. Walking away leaves it there. Nothing is auto-picked.
## - Potions are used on pickup (refused at full HP). Other items go into GameState.bag, which
##   holds Items.BAG_SIZE slots, so a full bag means choosing what to leave behind.
## - End of a run: escape (run_result with survived) moves the bag into GameState.stash (saved);
##   dying or giving up (Esc to the hub) loses the bag, like run gold.
## No other script needs to call this; it only listens.

const RUN_SCENES := ["floor.tscn", "floor2.tscn"]   # every labyrinth level
const PICK_RANGE := 26.0
const HUD_LAYER := 50              # above the fog layer
const MSG_TIME := 2.2

var _player: Node2D
var _focus: LootItem
var _hud: CanvasLayer
var _bag_label: Label
var _msg_label: Label
var _msg_t := 0.0
var _rng := RandomNumberGenerator.new()
var _in_run := false                   # a cave scene was entered and no run_result has been shown yet


func _ready() -> void:
	_rng.randomize()
	if not InputMap.has_action("interact"):
		InputMap.add_action("interact")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_F       # F = pick up / interact (E is a skill)
		InputMap.action_add_event("interact", ev)
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(n: Node) -> void:
	if n is Enemy:
		var e := n as Enemy
		if not e.died.is_connected(_on_enemy_died):
			e.died.connect(_on_enemy_died)
	elif n is Player:
		_player = n
	elif n.get_parent() == get_tree().root:
		_on_scene(n)


## Scene changes decide what happens to the bag.
func _on_scene(scene: Node) -> void:
	var path := scene.scene_file_path
	if path.get_file() in RUN_SCENES or path.ends_with("hub.tscn"):
		_add_bag_window(scene, path.ends_with("hub.tscn"))
	if path.get_file() in RUN_SCENES:
		_in_run = true
		_build_hud(scene)                  # the bag keeps what you packed in town (Tab)
	elif path.ends_with("run_result.tscn"):
		_in_run = false
		if bool(GameState.last_run.get("survived", false)):
			for id in GameState.bag:
				GameState.stash[id] = int(GameState.stash.get(id, 0)) + int(GameState.bag[id])
			GameState.last_run["items_kept"] = GameState.bag.duplicate()
		else:
			GameState.last_run["items_lost"] = GameState.bag.duplicate()
		GameState.bag = {}
		GameState.save()
	elif path.ends_with("hub.tscn") and _in_run:
		_in_run = false                    # straight from the cave to town = gave up with Esc: the labyrinth keeps the bag
		GameState.bag = {}
		GameState.save()


func _on_enemy_died(e: Enemy) -> void:
	var data: Dictionary = MonsterData.MONSTERS.get(e.id, {})
	var drops: Array = []
	for d: Dictionary in data.get("drops", []):
		if _rng.randf() < float(d["chance"]):
			drops.append([str(d["id"]), _rng.randi_range(int(d["count"][0]), int(d["count"][1]))])
	if _rng.randf() < float(data.get("essence_chance", 0.0)):
		drops.append(["essence_orb", 1])
	var parent := e.get_parent()
	var should_drop_essence: bool = _rng.randf() < float(data.get("essence_chance", 0.0)) or bool(data.get("boss", false))
	if should_drop_essence and parent != null:
		var ess_res: EssenceData = GameState.get_essence_resource(e.id)
		if ess_res != null:
			var pickup: EssencePickup = preload("res://scenes/pickups/essence_pickup.tscn").instantiate() as EssencePickup
			pickup.set_essence(ess_res)
			pickup.position = e.position + Vector2(0, -6)
			parent.add_child(pickup)
	for i in drops.size():
		var item := LootItem.new()
		item.id = drops[i][0]
		item.count = drops[i][1]
		item.position = e.position
		parent.add_child(item)
		var ang := _rng.randf_range(0.0, TAU) if drops.size() == 1 else TAU * i / drops.size() + _rng.randf_range(-0.4, 0.4)
		item.pop_to(e.position + Vector2.from_angle(ang) * _rng.randf_range(12.0, 20.0))


func _process(delta: float) -> void:
	if _msg_t > 0.0:
		_msg_t -= delta
		if _msg_label != null:
			_msg_label.modulate.a = clampf(_msg_t / 0.5, 0.0, 1.0)
	if _player == null or not is_instance_valid(_player):
		_set_focus(null)
		return
	var best: LootItem = null
	var best_d := PICK_RANGE
	for n in get_tree().get_nodes_in_group("loot_items"):
		var it := n as LootItem
		var d := it.global_position.distance_to(_player.global_position)
		if d < best_d:
			best_d = d
			best = it
	_set_focus(best)
	_update_bag_label()


func _set_focus(it: LootItem) -> void:
	if _focus == it:
		return
	if _focus != null and is_instance_valid(_focus):
		_focus.focused = false
	_focus = it
	if _focus != null:
		_focus.focused = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and _focus != null and is_instance_valid(_focus):
		pick_up(_focus)
		get_viewport().set_input_as_handled()


## Try to take an item. Returns true when it left the floor.
func pick_up(it: LootItem) -> bool:
	var item := Items.get_item(it.id)
	var name := str(item.get("name", it.id))
	if item.get("kind", "") == "potion":
		if GameState.hp >= GameState.max_hp:
			_say("Full HP. Leave the %s for later." % name)
			return false
		var heal := int(item.get("heal", 0)) * it.count
		GameState.hp = mini(GameState.max_hp, GameState.hp + heal)
		AudioManager.play("potion", -3.0)
		_say("+%d HP" % heal)
	else:
		var need := int(item.get("weight", 1)) * it.count
		var used := Items.bag_used(GameState.bag)
		if used + need > Items.BAG_SIZE:
			AudioManager.play("bag_full", -4.0)
			_say("Bag full (%d/%d). Leave something behind." % [used, Items.BAG_SIZE])
			return false
		GameState.bag[it.id] = int(GameState.bag.get(it.id, 0)) + it.count
		AudioManager.play("essence_pickup" if item.get("kind", "") == "essence" else "item_pickup", -3.0)
		_say("Took %s%s" % [name, " x%d" % it.count if it.count > 1 else ""])
	if _focus == it:
		_focus = null
	it.queue_free()
	return true


## Tab opens the bag: Pack / Unpack in town, Use / Drop in the cave (scripts/ui/bag_panel.gd).
func _add_bag_window(scene: Node, town: bool) -> void:
	var layer := CanvasLayer.new()
	layer.layer = HUD_LAYER + 5
	scene.add_child(layer)
	var bag := BagPanel.new()
	bag.in_town = town
	layer.add_child(bag)


func _build_hud(scene: Node) -> void:
	_hud = CanvasLayer.new()
	_hud.layer = HUD_LAYER
	scene.add_child(_hud)
	_bag_label = _make_label(Vector2(16, 676), Color("e8dcc0"))
	_msg_label = _make_label(Vector2(16, 646), Color("ffe28a"))
	_msg_label.modulate.a = 0.0


func _make_label(pos: Vector2, color: Color) -> Label:
	var l := Label.new()
	l.position = pos
	var ls := LabelSettings.new()
	ls.font_size = 18
	ls.font_color = color
	ls.outline_size = 6
	ls.outline_color = Color(0, 0, 0, 0.85)
	l.label_settings = ls
	_hud.add_child(l)
	return l


func _update_bag_label() -> void:
	if _bag_label == null or not is_instance_valid(_bag_label):
		return
	var parts: Array[String] = []
	for id in GameState.bag:
		var n := int(GameState.bag[id])
		parts.append(str(Items.get_item(id).get("name", id)) + (" x%d" % n if n > 1 else ""))
	_bag_label.text = "Bag (Tab) %d/%d   %s" % [Items.bag_used(GameState.bag), Items.BAG_SIZE, "  ·  ".join(parts) if parts else "empty"]


func _say(text: String) -> void:
	if _msg_label == null or not is_instance_valid(_msg_label):
		return
	_msg_label.text = text
	_msg_label.modulate.a = 1.0
	_msg_t = MSG_TIME
