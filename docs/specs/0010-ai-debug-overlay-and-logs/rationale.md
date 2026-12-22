# 0010. AI Debug Overlay and Diagnostic Logs: Rationale

Decision record for [index.md](index.md).

## Context

Football Glory now runs a complete autonomous 11v11 match with limited vision cones, Utility AI action scoring, collective team tactics, set pieces, live tactical changes, and substitutions. When players make surprising choices on the pitch (hesitating on a pass, failing to press, or drifting out of position), you currently cannot see what each player perceived, which actions they scored, or which team tactical rule fired without reading source code or adding temporary `print()` statements.

The codebase enforces strict separation between headless simulation (`src/sim/`, `src/data/`) and presentation (`src/render/`, `src/ui/`), deterministic seeded replay via `MatchRng`, and `30 Hz` sim / `10 Hz` AI stepping. Any inspection or logging feature must keep simulation results bit identical whether debugging is on or off, add negligible cost during normal play, and reuse the existing `debug_toggle_overlay` (`D`) hotkey, `UiTokens`, and `user://` atomic save conventions.

## Options considered

### Option 1: Opt in read only snapshot capture + dedicated `DebugOverlayView` + `DiagnosticLogger` JSONL exporter

`MatchEngine` builds an `AiDebugSnapshotData` on 10 Hz AI ticks only when `debug_capture_enabled` is `true`, using a nullable `AiDebugTraceData` object inside `UtilityAi.choose_action(...)` so disabled ticks allocate zero dictionaries. A pure in memory `DiagnosticLogger` inside `src/sim/` maintains a fixed O(1) 2000 entry circular buffer for match events, validation errors, lifecycle events, and optional `ai_change` transitions, while `SaveRepository.save_diagnostic_log()` handles strict slug validation and atomic compact JSONL export under `user://logs/<match_id>.jsonl` with a reproducibility header. A dedicated `DebugOverlayView` (`Node2D`) draws the four toggleable layers (`States`, `Cones`, `Lanes`, `Tactics`) while `MatchScreen` manages the floating debug bar, top left corner inspector, and `D` hotkey.

**Pros**:
- Zero snapshot allocation and zero per player tracing overhead during normal matches when capture is off.
- Single source of truth: utility scores, vision geometry, and lane danger come directly from the real `UtilityAi`, `PlayerPerception`, and `TeamTactics` execution paths.
- Keeps `src/sim/` and `src/data/` strictly headless and preserves bit identical seeded determinism.
- JSONL format is easy to stream, grep, and parse in Python or shell scripts during future AI balancing.

**Cons**:
- Requires threading an optional `debug_trace` dictionary into `UtilityAi.choose_action(...)` and `MatchEngine._run_ai_tick()`.
- Turning the overlay on mid match only starts capturing `ai_change` entries from that moment forward (unless the user enabled `Log AI` earlier).

### Option 2: Always capture full debug snapshots inside `PlayerMatchData`

Expand `PlayerMatchData` with utility scores, vision cones, and candidate pass lists, always populating them every 10 Hz AI tick even when the overlay is hidden, and draw overlays directly inside `PitchView._draw()`.

**Pros**:
- Simplest mental model with no capture flag to synchronize.
- Opening the overlay mid match immediately shows full prior AI change history.

**Cons**:
- Allocates dictionaries and candidate pass arrays for all 22 players at 10 Hz in every match, increasing GC pressure and slowing headless multi seed GUT sweeps.
- Bloats `PitchView` with debug rendering logic that mixes normal presentation with developer diagnostics.
- Pollutes `PlayerMatchData` (which is meant to stay lightweight for rendering and replay serialization).

### Option 3: Print only console logging plus external Godot remote debugger inspection

Avoid building an in game overlay or file exporter; log AI decisions via `print()` behind a flag and inspect variables using the Godot editor debugger.

**Pros**:
- Lowest implementation effort and zero new UI or `Node2D` rendering code.

**Cons**:
- Cannot visually compare vision cones, passing lanes, and dynamic team anchors over the live vertical pitch.
- Hard for playtesters to share structured logs without running inside the Godot editor.

## Rationale

Option 1 fits every constraint in Football Glory's architecture: it preserves lightweight `PlayerMatchData` snapshots, enforces strict headless separation in `src/sim/` and `src/data/`, and guarantees zero allocation overhead when debugging is off (which matters for multi seed headless GUT test sweeps). Using an optional `debug_trace` parameter inside `UtilityAi` avoids duplicating scoring logic so what you see on the pitch inspector is always the exact math that drove the decision. Finally, pairing a 2000 entry ring buffer with atomic JSONL export under `user://logs/` reuses the repo's existing safe slug and atomic write pattern while producing script friendly logs ready for future batch tuning tools.
