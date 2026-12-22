# Review, dev (uncommitted feature slice: match audio and highlight replays), 2026-12-23

**Reviewed by**: Devin review subagent (author: feature-12 implementer, model unknown)
**Scope**: 9 files, uncommitted working tree on `dev` (spec 0011; feature-11 debug-overlay hunks in `save_repository.gd` / `match_screen.gd` excluded)
**Verdict**: Approve with nits

## Summary

The change adds four pure `RefCounted` data models, `SaveRepository` audio-settings persistence, a presentation-side `MatchAudioController` (whistle/kick/crowd/cheer with pause, >2x kick muting, and a softer replay mix), a `HighlightRecorder` with a 240/60-frame ring buffer and 20-clip cap, and full `MatchScreen` wiring (HUD mute/volume, Highlights picker, replay transport, Esc/Space guards, drawer handoff). The layering is clean — `src/sim/` and `src/data/` stay headless, kick detection is deterministic, and the recorder correctly handles the event-before-state ordering via score latching. No blockers or majors; the findings are edge-case robustness gaps and minor perf/test-coverage notes.

## Major

(none)

## Minor

### 🟡 Replay can start while `MatchDrawer` is open, leaving speed/pause state inconsistent, `src/ui/match_screen.gd:736-739` (`_on_highlight_item_selected`) and `:749-788` (`_start_replay`)

**Problem**: `_open_drawer()` disables only the pause and speed buttons (`_set_speed_controls_locked`, line 964). The `Highlights` button in the match bar stays enabled, so with the drawer open the user can open the highlights modal and pick a clip. `_start_replay()` does not check `_drawer_open`, so a replay begins on top of the open drawer. `_pre_replay_speed_index` is captured as `_current_speed_index`, which is `0` while the drawer is open. When the drawer later closes, `_close_drawer()` restores `_pre_drawer_speed_index` (live `advance_frame` stays gated by the `_replaying` early-return in `_process`, so the sim does not actually run underneath — good), but `_exit_replay()` then calls `_set_speed_index(_pre_replay_speed_index)` = `0`, leaving the match paused even though the drawer's remembered speed was e.g. `2x`.

**Why it matters**: Spec AC-8 only specifies the drawer-opens-during-replay direction (`_open_drawer` correctly transfers `_pre_replay_speed_index` into `_pre_drawer_speed_index`, lines 936-941). The reverse direction is unhandled and produces a silently paused match that the user must manually resume. Reachable through normal UI clicks, not just tests.

**Suggested fix**: Either disable the Highlights button while `_drawer_open`, or have `_start_replay()` refuse/close the drawer first (mirroring `_on_highlight_clip_ready`'s `_drawer_open` guard at line 744, which only covers the auto-replay path).

### 🟡 Pre-replay overlay flags are captured from `Control.visible`, which lags the state that can trigger the clip seal, `src/ui/match_screen.gd:754-755` and `:795-796`

**Problem**: `_start_replay()` records `_pre_replay_was_half_time` / `_pre_replay_was_full_time` from `_halftime_overlay.visible` / `_fulltime_overlay.visible`. Those flags are only updated in `_update_overlays()`, which runs inside `_on_state_updated` — *after* `event_emitted`. `HighlightRecorder.on_match_event()` seals a pending clip on `half_time`/`full_time` events (spec AC-6's "goal right before half/full time" case), and `MatchRunner.step_tick()` emits events before `state_updated` (match_runner.gd:255-260). If a pending clip is ever flushed by a boundary event, `clip_ready` → `_start_replay()` runs while the overlays still show the previous phase, so both flags are `false`; the subsequent `state_updated` for `half_time`/`full_time` then early-returns on `if _replaying: return` (line 795) and `_update_overlays()` never runs for that state. On exit, the overlay is not restored — and since the match then sits idle at `half_time` with no further `state_updated`, the Continue button never reappears (soft-lock); at `full_time` the ratings/report UI is lost.

**Why it matters**: Currently masked by sim timing — post roll seals ~3 ticks before the earliest possible boundary event (60-tick goal pause + ~2 transition ticks vs 60-frame post roll), so a pending clip at the boundary appears unreachable today. But the spec explicitly requires this edge case, the detection mechanism is fragile, and any future `MatchFlow` timing change turns it into a soft-lock rather than a visible bug.

**Suggested fix**: Derive the pre-replay phase from `MatchRunner.get_match_state().phase` (or the recorder's latched frame) instead of overlay visibility, and/or let `_on_state_updated` still run `_update_overlays(state)` (with visibility suppressed during replay) rather than returning before it.

### 🟡 `_render_replay_frame()` runs every `_process` frame even when paused or the frame index is unchanged, `src/ui/match_screen.gd:791-800, 803-826`

**Problem**: `_advance_replay()` calls `_render_replay_frame(frame_index)` unconditionally each frame. When `_replay_paused` is true the cursor does not advance, yet `PitchView.apply_state()` (22 player tokens + `queue_redraw()`) and `MatchAudioController.on_state_updated()` still execute at display rate. At 0.5x replay speed the same frame is also re-applied ~4 times per advance.

**Why it matters**: Wasted per-frame work during a paused replay; `apply_state` iterates all players and forces a redraw every display frame regardless of change. Small, but it's a hot path running at up to 240 Hz on high-refresh displays.

**Suggested fix**: Track the last rendered `frame_index` and skip `_render_replay_frame()` when it has not changed (or when paused and the index is stable).

### 🟡 Test gaps around replay lifecycle transitions, `tests/test_audio_and_highlights.gd`

**Problem**: Coverage is good for data models, `SaveRepository`, recorder windowing/cap/overlap, audio gating, and the drawer handoff, but several AC-7/AC-8 behaviours are only exercised through direct private-method calls rather than the paths that matter: there is no test that `clip_ready` → `_on_highlight_clip_ready` → `_start_replay` auto-plays after post roll; no test that `_advance_replay()` reaching end-of-clip calls `_exit_replay()`; no test that the replay cheer fires via `frame.tick_index >= trigger_tick_index` inside `_render_replay_frame()` (only `trigger_replay_cheer()` is called directly); and no test that `_exit_replay()` restores the live pitch state via `_pitch_view.apply_state(live_state)`.

**Why it matters**: AC-9 asks for "MatchScreen replay state transitions"; the auto-play trigger and clip-end exit are the two transitions least covered, and both are where the ordering bugs above would hide.

**Suggested fix**: Add a test that feeds `recorder.record_state`/`on_match_event` sequences through a real `MatchScreen` (or calls `_on_highlight_clip_ready` and steps `_advance_replay` with a large delta) and asserts replay start/end and speed restoration.

## Nits

- ⚪ `src/ui/match_screen.gd:45,757` — `_replay_is_on_demand` is written in `_start_replay()` but never read anywhere; dead state.
- ⚪ `src/render/match_audio_controller.gd:60-71` — `reset_match()` does not clear `_cue_counts`, so `get_cue_play_count()` accumulates across matches (test-only counter, but misleading if reused).
- ⚪ `src/render/match_audio_controller.gd:188-190` — `mp3.loop = true` mutates the shared `ResourceLoader`-cached `AudioStreamMP3`; harmless today (single consumer) but worth a comment or `duplicate()` if the stream is ever reused.
- ⚪ `src/render/match_audio_controller.gd:39,62,75,117` — the `-100` sentinel for "no kick yet" is a magic number repeated four times; a named constant would match the file's otherwise careful constant style.
- ⚪ `src/ui/match_screen.gd:683-684,736-739` — `_start_replay()` does not hide `_highlights_modal`; an auto `clip_ready` while the modal is open leaves it floating over the replay (Esc then exits the replay before closing the modal, per the spec'd ordering — acceptable, but slightly odd UX).
- ⚪ `src/ui/match_screen.gd:847-861` — `_exit_replay()` restores halftime/fulltime overlays and debug overlay but not `_goal_banner`; harmless in practice (the 3 s banner would have expired during the ~10 s replay anyway) but "exact prior screen state" is approximated.
- ⚪ `src/data/audio_settings_data.gd:23-25` — `from_dict()` truncates a float `schema_version` like `1.5` to `1`; the `SaveRepository` load path pre-validates so this is only reachable via direct misuse.
- ⚪ `src/render/highlight_recorder.gd:63-65` — `on_match_event(event, config, state)` adds a third parameter not shown in the spec's API table (`(event, config = null)`); the rationale does sanction passing state, so this is a doc-table divergence only.

## Strengths

- `HighlightRecorder` is genuinely well designed: O(1) chronological ring snapshot, duplicate `tick_index` guard for paused redraws, overlapping-goal flush before starting the next post roll, immediate seal on `half_time`/`full_time`, 20-clip FIFO cap, and score latching that correctly handles `event_emitted` firing before `state_updated` — the trickiest ordering in the feature is handled explicitly and tested.
- `MatchAudioController` keeps all tuning as named typed constants (`WHISTLE_DB`, `KICK_COOLDOWN_TICKS`, `REPLAY_CROWD_OFFSET_DB`, etc.), degrades gracefully per-stream when an MP3 is missing, dedupes kicks deterministically, and routes volume through `linear_to_db()` with a `-80 dB` silent floor so muted/zero-volume never produces `-inf`.
- `SaveRepository.save_audio_settings()`/`load_audio_settings()` faithfully mirror the `_load_tactic()` schema/type-check pattern, reuse `_atomic_write()` and `_recover_interrupted_saves()`, strictly reject invalid saves without rewriting, and return safe defaults on missing/corrupt files — all covered by dedicated tests including bad-type and clamping cases.
- Test suite is thorough and spec-traced (`# covers: AC-N` on every test), uses `add_child_autofree`, real temp `SaveRepository` roots with cleanup, and exercises private MatchScreen state transitions the way the rest of the GUT suite does.

## Test coverage

`tests/test_audio_and_highlights.gd` (510 lines, 7 tests) covers AC-1 through AC-8 substantively: settings round-trip/clamping, corrupt and bad-type fallback, recorder 240/60 windowing, duplicate ticks, overlapping goals, half/full-time flush, 20-clip cap with chronological `clip_id` order, scorer-name resolution, frame fidelity, audio stream loading, whistle/kick/cheer gating, pause and >2x muting, replay mix (-6 dB crowd, one-shot cheer), mute/volume persistence via `drag_ended`, highlights modal newest-first ordering, Esc/Space/speed-key guards, and the drawer speed-index handoff. Gaps noted in Minor #4: auto `clip_ready` → replay start, end-of-clip exit, frame-tick-triggered replay cheer, and live-state restore on exit are untested.

## Scope note

Reviewed only the feature-12 hunks. `save_repository.gd`'s `ensure_directory("logs")`/`save_diagnostic_log()` and `match_screen.gd`'s debug overlay panel, `D` hotkey, and Export Log code belong to feature 11 (spec 0010) and were excluded per instructions; the audio/highlight code does interact with them (`_debug_overlay_view` hide/restore in `_start_replay`/`_exit_replay`, `_overlay_visible` restore), which is expected cross-feature coupling but means the two slices cannot be reverted independently without touching these lines. `# gdlint: disable=max-file-lines` at `match_screen.gd:1` now covers a ~1530-line file shared by both features.
