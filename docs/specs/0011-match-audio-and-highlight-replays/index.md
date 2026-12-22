# 0011. Match Audio and Highlight Replays

**Date**: 2026-12-23
**Status**: Accepted
**Companion docs**: [Rationale](rationale.md)

## Summary

Football Glory will add live match audio cues and in memory goal highlight replays inside the presentation layer, keeping the headless match simulation completely free of sound and replay playback code. Match audio plays the existing whistle, ball kick, ambient crowd loop, and goal cheer files from `Assets/sounds/`, reacts cleanly to pause and match speed, and stores mute and master volume settings locally through `SaveRepository`. A compact 30 Hz ring buffer records the last 8 seconds before each goal plus 2 seconds after it (up to 20 clips per match in memory), letting you watch automatic goal replays right after the celebration pause or open any recorded goal later through a simple replay transport bar.

## Requirements

**User stories**:
- As a manager, I want referee whistles, ball kicks, crowd atmosphere, and goal cheers synced to the match flow and speed controls so that watching a match feels alive without overwhelming me at fast speeds.
- As a manager, I want a mute button and master volume slider in the match HUD that persist across sessions so that my audio preference sticks every time I play.
- As a manager, I want each goal captured automatically with 8 seconds of build up and 2 seconds of celebration so that I can watch an immediate replay right after a goal and revisit earlier goals on demand.
- As a manager, I want clean replay transport controls (Play/Pause, 0.5x/1x speed, Skip to Live, and Esc exit) with softer replay audio so that reviewing a goal feels deliberate and never disrupts the live match state.

**Acceptance criteria**:
- **AC-1**: Pure `RefCounted` models live under `src/data/` with zero presentation or addon imports: `AudioSettingsData` (`schema_version: int = 1`, `master_volume: float = 0.8`, `muted: bool = false` with `to_dict()`, `from_dict()`, and clamped `0.0..1.0` volume), `HighlightPlayerFrameData` (`player_id`, `team_id`, `position`, `facing_dir`, `shirt_number`, `role_group`, `state`, `stamina`), `HighlightFrameData` (`tick_index`, `half_number`, `clock_seconds`, `home_score`, `away_score`, `phase`, `ball_position`, `ball_velocity`, `ball_owner_player_id`, `ball_kick_cooldown_ticks: int = 0`, `players: Array[HighlightPlayerFrameData]`, plus `to_match_state_data()`), and `HighlightClipData` (`clip_id`, `event_type`, `team_id`, `scorer_player_id`, `scorer_name`, `home_score`, `away_score`, `half_number`, `match_minute`, `trigger_tick_index`, `frames: Array[HighlightFrameData]`).
- **AC-2**: `SaveRepository` persists `AudioSettingsData` at `<root_dir>/settings/audio_settings.json` (creating `settings/` and recovering interrupted writes on `init()`), reusing `_atomic_write()`. `save_audio_settings(settings: AudioSettingsData) -> SaveResultData` strictly rejects null settings, `schema_version != 1`, non finite volume, or volume outside `0.0..1.0` without rewriting them. `load_audio_settings() -> AudioSettingsData` mirrors `_load_tactic()` schema and type checks, clamps finite values inside `from_dict()`, and returns safe defaults (`master_volume = 0.8`, `muted = false`) when the file is missing, unreadable, or corrupt without crashing.
- **AC-3**: `MatchAudioController` (`Node` under `src/render/match_audio_controller.gd`, keeping `src/sim/` and `src/data/` strictly headless) loads the four existing MP3 files from `Assets/sounds/` (`freesound_community-metal-whistle-6121.mp3`, `freesound_community-soccer-ball-kick-37625.mp3`, `freesound_community-football-crowd-3-69245.mp3`, `u_xg7ssi08yr-crowd-cheering-379666.mp3`) without adding new external tools or music tracks. It handles missing stream files gracefully by disabling only the missing cue without crashing.
- **AC-4**: Live audio reacts to `MatchEventData` and `MatchStateData` transitions: whistle plays on `kickoff`, `half_time`, `full_time`, and when `MatchFlow.complete_set_piece()` emits `throw_in`, `corner`, or `goal_kick` as play restarts; goal cheer plays on `goal`; ambient crowd loops continuously during active play; ball kick triggers in `MatchAudioController` when `ball.kick_cooldown_ticks` rises above the previous frame value or a player transitions into `state == "kick"` (gated by a deterministic `2` sim tick cooldown so overlapping kicks do not clip). Base cue levels live as typed constants in `MatchAudioController` (`WHISTLE_DB = -4.0`, `KICK_DB = -6.0`, `CROWD_DB = -14.0`, `CHEER_DB = -3.0`). Audio never emits new `MatchEventData` rows in `src/sim/` and never alters `MatchRng`, `MatchStateData`, or `DiagnosticLogger` output.
- **AC-5**: Audio respects pause, speed, and replay modes: when the match is paused (speed `0.0`, `MatchDrawer` open, `half_time`, or `full_time` idle), ambient crowd pauses and no live kick cues fire (final `half_time` / `full_time` whistle may finish playing once). At match speeds above `2.0x` (`3x` and `4x`), ball kick cues are muted completely while whistle and goal cheer remain audible. During a highlight replay, ambient crowd plays softer (`-6.0 dB` relative to `CROWD_DB`), ball kicks and the goal cheer play at replay level (using a one shot `_replay_cheer_played` flag reset whenever a clip starts so pausing and resuming never retriggers the cheer), and whistle cues are suppressed.
- **AC-6**: `HighlightRecorder` (pure `RefCounted` under `src/render/highlight_recorder.gd`) maintains a fixed O(1) circular buffer of `240` pre roll frames (`8.0` seconds at `30 Hz`), captures `60` post roll frames (`2.0` seconds at `30 Hz`) after each `goal` event, seals an immutable `HighlightClipData` once post roll finishes (or immediately if `half_time`, `full_time`, or a new match reset interrupts capture), and stores up to `20` clips per match in memory only (no disk writes). Because `MatchRunner.step_tick()` emits `event_emitted(goal)` before `state_updated(state)`, the recorder latches trigger time `home_score` and `away_score` when the matching `tick_index` frame arrives (or uses the `state` passed to `on_match_event`). Overlapping goals finalize the prior pending clip before starting the next post roll so no goal is dropped. `MatchScreen` calls `recorder.reset()` before `MatchRunner.start_match()` emits tick `0`.
- **AC-7**: `MatchScreen` wires a compact Mute toggle button, a Master volume slider (styled with `UiTokens`, saved via `SaveRepository` using `MatchScreen.save_root_dir` on slider `drag_ended` and mute toggle rather than every drag pixel), and a `Highlights` button showing the recorded clip count (disabled when count is `0`, opening a compact modal list ordered newest first). After a goal's `2.0` second celebration post roll completes (at all match speeds, since `Skip to Live` and `Esc` exit immediately), `MatchScreen` automatically pauses the live simulation (storing `_pre_replay_speed_index`), plays the newly sealed goal clip on `PitchView` using `HighlightFrameData.to_match_state_data()`, and resumes the match at `_pre_replay_speed_index` when the clip finishes or is skipped. Watching an on demand clip from `Highlights` during live play, `half_time`, or `full_time` keeps the underlying `MatchStateData` and live scoreboard untouched while showing replay clock and score inside the replay banner, hides `_goal_banner`, `_debug_overlay_view`, and phase overlays during playback, and restores the exact prior screen state and speed index when exited.
- **AC-8**: During highlight playback, `MatchScreen` shows a compact replay banner (scorer name, minute, scoreline, and replay clock) and transport bar with `Play/Pause`, `0.5x / 1x` speed toggle, and `Skip to Live` (or `Close Replay` at `half_time` / `full_time`). Add an `Esc` handler in `MatchScreen` that exits the active replay first before triggering any other back or close action. `MatchScreen` ignores live speed hotkeys (`1` through `4`) while a replay is active and routes `Space` to replay Play/Pause. If `MatchDrawer` opens during an active replay, `MatchScreen` cancels the replay first and transfers `_pre_replay_speed_index` into `_pre_drawer_speed_index` so closing the drawer never restores `0.0` or resumes live play underneath. Restarting a match cancels any active replay cleanly.
- **AC-9**: All new and updated scripts pass `gdlint`, `gdformat --check`, Godot headless boot check, `tests/test_scaffold.gd` boundary checks, and a new GUT test suite (`tests/test_audio_and_highlights.gd`) covering `AudioSettingsData` validation and persistence, corrupt settings fallback, `HighlightRecorder` 8s/2s windowing, 20 clip cap, overlapping goal finalization, match reset clearing, `to_match_state_data()` fidelity, `MatchAudioController` cue gating (pause, `> 2x` speed attenuation, kick cooldown dedup, replay mix), and `MatchScreen` replay state transitions and `Esc` / `Space` handling.

## Decision

**Chosen option**: Option 1: Presentation side `MatchAudioController` and `HighlightRecorder` driven purely by existing `MatchRunner` snapshots and signals.

Keep `src/sim/` and `src/data/` completely untouched by audio and replay playback concerns by recording compact `HighlightFrameData` snapshots and detecting ball kicks inside presentation nodes under `src/render/`, while reusing `SaveRepository` for local audio settings and `PitchView.apply_state()` for replay rendering.

**Implementation skills**: `godot-gdscript` (`football-glory`, `.agents/skills/godot-gdscript/`) · `godot-ui-control` (`football-glory`, `.agents/skills/godot-ui-control/`) · `godot-testing` (`football-glory`, `.agents/skills/godot-testing/`)

## Rationale

Reasoning and options: see [rationale.md](rationale.md).

## Feature design

**Data model sketch**:
All new models are pure `RefCounted` classes in `src/data/` with explicit static types and zero presentation or addon imports:

- `AudioSettingsData` (persisted at `<root_dir>/settings/audio_settings.json`):
  - `schema_version: int = 1` (required, must equal `1`)
  - `master_volume: float = 0.8` (required, finite, clamped `0.0..1.0`)
  - `muted: bool = false` (required)
  - Methods: `to_dict() -> Dictionary`, `from_dict(data: Dictionary) -> AudioSettingsData`
- `HighlightPlayerFrameData` (in memory only):
  - `player_id: String = ""`
  - `team_id: String = ""`
  - `position: Vector2 = Vector2.ZERO`
  - `facing_dir: Vector2 = Vector2.UP`
  - `shirt_number: int = 1`
  - `role_group: String = ""`
  - `state: String = "recover"`
  - `stamina: float = 100.0`
- `HighlightFrameData` (in memory only, 1:N with `HighlightPlayerFrameData`, 22 players per frame):
  - `tick_index: int = 0`
  - `half_number: int = 1`
  - `clock_seconds: float = 0.0`
  - `home_score: int = 0`
  - `away_score: int = 0`
  - `phase: String = "first_half"`
  - `ball_position: Vector2 = Vector2.ZERO`
  - `ball_velocity: Vector2 = Vector2.ZERO`
  - `ball_owner_player_id: String = ""`
  - `ball_kick_cooldown_ticks: int = 0`
  - `players: Array[HighlightPlayerFrameData] = []`
  - Methods: `static from_match_state(state: MatchStateData) -> HighlightFrameData`, `to_match_state_data(match_id: String = "") -> MatchStateData`
- `HighlightClipData` (in memory only, 1:N with `HighlightFrameData`, capped at `20` clips per match):
  - `clip_id: int = 0` (monotonic per match starting at `1`)
  - `event_type: String = "goal"`
  - `team_id: String = ""`
  - `scorer_player_id: String = ""`
  - `scorer_name: String = ""`
  - `home_score: int = 0`
  - `away_score: int = 0`
  - `half_number: int = 1`
  - `match_minute: int = 0`
  - `trigger_tick_index: int = 0`
  - `frames: Array[HighlightFrameData] = []`

Cardinality:
- One `AudioSettingsData` file per user profile (`user://settings/audio_settings.json`).
- One `HighlightRecorder` per `MatchScreen` session holds `0..20` `HighlightClipData` records.
- Each `HighlightClipData` holds up to `300` `HighlightFrameData` snapshots (`240` pre roll + `60` post roll at `30 Hz`).
- Each `HighlightFrameData` holds `22` `HighlightPlayerFrameData` entries.

**State transitions**:
`HighlightRecorder` capture state:
- `RECORDING` (default during live match ticks): pushes each new `HighlightFrameData` into the 240 frame circular buffer.
- `POST_ROLL` (entered when `event.event_type == "goal"`): freezes the 240 frame pre roll snapshot for the pending clip, continues appending incoming frames up to `60` post roll frames.
  - On `post_roll_count >= 60`: seals the clip, appends to `_clips` (keeping max `20`), emits `clip_ready(clip: HighlightClipData)`, returns to `RECORDING`.
  - On `half_time` or `full_time` while in `POST_ROLL`: seals the pending clip immediately with whatever post roll frames were captured so the goal is never lost.
  - On a second `goal` while in `POST_ROLL`: seals the first clip immediately, starts a new `POST_ROLL` window for the second goal.
  - On `reset()`: clears circular buffer, pending clip, and `_clips`, returns to `RECORDING`.

`MatchScreen` replay playback state:
- `LIVE` (default): `PitchView` renders live `MatchRunner` state; `MatchAudioController` runs live mix.
- `REPLAYING` (entered via automatic `clip_ready` after goal celebration, or user clicking a clip in the `Highlights` list):
  - Saves `_pre_replay_speed_index` and `_pre_replay_was_half_time` / `_pre_replay_was_full_time`.
  - Hides `_goal_banner`, `_debug_overlay_view`, and active half or full time overlays during playback.
  - Pauses `MatchRunner` (`set_speed_multiplier(0.0)`).
  - Steps `_replay_cursor: float` at `30.0 * _replay_speed` (`0.5` or `1.0`) when not replay paused.
  - Renders `_active_clip.frames[int(_replay_cursor)].to_match_state_data()` on `PitchView`.
  - Drives `MatchAudioController` in replay mode (softer crowd, ball kicks via `ball_kick_cooldown_ticks`, one shot goal cheer gated by `_replay_cheer_played` reset on clip start, no whistles).
  - Exits cleanly to `LIVE` when cursor reaches end of clip, user clicks `Skip to Live` / `Close Replay`, user presses `Esc`, user opens `MatchDrawer` (transferring `_pre_replay_speed_index` into `_pre_drawer_speed_index`), or match restarts. Restores `_pre_replay_speed_index` and any prior overlay (`half_time` or `full_time`).

**API surface**:
| Surface | Signature | Key inputs | Key outputs | Access | Key errors |
|---|---|---|---|---|---|
| `SaveRepository.save_audio_settings` | `save_audio_settings(settings: AudioSettingsData) -> SaveResultData` | `settings` (req) | `SaveResultData` (`ok`, `saved_path`, `errors`) | Local | Null settings, bad `schema_version`, non finite volume, write failure |
| `SaveRepository.load_audio_settings` | `load_audio_settings() -> AudioSettingsData` | none | `AudioSettingsData` (defaults on missing or corrupt) | Local | Logs warning and returns defaults, never throws |
| `MatchAudioController.configure` | `configure(settings: AudioSettingsData) -> void` | `settings` (req) | Updates master gain and mute flag | Presentation | Null settings falls back to defaults |
| `MatchAudioController.on_match_event` | `on_match_event(event: MatchEventData, is_replay: bool = false) -> void` | `event`, `is_replay` | Plays whistle or cheer cue per rules | Presentation | Missing stream ignored safely |
| `MatchAudioController.on_state_updated` | `on_state_updated(state: MatchStateData, speed_multiplier: float, is_paused: bool, is_replay: bool = false) -> void` | `state`, `speed_multiplier`, `is_paused`, `is_replay` | Updates crowd loop volume and fires throttled kick cue | Presentation | Null state no op |
| `MatchAudioController.reset_match` | `reset_match() -> void` | none | Resets previous kick cooldown tracker and active cues | Presentation | Safe when called before `_ready()` |
| `HighlightRecorder.reset` | `reset() -> void` | none | Clears buffer, pending clip, and saved clips | Presentation | Safe at any time |
| `HighlightRecorder.record_state` | `record_state(state: MatchStateData) -> void` | `state` (req) | Buffers frame; appends post roll; emits `clip_ready` when complete | Presentation | Null state or duplicate `tick_index` ignored |
| `HighlightRecorder.on_match_event` | `on_match_event(event: MatchEventData, config: MatchConfigData = null) -> void` | `event`, `config` (opt) | Starts post roll on `goal`; flushes on `half_time` / `full_time` | Presentation | Unknown scorer falls back to player ID |
| `HighlightRecorder.get_clips` | `get_clips() -> Array[HighlightClipData]` | none | Shallow copy of sealed clips in chronological order | Presentation | Empty array before first goal |

**Value sourcing**:
| Action | Value produced / displayed | Source |
|---|---|---|
| Save audio settings | `master_volume`, `muted`, `schema_version` | `AudioSettingsData` updated by `MatchScreen` HUD slider and mute button; validated in `SaveRepository` |
| Load audio settings | Initial slider value and mute toggle state | `SaveRepository.load_audio_settings()` from `user://settings/audio_settings.json`, or default `0.8` / `false` |
| Whistle cue | Audio stream trigger for phase or restart | `MatchEventData.event_type` (`kickoff`, `half_time`, `full_time`, `throw_in`, `corner`, `goal_kick`) emitted by `MatchRunner.event_emitted` |
| Ball kick cue | Audio stream trigger on pass, shot, clear, or restart | Edge detection inside `MatchAudioController` comparing `state.ball.kick_cooldown_ticks` against previous frame plus `player.state == "kick"` with minimum cooldown |
| Goal cheer cue | Audio stream trigger on goal | `MatchEventData.event_type == "goal"` live, or crossing `clip.trigger_tick_index` during replay |
| Highlight frame | Ball and 22 player positions, facing, shirt numbers, state, stamina, clock, score | `MatchStateData` snapshot emitted by `MatchRunner.state_updated` at 30 Hz |
| Highlight scorer label | `scorer_name` shown in replay banner and clip list | Looked up from `MatchConfigData.home_club.players` / `away_club.players` by `event.primary_player_id` when sealing the clip (matching `MatchScreen._player_display_name`); falls back to `event.primary_player_id` or `"Goal"` |
| Highlight clip minute and score | `match_minute`, `home_score`, `away_score` | `event.match_minute` and `state.home_score` / `state.away_score` at the goal trigger frame |
| Replay exit restore | Prior speed index and active overlay visibility | Stored in `MatchScreen` (`_pre_replay_speed_index`, `_pre_replay_phase`) when entering `REPLAYING` |

**Key invariants**:
- Zero audio or replay code enters `src/sim/` or `src/data/` presentation imports. Headless tests and `tests/test_scaffold.gd` boundary scans continue to pass unchanged.
- `MatchAudioController` never modifies `MatchStateData`, `MatchConfigData`, or `MatchRng`.
- Audio kick deduplication enforces a deterministic minimum interval of `2` sim ticks so simultaneous player state changes never stack loud pops.
- `HighlightRecorder` ignores duplicate `tick_index` frames so paused redraws never overwrite the 8 second pre roll window with copies of the same frame.
- `HighlightRecorder` keeps at most `20` clips in memory; if exceeded, it drops the oldest clip cleanly while maintaining chronological order.
- A goal scored right before `half_time` or `full_time` still seals a playable clip using all available pre roll and post roll frames.
- Replay playback never mutates the live `MatchRunner` state, tick index, or clock. Exiting a replay always restores the exact pre replay speed index and overlay state.
- Audio volume is always converted linearly from clamped `0.0..1.0` to decibels via `linear_to_db()` with mute silencing playback cleanly.

**Security model**:
- Single player local desktop app. No network endpoints, accounts, or PII.
- `SaveRepository.save_audio_settings()` writes to a fixed relative path `settings/audio_settings.json` under `root_dir` (no user supplied filename or path traversal surface).

**Critical test scenarios**:
- Happy path: live match plays whistle on kickoff, crowd loop during play, ball kick on `kick_cooldown_ticks` edge, goal cheer on goal, records 240 pre roll + 60 post roll frames, seals `HighlightClipData`, auto plays replay after post roll, and exits back to live speed, verifies **AC-1**, **AC-3**, **AC-4**, **AC-6**, **AC-7**, **AC-8**.
- Audio speed and pause gating: pausing silences ambient crowd and blocks live kicks; speeds `3x` and `4x` mute or attenuate kicks while whistle and goal cheer still trigger; replay mode softens crowd (`-6 dB`) and suppresses whistles, verifies **AC-4**, **AC-5**.
- Settings persistence and failure recovery: saving clamped `AudioSettingsData` round trips through `SaveRepository`; corrupt JSON or out of range values return safe defaults without crashing, verifies **AC-2**.
- Highlight edge cases: duplicate `tick_index` frames are ignored while paused; `half_time` / `full_time` during post roll flushes the pending clip immediately; two rapid goals seal the first clip before starting the second; exceeding `20` clips drops the oldest; `reset()` clears all clips and buffer, verifies **AC-6**.
- Replay controls and safety: `Esc` exits replay without leaving `MatchScreen`; `Space` toggles replay Play/Pause; `1` through `4` live speed keys are ignored during replay; opening `MatchDrawer` or restarting cancels replay cleanly; `to_match_state_data()` preserves ball and 22 player positions, shirt numbers, facing, and score, verifies **AC-1**, **AC-7**, **AC-8**.
- Headless boundary check: `src/sim/` and `src/data/` remain free of `AudioServer`, `AudioStreamPlayer`, `Node2D`, `Control`, and `addons/` references, verifies **AC-1**, **AC-3**, **AC-9**.

## Build plan

Ordered for **Tracer Bullet** (thin end to end thread through data, audio/recorder, and `MatchScreen` first, then full polish, persistence, controls, and tests):

1. Add pure `RefCounted` data models (`AudioSettingsData`, `HighlightPlayerFrameData`, `HighlightFrameData`, `HighlightClipData`) under `src/data/` with `to_dict()` / `from_dict()` and `HighlightFrameData.to_match_state_data()`, satisfies **AC-1**.
2. Extend `SaveRepository` with `settings/` directory init, `save_audio_settings()`, and `load_audio_settings()` using atomic writes and safe corrupt fallback, satisfies **AC-2**.
3. Build `MatchAudioController` (`src/render/match_audio_controller.gd`) loading the four `Assets/sounds/` MP3 files with graceful missing stream fallback, event cues, kick edge detection with cooldown dedup, pause/speed attenuation, and replay mix, satisfies **AC-3**, **AC-4**, **AC-5**.
4. Build `HighlightRecorder` (`src/render/highlight_recorder.gd`) with 240 frame circular pre roll, 60 frame post roll, duplicate tick guard, overlapping goal flush, half/full time flush, 20 clip cap, and `clip_ready` signal, satisfies **AC-6**.
5. Wire `MatchAudioController`, `HighlightRecorder`, Mute/Volume controls, `Highlights` clip picker button, automatic post goal replay playback, and the replay transport bar (`Play/Pause`, `0.5x/1x`, `Skip to Live`, `Esc`/`Space` guards) into `MatchScreen`, satisfies **AC-7**, **AC-8**.
6. Add `tests/test_audio_and_highlights.gd` covering all critical scenarios and verify `gdlint`, `gdformat --check`, Godot headless boot, `tests/test_scaffold.gd`, and the full GUT suite, satisfies **AC-9**.

## Consequences

**Positive**:
- Zero coupling between sound/replay presentation and the deterministic headless simulation.
- Reuses all four matching MP3 assets already checked into `Assets/sounds/` with zero new dependencies.
- Reuses `PitchView.apply_state()` and `SaveRepository._atomic_write()`, keeping the codebase small and consistent.
- Compact `HighlightFrameData` records avoid duplicating match stats, pending subs, and AI debug blobs at 30 Hz.

**Negative / tradeoffs**:
- Edge detecting ball kicks in `MatchAudioController` cannot distinguish exact kick power (soft pass vs hard shot) without adding kick power metadata from `src/sim/`.
- Storing up to `20` clips of `300` frames each in memory (`6,000` frames max) trades modest RAM during a match for zero disk I/O and instant playback; clips vanish when leaving or restarting the match.
- MP3 loop seams depend on how the source crowd audio file encodes trailing silence in `Assets/sounds/`.
- During automatic post goal replay, live match flow pauses for roughly 10 seconds unless the manager presses `Skip to Live` or `Esc`.

**Neutral**:
- `MatchRunner` requires no new signals or public APIs; everything hangs off existing `state_updated` and `event_emitted` signals.
- Shot on target and goalkeeper save highlights remain out of scope for this spec and can be enrolled later by extending the trigger list in `HighlightRecorder`.

## Follow-up

- [ ] Verify audio loop smoothness of `freesound_community-football-crowd-3-69245.mp3` and kick volume balance during a real live match playtest.
- [ ] Optional future enhancement: add kick power or explicit shot/save audio cues and highlight triggers if playtests show a need beyond goals.
- [ ] Optional future enhancement: export selected `HighlightClipData` clips as JSON under `user://replays/` if sharing replays becomes valuable.
