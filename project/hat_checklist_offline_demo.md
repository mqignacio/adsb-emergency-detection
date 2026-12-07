# Human Acceptance Checklist — Offline Demo

Run order matters. Each step names the command and the observable result.

## 1. Tests pass

Steps to perform: `cd("/MATLAB Drive/ai321_project"); addpath(genpath(pwd)); clear classes; runtests("tests")`.

Expected result: 75 passed, 0 failed, 0 incomplete. If `clear classes` warns that objects of
`flightReplayApp` exist, close the app window first.

## 2. The bundle exists and holds test records only

Steps to perform: `type results/project/stage_f/demo_manifest.csv`.

Expected result: five rows, one per role, each with a record identifier and the rule that chose
it. No training or validation record appears.

## 3. The demo opens and reads the bundle

Steps to perform: `flightReplayApp`.

Expected result: five records listed by short name with their roles, the badge reading NO FLAG or
FLAG, four channel panels with data, two score panels with a gold threshold line, and a table with
five columns.

## 4. The replay runs and stops

Steps to perform: press Play, then let it reach the end.

Expected result: the cursor advances, both the channels and the scores grow left to right, the
playback stops at the last sample, and it does not loop. Press Reset and the cursor returns to the
first sample.

## 5. The onset and the flag are different events

Steps to perform: select the delayed record and press Play.

Expected result: an orange dash-dot vertical line marks the onset at 0 minutes in every panel, the
badge turns maroon and pulses once when the score first crosses, and the status line reads
`Detection delay from the first observed 7700 code: 20 min`.

## 6. A missed emergency never reads normal

Steps to perform: select the missed record and press Step 10 s until the end.

Expected result: the badge reads NO FLAG, the observed line reads `7700 code set`, and the
detector line reads `no flag`. The word normal does not appear.

## 7. A normal record with a false flag keeps both states visible

Steps to perform: select the false-flag record and step to the end.

Expected result: the badge reads FLAG, the detector line names band power, and the observed line
still reads `no 7700 code in this record`.

## 8. A missing bundle explains itself

Steps to perform: rename `results/project/stage_f/demo_bundle.mat`, open the app, then restore the
name.

Expected result: the badge reads NO BUNDLE in grey, the header reads `No demo bundle`, the footer
tells you to run `exportDemoBundle`, and Play and Step are disabled.

## 9. The offline claim holds

Steps to perform: `checkOfflineDemo`.

Expected result: `scanned 6 source files for network calls, hits 0`, `scanned the rendered text
for development words, hits 0`, and `offline check 1`, from a temporary folder that has no data
folder.

## 10. The stills match the frames

Steps to perform: `exportDemoShots`, then open `results/project/stage_f/shots/`.

Expected result: five PNGs, one per record, each showing the channels and both scores up to the
frame that matters, with the status text under the title.

## 11. The layout has no clipped or overlapping text

Steps to perform: open the app and look at the list, the four channel labels, the two score labels,
the status area and the table header.

Expected result: no label overlaps another, no text runs past its panel, the five records fit
without clipping, and the onset line is at the same horizontal position in all six panels.

## 12. Evidence is on disk

Steps to perform: `type results/project/stage_a/relay_output.md`.

Expected result: the offline demo section is present with the probe output, the driver and export
failures, the bundle table, and the final 75-pass and offline-pass lines.