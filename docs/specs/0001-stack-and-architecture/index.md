# 0001. Stack and Architecture Foundation

**Date**: 2026-12-01
**Status**: Accepted

## Summary

Football Glory will run on Godot 4.7 using typed GDScript (Godot's native scripting language with explicit variable types) inside a strict two layer setup. The match simulation lives in headless Godot logic nodes (non visual scene nodes) using custom 2D math and isolated random streams so matches replay identically and run fast without a window. Rendering and menus live in separate view nodes that only observe simulation state, while game configs stay in JSON and tests run headless with GUT (Godot Unit Test).

## Decision

**Chosen option**: Option 1: Typed GDScript with a headless Godot Node simulation tree and custom 2D kinematics (basis: `project.godot`, `AGENTS.md`, `docs/scope/scope.md`).

Use typed GDScript inside the existing Godot 4.7 project, keeping match simulation in non visual `Node` classes under `src/sim/` driven by an explicit fixed step tick loop, custom deterministic 2D math, JSON text data, `.tres` Godot resources, and GUT headless tests.

## Proposed stack

| Layer | Choice | Reason |
|---|---|---|
| Engine and renderer | Godot 4.7 (`Mobile` renderer, `canvas_items` + `expand`) | Matches existing `project.godot` and scales cleanly from desktop to future mobile builds (basis: `project.godot`, `docs/scope/scope.md`). |
| Language | GDScript with strict static typing | Zero toolchain friction, compact mobile exports, and fast enough for 22 autonomous agents (basis: Godot Engine Official Docs, Godot GDScript Style Guide). |
| Simulation boundary | Headless Godot `Node` tree in `src/sim/` | Keeps match logic in Godot nodes with zero dependency on `Node2D`, `Control`, or screen rendering (basis: `AGENTS.md`). |
| Physics and movement | Custom deterministic 2D kinematics | Pure math movement, collisions, and ball friction avoid float drift in engine physics and run fast headless (basis: `AGENTS.md`). |
| Deterministic randomness | Isolated `RandomNumberGenerator` streams (PCG32) | One master match seed derives separate sub streams for AI, ball, and events for exact replay (basis: deterministic PCG32 sub stream seeding). |
| Tick and time model | Explicit fixed step accumulator (30 Hz sim, 10 Hz AI) | Decouples match speed (`1x`, `2x`, `4x`, headless max speed) from monitor refresh rate (basis: fixed timestep simulation loop). |
| Data and assets | JSON (`data/`, `user://` saves) and `.tres` resources | Human readable JSON stores clubs, tactics, tuning, and saves; `.tres` stores text based Godot assets (basis: `AGENTS.md`). |
| Folder layout | Layer first under `src/` (`sim`, `data`, `render`, `ui`) | Enforces one way dependencies from presentation to simulation while keeping `Assets/` and `addons/` at root (basis: `AGENTS.md`). |
| Automated testing | GUT (Godot Unit Test) via `godot --headless` | Mature GDScript test runner supporting deterministic unit tests and headless match sweeps (basis: GUT GitHub Repository). |
| Formatting and linting | GDScript Formatter plugin + Godot strict warnings | Editor format on save and compiler type checks need no external Python or Rust runtime (basis: Godot GDScript Style Guide). |
| Diagnostics and logging | In memory ring buffer + flag gated JSONL trace export | Captures structured match and AI events with zero disk cost during normal play (basis: `AGENTS.md`). |
| Editor dev addons | `addons/godot_ai` and `addons/ziva_agent` dev only | Never imported by `src/sim/` or game runtime, and excluded from release exports (basis: `AGENTS.md`). |

**Folder layout and dependency boundaries**:

```text
res://
├── Assets/                 # Existing art and sound assets
├── addons/
│   ├── godot_ai/           # Editor and dev MCP helper only (excluded from release exports)
│   ├── ziva_agent/         # Editor and dev only (excluded from release exports)
│   └── gut/                # GUT test runner (excluded from release exports)
├── data/                   # Built in JSON configs (clubs, formations, tactics, tuning)
├── scenes/                 # Godot .tscn scenes wiring render and UI views
├── src/
│   ├── sim/                # Headless simulation Nodes, kinematics, AI, match clock, RNG
│   ├── data/               # Typed JSON config loaders, validators, and save serializers
│   ├── render/             # Node2D pitch, ball, players, debug overlay observers
│   └── ui/                 # Control screens, scoreboard, tactics HUD, speed controls
└── tests/                  # GUT unit and headless simulation test suites
```

**Boundary rules enforced across layers**:
- `src/sim/` may only depend on `src/sim/` and `src/data/` value schemas. It must never reference `src/render/`, `src/ui/`, `Node2D`, `Control`, `CanvasItem`, `DisplayServer`, `AudioServer`, or `addons/`.
- Simulation nodes never read frame `delta` from `_process` or `_physics_process` directly. A match runner (`MatchRunner`) advances `src/sim/` exclusively through `step_tick(fixed_dt)` calls.
- `src/render/` and `src/ui/` observe simulation snapshots and signals read only. User actions emit manager commands into `src/sim/` rather than mutating player or ball positions directly.
- `RandomNumberGenerator` instances are never created ad hoc inside loops. A match creates one `MatchRng` container seeded once, which seeds child generators for AI, ball physics, and match events.

## Consequences

**Positive**:
- Preserves your existing `project.godot` setup, renderer choice, and `Assets/` without throwing away current configuration.
- Decouples match speed and headless batch testing completely from framerate, letting 10 to 12 minute matches run in milliseconds headless.
- Keeps strict GDScript static typing and zero extra runtime dependencies (no `.NET` SDK or Python install needed to build or test).
- Protects future mobile portability because `Mobile` renderer, `canvas_items` scaling, and compact GDScript exports already align.

**Negative / tradeoffs**:
- Choosing Godot `Node` instances over pure `RefCounted` objects for `src/sim/` requires strict code discipline so developers do not accidentally attach `_process`, `Node2D`, or scene tree coupling inside simulation scripts.
- Custom 2D kinematics means writing and testing ball bounce, friction, and player separation math ourselves instead of relying on Godot `Physics2D`.
- GDScript runs slower than C# for tight math loops, so high volume batch sweeps (hundreds of matches) rely on keeping AI scoring budgeted at 10 Hz.
- Relying on the GDScript Formatter editor plugin instead of a CLI linter like `gdtoolkit` means formatting happens in the Godot Editor rather than a standalone headless lint step unless added later.

## Follow-up

- [x] Install GUT into `addons/gut/` and ensure the `godot` binary is available on `PATH` (or a documented path) for `godot --headless` test runs.
- [x] Install and enable the GDScript Formatter editor plugin in Godot 4.7, and turn on strict static typing warnings in `project.godot`. (Strict warnings are active in `project.godot`; `gdtoolkit` 4.5.0 CLI and `.git/hooks/pre-commit` were chosen instead of the editor formatter plugin for Feature 2.)
- [ ] Install the seven selected Godot, GDScript, and GUT community skills once GitHub TLS root trust works on this machine (`npx skills add gamedev-skills/awesome-gamedev-agent-skills@godot-gdscript -y`, `@godot-nodes-scenes`, `@godot-ui-control`, `@godot-signals-groups`, `@godot-gdscript-headless-testing`, `wshobson/agents@godot-gdscript-patterns`, and `affaan-m/ecc@godot-testing`; automated install failed with `SEC_E_UNTRUSTED_ROOT`).
- [ ] Configure release export presets to exclude `addons/godot_ai/`, `addons/ziva_agent/`, `addons/gut/`, `tests/`, and the `_mcp_game_helper` dev autoload.
- [x] Run `/audit` after scaffolding `src/` and `tests/` to record the real folder layout, headless test command, and installed skills in `AGENTS.md`.

## Rationale

Reasoning, problem context, evaluated stack options, and references: see [rationale.md](rationale.md).
