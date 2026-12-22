# AGENTS.md

Instructions for AI coding agents on this repo. Read fully before changing anything.

---

## 1. Working Agreement: The Human Stays in Control

This project uses **agentic engineering**: the agent does the typing, the human
makes the decisions. Autonomy is earned in small, reviewable steps.

**Always**
- **Plan first.** For anything beyond a trivial fix, propose a short plan (files,
  approach, risks) and **wait for approval**.
- **Small increments.** One focused change per step, reviewable in minutes.
- **Ask when uncertain.** If requirements, architecture, or game-design intent
  are ambiguous, stop and ask. Never guess silently.
- **Surface trade-offs.** Present 2-3 options with a recommendation; the human chooses.
- **Summarise** what changed and why after each step; state what is untested,
  broken, or assumed. Never claim something works without running it.
- **Stay in scope.** Do exactly what was asked.

**Ask first**
- Adding/removing/upgrading dependencies.
- Choosing or changing language, engine, framework, or build tooling.
- Changing module interfaces or data schemas.
- Large refactors, mass renames/moves, deleting code or files.
- Changing game-design behaviour or tuning values the human set.
- Destructive commands, git history changes, or committing/pushing at all.

**Never**
- Put LLM or external AI calls in real-time match logic.
- Expand scope or "clean up" unrelated code (includes building post-MVP features).
- Script fixed sequences to fake good football, or weaken tests to pass them.
- Commit secrets or touch files outside the repo.

**Stop and check in** if a step exceeds ~5 files or ~300 lines, two fix attempts
fail, or the plan proves wrong. Report and re-plan; don't improvise.

---

## 2. Project Summary

A **2D top-down football management simulation**, inspired by *Super Soccer
Champs*. The user is the **manager only** and never controls footballers in a match.

> **You manage the team. The players play the football.**

The manager picks squad, formation, roles, and tactics, then watches autonomous
players execute. The defining feature is the link between managerial decisions
and autonomous football. No licensed clubs, players, or competitions needed.

---

## 3. Scope: MVP First

**Simulation first.** Match engine and football AI come before management menus.

**MVP features**
- 2D pitch, two teams of 11, movement and basic animation.
- Ball movement, possession, basic physics.
- Goalkeepers, goals, match clock, scoreboard, half-time, full-time.
- Per-player perception and decision-making.
- Passing, shooting, dribbling, tackling, defending.
- Off-ball movement and basic team coordination.
- Formation-based positioning and basic tactical instructions.
- Starting XI and substitutes, in-match tactical changes.
- Basic match stats and match-speed controls.

**MVP success criteria**
- A full match runs with no direct player control.
- Players make meaningful decisions from their surroundings.
- Teams hold recognisable formations; coordination is observable.
- Tactical instructions produce **visible** behaviour changes.
- Attributes affect decisions or execution quality.
- The manager influences matches only through decisions, not movement.

**Out of scope until the MVP works:** transfers, scouting, contracts, finances,
board, leagues/cups, careers, deep psychology, training. Don't build these or
their scaffolding unless the human starts that milestone.

---

## 4. Autonomous Footballer AI

Each footballer is an independent agent. Keep three concepts separate:

| Concept | Question | Lives in |
|---|---|---|
| Intelligence | What should I do? | Perception + Utility AI |
| Ability | How well can I do it? | Attributes, action execution |
| Mentality | How do I approach it? | Personality, confidence, risk |

**Components**
- **Perception:** ball, teammates, opponents, space, pressure, passing lanes,
  goal, pitch bounds. Limited by awareness/vision, not perfect global knowledge.
- **Utility AI:** scores candidate actions, picks the most useful. Tactics, role,
  mentality, and situation feed the scores.
- **FSM:** executes the chosen behaviour (move, control, pass, shoot, tackle,
  recover position).
- **Attributes:** passing, shooting, dribbling, ball control, tackling,
  positioning, vision, pace, stamina, strength, composure.
- **Personality:** creative, aggressive, cautious, team-oriented, determined,
  composed. **Tactical awareness** interprets role, formation, instructions.
- **Memory/learning (later):** tactical familiarity, teammate/opponent
  familiarity, confidence, performance history.
- **Team coordination:** pressing, covering, support runs, overlaps, defensive
  shape, passing combinations.

**Behaviour rules**
- Players continually reassess as the match changes.
- Behaviour must **emerge** from situation + individual traits + tactics, never
  from fixed scripts.
- Strong teams show better positioning, anticipation, off-ball movement, and
  coordination, not just pace or accuracy. Weak teams react late, leave space,
  and struggle with complex tactics.
- Teams should be able to form recognisable styles (possession, counter-attack,
  physical, disciplined defence).

---

## 5. Team Tactics

A team is not 11 unrelated agents. Players decide independently within a shared
structure. Manager levers: formation and roles, mentality, build-up/passing
style, width, pressing intensity, defensive line and compactness, individual
instructions.

- Tactics **bias** positioning and utilities; they never dictate every move.
- Familiarity improves execution over time. Every setting must produce
  **visible, testable** change.

---

## 6. Match Targets

- Top-down 2D; the user watches and makes strategic adjustments only.
- Real-time length target **~10-12 min** incl. halves and transitions (tunable).
- Support all **22 players** at once with efficient decision-making.

---

## 7. Technical Principles

- **Modular:** separate player AI, team tactics, ball physics, match management,
  player data, and UI. UI never owns game logic.
- **Deterministic + seeded randomness** so matches replay and bugs reproduce.
- **Sim decoupled from rendering:** the match must run headless and accelerated
  for testing and balancing.
- **No LLMs in real-time decisions.**
- **Data-driven:** formations, tactics, attributes, tuning live in config.
- **Inspectable AI:** debug overlays / decision logs behind a flag.
- **Performance:** budget AI cost per player per tick; profile before optimising.

> **Tech stack:** Godot 4.7.2 with strictly typed GDScript (recorded in
> `## 11. Project Facts` and [0001 Stack and Architecture Foundation](docs/specs/0001-stack-and-architecture/index.md)).

---

## 8. Suggested Build Order (confirm with the human)

Sim core and ball physics, then formation movement, perception, Utility AI
(move/pass/shoot), FSM (dribble/tackle/goalkeeper), attributes, tactics layer,
team coordination, match flow and stats, then lineup and in-match changes.
Verify each stage before starting the next.

---

## 9. Verification

Every change is **verified, not assumed**.

- Run build, lint, and tests before reporting done; report failures honestly.
- Test deterministic logic (utility scoring, FSM, physics, formations).
- For behaviour, run many seeded headless matches and report aggregates (goals,
  possession, passes, shots, shape held) so the human judges with evidence.
- For AI changes, provide a way to **see** it (overlay or replay).

---

## 10. Code Conventions

- Follow existing conventions; ask before introducing new patterns.
- Small single-purpose modules, clear names, comments explain *why*.
- No magic numbers, dead code, or speculative abstractions.
- Propose edits to this file when decisions change; the human approves.
- GDScript style: tabs for indentation, `snake_case` for files/functions/variables, `PascalCase` for `class_name`, `SCREAMING_SNAKE_CASE` for constants, leading underscore for private members, `##` for doc comments.
- Static typing: `untyped_declaration=2` (error) and inferred/unsafe/discarded return warnings enabled in `project.godot`; prefer explicit `: Type` annotations.
- Layer boundaries: `src/sim/` steps at 30 Hz sim and 10 Hz AI via `MatchRunner.step_tick()` and `MatchRng` streams, with zero `_process`, `_physics_process`, `Node2D`, `Control`, or `addons/` references.
- Localization: user facing UI copy resolves through `LocaleManager.translate()` keys in `data/locales/translations.csv` (`en`, `es`); screens implement `retranslate()` on `NOTIFICATION_TRANSLATION_CHANGED`, data-bearing controls set `auto_translate_mode` disabled, and `src/sim/` plus `src/data/` models stay free of UI strings.

## 11. Project Facts (human-maintained; agents read, don't invent)

- Language/engine: Godot 4.7.2 (`Mobile` renderer, `canvas_items` + `expand`), strictly typed GDScript
- Build/run/test commands:
  - Godot console binary: `"C:\Users\Admin\OneDrive\Desktop\godot\godot new version\Godot_v4.7.2-stable_win64_console.exe"`
  - Import global script classes: `& $godot --headless --path . --import`
  - Headless boot check: `& $godot --headless --path . --quit-after 3`
  - Headless GUT tests: `& $godot --headless --path . -s addons/gut/gut_cmdln.gd`
  - Lint GDScript: `python -m gdtoolkit.linter src tests`
  - Format check: `python -m gdtoolkit.formatter --check src tests`
- Tooling and test config: `.gutconfig.json` (`res://tests/`, `test_*.gd`), `test-preferences.json` (GUT), `gdtoolkit` 4.5.0 (`gdlint`, `gdformat`), and local `.git/hooks/pre-commit` hook.
- Folder structure: `src/sim/` (headless simulation `Node`/`RefCounted`), `src/data/` (JSON schemas/loaders), `src/render/` (`Node2D` pitch/views), `src/ui/` (`Control` screens/HUD), `data/` (JSON configs, `locales/` translation CSVs), `scenes/` (`.tscn`), `tests/` (GUT tests), `addons/` (`godot_ai`, `ziva_agent`, `gut` dev/test only)
- Decisions log: [0001 Stack and Architecture Foundation](docs/specs/0001-stack-and-architecture/index.md)

## Build approach

Tracer Bullet: vertical slices built end to end through simulation, data, and pitch view, each stage working cleanly.

## Context files

- [docs/design.md](docs/design.md) (design system, typography, color contrast, and shared UI primitives)
- [src/sim/AGENTS.md](src/sim/AGENTS.md) (headless match simulation loop, RNG streams, and layer boundaries)
- [tests/AGENTS.md](tests/AGENTS.md) (GUT headless test suite, fixtures, and boundary checks)

---

## 12. Definition of Done

Plan approved and followed; small scope, no stray dependencies or edits; builds
and tests pass with honest reporting; behaviour changes visible or measurable;
short summary of what changed, why, and what to review next.
