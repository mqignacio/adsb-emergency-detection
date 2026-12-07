# Human Acceptance Checklist — Figures and Results Table

Run order matters. Each step names the command and the observable result.

## 1. The figures regenerate

Steps to perform: `cd("/MATLAB Drive/ai321_project"); addpath(genpath(pwd)); generateEvaluationFigures`.

Expected result: `fonts: body Arial (requested Source Sans 3), display Arial (requested Optima)`,
then `table check: 20 operating points reproduce from the scores`, then five
`wrote ...-paper.pdf and ...png` lines, then `checkFigurePalette: no PNG decoder on this MATLAB,
so the palette gate runs in scripts/check_figure_palette.py instead`, then `wrote 5 figures`.

## 2. The figures match the tables

Steps to perform: read the `table check` line.

Expected result: `20 operating points reproduce from the scores`. If the run stops with
`generateEvaluationFigures:tableMismatch`, a figure would have shown a number the tables do not support. Do not
deliver the figures; fix the score file or the table first.

## 3. The palette gate passes

Steps to perform, on the workstation, after downloading the figures:
`.venv/bin/python scripts/check_figure_palette.py`.

Expected result: `5 of 5 figures passed`, exit code 0. Each line reports the pixel count, the
white share, the distinct colour count and the corner pixel. A `FAIL` line names the offending
colour and its share.

## 4. The gate can still fail

Steps to perform: put a PNG with a large area of framework grey `(33,33,33)` in the folder and
rerun the gate.

Expected result: `FAIL` with `off-palette (33, 33, 33)`. This is the defect the gate caught during
the figure step, and the check is only worth running if it still catches it. Remove the test file after.

## 5. Nothing is clipped

Steps to perform: open each PNG and look at the four edges of the title, the axis labels and the
legend.

Expected result: every title fits inside the canvas on one or two lines, no tick label overlaps
its neighbour, no legend sits on top of a data line, and the time axis of the four channel panels
in `fig3` lines up with the score panel.

## 6. The delay axis says what it measures

Steps to perform: read the x label of `fig2` and `fig3`.

Expected result: `Detection delay from the first observed 7700 code (min)` and
`Time from first observed 7700 code (min)`. Neither says "from the failure".

## 7. Every figure has alt text

Steps to perform: `dir("results/project/stage_e/figures/*_alt.txt")`.

Expected result: five files, one per figure, each one line naming the figure's takeaway.

## 8. The report numbers come from the files

Steps to perform: compare the tables in `results/project/stage_e/stage_e_report.md` with
`results/project/stage_e/results_table.md`.

Expected result: identical detection counts, rates and delays. The report adds the delay curve,
the source comparison and the limits; it adds no number the generated table does not carry.

## 9. The trade is stated, not hidden

Steps to perform: read the section headed "Result at the one percent budget".

Expected result: it states that band power leads at one percent and that AR(1) overtakes it at
five and ten percent, 66 against 58 and 69 against 66. A version that reports only the one
percent point is incomplete.

## 10. Evidence is on disk

Steps to perform: `type results/project/stage_a/relay_output.md`.

Expected result: the figure section is present with the probe output, the three property errors,
the palette failure that found the text colour, the final run and the passing scan.

## 11. Every export carries the license mark at readable size

Steps to perform, on the workstation, after downloading the figures:
`.venv/bin/python scripts/verify_paper_figures.py`.

Expected result: every `*-paper.pdf` passes the text-size, license-mark, geometry and alt-text
gates: the CC BY 4.0 mark sits in the bottom right at 8 pt or more at final LaTeX placement, and
no in-figure text element is below 8 pt.