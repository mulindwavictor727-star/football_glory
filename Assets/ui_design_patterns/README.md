# Touchline — Football Manager Interface

Touchline is a responsive React/TypeScript prototype of a fictional football management simulation. It includes the Main Menu and all 12 requested management screens, with reusable navy UI components and dynamic club-specific accents for Rookhaven Athletic and Northstar Borough. The live match is a top-down manager-view display: players act autonomously while the manager changes team mentality, tactics, match speed and substitutions.

## Run locally

Requirements: Node.js 22 and pnpm 11.

```sh
pnpm install
pnpm dev
```

Open the Vite URL shown by pnpm. For a production build, run `pnpm build`; the compiled static files are written to `dist/`.

## Main routes

`/` Main Menu · `/clubs` Club Selection · `/dashboard` Dashboard · `/squad` Squad · `/player` Player Profile · `/tactics` Tactics · `/training` Training · `/match-preview` Match Preview · `/live-match` Live Match · `/analysis` Match Analysis · `/league` League & Fixtures · `/transfers` Transfers & Scouting · `/club-management` Club Management.

For the second dashboard theme, open `/dashboard?club=northstar`. Use the club card in the sidebar to switch clubs interactively.

## Source structure

- `src/App.tsx` — shared navigation shell, screen components and interactions.
- `src/data.ts` — fictional clubs, squads, fixtures, league rows and scouting targets.
- `src/styles.css` — design tokens, responsive layout and component styles.
- `public/manus-routes.json` — declared screen routes.
- `public/mark.svg` — the Touchline emblem.
- `public/assets/original-stadium.png` — the generated background asset used by menu, club preview, match preview and club-management screens.

The sample data is client-side only. Account login, persistence, real club data and a real match engine are outside this initial UI design stage. A separate screenshot archive contains viewport captures for all 14 views, including both dashboard club variants.
