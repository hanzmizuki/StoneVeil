class_name HubData
extends RefCounted
## Hub (Raphdonia) numbers. Content only (team rule 2): balance by editing this file.
## Design: docs/design/hub.md. A month is EXPEDITIONS_PER_MONTH trips into the cave; after the last one the
## Cave Mouth locks and the tax is due. Arriving with less gold than the tax brings the collector (Game Over).

const EXPEDITIONS_PER_MONTH := 3    # safe range 2-4
const HEAL_COST := 10
const HEAL_AMOUNT := 25
const TORCH_COST := 40
const TORCH_STEP := 30
const TORCH_MAX := 390              # keep (TORCH_MAX - 150) % TORCH_STEP == 0
const REVIVE_FRACTION := 0.5        # HP restored to at least this share of max after dying
