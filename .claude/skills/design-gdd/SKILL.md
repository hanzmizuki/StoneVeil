---
name: design-gdd
description: "Write the design doc (GDD) for ONE StoneVeil system, section by section: loot, combat, maze, fog, hub, audio, boss... Reads docs/CHECKPOINTS.md, cross-checks other design docs, and ends with a Godot implementation hand-off. Use before coding a checkpoint."
argument-hint: "<system-name> | retrofit docs/design/<file>.md"
user-invocable: true
allowed-tools: Read, Glob, Grep, Write, Edit, AskUserQuestion
---

# Design GDD (StoneVeil)

Adapted from `/design-system` in Donchitos/Claude-Code-Game-Studios (MIT, see `NOTICE.md`).
Trimmed for a small Godot 4.7.2 jam team: no config scripts, no registry, no agents, no gates.

**This skill spawns no agents.** Specialist views (game, systems, art, audio, QA) are
lenses in `references/lenses.md` that you apply yourself, in this conversation.

Output: `docs/design/<system-name>.md`. That file is the only state: if the session
is interrupted, re-run `/design-gdd <system>` and resume at the first section that still says
`[To be designed]`.

Read the reference file named in each phase when you reach it. Read it again if the
conversation was compacted.

## Phase 1: Parse arguments

1. **No argument** → read `references/systems-map.md`, find the first system whose GDD is
   not in `docs/design/` (CP order, Must tier first), and `AskUserQuestion`:
   `[A] Design <system>` / `[B] Pick another` / `[C] Stop`.
2. **`retrofit <path>`** (or a path to an existing `docs/design/*.md`) → Grep its headings
   (`^#`), report which sections are written and which are placeholders, ask
   "Fill the N missing sections? Existing content will not be touched." Then run phases 2-5
   skipping finished sections. Never overwrite written content; Edit only placeholders.
3. Otherwise normalise the name to kebab-case. If it is not in the systems map, warn and
   ask: add it as an off-map system, or pick another.

## Phase 2: Gather context (read before asking anything)

Read `references/gather-context.md` and follow it. In short: `docs/CHECKPOINTS.md` section for
this CP, the systems map row, only the contract sections of dependency GDDs, existing values
in `godot/scripts/autoload/game_state.gd` and `godot/data/`, then present a context summary and
ask "Ready to start?".

## Phase 3: Skeleton

Read `references/template.md`. Ask "May I create `docs/design/<system>.md`?" On yes, write the
skeleton with only the sections this system needs (rules in the template). On no, stop.

## Phase 4: Section by section

Read `references/sections.md` and follow it. Every section runs:

`Context → Questions → Options → Decision → Draft → Approval → Write`

- Draft and the approval widget go in the **same response**:
  `AskUserQuestion` "Approve the [Section] section?" → `[A] Approve, write it` /
  `[B] Make changes` / `[C] Start over`.
- Write each approved section immediately with Edit. Put the section heading in `old_string`
  (`## Name\n\n[To be designed]`) because the placeholder alone is not unique.
- Never write a section the user has not approved. Never auto-generate the whole doc.

## Phase 5: Post-design

Read `references/post-design.md` and follow it: summary, self-check, Godot hand-off,
asset/audio flags, and next steps.

## Collaborative protocol

1. Ask, offer 2-4 options with a recommendation, let the user decide, draft, get approval, write.
2. "May I write to <path>?" before the skeleton. Section writes follow the approval widget.
3. Cross-check every rule against dependency GDDs and `CHECKPOINTS.md`. **Never silently
   contradict a locked value**: show the conflict and ask which is right.
4. Show where a decision comes from (checkpoint text, another GDD, the user's choice).
5. Respect the team rules in `CHECKPOINTS.md`: content in `godot/data/*.gd`, one owner per
   scene/script, shared state only in the `GameState` autoload, scripts under ~300 lines.
6. Ask before anything that costs money (image generation, about US$0.04 each). This skill
   only writes the *prompt/spec*; it never calls the image API.
7. Jam scale: **terse by default** (bullets, 2-5 lines per section). Mandated structures
   (formula variable table, Given-When-Then) are never trimmed. If the user says
   "detailed", write fuller prose.
