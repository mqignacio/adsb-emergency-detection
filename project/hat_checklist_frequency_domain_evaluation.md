# Human Acceptance Checklist — Spectral and Sequence Detectors

Run order matters. Each step names the command and the observable result.

## 1. Tests pass

Steps to perform: `cd("/MATLAB Drive/ai321_project"); addpath(genpath(pwd)); runtests("tests")`.

Expected result: 52 passed, 0 failed, 0 incomplete, across seven test classes.

## 2. The band-power gate holds before real data

Steps to perform: `run("/MATLAB Drive/ai321_project/probes/probe_stage_d.m")`.

Expected result: `sum(pxx)*df 0.5, mean(x.^2) 0.5`, `band3 ratio P2/P1 4 (expect 4)`, and
`relative error 3`. The 3 is the probe's own wrong expectation on its first line, which
compares two equal-amplitude tones. The asserted gate is
`bandPowerTest/testKnownToneRatioRecoversToMachinePrecision` at 1e-10, and it passes.

## 3. The arm resumes from its checkpoint

Steps to perform: note the batch count printed by `evaluateSpectralAndSequenceDetectors(Arms="band", MaxBatches=1)`, then
run `evaluateSpectralAndSequenceDetectors(Arms="band")` again.

Expected result: the second call prints `resumed checkpoint: 100 records already scored` and
`records to score 2345`, so it continues instead of restarting. The checkpoint lives at
`data/interim/project/stage_d/checkpoint_band.mat`.

## 4. A finished arm is not recomputed

Steps to perform: `evaluateSpectralAndSequenceDetectors(Arms="band")` a second time.

Expected result: `arm already complete, see .../results_band.mat`. Delete that file to force the
arm to run again.

## 5. The frequency arm reproduces

Steps to perform: `evaluateSpectralAndSequenceDetectors(Arms=["band" "stft" "lstm"])`.

Expected result, matching `results/project/stage_d/frequency_arm_results.csv` at the one percent
target:

- `band`: threshold about 2.6106, 53 of 109 detected, window false-alarm rate about 0.0095.
- `lstm`: threshold about 0.7662, 33 of 109 detected, window false-alarm rate about 0.0109.
- `stft`: threshold about 0.9602, 1 of 109 detected, window false-alarm rate about 0.0218.

## 6. Both arms are measured by one implementation

Steps to perform: read the last two lines of the run.

Expected result: `time-domain cross-check, arm ar1: largest difference 3.33e-16` and
`time-domain cross-check, arm ss: largest difference 8.88e-16`. The new metric code recomputes the
committed time-arm table from the saved scores, so a difference near zero is the proof that the
two arms are scored identically.

## 7. Thresholds come from validation normal windows only

Steps to perform: `T = readtable("results/project/stage_d/operating_points.csv"); g = groupsummary(T, ["arm","target_false_alarm"], "max", "threshold"); disp(g.Properties.VariableNames)`.

Expected result: 20 rows, five arms by four targets, and thresholds that fall as the target
false-alarm rate rises. No test window and no emergency window enters the threshold.

## 8. The context travels with every false-alarm number

Steps to perform: `T = readtable("results/project/stage_d/operating_points.csv"); any(ismissing(T.emergency_period) | ismissing(T.normal_period))`.

Expected result: `0`. Every row carries `2018-2020 worldwide` against `2023 Europe`.

## 9. Evidence is on disk

Steps to perform: `type results/project/stage_a/relay_output.md`.

Expected result: the spectral and sequence section is present with the probe, the gate, the test totals, the
three arm runs, the side-by-side table and the operating points.

## 10. The interim files are readable before a long job

Steps to perform: `whos("-file", "data/interim/project/stage_b/windows.mat")`.

Expected result: one variable `W`, about 116 MB. If this fails with `Could not open ... as a
valid MAT-file`, the file is damaged even if `dir` still reports its size. Rebuild it with
`buildAnalysisWindows`; the split reproduces exactly because the seed is fixed. Run this check before a
long arm, because a damaged file only shows up when something tries to read it.