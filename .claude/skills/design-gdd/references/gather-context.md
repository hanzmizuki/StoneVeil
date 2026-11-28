# Phase 2: Gather context

Read first, ask later. The skill's value is that it arrives informed.

## Required reads

1. `docs/CHECKPOINTS.md`: the `## CPn` block for this system, the team rules, "Cut first if behind",
   and the "Who can work in parallel" table. Quote it, do not paraphrase from memory.
2. `references/systems-map.md`: this system's row (owner, category, tier, depends on, files).
3. `godot/scripts/autoload/game_state.gd` and `godot/data/*`: existing fields and constants this
   system must reuse, not reinvent (for example `torch_radius`, `max_hp`, tax formula).
   Grep first, then Read the ranges you need.
4. `godot/project.godot`: input actions already bound (move, attack...) so new inputs do not collide.
5. If `docs/design/<system>.md` exists, resume from it instead of starting over.

## Dependency reads

For each dependency whose GDD exists in `docs/design/`, read **only** these sections, not the whole file:

```
Grep pattern="^## (Dependencies|Formulas|Edge Cases|Tuning Knobs)" glob="docs/design/<dep>.md" output_mode="content" -A 20
```

Treat what they contain as **locked facts**. If this GDD needs a different value, surface the
conflict before writing (see sections.md, conflict check).

If a dependency has no GDD yet, mark the interface **provisional** and say so.

## Technical feasibility pre-check (Godot 4.7.2, Compatibility renderer, Web export)

Flag anything in this system that is risky on the web build, in one short list:
- Shaders: Compatibility renderer only, no compute, keep fog/glow shaders simple.
- Threads and heavy per-frame allocation: pool projectiles, particles, pickups.
- Audio: browsers block audio until a click, so the Title screen must unlock it.
- Build size: web export target is under 20 MB, so large audio/art needs budgeting.
- Godot 4.7 is newer than much training data. If a node/API detail is uncertain, say
  "verify in the editor docs" instead of asserting it.

## Present the context summary

> **Designing: <System>** (CP<n>, owner <person>, <Must/Should>)
> - Depends on: <list, noting which have GDDs>
> - Depended on by: <list>
> - Locked facts to respect: <values from CHECKPOINTS / other GDDs / GameState>
> - Existing code to reuse: <files/fields>
> - Web-build risks: <list or none>
> - Cut-first status: <e.g. "Spitter is the first cut if behind">

If an upstream dependency is undesigned, warn and offer: design it first, or define the expected
contract and mark it provisional.

Then `AskUserQuestion`: "Ready to start designing <system>?" →
`Yes, let's go` / `Show me more context` / `Design a dependency first`.
