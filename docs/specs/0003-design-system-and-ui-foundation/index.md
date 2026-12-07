# 0003. Design System and UI Foundation

**Date**: 2026-12-07
**Status**: Proposed

## Summary

Football Glory will adopt the dark navy base from the existing Touchline prototype inside `Assets/ui_design_patterns/` and make screen accent and highlight themes dynamic per team. A typed design token script (`UiTokens`), runtime `Theme` builder (`UiTheme`), and theme context (`UiThemeContext`) automatically shift screen accents, active borders, and badges to match whichever club the user is managing or browsing, then revert cleanly to the neutral gold default when returning to unrelated screens. A `ContrastGuard` helper keeps every dynamic club color WCAG AA readable on dark panels and green pitch turf, while shared components and a live gallery prove scaling from desktop (`1280x720` minimum) down to a narrow layout mode below `900px` width.

## Requirements

**User stories**:
- As a manager, I want screen accent colors and highlights to adapt dynamically to the football team I am managing or browsing and revert when I return to unrelated screens so that every club feels distinct without losing readability.
- As a manager, I want player tokens on the pitch and tactics board to show team kits, shirt numbers, role codes, and stamina or selection state clearly so that I can read team shape and instructions at a glance.
- As a manager, I want desktop keyboard shortcuts and responsive layouts that adapt cleanly to narrower viewports so that match controls stay fast on desktop and remain ready for future mobile builds.

**Acceptance criteria**:
- **AC-1**: `docs/design.md` documents the full visual language derived from `Assets/ui_design_patterns/`: color palette tokens, typography scale (`Barlow Condensed`, `Inter`, `JetBrains Mono`), spacing grid (`4px` base unit), contrast rules, shared component anatomy, player token anatomy, and keyboard shortcuts.
- **AC-2**: `UiTokens` and `UiTheme` under `src/ui/theme/` provide a single typed source of truth for colors, spacing, corner radii, and font sizes, loading local `.ttf` fonts from `Assets/fonts/` when present and falling back cleanly to Godot default fonts without error if any font file is missing.
- **AC-3**: `ContrastGuard` (shared pure helper usable by both `src/ui/` and `src/render/`) enforces WCAG AA text contrast (`>= 4.5:1`) on dynamic `ClubData` and `KitPaletteData` accents by automatically selecting dark (`#07111d`) or light (`#e9eef2`) foreground text, clamping UI badge accent luminance, and signaling when a pitch kit requires a high contrast outline ring against green turf.
- **AC-4**: Shared base components under `src/ui/components/` (`PanelCard`, `ActionButton`, `BadgePill`, `StatBar`) and `ResponsiveShell` render with consistent theme styles, support focus outlines, and switch cleanly between desktop sidebar mode (`>= 900px` viewport width) and narrow compact bar mode (`< 900px` viewport width) without clipping or overlapping controls.
- **AC-5**: `PlayerTokenView` under `src/render/` (and reusable preview widget for UI/tactics) renders a player token with primary/secondary kit fill, turf contrast ring when needed, high contrast shirt number, compact role group badge (`GK`, `DEF`, `MID`, `FWD`), and optional stamina/selection ring without depending on `src/sim/` internals.
- **AC-6**: Standard `InputMap` actions (`match_toggle_pause` on `Space`, `match_speed_1` on `1`, `match_speed_2` on `2`, `match_speed_3` on `3`, `match_speed_4` on `4`, `ui_back_menu` on `Esc`, `debug_toggle_overlay` on `D`, plus standard `ui_focus_next`/`ui_focus_prev`) are registered cleanly via `UiInputConfig` without breaking existing `project.godot` defaults.
- **AC-7**: A runnable `DesignGallery` scene (`scenes/design_gallery.tscn` and `src/ui/design_gallery.gd`) showcases typography, color tokens, club contrast pairings from `DataRegistry`, live club theme switching across clubs and neutral screens, all shared components, `PlayerTokenView` states, and live narrow/desktop resizing, and headless GUT tests under `tests/test_ui_foundation.gd` verify token invariants, contrast math, missing font fallback, `ResponsiveShell` breakpoint switching, dynamic club theme switching, and `InputMap` registration.
- **AC-8**: `UiThemeContext` resolves the active `ClubThemePalette` from the current screen scope (`NEUTRAL`, `MANAGED_CLUB`, or `BROWSED_CLUB`), dynamically updates `UiTheme` and subscribed `ResponsiveShell` / component accents when the user opens or browses a different club, and automatically reverts to the `MANAGED_CLUB` or `NEUTRAL` gold palette when navigating back to an unrelated screen.

## Decision

**Chosen option**: Option 1: Typed `UiTokens` plus runtime `UiTheme` builder, `UiThemeContext` dynamic club theming, shared `Control` primitives, and `ContrastGuard` helper.

Define all base visual constants in `UiTokens`, build and update a shared Godot `Theme` via `UiTheme` and `UiThemeContext` so screen accents dynamically follow the active or browsed club (reverting on unrelated screens), enforce accessible club and turf contrast through `ContrastGuard`, and prove scaling and readability in `DesignGallery` before Slice 1 screens are built.

## Rationale

Reasoning, problem context, evaluated options, and tradeoffs: see [rationale.md](rationale.md).

## Feature design

**Data model sketch**:
No persistent JSON schema or `user://` save format is added; this feature consumes `ClubData` and `KitPaletteData` from `0002` read only and defines in memory presentation helpers:

| Type | Layer | Key Fields / Constants | Purpose |
|---|---|---|---|
| `UiTokens` (`RefCounted`) | `src/ui/theme/` | Palette (`BG_CANVAS`, `BG_PANEL`, `BG_PANEL_ELEVATED`, `BORDER_SUBTLE`, `BORDER_LIGHT`, `TEXT_PRIMARY`, `TEXT_MUTED`, `TEXT_FAINT`, `ACCENT_GOLD`, `ACCENT_GREEN`, `STATE_DANGER`, `STATE_WARNING`), spacing (`SPACE_1`..`SPACE_8` on `4px` grid), radii (`RADIUS_SM = 4`, `RADIUS_MD = 8`, `RADIUS_LG = 12`), font sizes (`FONT_XS = 11`..`FONT_2XL = 28`), breakpoint (`NARROW_BREAKPOINT_PX = 900.0`) | Single typed source of truth for UI dimensions and colors |
| `UiTheme` (`RefCounted`) | `src/ui/theme/` | `build_theme(font_dir := "res://Assets/fonts") -> Theme`, `apply_club_palette(theme: Theme, palette: ClubThemePalette) -> void`, `FONT_PATHS: Dictionary` | Constructs the shared `Theme` with `StyleBoxFlat` panel/button states, safe `.ttf` fallback, and dynamic club accent recoloring |
| `ClubThemePalette` (`RefCounted`) | `src/ui/theme/` | `club_id: String`, `primary: Color`, `secondary: Color`, `accent: Color`, `accent_soft: Color`, `text_on_accent: Color`, `is_neutral: bool` | Resolved, WCAG checked color set derived from `KitPaletteData` or neutral gold |
| `UiThemeContext` (`RefCounted`) | `src/ui/theme/` | `managed_club: ClubData`, `browsed_club: ClubData`, `screen_scope: String` (`NEUTRAL`, `MANAGED_CLUB`, `BROWSED_CLUB`), signal `palette_changed(palette: ClubThemePalette)` | Tracks active vs browsed club and reverts cleanly to `MANAGED_CLUB` or `NEUTRAL` on unrelated screens |
| `ContrastGuard` (`RefCounted`) | `src/ui/theme/` (pure math, zero `Control` lock) | `relative_luminance(c: Color) -> float`, `contrast_ratio(a: Color, b: Color) -> float`, `pick_text_color(bg: Color) -> Color`, `safe_club_accent(raw: Color) -> Color`, `needs_turf_outline(kit_primary: Color, turf_color: Color) -> bool` | Guarantees WCAG AA text readability and pitch kit visibility |
| `PlayerTokenSpec` (`RefCounted`) | `src/render/` | `shirt_number: int`, `role_group: String` (`GK`, `DEF`, `MID`, `FWD`), `primary_color: Color`, `secondary_color: Color`, `number_color: Color`, `stamina_ratio: float` (`0.0..1.0`), `is_selected: bool`, `show_stamina_ring: bool` | Pure presentation input for `PlayerTokenView` |

**State transitions**:
- `UiThemeContext.screen_scope`: `NEUTRAL` (Touchline gold `#d8b36b` on unrelated screens such as Main Menu, Club Selection, or League) -> `MANAGED_CLUB` (uses `managed_club.home_kit` via `ContrastGuard`) -> `BROWSED_CLUB` (temporarily overrides with `browsed_club.home_kit` while inspecting another team) -> automatically clears `browsed_club` and reverts to `MANAGED_CLUB` or `NEUTRAL` when navigating to an unrelated screen.
- `ResponsiveShell.layout_mode`: `DESKTOP` (`viewport.size.x >= 900.0`, left navigation rail `234px` wide plus main content area) <-> `NARROW` (`viewport.size.x < 900.0`, top header bar plus bottom/compact navigation strip and full width content area), evaluated on `resized` signal.
- `ActionButton.variant`: `PRIMARY` (gold accent fill, dark `#07111d` text), `SECONDARY` (`#102033` panel fill, subtle `#263b4d` border, light text), `GHOST` (transparent fill, muted text, hover tint), `DANGER` (crimson tint, light text); each supports `NORMAL`, `HOVER`, `PRESSED`, `DISABLED`, and `FOCUS` (`2px` `#d8b36b` outline).

**API surface**:

| Entry point | Signature / Method | Key inputs | Key outputs | Auth | Key errors |
|---|---|---|---|---|---|
| `UiTheme` | `build_theme(font_dir := "res://Assets/fonts") -> Theme` | `font_dir: String` | Configured `Theme` resource | Local | Missing `.ttf` logs warning once and falls back to Godot default font |
| `UiTheme` | `apply_club_palette(theme: Theme, palette: ClubThemePalette) -> void` | `theme`, `ClubThemePalette` | Updates primary/focus/accent `StyleBoxFlat` styles in place | Local | Null `theme` ignored cleanly |
| `UiThemeContext` | `set_managed_club(club)`, `browse_club(club)`, `set_screen_scope(scope)`, `resolve_palette() -> ClubThemePalette` | `ClubData` (opt), `scope: String` | Active `ClubThemePalette`; emits `palette_changed` when resolved club or scope changes | Local | Switching `screen_scope` to `NEUTRAL` or `MANAGED_CLUB` clears `browsed_club` override |
| `ContrastGuard` | `pick_text_color(bg: Color) -> Color` | `bg: Color` | `#07111d` or `#e9eef2` (whichever yields higher contrast) | Local | None (pure math) |
| `ContrastGuard` | `safe_club_accent(raw: Color) -> Color` | `raw: Color` | Clamped `Color` safe for UI pill/header backgrounds | Local | None (pure math) |
| `ContrastGuard` | `needs_turf_outline(kit_primary: Color, turf_color: Color) -> bool` | `kit_primary`, `turf_color` | `true` when contrast ratio `< 2.2` against turf | Local | None (pure math) |
| `ResponsiveShell` | `set_nav_items(items: Array[Dictionary])`, `set_active_route(route_id: String)`, `set_club_theme(club: ClubData)` | Nav item descriptors, `route_id`, `ClubData` | Emits `route_selected(route_id: String)` and switches `DESKTOP`/`NARROW` layout | Local | Unknown `route_id` ignored cleanly |
| `PlayerTokenView` | `apply_spec(spec: PlayerTokenSpec)` | `PlayerTokenSpec` | Updates `Node2D` kit circle, collar/secondary arc, contrast ring, shirt number, role badge, stamina/selection arc | Local | Clamps `stamina_ratio` to `0.0..1.0`; defaults unknown role to `MID` |
| `UiInputConfig` | `register_default_actions() -> void` | None | Idempotently registers `InputMap` actions and key events | Local | Skips existing actions without duplicating events |

**Value sourcing**:

| Action | Value produced / displayed | Source |
|---|---|---|
| Apply base palette and spacing | Background, panel, border, text, gold, and pitch green hex values; `4px` spacing multiples | `UiTokens` constants derived from `Assets/ui_design_patterns/src/styles.css` |
| Load display, body, and mono fonts | `FontFile` resources for `Barlow Condensed`, `Inter`, and `JetBrains Mono` | `Assets/fonts/*.ttf` loaded by `UiTheme.build_theme()`, or Godot default font if absent |
| Render dynamic screen theme and club headers | Active `ClubThemePalette` (`primary`, `secondary`, `accent`, `text_on_accent`) | `UiThemeContext.resolve_palette()`: uses `browsed_club.home_kit` in `BROWSED_CLUB` scope, `managed_club.home_kit` in `MANAGED_CLUB` scope, and `UiTokens.ACCENT_GOLD` in `NEUTRAL` scope, each passed through `ContrastGuard` |
| Render player pitch token | Shirt number, role group badge (`GK`, `DEF`, `MID`, `FWD`), kit colors, and optional turf outline ring | `PlayerData.shirt_number` and `natural_position` (mapped to role group) or `TacticalSlotData.position_code`, `KitPaletteData` (from `MatchConfigData`), and `UiTokens.PITCH_TURF` checked via `ContrastGuard.needs_turf_outline()` |
| Adapt shell to viewport width | `DESKTOP` (`>= 900px`) vs `NARROW` (`< 900px`) layout mode | `get_viewport_rect().size.x` compared against `UiTokens.NARROW_BREAKPOINT_PX` |
| Handle keyboard shortcuts | Pause/play, speed `1x` to `4x`, back/menu, debug toggle | `InputMap` actions registered by `UiInputConfig.register_default_actions()` |

**Key invariants**:
- `src/sim/` and `src/data/` never import `src/ui/`, `src/render/`, `Theme`, `Control`, or `Node2D` (existing layer isolation from `0001` and `0002`).
- `ContrastGuard.pick_text_color(bg)` always returns a foreground color achieving at least `4.5:1` contrast against `#07111d` or `#e9eef2` for any opaque background color.
- `UiTheme.build_theme()` never crashes or returns `null` when `Assets/fonts/` is empty or missing a `.ttf` file.
- `ResponsiveShell` keeps minimum touch/click target height `>= 36px` on desktop and `>= 44px` in narrow mode.
- `UiInputConfig.register_default_actions()` is idempotent (calling it multiple times in tests or scene boots does not duplicate `InputEventKey` bindings).
- `UiThemeContext` always clears any temporary `browsed_club` override when `screen_scope` transitions to `NEUTRAL` or `MANAGED_CLUB`, ensuring unrelated screens never retain another team's colors.

**Security model**:
- Local offline UI layer with no network requests, no user credentials, and no external asset fetches at runtime.

**Critical test scenarios**:
- Happy path: `UiTheme.build_theme()` produces a valid `Theme` with panel, button, label, and progress bar styles; `DesignGallery` boots cleanly and switches `ResponsiveShell` between `1280x720` (`DESKTOP`) and `760x900` (`NARROW`), verifies **AC-2**, **AC-4**, and **AC-7**.
- Contrast guard: `ContrastGuard.pick_text_color()` returns dark text on bright yellow/white kits (`>= 4.5:1`) and light text on deep navy/crimson kits (`>= 4.5:1`), and `needs_turf_outline()` returns `true` for green kits matching pitch turf, verifies **AC-3**.
- Missing font fallback: calling `UiTheme.build_theme("res://nonexistent_fonts")` succeeds without errors and returns a valid fallback `Theme`, verifies **AC-2**.
- Player token and role mapping: `PlayerTokenView` maps all position codes (`GK`, `CB`, `FB`, `DM`, `CM`, `AM`, `W`, `ST`) into readable `GK`, `DEF`, `MID`, `FWD` badges and clamps stamina values safely, verifies **AC-5**.
- InputMap idempotency: calling `UiInputConfig.register_default_actions()` twice registers all `7` match/UI actions with exact single key bindings and zero duplicates, verifies **AC-6**.
- Dynamic club theme switching: setting a managed club, browsing another team (`BROWSED_CLUB`) to switch screen accents, and returning to an unrelated `NEUTRAL` screen updates and restores `ClubThemePalette` and `Theme` styles cleanly, verifies **AC-8**.

## Build plan

Ordered following **Tracer Bullet** slicing so the typed tokens, theme, and contrast core compile and render first, then shared components, pitch token view, shortcuts, documentation, and verification tests complete the foundation:

1. [ ] Create `src/ui/theme/ui_tokens.gd`, `src/ui/theme/contrast_guard.gd`, `src/ui/theme/club_theme_palette.gd`, `src/ui/theme/ui_theme_context.gd`, and `src/ui/theme/ui_theme.gd` with palette/spacing/typography constants, WCAG contrast helpers, dynamic club theme switching/reversion, and safe `Assets/fonts/` loading with default font fallback, satisfies **AC-2**, **AC-3**, **AC-8**.
2. [ ] Create `src/ui/input/ui_input_config.gd` and wire default `InputMap` registration (`Space`, `1` to `4`, `Esc`, `D`, focus navigation) cleanly into boot/UI initialization, satisfies **AC-6**.
3. [ ] Implement shared base components under `src/ui/components/` (`panel_card.gd`, `action_button.gd`, `badge_pill.gd`, `stat_bar.gd`) and `src/ui/layout/responsive_shell.gd` (`>= 900px` desktop rail vs `< 900px` narrow bar, reacting live to `UiThemeContext`), satisfies **AC-4**, **AC-8**.
4. [ ] Implement `src/render/player_token_view.gd` (`Node2D` pitch token with kit colors, turf contrast ring, shirt number, role group badge, and optional stamina/selection ring) plus a `Control` wrapper or preview support for UI boards, satisfies **AC-5**.
5. [ ] Author `docs/design.md` capturing the Touchline visual language, token table, typography scale, contrast rules, component specs, player token anatomy, and shortcut reference, satisfies **AC-1**.
6. [ ] Build `scenes/design_gallery.tscn` (`src/ui/design_gallery.gd`) showcasing tokens, `DataRegistry` club contrast pairings, live club theme switching across clubs and neutral screens, components, `PlayerTokenView` states, and viewport resizing, plus headless GUT tests in `tests/test_ui_foundation.gd`, satisfies **AC-1**, **AC-2**, **AC-3**, **AC-4**, **AC-5**, **AC-6**, **AC-7**, **AC-8**.

## Consequences

**Positive**:
- Establishes one shared dark navy, gold, and pitch green visual language across all Slice 1 through Slice 4 screens without duplicating hex codes or margins.
- Protects readability when built in or future clubs use bright, dark, or green primary kits via `ContrastGuard`.
- Proves desktop to narrow viewport adaptation (`900px` breakpoint) early so later mobile builds do not require rewriting screen layouts.
- Keeps headless simulation and data tests fast and isolated because `src/sim/` and `src/data/` remain free of UI dependencies.

**Negative / tradeoffs**:
- Building `StyleBoxFlat` styles in `UiTheme` code instead of editing `.tres` files by hand means visual tweaks happen in GDScript and require running the gallery scene (or Godot editor) to inspect.
- Bundling `Barlow Condensed`, `Inter`, and `JetBrains Mono` `.ttf` files adds font binary weight to `Assets/fonts/` once downloaded, while missing files temporarily fall back to Godot's built in font.
- Maintaining `docs/design.md` alongside `UiTokens` requires updating both if tokens change in later slices.

## Follow-up

- [ ] Download and commit the open source `.ttf` font files (`Barlow Condensed`, `Inter`, `JetBrains Mono`) into `Assets/fonts/` when network/TLS access is available so the bundled typography renders identically to `Assets/ui_design_patterns/`.
- [ ] Run `/sync` after Feature 4 ships to record `src/ui/AGENTS.md` and `src/render/AGENTS.md` conventions if needed.
