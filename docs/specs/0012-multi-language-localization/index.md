# 0012. Multi Language Localization

**Date**: 2026-12-23
**Status**: Accepted

> Decision history (`Context`, `Options considered`, `Rationale`) lives in [rationale.md](rationale.md). Verification checklist lives in [verify.md](verify.md).

## Summary

This feature adds multi language support for the manager user interface across Football Glory using Godot's built in `TranslationServer` (the engine's translation lookup service) and a single CSV catalog (`res://data/locales/translations.csv`) for English (`en`) and Spanish (`es`). A small static `LocaleManager` helper handles first launch OS locale detection, missing key warnings, and `{placeholder}` formatting without adding any autoload singleton. Players can switch between English and Spanish at runtime from both `SquadTacticsView` and `MatchScreen`, and their choice is saved atomically to `user://settings/locale_settings.json` through `SaveRepository`. Simulation and data code stay completely free of localization calls.

## Requirements

**User stories**:
- As a player, I want the manager interface to start in my operating system language when supported (or English otherwise) so that the game feels immediately readable on first launch.
- As a player, I want to switch between English and Spanish at any time from the pre match screen or live match bar so that I can change languages without restarting the game.
- As a player, I want my language choice remembered between sessions so that I do not have to pick it again each time I open the game.
- As a developer, I want automated checks on translation key completeness, placeholder consistency, and simulation isolation so that missing strings or broken formatting are caught before merge.

**Acceptance criteria**:
- **AC-1**: On a fresh install with no saved preference, the app detects the operating system language and selects Spanish (`es`) when supported, otherwise defaults to English (`en`).
- **AC-2**: Choosing a language persists `LocaleSettingsData` atomically to `user://settings/locale_settings.json` through `SaveRepository` and restores that choice on the next launch. A missing file triggers OS locale detection (so an explicit English choice stays English even on a Spanish OS), while a corrupt or incompatible file logs a warning and falls back to `"en"`.
- **AC-3**: All in scope manager UI chrome strings (buttons, headings, dialogs, tabs, status messages, settings labels, and UI error prefixes) resolve through namespaced keys stored in `res://data/locales/translations.csv` for both `en` and `es`. Club names, player names, user saved custom tactic names, and raw backend `SaveRepository`/`MatchConfigBuilder` detail strings remain untouched data after any localized prefix.
- **AC-4**: A compact `OptionButton` showing native language names (`English`, `Español`) with locale code metadata appears in `SquadTacticsView._build_match_bar()` and in a compact top right control on `MatchScreen` beside or above the `Scoreboard`. Switching it updates active UI controls immediately via `retranslate()` and `NOTIFICATION_TRANSLATION_CHANGED` without restarting the app or match, and syncs the other screen's picker without looping.
- **AC-5**: When a translation key is missing in the active locale, lookup falls back to English source text; if missing from English as well, it logs a warning once per key and returns the key string without crashing. Controls populated via `LocaleManager.translate()` and user/club data labels disable `auto_translate_mode` so Godot never double translates text.
- **AC-6**: Longer Spanish strings (~15 to 25 percent wider than English) wrap cleanly or expand flexibly without clipping or overlapping controls touched by this feature at both `1280x720` desktop and `800x720` narrow (`< 900px`) viewports, preserving `44px` minimum touch target heights on narrow interactive buttons in `SquadTacticsView`. Pre existing desktop only bars in `MatchScreen` are not redesigned beyond fitting the new switcher cleanly.
- **AC-7**: Automated GUT tests verify `translations.csv` integrity (UTF 8 without BOM, LF endings, header `keys,en,es`, exactly 3 columns parsed with `FileAccess.get_csv_line(",")`, no duplicate keys, non empty `en` and `es` values, matching `{placeholder}` token sets), `LocaleManager` switching, OS detection override, and fallback behavior, `SaveRepository` atomic round trip and corrupt file handling, and zero `TranslationServer`, `LocaleManager`, or `\btr\s*\(` references inside `src/sim/` and `src/data/`. Tests restore the prior global locale in `after_each()`.

## Decision

**Chosen option**: Option 1: Godot built in TranslationServer with CSV catalog and typed LocaleManager helper

Store all manager UI chrome keys in `res://data/locales/translations.csv` for `en` and `es` using Godot's native `TranslationServer`, coordinated by a lightweight `LocaleManager` helper in `src/ui/` and persisted via `LocaleSettingsData` in `SaveRepository`.

**Implementation skills**: `godot-gdscript` (`.agents/skills/godot-gdscript/`) · `godot-ui-control` (`.agents/skills/godot-ui-control/`) · `godot-testing` (`.agents/skills/godot-testing/`)

## Feature design

**Data model sketch**:

| Entity | Field | Type | Required | Default | Rules |
|---|---|---|---|---|---|
| `LocaleSettingsData` (`src/data/locale_settings_data.gd`) | `schema_version` | `int` | Yes | `1` | Must equal `SCHEMA_VERSION` (`1`) on load |
| `LocaleSettingsData` | `locale` | `String` | Yes | `"en"` | Must be in `SUPPORTED_LOCALES` (`["en", "es"]`); invalid values fall back to `"en"` |

Storage path: `user://settings/locale_settings.json` written atomically by `SaveRepository` (mirroring `AudioSettingsData` in `user://settings/audio_settings.json`).

**In scope vs deferred string boundary**:

| String group | Status in this pass |
|---|---|
| Buttons, dialogs, tabs (`TAB_LABELS`), headings, confirmation prompts, settings labels, `Save Report` / `Mute` / `Skip to Live` / `Close Replay` | **In scope** (translate via `translations.csv`) |
| `ResponsiveShell._header_label` (`FOOTBALL GLORY`) | **Out of scope** (brand title) |
| Club names, player names, user saved custom tactic names | **Out of scope** (user and club data; disable `auto_translate_mode`) |
| Tactical terms (`SLIDER_LABELS`, `SLOT_FLAG_LABELS`, `FORMATION`, `ROLE`, `DUTY`, `DEFEND/SUPPORT/ATTACK`) | **Deferred** (follow up pass) |
| Match phase labels (`PHASE_LABELS`), `GOAL! %s`, `REPLAY`, `Highlights (%d)`, stats table labels | **Deferred** (follow up pass) |
| AI debug overlay labels | **Deferred** (follow up pass) |
| Raw `SaveRepository` and `MatchConfigBuilder` error/warning prose | **Deferred** (show localized UI prefix plus raw English detail) |

CSV catalog rules (`res://data/locales/translations.csv`):
- Encoding: UTF 8 without BOM, LF line endings, RFC 4180 quoting (`"..."` with `""` escaped quotes for strings containing commas).
- Exact header: `keys,en,es` with exactly 3 columns per row.
- Generated files `translations.csv.import`, `translations.en.translation`, and `translations.es.translation` are committed so fresh clones and headless CI work without reimporting.
```csv
keys,en,es
ui.common.cancel,Cancel,Cancelar
ui.common.save,Save,Guardar
ui.language.label,Language,Idioma
ui.squad.kickoff,Kickoff,Saque inicial
```

**State transitions**:
1. App boot (`MainCoordinator._ready()` runs **before** `add_child(_squad_screen)`):
   - Call `LocaleManager.bootstrap_locale(repo)` using `MainCoordinator.save_root_dir` (default `"user://"`).
   - If `SaveRepository.has_locale_settings()` is `false`: detect OS locale via `LocaleManager.detect_os_locale()` (`"es"` for any `es*` code, else `"en"`).
   - If file exists and is valid: apply the saved `locale` (even if explicitly `"en"` on a Spanish OS).
   - If file exists and is corrupt or incompatible: log a warning and fall back to `"en"`.
2. Runtime switch (`OptionButton.item_selected` on `SquadTacticsView` or `MatchScreen`):
   - Read locale code from `option_button.get_item_metadata(index)` (fixed order `["en", "es"]`).
   - Call `LocaleManager.apply_locale(locale, screen_repo)`. Reject unsupported codes and return `false`. On valid code, update `TranslationServer.set_locale(locale)` and persist if `repo != null`; if disk save fails, log and surface a UI error while keeping the active locale switched (returns `true` for valid locale).
   - Guard picker syncing with a `_syncing_pickers` boolean so updating `selected` does not retrigger `item_selected`.
   - Each screen/view (`SquadTacticsView`, `MatchScreen`, `MatchDrawer`, `DesignGallery`) implements a single `retranslate()` method invoked after `_build_ui()` and from `_notification(NOTIFICATION_TRANSLATION_CHANGED)` (guarded by `is_node_ready()`), refreshing both static labels and dynamic stateful button labels.

**API surface**:

| Class / Method | Inputs | Outputs | Key errors / fallbacks |
|---|---|---|---|
| `LocaleSettingsData.to_dict()` | none | `Dictionary` | Clamps unknown `locale` to `"en"` |
| `LocaleSettingsData.from_dict(data)` | `data: Dictionary` | `LocaleSettingsData` | Falls back to defaults on missing or invalid fields |
| `SaveRepository.has_locale_settings()` | none | `bool` | Returns `true` if `user://settings/locale_settings.json` exists |
| `SaveRepository.save_locale_settings(settings)` | `settings: LocaleSettingsData` | `SaveResultData` | Validates `settings != null`, strict int `schema_version == 1`, and raw `settings.locale` in `SUPPORTED_LOCALES` **before** calling `to_dict()` |
| `SaveRepository.load_locale_settings()` | none | `LocaleSettingsData` | Returns `null` when missing; logs warning and returns default `"en"` on corrupt or incompatible JSON |
| `LocaleManager.normalize_locale(raw_code)` | `raw_code: String` | `String` | `strip_edges().to_lower().replace("-", "_").get_slice("_", 0)` allowlisted against `SUPPORTED_LOCALES`, else `""` |
| `LocaleManager.detect_os_locale(raw_override)` | `raw_override: String = ""` | `String` | Uses `raw_override` when non empty else `OS.get_locale()`; normalizes and falls back to `"en"` |
| `LocaleManager.bootstrap_locale(repo)` | `repo: SaveRepository` | `String` | Saved preference first (`has_locale_settings()`), then OS detection when missing, then `"en"` on corrupt file |
| `LocaleManager.apply_locale(locale, repo)` | `locale: String`, `repo: SaveRepository = null` | `bool` | Rejects unsupported codes without changing `TranslationServer`; skips disk I/O when `repo == null`; logs error if save fails without reverting UI |
| `LocaleManager.translate(key, params)` | `key: String`, `params: Dictionary = {}` | `String` | Checks active locale then `"en"` via `TranslationServer.get_translation_object()`; warns once per missing key and returns `key`; single pass `str(params[k])` replacement leaving unknown tokens literal |
| `LocaleManager.clear_missing_key_warnings()` | none | `void` | Clears `static var _warned_missing_keys: Dictionary` for test isolation |
| `LocaleManager.get_supported_locales()` | none | `Array[String]` | Returns `["en", "es"]` |
| `LocaleManager.get_native_name(locale)` | `locale: String` | `String` | `"English"` for `"en"`, `"Español"` for `"es"` |

All `LocaleManager` methods are `static func` (no autoload required, so `MatchDrawer._init()` and standalone scenes can call them before entering the scene tree). `MainCoordinator` adds `var save_root_dir: String = "user://"` for boot loading, while `SquadTacticsScreen` and `MatchScreen` pass their own `_save_repository` when saving switches.

**Value sourcing**:

| Action | Value produced / displayed | Source |
|---|---|---|
| Fresh boot locale selection | Active locale code (`"en"` or `"es"`) | `SaveRepository.load_locale_settings()`, or `OS.get_locale_language()` when no saved file exists, else `"en"` |
| Language switcher options | Native names (`"English"`, `"Español"`) | `LocaleManager.get_native_name(code)` from constant table in `LocaleManager` |
| Translated UI string | Localized text for a key | `TranslationServer.translate(key)` loaded from `res://data/locales/translations.csv` (`en` fallback configured in `project.godot`) |
| Formatted dynamic message | Message with substituted runtime values | `LocaleManager.translate(key, params)` replacing `{placeholder}` tokens passed by caller |
| Missing key warning | Single warning log per missing key | Tracked in memory dictionary `_warned_missing_keys` inside `LocaleManager` |
| Persisted preference | JSON file `user://settings/locale_settings.json` | `LocaleSettingsData.to_dict()` written atomically by `SaveRepository` |

**Key invariants**:
- Every key in `res://data/locales/translations.csv` uses lowercase dot separated namespaces (`ui.common.*`, `ui.squad.*`, `ui.match.*`, `ui.drawer.*`, `ui.gallery.*`, `ui.errors.*`).
- Both `en` and `es` columns contain non empty strings for every key and share the exact same set of `{placeholder}` tokens.
- `LocaleSettingsData.locale` is always allowlisted to `SUPPORTED_LOCALES` (`["en", "es"]`).
- Controls populated via `LocaleManager.translate()` and user/club data labels set `auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED` so Godot never double translates or matches user text against CSV keys.
- `src/sim/` and `src/data/` never call `TranslationServer`, `LocaleManager`, or `tr()` (checked with a word boundary regex `\btr\s*\(`).
- Switching locales never pauses, resets, or alters `MatchRunner` state, RNG streams, or simulation outputs.

**Security model**:
- Local desktop preference file only; no user authentication, network calls, or regulated personal data.
- `SaveRepository` validates `schema_version` and allowlists raw `locale` before accepting or saving JSON so malformed or tampered save files fall back cleanly to `"en"`.

**Configuration required**:
- `project.godot` `[internationalization]`:
  - `locale/fallback="en"`
  - `locale/translations=PackedStringArray("res://data/locales/translations.en.translation", "res://data/locales/translations.es.translation")`

**Critical test scenarios**:
- Happy path: `LocaleManager.apply_locale("es", repo)` switches active locale, persists `user://settings/locale_settings.json`, updates labels via `retranslate()` and `NOTIFICATION_TRANSLATION_CHANGED`, and restores `"es"` on a fresh bootstrap call, verifies **AC-2**, **AC-4**
- First launch OS detection: with no saved file, `detect_os_locale("es-MX")` or `"es_ES"` selects `"es"` and `"fr_FR"` falls back to `"en"`, while an explicit saved `"en"` overrides a Spanish OS code, verifies **AC-1**, **AC-2**
- Fallback and missing key: missing key in active locale falls back to `en` via `get_translation_object()`; completely unknown key warns once (reset via `clear_missing_key_warnings()`) and returns the raw key without crashing, verifies **AC-5**
- Failure case: corrupt or invalid `locale_settings.json` (wrong `schema_version`, unsupported locale `"xx"`, bad JSON) logs a warning and falls back cleanly to `"en"` without throwing errors, and `save_locale_settings()` rejects raw invalid locale codes before `to_dict()`, verifies **AC-2**, **AC-5**
- Catalog integrity and layout: GUT parses `res://data/locales/translations.csv` using `FileAccess.get_csv_line(",")` and verifies header, 3 columns per row, no duplicate keys, non empty `en` and `es` cells, and matching `{placeholder}` tokens (`\{[a-z_][a-z0-9_]*\}`) across locales, plus checks touched controls in `"es"` at `1280x720` and `800x720` for no clipping or overlap and `44px` narrow touch heights in `SquadTacticsView`, verifies **AC-3**, **AC-6**, **AC-7**
- Layer boundary: static scan across `src/sim/` and `src/data/` confirms zero `TranslationServer`, `LocaleManager`, or `\btr\s*\(` references, and `after_each()` restores the prior global locale so existing English text tests stay unaffected, verifies **AC-7**

## Build plan

Ordered for the **Tracer Bullet** build approach: stand up one thin end to end thread (data, CSV import, `LocaleManager`, and live switcher) before migrating all remaining UI chrome strings and adding full verification.

1. [x] Add `LocaleSettingsData` (`src/data/locale_settings_data.gd`), `has_locale_settings`, `save_locale_settings`, and `load_locale_settings` in `SaveRepository` (`user://settings/locale_settings.json`, mirroring `AudioSettingsData`), and static `LocaleManager` (`src/ui/locale_manager.gd`) with `detect_os_locale(raw_override)`, allowlist validation, `get_translation_object()` fallback, missing key once warning, `clear_missing_key_warnings()`, and single pass `{placeholder}` formatting, satisfies **AC-1**, **AC-2**, **AC-5**
2. [x] Create UTF 8 (no BOM, LF, RFC 4180) `res://data/locales/translations.csv` with initial seed keys (`keys,en,es`), run Godot `--import`, register `locale/fallback="en"` and compiled `.translation` files in `project.godot`, and commit `translations.csv.import` plus `translations.{en,es}.translation`, satisfies **AC-3**, **AC-5**
3. [x] Add `var save_root_dir: String = "user://"` to `MainCoordinator`, call `LocaleManager.bootstrap_locale()` before `add_child(_squad_screen)`, add the compact `English` / `Español` `OptionButton` (with item metadata) to `SquadTacticsView._build_match_bar()` and a compact top right control on `MatchScreen`, and wire guarded `retranslate()` handlers with `_syncing_pickers`, satisfies **AC-4**
4. [x] Extract all remaining in scope manager UI chrome strings across `SquadTacticsView` (keeping `squad_tactics_screen.gd` lean), `MatchScreen`, `MatchDrawer`, `DesignGallery`, and UI error prefixes into `translations.csv` (`en` and `es`), disabling `auto_translate_mode` on translated and user/club data labels, satisfies **AC-3**, **AC-5**
5. [x] Update `SquadTacticsView._build_match_bar()` to wrap cleanly (for example `HFlowContainer` or stacked narrow rows) and tune button widths, wrapping, and `44px` narrow touch heights so Spanish text renders without clipping or overlap at `1280x720` and `800x720`, satisfies **AC-6**
6. [x] Add `tests/test_localization.gd` (restoring prior locale in `after_each()`) covering OS detection override, `SaveRepository` round trip and corrupt file recovery, missing key fallback, live switching, `translations.csv` integrity via `get_csv_line(",")`, layout checks, and `src/sim/` plus `src/data/` isolation via word boundary regex, then run `--import`, lint, format, boot, and full GUT checks, satisfies **AC-7**

## Consequences

**Positive**:
- Adds clean English and Spanish runtime switching using Godot's built in `TranslationServer` with zero external dependencies and no autoload sprawl.
- Establishes a repeatable CSV key and GUT parity pattern so future languages can be added as new columns with minimal code changes.
- Keeps `src/sim/` strictly headless and deterministic.

**Negative / tradeoffs**:
- Editing `res://data/locales/translations.csv` requires running Godot `--import` before headless tests or runs pick up updated `.translation` files.
- One shared CSV file can create merge conflicts if multiple contributors edit translations simultaneously.
- Because `Assets/fonts/` does not exist on disk yet, visual rendering relies on `ThemeDB.fallback_font`; accented Latin characters work, but non Latin scripts (such as Arabic, Cyrillic, or CJK) will require font bundling first.

**Neutral**:
- Manager UI chrome is localized first; tactical terms, match phase and event commentary, stats table labels, and AI debug overlay strings remain English until a follow up pass.
- Right to left (RTL) layout mirroring is not needed for `en` or `es` and remains deferred until an RTL locale is requested.

## Follow-up

- [ ] Follow up localization pass: extract tactical terms, formation labels, player instructions, position badges, match phase labels, highlight/event commentary, and stats table copy into `translations.csv`.
- [ ] Bundle real `.ttf` fonts (`Barlow Condensed`, `Inter`, `JetBrains Mono` with broad glyph coverage) in `Assets/fonts/` before adding non Latin locales.
- [ ] Consider referencing `.agents/skills/godot-gdscript/`, `.agents/skills/godot-ui-control/`, and `.agents/skills/godot-testing/` in `AGENTS.md` or nested area guides if not already linked.
