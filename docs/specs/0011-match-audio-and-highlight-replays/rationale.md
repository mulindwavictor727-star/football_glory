# 0011. Match Audio and Highlight Replays: Rationale

Companion decision record for [index.md](index.md).

## Context

Football Glory now runs a complete deterministic 11v11 autonomous match loop with tactics, substitutions, set pieces, stats, and an opt in AI debug overlay. Matches are currently silent even though `Assets/sounds/` already contains referee whistle, ball kick, crowd atmosphere, and goal cheer MP3 files. Watching a goal also cuts straight into the 2 second celebration pause and next kickoff with no way to replay the build up or revisit earlier goals.

Two hard project constraints shape this design. First, `src/sim/` and `src/data/` must stay strictly headless and deterministic, with zero references to `AudioServer`, `AudioStreamPlayer`, `Node2D`, `Control`, or addons. Second, Football Glory uses fixed timestep stepping (`30 Hz` sim, `10 Hz` AI) and variable presentation speeds (`0x`, `1x`, `2x`, `3x`, `4x`). Audio cues must stay pleasant and synchronized without spamming kicks at `3x` or `4x`, and replay playback must never disturb the live simulation state or random number streams.

## Options considered

### Option 1: Presentation side `MatchAudioController` and `HighlightRecorder` driven by existing snapshots and signals

Place both audio playback (`MatchAudioController`) and snapshot recording (`HighlightRecorder`) under `src/render/`, listening purely to `MatchRunner.state_updated` and `MatchRunner.event_emitted`. Persist only the small `AudioSettingsData` preferences file via `SaveRepository`. Render replays by converting compact `HighlightFrameData` structs back into minimal `MatchStateData` objects fed to `PitchView.apply_state()`.

**Pros**:
- Zero changes required inside `src/sim/`, guaranteeing bit identical determinism and zero simulation overhead when running headless tests or sweeps.
- Keeps `DiagnosticLogger` and `MatchEventData` logs free of hundreds of high frequency ball kick events per match.
- Reuses `PitchView.apply_state()`, `SaveRepository._atomic_write()`, and existing `Assets/sounds/` MP3 files cleanly.

**Cons**:
- Ball kick sounds are inferred from `ball.kick_cooldown_ticks` and `player.state == "kick"`, so the controller cannot vary pitch or volume by exact kick force.
- Replay clips live only in memory for the current match session and cannot be shared across restarts.

### Option 2: Simulation side audio events and replay buffer inside `MatchEngine`

Emit explicit `MatchEventData` events for every pass, shot, clear, parry, and tackle from `MatchEngine`, and record highlight frames directly inside `src/sim/` using full cloned `MatchStateData` objects.

**Pros**:
- Exact knowledge of kick power, shot vs pass type, and goalkeeper saves without edge detection.
- Captures frames even if rendering drops ticks during heavy frame spikes.

**Cons**:
- Floods `MatchEventData`, `event_emitted`, and `DiagnosticLogger` (whose circular buffer is capped at 2000 entries) with high frequency kick events.
- Couples replay memory and lifecycle concerns into the core simulation engine, making `src/sim/` heavier and increasing headless test memory footprint.
- Full `MatchStateData` clones copy stats, pending substitutions, and summaries at 30 Hz even though `PitchView` never uses them during a replay.

### Option 3: Audio only now, defer highlight replays to a later spec

Ship `MatchAudioController` first and leave goal replays as a separate future feature.

**Pros**:
- Smaller initial pull request and faster manual playtest.
- Avoids designing replay transport UI and live pause restore logic right now.

**Cons**:
- Splits a single scope feature (Feature 12) across two design and build cycles.
- Misses the shared audio and highlight goal trigger coordination (playing softer crowd, kicks, and goal cheer during replay without whistles).

## Rationale

Option 1 best fits the project architecture and current MVP stage. The headless simulation boundary in `AGENTS.md` and `tests/test_scaffold.gd` is one of Football Glory's strongest guarantees; keeping `MatchAudioController` and `HighlightRecorder` strictly in `src/render/` preserves deterministic simulation and leaves `DiagnosticLogger`'s 2000 entry buffer focused on meaningful match events and AI diagnostics.

Inferring kicks from `ball.kick_cooldown_ticks` transitions with a short cooldown guard avoids polluting `src/sim/` with hundreds of audio only events while still producing crisp kick feedback. Likewise, compact `HighlightFrameData` structs hold only what `PitchView` draws (ball kinematics plus 22 lightweight player frames), making an 8 second pre roll plus 2 second post roll buffer (`300` frames per clip, capped at `20` clips) easy on memory while keeping replay rendering identical to live play.
