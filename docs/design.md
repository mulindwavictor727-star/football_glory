# Football Glory Visual Language

## Character

Football Glory uses a focused dark navy management interface inspired by the
Touchline prototype. The screen feels professional, tactical, and calm, with
warm gold reserved for neutral emphasis and club colors reserved for active
identity. Screens use compact typography and strong hierarchy rather than
decorative effects.

## Build mandate

- Use the typed tokens in `src/ui/theme/ui_tokens.gd`. Do not add page specific
  hex values or spacing increments.
- Keep the pitch green as a high contrast surface. Player tokens may need a
  light outline ring when kit and turf contrast is low.
- Preserve fast keyboard operation. Every new interactive control needs visible
  hover, pressed, focus, and disabled states.
- At widths below `900px`, replace the desktop navigation rail with a compact
  top and bottom bar. Do not clip or overlap controls.
- Keep UI and pitch presentation independent from `src/sim/` internals.

## Palette

| Token | Value | Use |
|---|---:|---|
| `BG_CANVAS` | `#07111d` | Page background |
| `BG_PANEL` | `#0d1a28` | Base panels |
| `BG_PANEL_ELEVATED` | `#102033` | Raised panels and secondary fills |
| `BORDER_SUBTLE` | `#1e3041` | Panel borders |
| `BORDER_LIGHT` | `#263b4d` | Raised borders and controls |
| `TEXT_PRIMARY` | `#e9eef2` | Primary copy |
| `TEXT_MUTED` | `#8494a3` | Supporting copy |
| `TEXT_FAINT` | `#5d6e7d` | Disabled or tertiary copy |
| `ACCENT_GOLD` | `#d8b36b` | Neutral accent |
| `ACCENT_GREEN` | `#4f9b7c` | Positive state and stamina |
| `STATE_DANGER` | `#c86b73` | Error or low stamina |
| `STATE_WARNING` | `#d8a65f` | Warning state |
| `PITCH_TURF` | `#277a4b` | Pitch contrast reference |

Dynamic club accents come from `ClubData.home_kit`. `UiThemeContext` resolves
neutral, managed club, or browsed club scope. `ContrastGuard` selects dark or
light text and clamps unsafe accents before UI rendering.

## Typography

The preferred local fonts are `Barlow Condensed` for display and condensed
labels, `Inter` for body copy, and `JetBrains Mono` for numeric or technical
labels. `UiTheme.build_theme()` loads matching `.ttf` files from
`Assets/fonts/`. Missing files fall back to Godot default fonts without error.

| Token | Size |
|---|---:|
| `FONT_XS` | 11px |
| `FONT_SM` | 12px |
| `FONT_MD` | 14px |
| `FONT_LG` | 18px |
| `FONT_XL` | 22px |
| `FONT_2XL` | 28px |

Use title case sparingly. Navigation captions and metadata use compact
uppercase labels with tracking.

## Spacing and radii

Use the `4px` base grid:

- `SPACE_1` through `SPACE_8`: `4px` to `32px`
- Small radius: `4px`
- Medium radius: `8px`
- Large radius: `12px`

## Shared components

### PanelCard

Use `PanelCard` for grouped information. The default panel uses `BG_PANEL`.
Elevated panels use `BG_PANEL_ELEVATED`. Keep one visual radius on the card,
subtle borders, and `16px` interior padding.

### ActionButton

Variants:

- `PRIMARY`: club or gold accent fill, high contrast text
- `SECONDARY`: elevated panel fill, light border
- `GHOST`: transparent base, muted text, hover tint
- `DANGER`: danger tint with light text

Interactive controls use at least a `36px` height on desktop and `44px` on
narrow layouts. Focus always shows a gold `2px` outline.

### BadgePill

Use short labels, status values, and role groups. The text color is chosen by
`ContrastGuard.pick_text_color()` for a valid `4.5:1` or higher contrast ratio.

### StatBar

Use compact horizontal progress for stamina and other bounded values. Clamp
all ratios to `0.0..1.0`.

## Player token anatomy

The token is a kit circle with:

- primary kit fill
- secondary kit arc or collar
- high contrast shirt number
- role badge for `GK`, `DEF`, `MID`, or `FWD`
- optional stamina ring
- optional gold selection ring
- light turf contrast ring when the kit is too close to pitch green

Position codes map as follows:

| Codes | Badge |
|---|---|
| `GK` | `GK` |
| `CB`, `FB`, `LB`, `RB`, `WB` | `DEF` |
| `DM`, `CM`, `AM` | `MID` |
| `W`, `LW`, `RW`, `ST`, `CF` | `FWD` |

Unknown position codes default to `MID`.

## Responsive behavior

The breakpoint is `900px`.

- Desktop: left navigation rail `234px` wide and expandable main content
- Narrow: compact top header and bottom navigation strip

The shell recalculates on viewport resize. Touch targets are `44px` or larger
in narrow mode.

## Keyboard shortcuts

| Action | Key |
|---|---|
| Pause or resume match | `Space` |
| Match speed 1x | `1` |
| Match speed 2x | `2` |
| Match speed 3x | `3` |
| Match speed 4x | `4` |
| Back or menu | `Esc` |
| Debug overlay | `D` |
| Next focus target | `Tab` |
| Previous focus target | `Shift + Tab` |
