---
slug: upflight
name: UP Radar Scope
one_liner: The AI 321 mini-project's operational identity — UP institutional anchors (maroon, forest, gold, Optima) fused with an aviation radar-scope aesthetic of deep navy, steel blue, hairline instrument furniture, and reserved alert semantics.
version: 1
status: active
provenance: created
created: 2026-11-29
updated: 2026-11-29
sources: []
---

# UP Radar Scope (upflight)

## Visual Theme & Atmosphere

The brand should feel like sitting at an air traffic operations console that happens to carry the university's colors. The canvas is always white paper or a white instrument panel; the data speaks in a disciplined navy-and-steel family, with the university's maroon held back for the one moment that matters: the emergency flag. Green says the flight is nominal. Gold says look here. Nothing pulses, glows, or decorates; motion exists only as a single 600 ms sweep beat when a flag raises, like one rotation of a radar antenna.

Authority comes from restraint. Hairlines are 1 px. Corners are 2 px, machined rather than soft. Labels inside figures are a humanist sans at small sizes, because an instrument panel is read at a glance, while titles keep the university's Optima law. The radar motif appears only where it earns its place: faint range rings behind trajectory plots, a sweep-line accent in the app header. A paper figure and an app screen made by this brand should be recognizably siblings.

**Key Characteristics**

- White canvas everywhere; dark canvases are a defect, not a theme.
- Radar Navy leads; Steel Blue is the second family; the two project arms stay visually distinct.
- UP Maroon, Forest, and Gold are institutional anchors with assigned semantics: flag, nominal, highlight.
- Hairline instrument furniture: 1 px rules, 2 px corners, faint range rings as the only motif.
- One motion idea: a single 600 ms sweep pulse on flag raise; no loops.

## Color Palette & Roles

| Token | Hex | Role | Usage |
| :---- | :---- | :---- | :---- |
| `color.background` | `#FFFFFF` | Canvas | Paper, figure, and app base. Always white. |
| `color.surface` | `#F2F6FA` | Panel | App cards and inset axes. |
| `color.foreground` | `#1B2836` | Ink | Primary text, axis labels. |
| `color.muted` | `#52657A` | Secondary ink | Captions, tick labels, footnotes. |
| `color.border` | `#D5DFE8` | Hairline | Rules, spines, range rings at rest. |
| `color.accent` | `#1F3A5F` | Radar Navy | Primary identity; time-domain arm lead; app chrome. |
| `color.accentSecondary` | `#4A7BA6` | Steel Blue | Second family; frequency-domain arm lead. |
| `color.brand.maroon` / `color.danger` | `#78223C` | UP Maroon | Emergency flag/alert only. Never decorative. |
| `color.brand.forest` / `color.success` | `#235641` | UP Forest | Nominal flight, pass state. |
| `color.brand.gold` / `color.warning` | `#E9B34C` | UP Gold | Highlights, thresholds, selected series. Never body text on white. |
| `color.brand.folioOrange` | `#F08634` | Folio Orange | Warm contrast series (blue/orange pair). |
| `color.brand.slate` | `#395A57` | Slate Teal | Extra dark series for dense overlays. |
| `color.chart.1`–`color.chart.8` | see `tokens.json` | Series | Ordered series palette; see rules for pairing. |

Computed contrast (WCAG relative luminance, 2026-11-29): foreground/background 14.96:1; accent/background 11.48:1; muted/background 6.00:1; maroon/background 10.04:1; foreground/surface 13.78:1; white-on-accent 11.48:1; gold-on-accent 6.02:1. All exceed the 4.5:1 creation gate.

## Typography Rules

Families: display stack `Optima, Marcellus, Candara, sans-serif`; body stack `Source Sans 3, Segoe UI, Arial, sans-serif`; mono stack `JetBrains Mono, Menlo, monospace`. Weights: headings 700, body 400. Headings render roman.

| Role | Family | Size | Weight | Notes |
| :---- | :---- | :---- | :---- | :---- |
| Paper figure title | Optima (Marcellus in HTML) | 9–10 pt in-print | 700 | Matches IEEE caption sizing discipline. |
| Axis labels / in-figure text | Source Sans 3 | 7–8 pt in-print | 400 | The instrument-panel voice. |
| App screen title | Optima (Marcellus in HTML) | 20 px | 700 | |
| App body / controls | Source Sans 3 | 14 px | 400 | |
| Numeric readouts | JetBrains Mono | 13 px | 400 | Timestamps, scores; tabular. |

Principles: the IEEE template owns the document's body typography; this brand owns type inside figures and the app. One deliberate departure from the UP body law (Palatino → Source Sans 3) is recorded in `DECISIONS.md`. Never rename the families; keep real names at stack position 1 with stand-ins behind them.

## Component Stylings

- **Primary button.** Background `#1F3A5F`; text `#FFFFFF`; border none; radius 2 px; font Source Sans 3 14 px 400. Hover darkens 10%; press 200 ms.
- **Card.** Background `#F2F6FA`; text `#1B2836`; border 1 px `#D5DFE8`; radius 2 px; shadow `0 1px 2px #1F3A5F1A`. App-only; print figures stay flat.
- **Badge/pill — status.** Nominal: fill `#235641`, text `#FFFFFF`. Caution: fill `#E9B34C`, text `#1B2836`. Flag: fill `#78223C`, text `#FFFFFF`. Radius 2 px; text 12 px.
- **Flag pulse (app).** On raise, the flag badge and its marker pulse once, 600 ms, standard easing; no loops.

## Layout Principles

Base unit 8 px; component padding in multiples of 4. App grid: a left flight-list column (280 px), a central track/radar panel, a right detector panel; max content width 1200 px. Whitespace is generous between panels, tight inside them. Radius scale: 2 px for cards and buttons, 0 px for plots. Range rings sit behind trajectories at low opacity (`#D5DFE8` at 30–40%) and never carry data.

## Motion & Video Branding

The only sanctioned motion: a single 600 ms sweep pulse when an emergency flag raises, and 200 ms control feedback. Durations: fast 200 ms, base 600 ms, slow 1200 ms; easing `[0.4, 0, 0.2, 1]`. Paper figures never animate. No video assets exist for this brand; if a demo video is produced, reuse the sweep pulse as the only transition and keep UP gold for highlights. No logo sting exists — the brand carries no mark by decision (see `DECISIONS.md`).

## Do's and Don'ts

- Do render every figure and app screen on white; do not ship a dark canvas.
- Do reserve UP Maroon for the emergency flag; do not use it decoratively.
- Do pair every series color with a marker, linestyle, or pattern; never color alone.
- Do use Radar Navy for the time-domain arm and Steel Blue for the frequency arm.
- Do use Optima/Marcellus for titles and Source Sans 3 for labels; do not substitute Inter or system defaults.
- Do keep range rings behind data at hairline opacity; do not draw rings over data or add other decoration.
- Do pulse once on flag raise; do not loop animations.
- Do use gold only for highlights and thresholds; do not set body text in gold on white.

## Agent Prompt Guide

Quick color reference: canvas `#FFFFFF`; ink `#1B2836`; secondary ink `#52657A`; hairline `#D5DFE8`; navy `#1F3A5F`; steel `#4A7BA6`; maroon `#78223C` (flag only); forest `#235641`; gold `#E9B34C` (highlight only).

Example prompts:

1. "Plot this flight's groundspeed series (Radar Navy, solid) with the AR(1) innovation score underneath (Steel Blue, 1 px); mark the 7700 onset with a vertical Folio Orange dash-dot line and raise a maroon flag marker where the detector fires; white background, hairline spines, Source Sans 3 tick labels."
2. "Render the app header: Optima bold title 'Flight Track Monitor' on white, a 1 px hairline under it, a Steel Blue sweep-line accent, and a status badge — forest 'NOMINAL', gold 'CAUTION', or maroon 'FLAG'."
3. "Compose the results figure: grouped bars for detection rate, navy for the time-domain arm and steel blue for the frequency arm, gold threshold line at the fixed false-alarm level, hatching on the second bar of each pair, values labeled in JetBrains Mono."
