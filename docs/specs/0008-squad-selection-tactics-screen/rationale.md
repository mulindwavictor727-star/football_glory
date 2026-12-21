# 0008 · Squad Selection and Tactics Screen — Rationale

**Date**: 2026-12-15

## Context

The headless match engine, utility AI, team tactics coordination, and set piece restarts already run end to end, and the data layer (`DataRegistry`, `SaveRepository`, `MatchConfigBuilder`) already supports custom formations, slot anchors, tactical sliders, and local persistence. Right now, however, `scenes/main.tscn` boots directly into `MatchScreen` with hardcoded default clubs and no user interface to manage a squad or tactics before kickoff.

Without a pre match management screen, the defining link between managerial decisions and autonomous football cannot be experienced interactively. The screen must follow `docs/design.md` (`UiTokens`, `UiThemeContext`, `ResponsiveShell`, `PlayerTokenView`) so desktop (`1280x720` minimum) and narrow (`< 900px` width) viewports stay crisp, while keeping `src/sim/` completely decoupled from UI code.

## Options considered

### Option 1: Single `SquadTacticsScreen` workspace with `ResponsiveShell` and `MatchSessionData`

Build one unified pre match screen inside `ResponsiveShell` containing a top match bar and three coordinated panels (Squad and Bench list, Interactive Tactics Pitch, Team Sliders and Slot Inspector) that collapse into tabs below `900px`. A lightweight `MatchSessionData` (`RefCounted`) holds deep cloned working setups and transfers between `SquadTacticsScreen` and `MatchScreen`.

**Pros**:
- Keeps squad, pitch shape, and tactical sliders visible together on desktop without extra navigation clicks.
- Reuses `DataRegistry`, `SaveRepository`, `MatchConfigBuilder`, `ResponsiveShell`, and `UiThemeContext` directly.

**Cons**:
- Requires careful responsive layout handling so the three desktop panels stack cleanly into tabs below `900px`.

### Option 2: Two step wizard (Club and Squad first, then Tactics)

Split club/squad selection and formation/tactics editing into two sequential screens before kickoff.

**Pros**:
- Less information on screen at one time on smaller viewports.

**Cons**:
- Forces repeated Back and Next clicks when checking how a player swap or formation change affects tactical roles.

## Rationale

The Tracer Bullet build approach favors getting the complete manager match day loop working end to end without extra menu layers. A single three column desktop workspace keeps player selection, pitch shape, and tactical sliders in one view so managers immediately see how every change affects the XI, while `ResponsiveShell` already handles the `< 900px` breakpoint cleanly. Deep cloning setups into `MatchSessionData` protects `DataRegistry` presets from accidental mutation and makes returning from `MatchScreen` seamless.
