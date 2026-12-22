# 0012. Multi Language Localization — Rationale

## Context

> Premise note: Scope row 13 originally mentions UI copy, tactical terms, and match commentary labels. This spec narrows the first pass to **manager UI chrome only** (buttons, headings, dialogs, tabs, status messages, settings, and error prompts) as confirmed during design discovery. Tactical terms, match phase and event commentary labels, stats table copy, and developer AI debug overlay labels are deferred to a follow up pass so this slice proves the full localization pipeline cleanly.

Football Glory currently embeds English user interface copy directly inside UI scripts across `src/ui/`, including `SquadTacticsScreen`, `MatchScreen`, `MatchDrawer`, `DesignGallery`, and shared dialogs. Without a central translation layer, every new screen or string adds to future refactoring cost, and there is no way for non English players to read the interface in their language or test how longer translations affect the desktop and narrow (`< 900px`) layouts.

Several repository constraints shape the design. First, `src/sim/` and `src/data/` must remain strictly headless and deterministic with zero presentation or engine UI coupling, so match logic and replays cannot depend on the active display language. Second, `Assets/fonts/` does not exist on disk yet, so `UiTheme` falls back to Godot's built in `ThemeDB.fallback_font`. Third, `SaveRepository` already provides an atomic JSON persistence pattern under `user://settings/` (established by `AudioSettingsData` in `user://settings/audio_settings.json`). Fourth, `src/ui/squad_tactics_screen.gd` is already 955 lines, so new UI translation wiring belongs primarily in `SquadTacticsView`. Finally, `project.godot` enforces strict static typing (`untyped_declaration=2`), lists `config/features=PackedStringArray("4.8", "Mobile")` while `AGENTS.md` targets Godot 4.7.2, and currently has no `[internationalization]` configuration or autoload singletons.

## Options considered

### Option 1: Godot built in TranslationServer with CSV catalog and typed LocaleManager helper

Use Godot's native CSV import pipeline (`res://data/locales/translations.csv` compiled to `.translation` resources) registered in `project.godot`, wrapped by a small stateless `LocaleManager` helper in `src/ui/` that handles OS detection, persistence coordination, missing key warnings, and `{placeholder}` formatting. Active controls refresh via `NOTIFICATION_TRANSLATION_CHANGED`.

**Pros**:
- Uses Godot's built in, zero dependency translation engine with automatic `NOTIFICATION_TRANSLATION_CHANGED` broadcast across the scene tree.
- Easy to edit in any spreadsheet tool or git diff because all keys and locales live side by side in one CSV file.
- Matches the repository convention of avoiding autoload singletons and keeping `src/sim/` untouched.

**Cons**:
- Requires running Godot `--import` after editing `translations.csv` so compiled `.translation` resources stay up to date for headless test runs.
- CSV does not support gettext plural forms natively, so plural variants need distinct keys (for example `singular` and `plural`) if added later.

### Option 2: GNU gettext PO files (`en.po`, `es.po`) with TranslationServer

Store each language in its own `.po` file, still loaded via `TranslationServer`, and rely on external gettext editors for translation workflows.

**Pros**:
- Industry standard format with native support for plural rules and translator comments.
- Separate files per language reduce merge conflicts when multiple translators work in parallel.

**Cons**:
- Adds format syntax overhead and tooling expectations when there are only two languages maintained inside one small repo.
- Harder to inspect side by side key parity directly in one file without a helper script.

### Option 3: Custom JSON catalogs loaded via DataRegistry

Store `res://data/locales/en.json` and `es.json` files parsed at startup into a custom dictionary service rather than using Godot's `TranslationServer`.

**Pros**:
- Reuses the existing JSON parsing style in `src/data/` and works without Godot `--import` resource compilation.
- Supports nested JSON structures for organizing namespaces.

**Cons**:
- Rebuilds engine functionality (`TranslationServer`, fallback chaining, and `NOTIFICATION_TRANSLATION_CHANGED`) by hand.
- Loses built in compatibility with Godot Control auto translation hooks and Inspector tooling.

## Rationale

Option 1 fits the project's actual size and constraints best. Football Glory already runs on Godot 4.7.2 with no autoload singletons, a strict `src/sim/` boundary, and a single small team maintaining the repository. Using `TranslationServer` with a CSV file avoids inventing a custom translation runtime (Option 3) and avoids gettext tooling overhead (Option 2) while giving us native `NOTIFICATION_TRANSLATION_CHANGED` live updates across both `SquadTacticsScreen` and `MatchScreen`. The only operational tradeoff is remembering to reimport the CSV when keys change, which our GUT parity test and `--import` workflow already guard.
