# Phase 4: Section-by-section design

Walk the sections scaffolded in Phase 3, in this order. For each one run the cycle:

`Context → Questions → Options → Decision → Draft → Approval → Write`

1. **Context**: what this section must contain and which locked facts constrain it.
2. **Questions**: `AskUserQuestion` for constrained choices, plain text for open ones.
3. **Options**: for real design choices give 2-4 approaches with pros/cons and a recommendation.
4. **Decision**: user picks or gives custom direction.
5. **Draft**: show the section text. Flag provisional assumptions about undesigned dependencies.
6. **Approval**: in the SAME response as the draft, `AskUserQuestion`
   "Approve the [Section] section?" → `[A] Approve, write it` / `[B] Make changes` / `[C] Start over`.
7. **Write**: Edit the placeholder, with the heading in `old_string`:
   `old_string: "## <Section>\n\n[To be designed]"` → `new_string: "## <Section>\n\n<approved text>"`.
8. **Conflict check** (after Detailed Design and Formulas): scan what you wrote for names/values that
   already exist in `CHECKPOINTS.md`, `GameState`, `godot/data/*`, or another GDD. If one differs, stop:
   > "Conflict: <name> is <value> in <source>. This section wrote <new>. Which is correct?"

Density is **terse** unless the user asks for more: bullets, 2-5 lines, no preamble.
Required structures (formula table, Given-When-Then) are never trimmed.

Where a section has a specialist lens, read `references/lenses.md` and apply the named lens
yourself. Show each lens as a short block named by role. If two lenses disagree, or a lens
disagrees with the user's idea or a locked fact, put both positions to the user via
`AskUserQuestion`. Never settle a disagreement silently inside the draft.

---

## A: Overview
Goal: one paragraph a teammate who has never seen this system understands.
Ask: what is it in one sentence; how does the player interact (active / passive / automatic);
what does the game lose without it.
Stay at behaviour level (what it does, not how it is coded). Implementation questions
(autoload vs signal, node layout) go to **Open Questions** as "-> decide when building".
Check it against the CHECKPOINTS description and flag any mismatch.

## B: Player Fantasy (player-facing systems only)
Goal: what the player should *feel*. Ask what emotion it serves and a reference game that nails it.
Apply the **game** lens: give 2-3 candidate framings, each anchored to one concrete player moment,
in the game's tone (dark, tense, "greedy descent while the torch burns"). The user picks.
Known tone anchors from the project: fog + torch tension, a 120 s timer that turns punishing,
doubling monthly tax, HP shown only by body tint.

## C: Detailed Design
Goal: a teammate could implement it without asking questions.
- **Core Rules**: numbered for sequences, bullets for properties. Include what the player *cannot* do.
- **States and Transitions**: a table of every state and every valid transition (enemy FSMs,
  essence popup, boss phases, hub screens). Flag impossible or missing transitions.
- **Interactions**: for each dependency, what data goes in/out and who owns the interface.
  For cross-owner hand-offs name the **signal or function** (see systems-map hand-offs).
Questions: walk me through one typical use; what are the player's decision points?
Apply the lenses the category picks in `lenses.md` (routing table) **before drafting**,
one block per role, then draft.

## D: Formulas (when any tunable number exists)
Every formula uses exactly this structure:

```
The <formula_name> formula is defined as:

`<formula_name> = <expression>`

**Variables:**
| Variable | Type | Range | Source | Description |
|----------|------|-------|--------|-------------|
| name | float/int | min-max | data file / calculated / constant | what it is |

**Output Range:** min to max in normal play; behaviour at extremes
**Example:** worked example with real numbers
```

Source `data file` = a tuning knob (lives in `godot/data/*.gd`); `constant` = a deliberate exception.
No prose-only formulas, no "TBD".
Apply the **systems** lens: work every variable at min, max and 0 and show any input that breaks the
formula (divide by zero, negative damage, unbounded growth). Offer bounds as options, never fix silently.
Give the reasoning behind every number you propose. The user decides.
Known formula to stay consistent with: `tax = 50 * 2^(month-1)` (already in `GameState`).
For cost/economy systems also check: time to afford at early/mid/late, every faucet has a sink,
no item strictly dominates at the same price.

## E: Edge Cases
Format every entry as: **If <condition>**: <exact outcome>. <rationale if non-obvious>.
No "handle appropriately". An entry without a resolution is an open question, so move it to Open Questions.
Walk: zero, max, out of range, two rules at once (and their order), a dependency's floor/cap this
system could break, repeatable degenerate loops, and web-specific cases (tab loses focus, audio
locked, window resize, saved game from an older version).
Apply the **systems** lens, present findings, let the user choose which go in.

## F: Dependencies
Pre-fill from the systems map. Ask what is missing and, per dependency: the data interface, and
hard (cannot work without) vs soft (better with). Must be two-way consistent: if this depends on
`enemies`, `enemies` should list this as a dependent. Flag one-directional links.

## G: Tuning Knobs
Derive from Formulas: every `data file` variable is a knob. For each: safe range, what breaks too
high, what breaks too low. Name interacting knobs in both rows. If a dependency owns the knob, point
to it, do not duplicate. State which file holds it (`godot/data/<x>.gd`).

## H: Acceptance Criteria
Every criterion is **GIVEN** <state>, **WHEN** <action>, **THEN** <measurable outcome>.
At least: one per core rule, one per formula (include a boundary value such as 0 or the cap), one for
a cross-system interaction. Each must be testable by a teammate in the running game without reading
the GDD (put the setup in the GIVEN). Mark each as `auto` (logic, can be a unit test), `playtest`
(feel) or `visual` (screenshot).
Apply the **QA** lens: list rules/formulas with no criterion and any untestable line ("feels good",
"works as designed"); propose rewrites with a threshold.
If Formulas was skipped but Core Rules states a number, stop and author Formulas first.

## Optional sections (after the required ones)

- **Visual/Audio** (required for Gameplay, UI, Audio, Economy, Presentation): apply the **art** and
  **audio** lenses. Specify per event: visual feedback, animation constraint, sound id(s) the system
  needs (these must be ids the `AudioManager` will expose), and which style anchor applies
  (blue crystal cavern palette, dark slate stone, warm brown/orange accents, crisp pixels, nearest filter).
  After writing real content, output:
  > **Asset spec**: Visual/Audio requirements are defined. Use `references/asset-prompts.md`
  > to turn them into generation prompts. Image generation costs about US$0.04 each, so ask first.
- **Game Feel** (required for Gameplay and UI): numbers for responsiveness and weight: input-to-action
  latency, hit-stop ms, shake amplitude, telegraph length, cooldown feedback. Reference: hit-stop ~40 ms
  by pausing the update step only (not a global time scale).
- **Open Questions**: anything unresolved, each with an owner and a decide-by checkpoint.
- Offer the remaining optional sections via `AskUserQuestion` (`All of them` / `Just open questions` /
  `Skip, I'll add later`). Do not offer to skip one the category made mandatory.
