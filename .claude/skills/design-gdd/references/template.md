# Phase 3: GDD skeleton

Which sections to scaffold (jam tier):

- **Always:** Summary, Overview, Detailed Design (Core Rules, States and Transitions, Interactions),
  Edge Cases, Dependencies, Tuning Knobs, Acceptance Criteria.
- **Formulas:** required when the system states any number a balance pass would tune (rates,
  costs, damage, drop weights, timers, curves). The category is a hint, the test is "does the
  design state a quantity". Omit only if there is truly none.
- **Visual/Audio:** required for `Gameplay`, `UI`, `Audio`, `Economy` (pickups/feedback) and
  `Presentation`. Optional otherwise.
- **Game Feel:** required for `Gameplay` and `UI` that the player directly operates (combat,
  movement, loot popup, hub).
- **Player Fantasy:** include only for player-facing systems; skip for infrastructure
  (`web-deploy`, `save-load`, `ship`).
- **Open Questions:** always (it is where unresolved hand-offs go).

Do not leave `[To be designed]` placeholders for sections you decided to omit.

```markdown
# <System Name>

> **Status**: In Design
> **Checkpoint**: CP<n>   **Owner**: <Person 1|2|3>   **Tier**: <Must|Should>
> **Last Updated**: <today>
> **Files (planned)**: <from systems-map>

## Summary

[To be designed]

> **Quick reference**: Category `<...>` · Depends on `<...>` · Used by `<...>`

## Overview

[To be designed]

## Player Fantasy

[To be designed]

## Detailed Design

### Core Rules

[To be designed]

### States and Transitions

[To be designed]

### Interactions with Other Systems

[To be designed]

## Formulas

[To be designed]

## Edge Cases

[To be designed]

## Dependencies

[To be designed]

## Tuning Knobs

[To be designed]

## Visual/Audio Requirements

[To be designed]

## Game Feel

[To be designed]

## Acceptance Criteria

[To be designed]

## Open Questions

[To be designed]
```

Ask: "May I create the skeleton at `docs/design/<system>.md`?"
If declined, stop: "BLOCKED: skeleton declined. Re-run `/design-gdd <system>` when ready."
Create `docs/design/` if it does not exist (Write creates the folder).
