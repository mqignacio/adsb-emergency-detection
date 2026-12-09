%% AI 321 Mini-Project: Implementation Report
%% Time-domain versus frequency-domain detection of in-flight emergencies from ADS-B flight tracks
% *AI 321 Machine Learning for Sequential Data, University of the Philippines 
% Diliman*
% 
% 2026-12-05
% 
% This report runs the whole project pipeline from the raw data to the evaluated 
% comparison. It asks one question: at the same false-alarm % allowance, on the 
% same flights, scored by the same metrics, does a frequency-domain model beat 
% a time-domain model at detecting an aircraft that has just squawked 7700? Five 
% models are run over the same 13,057 analysis windows: 3 raw-sequence models 
% (an AR(1) innovation floor, a state-space Kalman innovation floor, and an LSTM 
% autoencoder) and 2 spectral models (a band-power floor and an STFT logistic 
% classifier).
% 
% *How to run.* Open this file in MATLAB Online, set the two data paths in the 
% next section if they differ on your machine, and run the whole file. Data preparation 
% always reads the raw parquet and CSV files. The time-domain and spectral models 
% keep their per-record fits in |data/interim|, so a run on a machine that holds 
% those fits resumes instead of refitting, and the whole report takes about 10 
% minutes. On a machine with no saved fits, the same calls refit every record 
% and take hours. The report states which case it is in when each step starts.
%% 0. Setup
% The root is the folder that holds |results/| and |data/|, and the code folder 
% is wherever |prepareFlightData.m| was found. Both the code folder and its |app| 
% subfolder go on the path, because the demo app and its replay logic live in 
% |app| and the test suite covers them. Every stage writes its results under |results/project/| 
% and its large intermediate data under |data/interim/project/|, both relative 
% to the root.

clc; clear; close all;

thisFile = string(mfilename("fullpath"));
seeds = [string(fileparts(thisFile)); string(pwd)];
nSeed = numel(seeds);
nParent = 4;
% Preallocated in the order the search has always used: both seeds, the
% MATLAB Drive root, then each parent level of both seeds.
candidates = strings(nSeed + 1 + nParent * nSeed, 1);
candidates(1:nSeed) = seeds;
candidates(nSeed + 1) = "/MATLAB Drive/ai321_project";
for k = 1:nParent
    seeds = string(fileparts(seeds));
    candidates(nSeed + 1 + (k - 1) * nSeed + (1:nSeed)) = seeds;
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
%% 1. Data and preprocessing
% *The emergency set* is the public reference collection of in-flight emergency 
% trajectories from the OpenSky Network archive, curated by Xavier Olive (ONERA), 
% Zenodo record 3937483. It holds 832 flights that set squawk 7700 at some point, 
% stored as one Apache Parquet table of state vectors.
% 
% *The normal set* is four 30 minute OpenSky state-vector windows over Europe 
% on 5 and 6 June 2023. These supply the false-alarm rate, which must be measured 
% on real flights that did not declare an emergency, rather than on resampled 
% emergency data.
% 
% *One preprocessing path serves both sources.* Rows are sorted by time, rows 
% outside physical bounds are removed with a count, repeated timestamps are dropped, 
% the track angle is unwrapped, and the record is resampled onto a uniform 10 
% s grid. A gap longer than 120 s becomes NaN. The onset for an emergency flight 
% is the first observed 7700 row, so every delay in this report is a delay from 
% the first observed code 7700.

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
% Discussion: what the loader produced
% The loader reads 832 emergency flights and keeps 818 usable ones, each with 
% an onset. The 14 rejected flights fail for two counted reasons: nine have no 
% usable row left after the missing-value and physical-bounds checks, and five 
% hold too few rows to resample. Both counts are in the summary table rather than 
% dropped silently. On the normal side, 4,462 aircraft groups give 1,699 usable 
% segments; a group is split into separate segments wherever it has a gap, and 
% a group that shows a 7700 row anywhere is removed whole.
% Discussion: the dataset distribution shift
% The two sources are not from the same place or the same year. The emergency 
% flights are worldwide in 2018–2020 and the normal flights are European in 2023, 
% after the emergency period. The 2019 weekly snapshots planned in the proposal 
% are no longer hosted and the OpenSky account cannot read partitions older than 
% 2023, so the closest readable period is used. The table above shows the distribution 
% shift. The motion distributions agree closely, where ground speed differs by 
% 1.93%, altitude by 3.51%, and the median absolute vertical rate is identical 
% at 0.32512 m/s. The record shapes, however, do not agree, where the emergency 
% pre-onset blocks have a median of 239 grid points against 176, and 1.96% of 
% them carry a gap against 0%. Both differences come from the window design (and 
% not from the flights) and the window step removes them by cutting every record 
% to the same 120-sample window and dropping any window that touches a gap. The 
% shift table is printed beside every false-alarm number for the rest of this 
% report.
%% 2. Windows and the flight-level split
% *Window* is 120 samples, which is 20 minutes on the 10 s grid, with a stride 
% of 30 samples, so consecutive windows overlap by 90 samples. A window is used 
% only when all of its samples are finite.
% 
% *Label.* Emergency windows are cut on a grid aligned to the onset, so the 
% first post-onset window starts exactly at the onset sample and pre-onset windows 
% step backwards from the sample before it. No window contains the onset, so no 
% label is ambiguous. The detection delay is quantized by the stride for this 
% reason, which is why the delays in the results are multiples of 300 s.
% 
% *Split.* Records are assigned to train, validation, or test at 60/20/20 with 
% the fixed seed 20261129, stratified by source and label. The split is by flight 
% for emergencies and by segment for normal records, rather than by window, so 
% that there will be no flight appearing on both sides of an evaluation. Both 
% methods read the same window data and the same split file, so neither can choose 
% its own.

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
% Discussion: the two denominators
% The split holds 1,467 training, 488 validation, and 490 test records. Of the 
% 149 test emergency records, 109 hold at least one post-onset window, and those 
% 109 are the denominator for every detection rate in this report. A record with 
% no post-onset window cannot be detected at all, so including it would report 
% a miss the detector never had a chance to make. False alarms are measured on 
% 341 held-out normal records holding 734 windows, so a 1% window budget is about 
% seven expected flags over the whole test set.
%% 3. Time-domain models
% *AR(1) innovations.* Each channel of each record is fitted with a first-order 
% autoregression, |x(t) = a x(t-1) + b + e(t)|. The innovation |e(t)| is what 
% the model cannot explain, so a maneuver raises it. A window's level is its mean 
% squared innovation, and its score is that level divided by the median level 
% of the record's own pre-change windows, plus a small per-channel floor taken 
% from normal training windows.
% 
% *State space.* The same shape is repeated with a standardized second-order 
% state-space model fitted per channel and run as a Kalman innovation recursion. 
% The recursion is written in project code, which also makes the innovation definition 
% explicit.
% 
% *Threshold.* The threshold is a quantile of validation normal-window scores 
% at the 1 percent target, chosen on validation flights only and then applied 
% unchanged to the test flights.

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
% Discussion: the AR(1) floor works, the state-space floor is fragile
% AR(1) detects 35 of the 109 test emergency flights, 32.1%, at a 0.27% window 
% false-alarm rate and 0.59% at record level, with a median delay of 0 s. The 
% state-space model detects 14 of 109, 12.8%, at 0.68% and 1.17%, with a median 
% delay of 300 s, which is one stride.
% 
% The state-space model is weak and numerically fragile. Its per-channel floors 
% reach 8.2e11 for vertical rate and 1.8e11 for track angle, against 0.82 to 21.5 
% for AR(1), because the Kalman level still explodes on some records. When the 
% floor of a channel is eleven orders of magnitude above the others, that channel 
% is effectively switched off and the model is running on fewer channels.
% 
% Two design facts came out of this stage. First, 2,517 records were processed 
% and 2,515 models were kept: a state-space fit is rejected when it errors or 
% when the fitted model is unstable, and a rejected record stays in the count 
% instead of leaving the denominator. Second, a rolling comparison between consecutive 
% windows was measured first and carried no signal at all, because an emergency 
% is a persistent shift and not a transient. The comparison against the record's 
% own pre-change baseline is what works.
%% 4. Spectral models and the raw-sequence baseline
% *Two spectral models and one raw-sequence model.* Band power and the STFT 
% classifier use spectral features. The LSTM autoencoder in this group reads the 
% raw four-channel sequence and never a spectrum. It is scored here because it 
% shares the same windows, split, and protocol as the other two.
% 
% *Band power.* Each 120 by 4 window is turned into 12 features: the power in 
% three fixed bands for each of the four channels, from a Hann-windowed periodogram. 
% The three bands are 0 to 0.001 Hz, 0.001 to 0.005 Hz, and 0.005 to 0.05 Hz. 
% Each feature is compared with the median of the record's own label-zero windows, 
% with a per-feature floor from normal training windows, and the largest log ratio 
% is the score. This is the same baseline shape as the time-domain model, with 
% band power in place of the innovation level.
% 
% *STFT logistic.* A ridge logistic classifier on 24 short-time Fourier features 
% per window, trained on within-emergency labels only, so it learns the difference 
% between pre-onset and post-onset windows of the same flights. Normal windows 
% are then a transfer test, rather than training data.
% 
% *LSTM autoencoder.* A small sequence-to-sequence LSTM autoencoder trained 
% on normal training windows only, reading the raw four-channel window rather 
% than a spectrum, with the reconstruction error of every channel as its feature. 
% Its score uses the same record-baseline shape.
% 
% *Same protocol.* The same windows, the same split, the same target, and the 
% same metrics as the time-domain method.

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
% Discussion: band power leads, the autoencoder matches AR(1), the classifier fails to transfer
% Band power is the strongest single model at this false-alarm budget: 53 of 
% 109 test flights, 48.6%, at a 0.95% window false-alarm rate and 2.05% at record 
% level, with a median delay of 0 s.
% 
% The LSTM autoencoder detects 33 of 109, 30.3%, at 1.09% and 2.35%, with a 
% 0 s delay. That is within two flights of AR(1), and the network is not underfit: 
% 996 parameters, trained for 20 epochs on 2,003 normal windows with 223 held 
% out for validation, and the validation loss falls from 0.142 to 0.0056.
% 
% The STFT classifier is a transfer failure. It separates pre-onset from post-onset 
% windows on held-out training flights at 70.6%, which means it learned the within-flight 
% change, and then it detects only 1 of 109 flights at the 1% budget. It recovers 
% only when the budget is loosened: 61 of 109 at 10% and 89 of 109 at 20%. This 
% is most likely because a 30-sample STFT window on a 10 s grid resolves 0.0033 
% Hz, so the two lowest bands sit at or below the resolution limit and those features 
% mostly carry window leakage. That limit is a property of the window length, 
% rather than the classifier.
%% 5. Evaluation at fixed false-alarm budgets
% This stage reads the score files. Before it draws a figure it recomputes every 
% operating point from the scores and stops if any of them disagrees with the 
% table, so a figure cannot show a number the tables do not support. It then draws 
% five figures: navy for the time-domain and the raw-sequence models, steel for 
% the spectral models, maroon only where a model raises a flag.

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
% Discussion: the result is a tradeoff, rather than a universal winner
% At the 1% budget the spectral model wins on detection: band power 53 flights 
% against AR(1) 35, at a 0.95% realized window false-alarm rate against 0.27% 
% for AR(1), and with a delay of 0 s against 0 s, so not by being slower.
% 
% The comparison reverses as the false-alarm budget loosens. At 5% AR(1) detects 
% 66 flights against 58 for band power, and at 10% AR(1) detects 69 against 66. 
% At 20% the two are 71 and 68. The two models trade places between 1 and 5%, 
% so the result does not point to a single winner, because band power is the better 
% model when a false alarm is costly, while the AR(1) innovation floor is the 
% better model when a miss is costly.
% 
% The STFT classifier and the raw-sequence autoencoder do not beat AR(1) at 
% the 1, 5, or 10% false-alarm budgets. The autoencoder stays within 12 flights 
% of AR(1) at every budget. The STFT classifier is the weakest arm at 1 and 5%, 
% sits just above the state-space model at 10% (61 against 59), and then jumps 
% to 89 of 109 at 20%, above every other model.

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
% Discussion: the meaning of detection delays
% Every delay is measured from the first observed 7700 code, rather than from 
% the failure that caused it, and it is quantized by the 30-sample stride, so 
% 0 s means "in the first post-onset window" and 300 s means "one window later". 
% AR(1), band power, and the autoencoder all report a median delay of 0 s. The 
% state-space model reports 300 s and the STFT classifier 2100 s. A model with 
% a longer delay is not necessarily worse at the same detection rate, but a 35 
% minute delay at a 1% budget is not operationally useful.
% Discussion: the false-alarm numbers carry the shift caveat
% Every false-alarm number in this section is measured on 2023 European normal 
% flights while the emergencies are 2018–2020 and worldwide. The shift table in 
% section 1 is the reason those numbers are printed beside a caveat rather than 
% on their own. The motion distributions agree, so the comparison is not obviously 
% unfair, but a model tuned to one region and season will not transfer perfectly 
% to another.
%% 6. Pipeline checks
% The pipeline carries a class-based test suite: preprocessing, the normal loader, 
% window construction, the two score shapes, the frequency features, the replay 
% logic, and the demo app.

testDir = fullfile(codeDir, "tests");
testResults = runtests(testDir);
fprintf("tests %d passed, %d failed, %d incomplete\n", ...
    sum([testResults.Passed]), sum([testResults.Failed]), ...
    sum([testResults.Incomplete]));
%% 7. Known limits
% 1. *The normal flights are from 2023, after the 2018–2020 emergency source, 
% and from one region.* The 2019 weekly snapshots planned in the proposal are 
% no longer hosted and the OpenSky account cannot read partitions older than 2023, 
% so the false-alarm rate rests on June 2023 Europe. The shift table is reported 
% beside every false-alarm number because of this gap.
% 
% 2. *"Normal" means no observed 7700 code in the selected record.* It does 
% not automatically mean the flight had no emergency, so some normal records may 
% contain an unreported event.
% 
% 3. *The 7700 squawk time is the onset stand-in.* Every delay is a delay from 
% the first observed code, which is later than the failure and earlier than the 
% crew's response. No claim is made about detecting the failure itself.
% 
% 4. *The STFT model is limited by its window length.* A 30-sample window at 
% 10 s resolves 0.0033 Hz, so the two lowest bands are at or below that limit. 
% That limits this arm independently of the classifier, and it is stated with 
% the result rather than tuned away.
% 
% 5. *The band-power score is a ratio against the record's own pre-change median.* 
% A record whose baseline band power is already large is harder to move, so the 
% score is not a pure measure of change.
%% 8. Conclusion
% At the false-alarm budget an operator would actually accept, the frequency-domain 
% band-power model catches more emergencies than the time-domain AR(1) innovation 
% floor: 53 of 109 flights against 35, both with no delay, but at a 0.95% realized 
% window false-alarm rate against AR(1)'s 0.27%, so the count lead is not a like-for-like 
% win at an equal false-alarm cost. That advantage does not survive a looser budget, 
% where AR(1) overtakes it at 5 and 10%. The state-space and STFT-classifier variants 
% are weaker and are reported as measured, and the LSTM autoencoder matches the 
% time arm rather than beating it. The honest result is a trade between the two 
% domains that depends on the cost of a false alarm, measured on one split, one 
% set of windows, and one metric definition, with the distribution shift between 
% the two data sources stated beside every false-alarm number.
%% Sources
%% 
% * Emergency trajectories: X. Olive, "Reference datasets for in-flight emergency 
% situations," ONERA, Zenodo record 3937483. Non-commercial licence, used here 
% for coursework.
% * Normal flights: OpenSky Network historical state vectors, queried through 
% the OpenSky Trino interface; the query for each file is committed in |project/sql/|.