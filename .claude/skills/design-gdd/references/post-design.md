# Phase 5: Post-design

Run after every required section is written.

## 5a. Summary
Now that the design exists, write `## Summary` (2-3 sentences: what it is, what it does for the
player, why it is in this game) and fill the Quick reference line (category, depends on, used by).
Replace the placeholders with Edit, using the heading in `old_string`.

## 5b. Self-check
Re-read the GDD **from disk** (Grep `^#`, then Read ranges). Verify:
- Summary and Quick reference are populated.
- Every scaffolded section has real content (no `[To be designed]`).
- Every formula has a variable table, a range and an example.
- Every edge case has an exact resolution.
- Dependencies list the interface and hard/soft.
- Every acceptance criterion is Given/When/Then and testable.
- No locked value from CHECKPOINTS / GameState / another GDD was contradicted.

## 5c. Pillar check
Apply the pillar check in `lenses.md`. Write the verdict into the header.
On CONCERNS/MISALIGNED, send each flagged section back through its section cycle and re-approve it.

## 5d. Godot hand-off (replaces the original's registry/index steps)
Append `## Implementation Hand-off` at the end of the GDD, **after the user approves it**:

- **Files to create/edit** with the owner, matching the CHECKPOINTS "Files" line.
- **Data file entries**: the exact `godot/data/<x>.gd` keys/rows and fields this design needs
  (for example the essence record: id, name, passiveType, passiveValue, activeSkillId, cooldown, color).
- **Signals and public functions** other systems call, with signatures, and who owns them.
- **Input actions** to add in `project.godot` (check they do not collide with existing ones).
- **`GameState` fields** to add or read (shared state lives only there; saved fields need a
  save/load migration note so old saves still load).
- **AudioManager ids** this system needs (`AudioManager.play("<id>")`).
- **Suggested branch name** (`cpN-<name>`) and a **build order** of 3-6 small steps, each testable with F5.
- **Test plan**: which acceptance criteria to check first, and in which scene (test room before the
  maze exists).

Reminder to print: after implementing, press F5, check the Output panel for errors, then PR.

## 5e. Update the project docs (ask first)
- Ask: "May I mark `<system>` as designed in `references/systems-map.md` (add `GDD: docs/design/<system>.md`)?"
  Only edit that one row.
- Do **not** edit `docs/CHECKPOINTS.md` unless the design changed scope. If it did, show the diff and ask.

## 5f. Asset and audio flags
- If Visual/Audio has real content: print the asset-spec notice from `sections.md`. Offer to write
  prompts with `references/asset-prompts.md`. **Never call the image API from this skill**; image
  generation is done by the user's separate request, and each image costs about US$0.04.
- If it lists sound ids: list them in one block so the `audio` owner can add them to `AudioManager`.

## 5g. Completion summary
> **GDD complete: <System>**
> - Sections written: <list>
> - Provisional assumptions: <list or none>
> - Cross-system conflicts: <list or none>
> - Pillar check: <verdict>

Recommend a **fresh session** for an independent read: "Open a new session and ask Claude to review
`docs/design/<system>.md` against CHECKPOINTS.md before you build." Reviewing in the authoring
session inherits its assumptions. Never offer to review inline.

## 5h. Next step
`AskUserQuestion` "What's next?":
- Design the next system (name the next one in CP order for this owner)
- Start building from the hand-off
- Fix review findings
- Stop here

## Recovery
If the session was interrupted, `docs/design/<system>.md` is the only state. Grep headings (`^#`),
treat sections with real content as done, resume at the first `[To be designed]`.
If context is above ~70%, tell the user progress is saved and to re-run `/design-gdd <system>`
in a fresh session.
