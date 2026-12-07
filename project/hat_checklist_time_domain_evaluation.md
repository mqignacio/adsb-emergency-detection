# Human Acceptance Checklist — Analysis Windows and Time-Domain Detectors

Run order matters. Each step names the command and the observable result.

## 1. Tests pass

Steps to perform: `cd("/MATLAB Drive/ai321_project"); addpath(genpath(pwd)); runtests("tests")`.

Expected result: 33 passed, 0 failed, 0 incomplete, across five test classes.

## 2. Windows and split reproduce

Steps to perform: `buildAnalysisWindows`.

Expected result: `records 2517`, `windows 13057`, and a counts table with nine rows. The test
split should hold about 109 emergency flights.

## 3. Time arm reproduces from its checkpoints

Steps to perform: `evaluateTimeDomainDetectors`.

Expected result, matching `results/project/stage_c/time_arm_results.csv`:

- `ar1`: threshold about 1.5975, 35 of 109 detected, window false-alarm rate about 0.0027.
- `ss`: threshold about 2.2339, 14 of 109 detected, window false-alarm rate about 0.0068.

## 4. Checkpointing resumes rather than restarts

Steps to perform: note the record count printed by `evaluateTimeDomainDetectors(MaxBatches=1)`, then run it
again.

Expected result: the second call starts from a higher record count, because the first batch is
already in `data/interim/project/stage_c/checkpoint_<arm>.mat`. It never restarts from zero
unless the checkpoint file is deleted.

## 5. No record sits in two splits

Steps to perform: `t = readtable("results/project/stage_b/split_assignment.csv"); g = groupsummary(t,"id","numunique","split"); max(g.GroupCount)`.

Expected result: 1.

## 6. Edge case: an unstable state-space fit is rejected, not scored

Steps to perform: `runtests("tests", Name="*Constant*")`.

Expected result: 1 passed. A constant channel is fitted exactly with a slope of one, without a
rank-deficiency warning.

## 7. Evidence is on disk

Steps to perform: `type results/project/stage_a/relay_output.md`.

Expected result: the data preparation, window building, and time-domain sections are present, with the time-domain table
showing the same numbers as the results CSV.