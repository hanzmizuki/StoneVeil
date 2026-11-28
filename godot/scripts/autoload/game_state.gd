extends Node
## Single global state (autoload "GameState"). Everything mutable about a run lives here.

const SAVE_PATH := "user://stoneveil_save_v1.json"
const BESTIARY_PATH := "user://bestiary_save.json"

const ESSENCE_PATHS := {
	"goblin": "res://resources/essences/goblin_scout.tres",
	"stone_golem": "res://resources/essences/stone_golem.tres",
	"werewolf": "res://resources/essences/blood_wolf.tres",
	"orc": "res://resources/essences/cave_troll.tres",
	"shadow_stalker": "res://resources/essences/shadow_stalker.tres",
	"shadow_behemoth": "res://resources/essences/labyrinth_minotaur.tres",
}

# Persistent Meta-Progression (saved to user://bestiary_save.json across permadeath)
var discovered_monsters: Dictionary = {}   # monster_id -> kill_count
var discovered_essences: Dictionary = {}   # essence_id -> bool

# Per-Run State (resets on death/bankruptcy)
var month := 1
var gold := 20
var hp := 100
var max_hp := 100
var torch_radius := 150
var torch_radius_mult: float = 1.0
var equipped_essences: Array = [null, null, null]  # max 3 slots
var soul_strain_level: int = 0
var floors_cleared := 0
var next_level := 1        # which labyrinth the Cave Mouth sends you to (1 or 2; not saved). Level 2 unlocks after floors_cleared >= 1
var race := "human"         # chosen on the race-select screen, see data/races.gd
var trait_levels := {}      # trait id -> level (0-3), bought in the Hub, see data/traits.gd
var base_max_hp := 100      # race HP before trait bonuses; max_hp = base_max_hp + trait max_hp
var run_gold := 0           # gold picked up on the current expedition (lost if the player dies)
var last_run := {}          # result of the last expedition for the result screen (not saved)
var bag := {}               # items picked up on the current expedition, id -> count (lost if the player dies)
var stash := {}             # items kept from escaped expeditions, id -> count (saved), see data/items.gd
var shop_stock := {}        # Trading Post shelf: id -> how many are left (saved); rolled again every expedition
var shop_key := ""          # which expedition the shelf was rolled for ("month-tripsleft")
var teammate := ""          # who comes into the cave with you ("" = going alone), chosen at the Cave Mouth, see data/teammates.gd
var expeditions_left := 3  # trips into the cave left this month (saved); at 0 the tax is due, see data/hub.gd
var muted := false
var game_over_reason := ""  # not saved; passed to the GameOver scene

var current_hp: float:
	get: return float(hp)
	set(v): hp = roundi(v)


func _ready() -> void:
	load_bestiary()


func tax() -> int:
	return 50 * int(pow(2, month - 1))


func get_monthly_tax() -> int:
	return tax()


# ---------------------------------------------------------------- bestiary meta-progression

func save_bestiary() -> void:
	var data := {
		"discovered_monsters": discovered_monsters,
		"discovered_essences": discovered_essences,
	}
	var f := FileAccess.open(BESTIARY_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))


func load_bestiary() -> void:
	if not FileAccess.file_exists(BESTIARY_PATH):
		return
	var f := FileAccess.open(BESTIARY_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		var d: Dictionary = parsed
		discovered_monsters = d.get("discovered_monsters", {})
		discovered_essences = d.get("discovered_essences", {})


func record_monster_kill(monster_id: String) -> void:
	discovered_monsters[monster_id] = int(discovered_monsters.get(monster_id, 0)) + 1
	save_bestiary()


func is_monster_discovered(monster_id: String) -> bool:
	return int(discovered_monsters.get(monster_id, 0)) > 0


func discover_essence(essence_id: String) -> void:
	discovered_essences[essence_id] = true
	save_bestiary()


func is_essence_discovered(essence_id: String) -> bool:
	return bool(discovered_essences.get(essence_id, false))


func get_monster_display_name(monster_id: String) -> String:
	if is_monster_discovered(monster_id):
		if MonsterData.MONSTERS.has(monster_id):
			return str(MonsterData.MONSTERS[monster_id].get("name", monster_id))
		return monster_id.capitalize()
	return "Unknown Threat"


# ---------------------------------------------------------------- essence & soul strain

func get_essence_resource(essence_id_or_res: Variant) -> EssenceData:
	if essence_id_or_res is EssenceData:
		return essence_id_or_res as EssenceData
	var id_str := str(essence_id_or_res)
	if ESSENCE_PATHS.has(id_str):
		var path: String = ESSENCE_PATHS[id_str]
		if ResourceLoader.exists(path):
			return load(path) as EssenceData
	return null


func can_equip_essence() -> bool:
	for slot in equipped_essences:
		if slot == null or str(slot) == "":
			return true
	return equipped_essences.size() < 3


func equip_essence(essence: EssenceData) -> bool:
	if not can_equip_essence():
		return false
	# Soul Strain check:
	# "Absorbing an Essence whose conflict_tag matches any already-equipped Essence's synergy_tag increments soul_strain_level += 1"
	for slot in equipped_essences:
		if slot != null and str(slot) != "":
			var existing := get_essence_resource(slot)
			if existing != null:
				if existing.synergy_tag == essence.conflict_tag or existing.conflict_tag == essence.synergy_tag:
					soul_strain_level += 1
	var placed := false
	for i in range(equipped_essences.size()):
		if equipped_essences[i] == null or str(equipped_essences[i]) == "":
			equipped_essences[i] = essence.id
			placed = true
			break
	if not placed and equipped_essences.size() < 3:
		equipped_essences.append(essence.id)
	discover_essence(essence.id)
	_apply_essence_passives()
	save()
	return true


func get_soul_strain_healing_penalty() -> float:
	return float(soul_strain_level) * 0.25


func get_soul_strain_cooldown_penalty() -> float:
	return float(soul_strain_level) * 0.15


func get_essence_passive(p_type: String, default_val: float = 0.0) -> float:
	var total := default_val
	for slot in equipped_essences:
		if slot != null and str(slot) != "":
			var res := get_essence_resource(slot)
			if res != null and res.passive_type == p_type:
				total += res.passive_value
	return total


func _apply_essence_passives() -> void:
	# Update max HP if any essence adds max HP
	var bonus_hp := int(get_essence_passive("max_hp", 0.0))
	var race_base := int(Races.get_race(race).get("hp", 100))
	var trait_bonus := 0
	for t_id in trait_levels:
		if t_id == "tat_vitality":
			trait_bonus += trait_levels[t_id] * 20
	max_hp = race_base + trait_bonus + bonus_hp
	hp = mini(hp, max_hp)



func reset() -> void:
	month = 1
	gold = 20
	hp = 100
	max_hp = 100
	torch_radius = 150
	torch_radius_mult = 1.0
	equipped_essences = [null, null, null]
	soul_strain_level = 0
	floors_cleared = 0
	race = "human"
	trait_levels = {}
	base_max_hp = 100
	run_gold = 0
	bag = {}
	stash = {}
	shop_stock = {}
	shop_key = ""
	expeditions_left = HubData.EXPEDITIONS_PER_MONTH
	teammate = ""
	save()


## Start a fresh game as this race: its HP becomes the starting and maximum HP.
func start_as(race_id: String) -> void:
	reset()
	race = race_id
	PlayerVisual.character = race_id
	base_max_hp = int(Races.get_race(race_id)["hp"])
	max_hp = base_max_hp
	hp = max_hp
	save()


func trait_level(id: String) -> int:
	return int(trait_levels.get(id, 0))


## Buy the next level of a trait. Returns "" on success, otherwise the reason it failed.
func buy_trait(id: String) -> String:
	var cost := Traits.next_cost(race, id, trait_level(id))
	if cost < 0:
		return "Already at maximum."
	var need := Traits.requirement(race, id)          # trait tree: learn the tier before it first
	if not need.is_empty() and trait_level(need["id"]) <= 0:
		return "Learn %s first." % need["name"]
	if gold < cost:
		return "Not enough gold (%d needed)." % cost
	gold -= cost
	trait_levels[id] = trait_level(id) + 1
	RacialSystem.apply_to_state()      # recalculates max HP (and keeps the HP gained)
	save()
	return ""


## Trading Post: sell `count` of a material from the stash for gold. Returns gold earned (0 = nothing sold).
func sell_item(id: String, count := 1) -> int:
	var have := int(stash.get(id, 0))
	if not TradeData.can_sell(id) or have <= 0 or count <= 0:
		return 0
	var n := mini(count, have)
	var earned := TradeData.sell_price(id) * n
	stash[id] = have - n
	if int(stash[id]) <= 0:
		stash.erase(id)
	gold += earned
	save()
	return earned


## Sell every sellable material at once. Essence Orbs and anything without a price are kept.
func sell_all() -> int:
	var total := 0
	for id in stash.keys():
		if TradeData.can_sell(str(id)):
			total += sell_item(str(id), int(stash[id]))
	return total


## Trading Post: buy one supply (see TradeData.BUY_STOCK) into the stash. Returns "" on success, else why not.
func buy_supply(id: String) -> String:
	if not TradeData.BUY_STOCK.has(id):
		return "Not for sale."
	var price := int(TradeData.BUY_STOCK[id])
	if gold < price:
		return "Not enough gold (%d needed)." % price
	gold -= price
	stash[id] = int(stash.get(id, 0)) + 1
	save()
	return ""


## Today's Trading Post shelf. A new one is rolled whenever the expedition count changes (every trip, every month).
func shop_today() -> Dictionary:
	var key := "%d-%d" % [month, expeditions_left]
	if key != shop_key:
		shop_key = key
		shop_stock = {}
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var pool: Array = TradeData.SHOP_POOL.keys()
		for i in mini(TradeData.SHOP_SLOTS, pool.size()):
			var total := 0
			for id in pool:
				total += int(TradeData.SHOP_POOL[id]["weight"])
			var roll := rng.randi_range(1, total)
			for id in pool:
				roll -= int(TradeData.SHOP_POOL[id]["weight"])
				if roll <= 0:
					var q: Array = TradeData.SHOP_POOL[id]["qty"]
					shop_stock[id] = rng.randi_range(int(q[0]), int(q[1]))
					pool.erase(id)
					break
		save()
	return shop_stock


## Buy one from today's shelf into the stash. Returns "" on success, otherwise why not.
func buy_from_shop(id: String) -> String:
	var left := int(shop_today().get(id, 0))
	if left <= 0:
		return "Sold out."
	var price := TradeData.shop_price(id)
	if gold < price:
		return "Not enough gold (%d needed)." % price
	gold -= price
	shop_stock[id] = left - 1
	stash[id] = int(stash.get(id, 0)) + 1
	save()
	return ""


## Move one item between the stash and the bag (town only). Returns "" on success.
func pack(id: String) -> String:
	if int(stash.get(id, 0)) <= 0:
		return ""
	var w := int(Items.get_item(id).get("weight", 1))
	if Items.bag_used(bag) + w > Items.BAG_SIZE:
		return "Bag full (%d/%d)." % [Items.bag_used(bag), Items.BAG_SIZE]
	stash[id] = int(stash[id]) - 1
	if int(stash[id]) <= 0:
		stash.erase(id)
	bag[id] = int(bag.get(id, 0)) + 1
	save()
	return ""


func unpack(id: String) -> void:
	if int(bag.get(id, 0)) <= 0:
		return
	bag[id] = int(bag[id]) - 1
	if int(bag[id]) <= 0:
		bag.erase(id)
	stash[id] = int(stash.get(id, 0)) + 1
	save()


static func _int_dict(v: Variant) -> Dictionary:
	var out := {}
	if typeof(v) == TYPE_DICTIONARY:
		for k in v:
			out[str(k)] = int(v[k])
	return out


## Tax day: the month's last expedition is used up. Pay now or the collector comes.
func tax_is_due() -> bool:
	return expeditions_left <= 0


## With no expeditions left you cannot earn more gold, so arriving short of the tax is already Game Over.
func collector_waiting() -> bool:
	return tax_is_due() and gold < tax()


## Pay the tax. Returns "" on success (month +1, expeditions back to full), otherwise why it failed.
func pay_tax() -> String:
	if not tax_is_due():
		return "The collector comes after your last expedition (%d left)." % expeditions_left
	if gold < tax():
		return "You owe %d gold." % tax()
	gold -= tax()
	month += 1
	expeditions_left = HubData.EXPEDITIONS_PER_MONTH
	save()
	return ""


## Walking into the cave uses one expedition, counted on entry (escaping, dying and giving up all count).
## Returns false when the Cave Mouth is locked.
func use_expedition() -> bool:
	if expeditions_left <= 0:
		return false
	expeditions_left -= 1
	save()
	return true


func save() -> void:
	var data := {
		"month": month, "gold": gold, "hp": hp, "max_hp": max_hp,
		"torch_radius": torch_radius, "torch_radius_mult": torch_radius_mult, "equipped_essences": equipped_essences, "soul_strain_level": soul_strain_level,
		"floors_cleared": floors_cleared, "race": race,
		"trait_levels": trait_levels, "base_max_hp": base_max_hp, "stash": stash,
		"expeditions_left": expeditions_left, "bag": bag, "shop_stock": shop_stock, "shop_key": shop_key,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func load_save() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = parsed
	month = int(d.get("month", month))
	gold = int(d.get("gold", gold))
	hp = int(d.get("hp", hp))
	max_hp = int(d.get("max_hp", max_hp))
	torch_radius = int(d.get("torch_radius", torch_radius))
	equipped_essences = d.get("equipped_essences", equipped_essences)
	floors_cleared = int(d.get("floors_cleared", floors_cleared))
	race = str(d.get("race", race))   # old saves without a race stay human
	var tl: Variant = d.get("trait_levels", {})
	trait_levels = tl if typeof(tl) == TYPE_DICTIONARY else {}
	base_max_hp = int(d.get("base_max_hp", int(Races.get_race(race)["hp"])))
	var st: Variant = d.get("stash", {})
	stash = {}
	if typeof(st) == TYPE_DICTIONARY:
		for k in st:
			stash[str(k)] = int(st[k])   # JSON numbers come back as floats
	bag = _int_dict(d.get("bag", {}))                 # what you packed in town (Tab) and carry into the cave
	shop_stock = _int_dict(d.get("shop_stock", {}))
	shop_key = str(d.get("shop_key", ""))
	# old saves have no counter: they start a fresh month
	expeditions_left = clampi(int(d.get("expeditions_left", HubData.EXPEDITIONS_PER_MONTH)), 0, HubData.EXPEDITIONS_PER_MONTH)
	PlayerVisual.character = race
	return true
