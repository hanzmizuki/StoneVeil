class_name TradeData
extends RefCounted
## The Trading Post (content only, team rule 2). The Trader BUYS monster materials from your stash for gold
## (a supply shelf is wired but empty, see BUY_STOCK). Prices live here so balancing never touches game logic.
##
## Why it exists: materials (goblin ears, orc tusks, pelts) used to pile up with nowhere to go. A run earns about
## 114 gold against a tax that doubles every month, so selling a run's drops (about 60 g) is a real choice:
## spend the materials on camp upgrades, or turn them into tax money.
##
## SELL_PRICE   gold per item when you sell from the stash. Essence Orbs are NOT sold: the Altar needs them.
## BUY_STOCK    things the Trader sells. EMPTY on purpose: nothing carries stash items into the cave yet (potions only work
##               when picked up off the cave floor), so a shelf would sell things the player can never use. Add entries
##               here once a "bring supplies into the run" feature exists; GameState.buy_supply() is already wired.

const SELL_PRICE := {
	"goblin_ear": 6,
	"orc_tusk": 25,
	"wolf_pelt": 35,
	"shadow_claw": 30,
	"behemoth_horn": 150,
}

const BUY_STOCK := {}

## The shelf (buy side). Every expedition the Trader rolls SHOP_SLOTS different items from this pool:
## weight = how often it shows up (relative), price in gold, qty = how many are on the shelf [min, max].
const SHOP_SLOTS := 4
const SHOP_POOL := {
	"healing_potion": {"price": 25, "weight": 40, "qty": [2, 3]},
	"healing_herb": {"price": 10, "weight": 30, "qty": [2, 4]},
	"swift_tonic": {"price": 30, "weight": 25, "qty": [1, 2]},
	"iron_draught": {"price": 35, "weight": 25, "qty": [1, 2]},
	"essence_orb": {"price": 120, "weight": 6, "qty": [1, 1]},
}


static func shop_price(id: String) -> int:
	return int(SHOP_POOL.get(id, {}).get("price", 0))

const SELL_ALL_BUTTON := true   # show a "Sell all materials" row


static func sell_price(id: String) -> int:
	return int(SELL_PRICE.get(id, 0))


static func can_sell(id: String) -> bool:
	return SELL_PRICE.has(id)


## How much gold your whole sellable stash is worth right now.
static func stash_value(stash: Dictionary) -> int:
	var total := 0
	for id in stash:
		total += sell_price(str(id)) * int(stash[id])
	return total
