---
slug: upflight
description: Machine-readable usage rules for the UP Radar Scope brand. Created 2026-11-29; provenance created (rules trace to DECISIONS.md, not to an external brand book).
rules:
  - id: white-canvas
    severity: must
    category: color
    statement: "Every figure, plot, and app screen renders on the white background #FFFFFF; dark canvases are defects, not themes."
  - id: maroon-reserved
    severity: must
    category: color
    statement: "UP Maroon #78223C is reserved for the emergency flag/alert semantics; it never appears as decoration, UI chrome, or a routine series color."
  - id: gold-highlight-only
    severity: must
    category: color
    statement: "UP Gold #E9B34C marks highlights, thresholds, and selected series only; it is never used for body text on white."
  - id: navy-steel-arm-families
    severity: must
    category: chart
    statement: "Time-domain arm plots lead with Radar Navy #1F3A5F; frequency-domain arm plots lead with Steel Blue #4A7BA6, so the two arms stay visually distinct."
  - id: no-color-alone
    severity: must
    category: chart
    statement: "Every data series pairs its color with a marker, linestyle, hatch, or direct label; color never encodes meaning alone."
  - id: optima-source-sans-law
    severity: must
    category: typography
    statement: "Titles use Optima (stand-in Marcellus); in-figure labels and app body use Source Sans 3 (stand-ins Segoe UI/Arial); never substitute Inter, Roboto, or unnamed system defaults."
  - id: hairline-furniture
    severity: must
    category: layout
    statement: "Rules, spines, and range rings are 1px hairlines in #D5DFE8; corners are 2px; no heavy borders or soft shadows in print figures."
  - id: radar-rings-behind-data
    severity: should
    category: chart
    statement: "Range rings may sit behind trajectory plots at 30-40% opacity of #D5DFE8; rings never carry data or render above series."
  - id: single-sweep-pulse
    severity: should
    category: motion
    statement: "App flag states pulse once for 600ms on raise with easing [0.4, 0, 0.2, 1]; no looping animations anywhere, and no animation in paper figures."
  - id: mono-for-readouts
    severity: should
    category: typography
    statement: "Numeric readouts (timestamps, detection scores) use JetBrains Mono; prose never uses the mono stack."
---

# UP Radar Scope — Usage Rules

**white-canvas (must, color).** The white canvas is the brand's contract with the IEEE template and with MATLAB Online (whose dark theme otherwise leaks into exports). Export figures with an explicit white background; verify on the exported file, not the editor.

**maroon-reserved (must, color).** The flag moment is the project's subject. Maroon appears when and only when the detector raises a flag: the flag marker, the flag badge, the alert series. Routine plots, axes, buttons, and titles never use maroon.

**gold-highlight-only (must, color).** Gold draws the eye to a threshold or a selected series. Gold text fails contrast on white, so gold never carries text on light backgrounds; on navy panels it may (6.02:1 computed).

**navy-steel-arm-families (must, chart).** The paper's core question is time-domain versus frequency-domain. The visual system answers with two families: navy leads time, steel leads frequency. Any figure mixing arms pairs the families explicitly.

**no-color-alone (must, chart).** Standing course rule, absorbed into the brand: markers, linestyles, hatches, or labels accompany every series, including inside the app.

**optima-source-sans-law (must, typography).** The UP display law holds (Optima, with Marcellus as the web stand-in). The body law shifts to Source Sans 3 by recorded decision for instrument readability. The mono stack is readouts only.

**hairline-furniture (must, layout).** The instrument look lives in restraint: 1 px hairlines, 2 px corners, no shadows in print. If a figure needs emphasis, use the palette, not heavier strokes.

**radar-rings-behind-data (should, chart).** The one motif. Faint, behind the track, never above it. Omitting rings is fine; rendering them over data is not.

**single-sweep-pulse (should, motion).** One pulse on flag raise. The demo must feel like an instrument, not a toy.

**mono-for-readouts (should, typography).** Tabular numerals align in JetBrains Mono; prose keeps the sans.
