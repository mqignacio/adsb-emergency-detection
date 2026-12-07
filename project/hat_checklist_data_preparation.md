# Human Acceptance Checklist — Data Preparation

Run order matters. Each step names the exact command and the observable result.

## 1. Tests pass

Steps to perform: in MATLAB Online, run `addpath(genpath("/MATLAB Drive/ai321_project")); runtests("tests")`.

Expected result: 16 passed, 0 failed, 0 incomplete. Two test classes run: `loadNormalFlightsTest`
with 5 tests and `preprocessFlightTest` with 11 tests.

## 2. Data preparation reproduces the counts

Steps to perform: run `prepareFlightData`.

Expected result, in the printed output:

- `resolved parquet:` names an existing file.
- `loaded rows 4344359, flights 832`
- `preprocessed 832 flights, usable 818`
- four `normal_*.csv` lines with aircraft counts 1210, 1159, 1038, 1055
- `segments 1699 from 4462 groups`
- `emergency pre-onset blocks 818`
- `normal segments 1699`

## 3. Shift table exists and is populated

Steps to perform: run `type results/project/stage_a/distribution_shift.csv`.

Expected result: two rows. `emergency_pre_onset` has n = 818, `normal_2023` has n = 1699.
Median ground speed is about 217 and 221 m/s, median altitude about 9670 and 9342 m.

## 4. No normal group carries an emergency code

Steps to perform: run `t = readtable("results/project/stage_a/normal_summary.csv"); sum(t.reason == "has7700")`.

Expected result: 0.

## 5. Interrupted input is reported, not hidden

Steps to perform: run `t = readtable("results/project/stage_a/normal_summary.csv"); groupsummary(t, "reason")`.

Expected result: four reasons appear, `ok`, `tooShort`, `tooFewRows`, `noUsableRows`, and every
group is accounted for. No group is silently absent.

## 6. Manifest matches the files on disk

Steps to perform: run `m = readtable("results/project/stage_a/normal_manifest.csv"); disp(m(:, ["file","rows","bytes"]))`
and compare with `dir("/MATLAB Drive/ai321_data/normal/*.csv")`.

Expected result: four files, row counts 116806, 114408, 100790, 99064, and byte sizes that
match the directory listing.

## 7. Edge case: a gap splits rather than bridges

Steps to perform: run `runtests("tests", Name="*GapSplits*")`.

Expected result: 1 passed. One aircraft with a 780 second gap becomes two segments, not one
interpolated segment.