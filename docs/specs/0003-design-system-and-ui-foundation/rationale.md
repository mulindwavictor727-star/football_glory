# 0003. Design System and UI Foundation Rationale

## Context

Football Glory already has a decoupled simulation and data foundation (`0001` and `0002`) plus a visual prototype inside `Assets/ui_design_patterns/` (Touchline). Before building Slice 1's live 2D pitch view and Slice 3's squad and tactics screens, the UI and rendering layers need a shared visual language, reusable `Control` primitives, responsive layout rules, readable player tokens, and standard keyboard shortcuts.

Without a shared design system up front, each screen in `src/ui/` would invent its own colors, font sizes, margins, and button styles, leading to visual drift and painful rework when adapting desktop layouts (`1280x720` and `1920x1080`) for narrower or mobile viewports later. At the same time, clubs carry arbitrary `KitPaletteData` hex colors that can clash with dark panels or green pitch turf if rendered raw.

## Options considered

### Option 1: Typed `UiTokens` plus runtime `UiTheme` builder, shared `Control` primitives, and `ContrastGuard` helper

Define all colors, spacing, corner radii, and typography sizes in a typed `UiTokens` script, construct and dynamically recolor the shared Godot `Theme` in `UiTheme` via `UiThemeContext` (loading `Assets/fonts/*.ttf` when present with automatic default font fallback), and pair it with `ContrastGuard`, `ResponsiveShell`, `PlayerTokenView`, `UiInputConfig`, and a `DesignGallery` preview scene. Each screen declares whether it is `NEUTRAL` (unrelated to a club), `MANAGED_CLUB`, or `BROWSED_CLUB`, so browsing another team shifts screen accents to that club's colors and navigating back to an unrelated screen reverts cleanly.

**Pros**:
- Single typed source of truth (`UiTokens`) that GUT tests can inspect and assert headlessly without parsing `.tres` text files.
- Graceful font fallback lets development and CI run cleanly even before `.ttf` binaries are added to `Assets/fonts/`.
- `ContrastGuard` solves both UI club accent readability and pitch turf kit visibility in one testable helper.

**Cons**:
- Tuning padding or borders happens in GDScript rather than dragging sliders in Godot's visual Theme Inspector.
- Requires keeping `docs/design.md` and `UiTokens` synchronized when new tokens are introduced.

### Option 2: Pure `.tres` Theme resource authored in the Godot Editor

Create a `default_theme.tres` resource manually in the Godot Inspector and attach it to the root scene, adding minimal per script styling only when needed.

**Pros**:
- Immediate visual feedback inside the Godot Editor Theme previewer.
- Zero GDScript boilerplate for constructing `StyleBoxFlat` instances.

**Cons**:
- `.tres` theme files are verbose to diff in code review and harder to validate in headless GUT tests.
- Dynamic club accent tinting and WCAG contrast checks still require GDScript helpers outside the `.tres` file.

### Option 3: `docs/design.md` specification only, deferring Godot Theme and components to Slice 1

Document the Touchline palette, typography, and layout rules in `docs/design.md` now, and implement Godot `Theme` and UI widgets piecemeal as Slice 1 and Slice 3 screens are built.

**Pros**:
- Fastest path to closing Feature 4 with zero new `.gd` or `.tscn` code.

**Cons**:
- Defers testing responsive breakpoints, font fallback, and kit contrast until Slice 1 and Slice 3 are already in flight, risking rework across multiple screens.

## Rationale

Option 1 is the right fit for Football Glory's Tracer Bullet workflow and strict GDScript architecture. Keeping tokens in typed GDScript (`UiTokens` and `UiTheme`) makes visual invariants, font fallback, and WCAG contrast math directly testable in headless GUT runs, matching the verification bar already established in `0001` and `0002`.

Drawing directly from `Assets/ui_design_patterns/` avoids inventing a visual direction from scratch while translating its dark navy (`#07111d`, `#0d1a28`, `#102033`) and warm gold (`#d8b36b`) hierarchy into native Godot `Control` primitives. Adding `ContrastGuard` and `PlayerTokenView` in the foundation ensures that Slice 1's 2D pitch and Slice 3's tactics board both inherit readable, clash safe club kits and clear role badges from day one.
