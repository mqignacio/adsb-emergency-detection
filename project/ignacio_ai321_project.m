%[text] # AI 321 Mini-Project: Implementation Report
%[text] ## Time-domain versus frequency-domain detection of in-flight emergencies from ADS-B flight tracks
%[text] AI 321 Machine Learning for Sequential Data, University of the Philippines Diliman
%[text] 2026-12-01
%[text] This report runs the whole project pipeline from the raw data to the evaluated comparison. It asks one question: at the same false-alarm budget, on the same flights, scored by the same metrics, does a frequency-domain detector beat a time-domain detector at spotting an aircraft that has just squawked 7700? Five detectors are run over the same 13,057 analysis windows: three raw-sequence detectors (an AR(1) innovation floor, a state-space Kalman innovation floor, and an LSTM autoencoder) and two spectral detectors (a band-power floor and an STFT logistic classifier).
%[text] **How to run.** Open this file in MATLAB Online, set the two data paths in the next section if they differ on your machine, and run the whole file. Data preparation always reads the raw parquet and CSV files. The time-domain and spectral arms keep their per-record fits in `data/interim`, so a run on a machine that holds those fits resumes instead of refitting, and the whole report takes about ten minutes. On a machine with no saved fits, the same calls refit every record and take hours. The report states which case it is in when each step starts. The five figures are left open on purpose: they appear inside this report and also in the figure panel, and closing the panel copies afterwards is safe.
%[text] The project code lives in `project/`. This file calls it and does not re-implement any part of the pipeline.
%%
%[text] ## 0. Setup
%[text] The repository root is found by looking for `prepareFlightData.m`, starting from this file's own folder and from the current folder and walking up four levels, with the MATLAB Drive location as a last fallback. Two layouts are accepted, because the project uses both: in the repository the code sits in `project/` with `results/` and `data/` beside it, while on MATLAB Drive the code sits at the top level of `ai321_project` with `results/` and `data/` in the same folder. The root is the folder that holds `results/` and `data/`, and the code folder is wherever `prepareFlightData.m` was found. Both the code folder and its `app` subfolder go on the path, because the demo app and its replay logic live in `app` and the test suite covers them. A temporary copy of this file therefore still finds the project. Every stage writes its results under `results/project/` and its large intermediate data under `data/interim/project/`, both relative to the root.
clc; clear; close all;

thisFile = string(mfilename("fullpath"));
seeds = [string(fileparts(thisFile)); string(pwd)];
candidates = [seeds; "/MATLAB Drive/ai321_project"];
for k = 1:4
    seeds = string(fileparts(seeds));
    candidates = [candidates; seeds];
end
candidates = unique(candidates(candidates ~= ""), "stable");

root = "";
codeDir = "";
for c = transpose(candidates)
    if isfile(fullfile(c, "project", "prepareFlightData.m"))
        root = c;
        codeDir = fullfile(c, "project");
        break
    elseif isfile(fullfile(c, "prepareFlightData.m"))
        root = c;
        codeDir = c;
        break
    end
end
if strlength(root) == 0
    error("report:noRepoRoot", ...
        "No folder in this list holds prepareFlightData.m: %s", ...
        strjoin(candidates, ", "));
end
cd(root);
addpath(codeDir);
addpath(fullfile(codeDir, "app"));
fprintf("repository root %s\n", root);
fprintf("code folder %s\n", codeDir);

v = ver;
fprintf("%s | MATLAB %s | products %d\n", version, v(1).Release, numel(v));
%%
%[text] ## 1. Data and preprocessing
%[text] **The emergency set** is the public reference collection of in-flight emergency trajectories from the OpenSky Network archive, curated by Xavier Olive (ONERA), Zenodo record 3937483. It holds 832 flights that set squawk 7700 at some point, stored as one Apache Parquet table of state vectors.
%[text] **The normal set** is four 30 minute OpenSky state-vector windows over Europe on 5 and 6 June 2023. These supply the false-alarm rate, which must be measured on real flights that did not declare an emergency, not on resampled emergency data.
%[text] **One preprocessing path serves both sources.** Rows are sorted by time, rows outside physical bounds are removed with a count, repeated timestamps are dropped, the track angle is unwrapped, and the record is resampled onto a uniform 10 s grid. A gap longer than 120 s becomes NaN instead of an invented straight line. The onset for an emergency flight is the first observed 7700 row, so every delay in this report is a delay from the first observed code, not from the underlying failure.
parquetPath = "/MATLAB Drive/squawk7700_trajectories.parquet";
normalFolder = "/MATLAB Drive/ai321_data/normal";

prepareFlightData(parquetPath, normalFolder);

emgSummary = readtable("results/project/stage_a/emergency_summary.csv", TextType="string");
nrmSummary = readtable("results/project/stage_a/normal_summary.csv", TextType="string");
shift = readtable("results/project/stage_a/distribution_shift.csv", TextType="string");

fprintf("emergency flights %d, usable %d\n", height(emgSummary), sum(emgSummary.ok));
fprintf("normal aircraft groups %d, usable segments %d\n", ...
    height(nrmSummary), sum(nrmSummary.nSegments));

fprintf("%-20s %5s %7s %7s %9s %8s %8s %7s\n", "source", "n", ...
    "medPts", "p90Pts", "gs_mps", "vr_mps", "alt_m", "gapFrac");
for k = 1:height(shift)
    fprintf("%-20s %5d %7.0f %7.0f %9.2f %8.5f %8.0f %7.4f\n", ...
        shift.source(k), shift.n(k), shift.median_points(k), ...
        shift.p90_points(k), shift.median_groundspeed_mps(k), ...
        shift.median_abs_vertrate_mps(k), shift.median_altitude_m(k), ...
        shift.fraction_with_gap(k));
end
%[text] ### Discussion: what the loader produced
%[text] The loader reads 832 emergency flights and keeps 818 usable ones, each with an onset. The 14 rejected flights fail for two counted reasons: nine have no usable row left after the missing-value and physical-bounds checks, and five hold too few rows to resample. Both counts are in the summary table rather than dropped silently. On the normal side, 4,462 aircraft groups give 1,699 usable segments; a group is split into separate segments wherever it has a gap, and a group that shows a 7700 row anywhere is removed whole.
%[text] ### Discussion: the distribution shift, and why it is reported first
%[text] The two sources are not from the same place or the same year. The emergency flights are worldwide in 2018–2020 and the normal flights are European in 2023, after the emergency period. The 2019 weekly snapshots planned in the proposal are no longer hosted and this account cannot read partitions older than 2023, so the closest readable period is used. The table above is the honest check on what that costs. The motion distributions agree closely: ground speed differs by 1.93 percent, altitude by 3.51 percent, and the median absolute vertical rate is identical at 0.32512 m/s. The record shapes do not agree: the emergency pre-onset blocks have a median of 239 grid points against 176, and 1.96 percent of them carry a gap against 0 percent. Both differences come from the window design, not from the flights, and the window step removes them by cutting every record to the same 120-sample window and dropping any window that touches a gap. The shift table is printed beside every false-alarm number for the rest of this report.
%%
%[text] ## 2. Windows and the flight-level split
%[text] **Window** is 120 samples, which is 20 minutes on the 10 s grid, with a stride of 30 samples, so consecutive windows overlap by 90 samples. A window is used only when all of its samples are finite.
%[text] **Label.** Emergency windows are cut on a grid aligned to the onset, so the first post-onset window starts exactly at the onset sample and pre-onset windows step backwards from the sample before it. No window contains the onset, so no label is ambiguous. The detection delay is quantised by the stride for this reason, which is why the delays in the results are multiples of 300 s.
%[text] **Split.** Records are assigned to train, validation, or test at 60/20/20 with the fixed seed 20261129, stratified by source and label. The split is by flight for emergencies and by segment for normal records, never by window, so no flight appears on both sides of an evaluation. Both arms read the same window data and the same split file, so neither arm can choose its own.
[W, assignment, ~] = buildAnalysisWindows();

counts = readtable("results/project/stage_b/window_counts.csv", TextType="string");
man = readtable("results/project/stage_b/windows_manifest.csv", TextType="string");

fprintf("windows %d, records %d\n", numel(W), numel(unique(man.id)));
fprintf("records: train %d, validation %d, test %d\n", ...
    sum(assignment.split == "train"), sum(assignment.split == "validation"), ...
    sum(assignment.split == "test"));

testEmg = man(man.split == "test" & man.kind == "emergency", :);
testEmgPost = testEmg(testEmg.label == 1, :);
testNrm = man(man.split == "test" & man.kind == "normal", :);
fprintf("test emergency records %d, of which with a post-onset window %d\n", ...
    numel(unique(testEmg.id)), numel(unique(testEmgPost.id)));
fprintf("test normal records %d\n", numel(unique(testNrm.id)));
fprintf("%-10s %-10s %5s %10s\n", "kind", "split", "label", "windows");
for k = 1:height(counts)
    fprintf("%-10s %-10s %5d %10d\n", counts.kind(k), counts.split(k), ...
        counts.label(k), counts.GroupCount(k));
end
%[text] ### Discussion: the two denominators
%[text] The split holds 1,467 training, 488 validation, and 490 test records. Of the 149 test emergency records, 109 hold at least one post-onset window, and those 109 are the denominator for every detection rate in this report. A record with no post-onset window cannot be detected at all, so including it would report a miss the detector never had a chance to make. False alarms are measured on 341 held-out normal records holding 734 windows, so a 1 percent window budget is about seven expected flags over the whole test set.
%%
%[text] ## 3. Time-domain arm
%[text] **AR(1) innovations.** Each channel of each record is fitted with a first-order autoregression, `x(t) = a x(t-1) + b + e(t)`. The innovation `e(t)` is what the model cannot explain, so a manoeuvre raises it. A window's level is its mean squared innovation, and its score is that level divided by the median level of the record's own pre-change windows, plus a small per-channel floor taken from normal training windows.
%[text] **State space.** The same shape is repeated with a standardized second-order state-space model fitted per channel and run as a Kalman innovation recursion. This release has no `kalman` entry point, so the recursion is written in project code, which also makes the innovation definition explicit.
%[text] **Threshold.** The threshold is a quantile of validation normal-window scores at the 1 percent target, chosen on validation flights only and then applied unchanged to the test flights.
timeResults = evaluateTimeDomainDetectors();

fprintf("%-5s %8s %8s %7s %8s %8s %6s\n", "arm", "thresh", ...
    "detected", "rate", "FARwin", "FARrec", "delay");
for k = 1:height(timeResults)
    fprintf("%-5s %8.4f %4d/%-3d %6.1f%% %7.2f%% %7.2f%% %4.0f s\n", ...
        timeResults.arm(k), timeResults.threshold(k), ...
        timeResults.detected_flights(k), ...
        timeResults.test_emergency_flights(k), ...
        100 * timeResults.detection_rate(k), ...
        100 * timeResults.false_alarm_rate_window(k), ...
        100 * timeResults.false_alarm_rate_record(k), ...
        abs(timeResults.median_delay_s(k)));
end
%[text] ### Discussion: the AR(1) floor works, the state-space floor is fragile
%[text] AR(1) detects 35 of the 109 test emergency flights, 32.1 percent, at a 0.27 percent window false-alarm rate and 0.59 percent at record level, with a median delay of 0 s. The state-space arm detects 14 of 109, 12.8 percent, at 0.68 percent and 1.17 percent, with a median delay of 300 s, which is one stride.
%[text] The state-space arm is reported as weak and numerically fragile, not as a fair second attempt. Its per-channel floors reach 8.2e11 for vertical rate and 1.8e11 for track angle, against 0.82 to 21.5 for AR(1), because the Kalman level still explodes on some records. When the floor of a channel is eleven orders of magnitude above the others, that channel is effectively switched off and the arm is running on fewer channels than it claims.
%[text] Two design facts came out of this stage and both are visible in the numbers. First, 2,517 records were processed and 2,515 models were kept: a state-space fit is rejected when it errors or when the fitted model is unstable, and a rejected record stays in the count instead of leaving the denominator. Second, a rolling comparison between consecutive windows was measured first and carried no signal at all, because an emergency is a persistent shift and not a transient. The comparison against the record's own pre-change baseline is what works, and it is the design the proposal described.
%%
%[text] ## 4. Spectral detectors and the raw-sequence baseline
%[text] **Two spectral detectors and one raw-sequence model.** Band power and the STFT classifier use spectral features. The LSTM autoencoder in this group reads the raw four-channel sequence and never a spectrum. It is scored here because it shares the same windows, split, and protocol as the other two.
%[text] **Band power.** Each 120 by 4 window is turned into 12 features: the power in three fixed bands for each of the four channels, from a Hann-windowed periodogram. The three bands are 0 to 0.001 Hz, 0.001 to 0.005 Hz, and 0.005 to 0.05 Hz. Each feature is compared with the median of the record's own label-zero windows, with a per-feature floor from normal training windows, and the largest log ratio is the score. This is the same baseline shape as the time arm, with band power in place of the innovation level.
%[text] **STFT logistic.** A ridge logistic classifier on 24 short-time Fourier features per window, trained on within-emergency labels only, so it learns the difference between pre-onset and post-onset windows of the same flights. Normal windows are then a transfer test, not training data.
%[text] **LSTM autoencoder.** A small sequence-to-sequence LSTM autoencoder trained on normal training windows only, reading the raw four-channel window rather than a spectrum, with the reconstruction error of every channel as its feature. Its score uses the same record-baseline shape.
%[text] **Same protocol.** The same windows, the same split, the same target, and the same metrics as the time-domain arm. The metric code is shared, and this arm reproduces the committed time-domain table to better than 1e-15 before it reports anything.
detectorResults = evaluateSpectralAndSequenceDetectors();

fprintf("%-5s %8s %8s %7s %8s %8s %6s\n", "arm", "thresh", ...
    "detected", "rate", "FARwin", "FARrec", "delay");
for k = 1:height(detectorResults)
    fprintf("%-5s %8.4f %4d/%-3d %6.1f%% %7.2f%% %7.2f%% %4.0f s\n", ...
        detectorResults.arm(k), detectorResults.threshold(k), ...
        detectorResults.detected_flights(k), ...
        detectorResults.test_emergency_flights(k), ...
        100 * detectorResults.detection_rate(k), ...
        100 * detectorResults.false_alarm_rate_window(k), ...
        100 * detectorResults.false_alarm_rate_record(k), ...
        abs(detectorResults.median_delay_s(k)));
end
%[text] ### Discussion: band power leads, the autoencoder matches AR(1), the classifier fails to transfer
%[text] Band power is the strongest single detector at this budget: 53 of 109 test flights, 48.6 percent, at a 0.95 percent window false-alarm rate and 2.05 percent at record level, with a median delay of 0 s.
%[text] The LSTM autoencoder detects 33 of 109, 30.3 percent, at 1.09 percent and 2.35 percent, with a 0 s delay. That is within two flights of AR(1), and the network is not underfit: 996 parameters, trained for 20 epochs on 2,003 normal windows with 223 held out for validation, and the validation loss falls from 0.142 to 0.0056.
%[text] The STFT classifier is a transfer failure and is reported as measured. It separates pre-onset from post-onset windows on held-out training flights at 70.6 percent, which means it learned the within-flight change, and then it detects 1 of 109 flights at the 1 percent budget. It recovers only when the budget is loosened: 61 of 109 at 10 percent and 89 of 109 at 20 percent. The likely cause is visible in the features: a 30-sample STFT window on a 10 s grid resolves 0.0033 Hz, so the two lowest bands sit at or below the resolution limit and those features mostly carry window leakage. That limit is a property of the window length, not of the classifier.
%[text] The per-feature floors span about eight orders of magnitude, from 0.528 to 9.5e7, which is why the floor is per feature and not one global number.
%%
%[text] ## 5. Evaluation at fixed false-alarm budgets
%[text] This stage reads the committed score files and nothing else. Before it draws a figure it recomputes every operating point from the scores and stops if any of them disagrees with the table, so a figure cannot show a number the tables do not support. It then draws five figures on the project's `upflight` brand: navy for the time arm and for the raw-sequence models, steel for the spectral detectors, maroon only where a detector raises a flag, a white canvas, and a marker and a line style on every series so nothing is encoded by colour alone.
%[text] The figures are left open, so they appear below in the order the evaluation asks its questions: detection against false alarms, detection within a delay budget, one detected emergency, one normal record that raises a false flag, and the distribution shift.
figOut = generateEvaluationFigures(KeepOpen=true);
fprintf("wrote %d figures to %s\n", numel(figOut.paths), ...
    fullfile("results", "project", "stage_e", "figures"));

ops = readtable("results/project/stage_d/operating_points.csv", TextType="string");
manifest = readtable("results/project/stage_e/figure_manifest.csv", ...
    TextType="string", Delimiter=",", VariableNamingRule="preserve");

atOne = ops(abs(ops.target_false_alarm - 0.01) < 1e-9, ...
    ["arm", "threshold", "detected_flights", "test_emergency_flights", ...
    "detection_rate", "false_alarm_rate_window", "false_alarm_rate_record", ...
    "median_delay_s"]);
fprintf("operating point: 1 percent target window false-alarm rate\n");
for k = 1:height(atOne)
    fprintf("%-5s %8.4f %4d/%-3d %6.1f%% %7.2f%% %7.2f%% %4.0f s\n", ...
        atOne.arm(k), atOne.threshold(k), atOne.detected_flights(k), ...
        atOne.test_emergency_flights(k), 100 * atOne.detection_rate(k), ...
        100 * atOne.false_alarm_rate_window(k), ...
        100 * atOne.false_alarm_rate_record(k), abs(atOne.median_delay_s(k)));
end

for k = 1:height(manifest)
    fprintf("%d. %s\n", k, manifest.fig(k));
    idText = manifest.id(k);
    if ismissing(idText) || strlength(idText) == 0
        idText = "(no single record)";
    end
    fprintf("   id %s\n", idText);
    fprintf("   %s\n", manifest.why(k));
end
%[text] ### Discussion: the honest comparison is a trade, not a winner
%[text] At the 1 percent budget the spectral arm wins on detection: band power 53 flights against AR(1) 35, at a 0.95 percent realized window false-alarm rate against 0.27 percent for AR(1), and with a delay of 0 s against 0 s, so not by being slower. That is the single most favourable point for the spectral arm, and on its own it would be a misleading headline.
%[text] The comparison reverses as the budget loosens. At 5 percent AR(1) detects 66 flights against 58 for band power, and at 10 percent AR(1) detects 69 against 66. At 20 percent the two are 71 and 68. The two detectors trade places between 1 and 5 percent, so the result of this project is not "frequency domain wins" but "band power is the better detector when a false alarm is expensive, and the AR(1) innovation floor is the better detector when a miss is expensive". The report states that trade rather than one point on the curve.
%[text] The STFT classifier and the raw-sequence autoencoder do not beat AR(1) at the 1, 5, or 10 percent budgets. The autoencoder stays within 12 flights of AR(1) at every budget. The STFT classifier is the weakest arm at 1 and 5 percent, sits just above the state-space arm at 10 percent (61 against 59), and then jumps to 89 of 109 at 20 percent, above every other arm. That last point is reported as measured and not recommended: at the 20 percent budget it raises a false alarm on 20.2 percent of normal windows, and at the 1 percent budget, where it would matter, it detects 1 flight.
budget = ops(ismember(ops.arm, ["ar1", "band"]) & ops.target_false_alarm <= 0.2001, ...
    ["target_false_alarm", "arm", "threshold", "detected_flights", ...
    "test_emergency_flights", "detection_rate"]);
fprintf("%7s %-5s %8s %8s %7s\n", "target", "arm", "thresh", ...
    "detected", "rate");
for k = 1:height(budget)
    fprintf("%6.0f%% %-5s %8.4f %4d/%-3d %6.1f%%\n", ...
        100 * budget.target_false_alarm(k), budget.arm(k), ...
        budget.threshold(k), budget.detected_flights(k), ...
        budget.test_emergency_flights(k), 100 * budget.detection_rate(k));
end
%[text] ### Discussion: delays, and what they mean
%[text] Every delay is measured from the first observed 7700 code, not from the failure that caused it, and it is quantised by the 30-sample stride, so 0 s means "in the first post-onset window" and 300 s means "one window later". AR(1), band power, and the autoencoder all report a median delay of 0 s. The state-space arm reports 300 s and the STFT classifier 2100 s. A detector with a longer delay is not necessarily worse at the same detection rate, but a 35 minute delay at a 1 percent budget is not operationally useful, and the classifier's delay is reported for that reason.
%[text] ### Discussion: the false-alarm numbers carry the shift caveat
%[text] Every false-alarm number in this section is measured on 2023 European normal flights while the emergencies are 2018–2020 and worldwide. The shift table in section 1 is the reason those numbers are printed beside a caveat rather than on their own. The motion distributions agree, so the comparison is not obviously unfair, but a detector tuned to one region and season will not transfer perfectly to another, and this report states the numbers with that limit attached.
%%
%[text] ## 6. Pipeline checks
%[text] The pipeline carries a class-based test suite: preprocessing, the normal loader, window construction, the two score shapes, the frequency features, the replay logic, and the demo app. It is the project's own gate, and a failure here means a number above cannot be trusted.
testDir = fullfile(codeDir, "tests");
testResults = runtests(testDir);
fprintf("tests %d passed, %d failed, %d incomplete\n", ...
    sum([testResults.Passed]), sum([testResults.Failed]), ...
    sum([testResults.Incomplete]));
%%
%[text] ## 7. Known limits
%[text] 1. **The normal flights are from 2023, after the 2018–2020 emergency source, and from one region.** The 2019 weekly snapshots planned in the proposal are no longer hosted and this account cannot read partitions older than 2023, so the false-alarm rate rests on June 2023 Europe. The shift table is reported beside every false-alarm number because of this gap.
%[text] 2. **"Normal" means no observed 7700 code in the selected record.** It does not mean the flight had no emergency, so some normal records may contain an unreported event.
%[text] 3. **The 7700 squawk time is the onset stand-in.** Every delay is a delay from the first observed code, which is later than the failure and earlier than the crew's response. No claim is made about detecting the failure itself.
%[text] 4. **The STFT arm is limited by its window length.** A 30-sample window at 10 s resolves 0.0033 Hz, so the two lowest bands are at or below that limit. That limits this arm independently of the classifier, and it is stated with the result rather than tuned away.
%[text] 5. **The band-power score is a ratio against the record's own pre-change median.** A record whose baseline band power is already large is harder to move, so the score is not a pure measure of change.
%[text] 6. **The figures render in Arial.** The brand asks for Optima and Source Sans 3 and neither is installed on MATLAB Online, so the style function resolves the stack and prints the fallback on every run. This is a recorded stand-in, not a silent substitution.
%[text] 7. **The fits are resumable, and that is a design choice with a cost.** The time-domain and spectral arms keep per-record fits in `data/interim`, which is not versioned. A run that resumes is fast; a run from a clean checkout refits everything. The tables themselves were rebuilt from scratch once during the project and came out identical, so the resume path does not change the numbers.
%%
%[text] ## 8. Conclusion
%[text] At the false-alarm budget an operator would actually accept, the frequency-domain band-power detector catches more emergencies than the time-domain AR(1) innovation floor: 53 of 109 flights against 35, both with no delay, but at a 0.95 percent realized window false-alarm rate against AR(1)'s 0.27 percent, so the count lead is not a like-for-like win at an equal false-alarm cost. That advantage does not survive a looser budget, where AR(1) overtakes it at 5 and 10 percent. The state-space and STFT-classifier variants are weaker and are reported as measured, and the LSTM autoencoder matches the time arm rather than beating it. The honest result is a trade between the two domains that depends on the cost of a false alarm, measured on one split, one set of windows, and one metric definition, with the distribution shift between the two data sources stated beside every false-alarm number.
%%
%[text] ## Sources
%[text] - Emergency trajectories: X. Olive, "Reference datasets for in-flight emergency situations," ONERA, Zenodo record 3937483. Non-commercial licence, used here for coursework.
%[text] - Normal flights: OpenSky Network historical state vectors, queried through the OpenSky Trino interface; the query for each file is committed in `project/sql/`.
%[text] - Project design and the fair-comparison protocol: the approved proposal for this project, `resources/project/Ignacio_AI321_Project_Proposal.docx`.
%[text] - Code, results tables, figure alt texts, and the offline demo bundle: this repository, `project/` and `results/project/`.