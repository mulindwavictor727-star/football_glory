# Touchline — implementation and design plan

## Product and implementation

Build a responsive React + TypeScript web prototype with a persistent app shell and client-side navigation. Shared sample data models will drive reusable components and club-specific theme variables. The first version is a visual prototype with interactive screen switching, club switching, filters, tactical controls, substitution selections, and a simulated autonomous live match. No account system, external API, or backend is needed; use local in-memory state and fictional sample data.

The initial screen collection includes: Main Menu, Club Selection, Club Dashboard, Squad Management, Player Profile, Tactics and Formation, Training and Development, Match Preview, Live Match Interface, Match Analysis, League and Fixtures, Transfers and Scouting, and Club Management. The live match communicates manager-only direction through team instructions and substitutions rather than direct footballer controls. The same shared shell and components will adapt between two fictional clubs, Rookhaven Athletic (crimson/ivory, Alder Park) and Northstar Borough (cobalt/gold, Meridian Ground).

## Design

Three possible style directions: modern broadcast control-room UI (0.05); heritage matchday editorial (0.05); tactical field-notes console (0.04). Chosen: **modern broadcast control-room UI**.

- **Design Movement:** Modern European matchday broadcast graphics, adapted for a professional manager's desk.
- **Core Principles:** The pitch and club identity anchor the experience; dense data is grouped into clear matchday modules; global navy stays stable while club colors appear only as accents; controls describe managerial intent rather than player movement.
- **Color Philosophy:** Ink navy and blue-grey provide a calm night-stadium base. White and cool slate carry the information. Muted brass marks milestones and high-value alerts. Club primary/secondary colors are tokens for the crest, kit, headers, and selected indicators, never a replacement for the global palette.
- **Layout Paradigm:** A fixed left rail and a broad, asymmetrical workbench: one primary action or visual in the wide column, with compact contextual modules at the edge.
- **Signature Elements:** A fine touchline pitch-grid motif; slim club-color rails on identity cards; a match clock rendered in monospaced figures.
- **Interaction Philosophy:** Navigation is always available, selection states are explicit, and live-match controls change whole-team tactics, substitutions, and tempo only.
- **Animation:** Restrained 150–220 ms fades/slides for panel changes, soft number transitions, and slow pitch-token motion during the autonomous match; respect reduced-motion settings.
- **Typography System:** Inter for interface and data labels, Barlow Condensed for display headings and scoreline emphasis, JetBrains Mono for time, form, and tactical values.
- **Brand Essence:** A focused matchday command desk for managers who shape the team without controlling individual players. Personality: precise, composed, competitive.
- **Brand Voice:** Headlines are short and action-oriented; CTAs sound like managerial decisions. Examples: “Set the XI.” “The team will take it from here.”
- **Wordmark & Logo:** A custom two-line pitch-corner monogram beside the TOUCHLINE wordmark.
- **Signature Brand Color:** Touchline brass, a restrained warm gold used for focus and milestones.

## Project structure

- `src/main.tsx`: React entry point.
- `src/App.tsx`: Shared shell, club state, screen navigation, and screen composition.
- `src/data.ts`: Fictional clubs, squads, fixtures, league and scouting sample records.
- `src/styles.css`: Design tokens, responsive layout, pitch drawings, and reusable component styles.
- `public/assets/original-stadium.png`: Original night-stadium artwork used only for the main-menu hero.
- `public/manus-routes.json`: Route manifest for the app's screen paths.

Use relative browser asset paths. Declare a managed dev command on port 3000 after creating meaningful source content, then confirm the route manifest and app respond over HTTP. Keep source code and screenshots as deliverables; do not publish unless requested.
