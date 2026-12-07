---
name: UP Radar Scope
version: "1.0"
style_prompt_short: "Aviation radar-scope analytics on a white canvas: deep navy and steel blue data families, UP maroon reserved for the emergency flag, forest green for nominal, gold for highlights, hairline instrument furniture with faint range rings, Optima titles over humanist sans labels."
style_prompt_full: "Design in the 'UP Radar Scope' identity. Canvas is always white (#FFFFFF). Data lives in two blue families: Radar Navy #1F3A5F leads the time-domain arm and primary chrome; Steel Blue #4A7BA6 leads the frequency-domain arm. UP Maroon #78223C is reserved exclusively for the emergency flag or alert moment — never decoration. Forest Green #235641 means nominal; UP Gold #E9B34C marks highlights, thresholds, or the selected series and never carries body text on white. Support colors: Folio Orange #F08634 for warm contrast, Slate Teal #395A57 and Light Steel #8BADCB for dense overlays. Furniture is instrument-grade: 1px hairlines in #D5DFE8, 2px corners, faint range rings (30-40% opacity) allowed only behind trajectory plots. Typography: Optima (web stand-in Marcellus) for titles at weight 700, Source Sans 3 (stand-ins Segoe UI/Arial) for labels and body at 400, JetBrains Mono for numeric readouts. Motion is a single 600ms sweep pulse on flag raise with easing [0.4, 0, 0.2, 1]; nothing loops. The overall feel: an air traffic operations console carrying the university's colors — quiet, machined, and honest, where the only loud moment is the flag."
colors:
  primary:
    - name: Radar Navy
      hex: "#1F3A5F"
      role: primary identity; time-domain arm lead; app chrome
    - name: Steel Blue
      hex: "#4A7BA6"
      role: second data family; frequency-domain arm lead
  accent:
    - name: UP Maroon (flag)
      hex: "#78223C"
      role: emergency flag/alert only
    - name: UP Gold (highlight)
      hex: "#E9B34C"
      role: highlights, thresholds, selected series
    - name: UP Forest (nominal)
      hex: "#235641"
      role: nominal flight, success states
  neutral:
    - name: Paper White
      hex: "#FFFFFF"
      role: canvas
    - name: Steel Surface
      hex: "#F2F6FA"
      role: panels, inset axes
    - name: Hairline
      hex: "#D5DFE8"
      role: rules, spines, range rings
typography:
  display: "Optima, Marcellus, Candara, sans-serif"
  body: "Source Sans 3, Segoe UI, Arial, sans-serif"
  mono: "JetBrains Mono, Menlo, monospace"
layout:
  base_unit: "8px"
  radius: "2px"
  grid: "left flight list (280px), central track panel, right detector panel; max 1200px"
motion:
  signature: "single 600ms sweep pulse on flag raise"
  easing: "[0.4, 0, 0.2, 1]"
mood:
  keywords: ["operational", "machined", "restrained", "institutional", "honest"]
  avoid: ["dark canvases", "gradients", "glow effects", "looping animation", "decorative maroon", "Inter/Roboto defaults"]
tags: ["aviation", "radar", "academic", "matplotlib", "app-designer", "safety-analytics"]
assets: []
---

# UP Radar Scope — Portability Projection

## Design Principles

1. White canvas, always. The brand survives in IEEE print and on a demo screen because it never fights the paper.
2. Two blue families answer the research question: navy for time, steel for frequency.
3. UP's three institutional colors keep their UP meaning (maroon primary, green secondary, gold accent) but take aviation semantics: flag, nominal, highlight.
4. Restraint is the aesthetic: hairlines, 2 px corners, one motif (range rings), one motion (the sweep pulse).
5. The only loud moment in any artifact is the flag.

## Extraction Notes

This is a created brand (flow C), not an extracted one: every value traces to a deliberate choice recorded in `DECISIONS.md` and the rationale fields of `tokens.json`. The UP anchors (#78223C, #235641, #E9B34C, #F08634, #395A57) are carried from the measured `up` package in the visualization-and-design skill registry; the navy/steel/ink/hairline family and the Source Sans 3 body posture are the Direction B choices made on 2026-11-29. Asset references in this file are relative paths into the package directory (sanctioned deviation from the absolute-URL rule).
