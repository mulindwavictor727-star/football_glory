# 0002. Data Model and Tactical Schema: Rationale

## Context

Football Glory separates headless match simulation (`src/sim/`), data loading (`src/data/`), 2D rendering (`src/render/`), and manager screens (`src/ui/`) under strict GDScript static typing (`untyped_declaration=2` in `project.godot`). Right now `src/data/` and `data/` contain only placeholder `.gitkeep` files, while `src/sim/` holds only the empty `MatchRunner` and `MatchRng` timing scaffold.

Four technical forces govern how entities, tactical instructions, and saves must be shaped before match simulation or UI screens begin:

1. **Simulation isolation and determinism**: `src/sim/` must remain strictly headless with zero `Node2D`, `Control`, or presentation imports, and live matches must run deterministically without UI edits mutating active match inputs partway through a match.
2. **Expressive autonomous football**: Players need distinct attributes (`11` outfield plus `3` goalkeeper ratings) and personality traits (`7` dimensions) so Utility AI, formation positioning, and team styles emerge from data rather than hardcoded scripts.
3. **Managerial flexibility without breaking rules**: Managers need quick preset formations (`4-4-2`, `4-3-3`, `3-5-2`), optional freeform grid adjustments, team tactical sliders, slot instructions, real football squad limits (up to `25` players per club, `11` starters, up to `7` bench subs, `5` substitutions), and the freedom to place any player in any starting slot (including goalkeeper) regardless of natural or secondary position.
4. **Future career compatibility and safe persistence**: MVP omits contracts, finances, training, and deep psychology, yet schemas and local `user://` saves should expand later without breaking existing files or losing custom tactics on write failures.

Without an agreed data contract first, Feature 5 (match engine), Feature 6 (player AI), and Feature 9 (tactics UI) would invent incompatible dictionary keys and duplicate validation logic.

## Options considered

### Option 1: Plain Dictionary wrappers with direct FileAccess writes

Keep JSON parsed directly into GDScript `Dictionary` objects accessed via string key constants, validate only at UI boundaries, and write `user://` saves directly with `FileAccess.open(..., FileAccess.WRITE)`.

**Pros**:
- Fastest initial code with zero boilerplate classes or `from_dict` serialization methods.
- Flexible key additions without updating class fields.

**Cons**:
- Bypasses Godot's strict compile time typing (`untyped_declaration=2`), turning field name typos into silent runtime bugs inside `src/sim/`.
- Sharing raw dictionaries risks accidental in place mutation from UI edits during a live match, and direct writes risk truncating saves on crash.

### Option 2: Typed RefCounted classes with JSON configs and atomic local saves

Represent every domain entity as a strictly typed `RefCounted` class in `src/data/` (`from_dict`, `to_dict`, `clone`), store built in configs in `data/` JSON with fail fast validation, persist custom setups and match reports in `user://` via temp file rename, and hand deep copied `MatchConfigData` snapshots to `src/sim/`.

**Pros**:
- Compile time static type checks catch missing or mistyped fields across `src/data/`, `src/sim/`, and `src/ui/` while keeping zero `Node` or rendering overhead.
- Keeps built in clubs, formations, and tuning human readable in JSON diffs while protecting `user://` saves from partial writes and schema drift via `schema_version` and `ext`.

**Cons**:
- Requires explicit `from_dict`, `to_dict`, and `clone` boilerplate whenever new fields are added.
- Embedding `PlayerData` inside `ClubData` JSON means future career transfers must relocate player objects between clubs rather than flipping one foreign key.

### Option 3: Godot Resource subclasses stored as `.tres` files

Model clubs, players, formations, and tactical setups as `Resource` subclasses saved as Godot `.tres` files in `data/` and `user://`.

**Pros**:
- Native Godot Inspector editing and built in `ResourceLoader` / `ResourceSaver` serialization with minimal custom JSON parsing.

**Cons**:
- Ties user saves and data schemas to Godot `.tres` object class paths, making refactoring class names fragile and risking broken saves across versions.
- Harder to inspect, diff, or validate externally with structured error messages compared to plain JSON.

## Rationale

Option 2 fits all four forces in Context while honoring the JSON and typed GDScript boundary settled in [0001 Stack and Architecture Foundation](../0001-stack-and-architecture/index.md). Unlike Option 1, `RefCounted` value classes enforce strict static typing across simulation and UI without carrying `Node` scene overhead, and explicit `clone()` snapshots guarantee UI slider changes never leak into a running match unless submitted through validated `MatchCommand` objects. Unlike Option 3, plain JSON keeps built in clubs and tuning easy to inspect and diff while preventing Godot resource script path lock in across future career updates.

**Key design choices made**:
- **Kit clash threshold in `MatchTuning`**: Set `kit_clash_distance` to `0.35` (normalized RGB Euclidean distance) inside `data/tuning/match_tuning.json`. Runner up: hardcoding a constant in `MatchConfigBuilder`, which prevents data driven tuning when adding new clubs.
- **Role catalog depth**: Include concise tactical role IDs (`gk`, `cb`, `ball_playing_cb`, `fb`, `wing_back`, `dm`, `cm`, `box_to_box`, `am`, `winger`, `inside_forward`, `striker`, `target_forward`) on slots rather than generic line names only, giving Slice 1 and Slice 2 Utility AI clear hooks without bloated per action weight tables. Runner up: position code only without `role_id`.
- **Save path safety and backup**: Enforce `[a-z0-9_-]` slug validation on persistent IDs and write `<path>.tmp` plus `<path>.bak` before `DirAccess.rename_absolute`, rather than overwriting files directly or hashing filenames (which hurts human debugging in `user://`).
- **Match half duration default**: Set `half_duration_sec` to `300.0` (`10` minutes active play across two halves, aligning with the `10` to `12` minute target match length in `AGENTS.md` including half time and restarts). Runner up: `90.0` seconds per half, which rushes tactical observation at `1x` speed.
- **Custom tactical preset IDs**: Generate `<club_id>_custom_<unix_ms>_<seq>` (or validate unique caller slugs) with `is_custom = true` so modifying a built in preset never shadows `data/tactics/`, avoiding a single overwrite slot per club.
