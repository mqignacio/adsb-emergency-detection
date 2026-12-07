function results = evaluateSpectralAndSequenceDetectors(opts)
%EVALUATESPECTRALANDSEQUENCEDETECTORS - Run the spectral detectors and the raw-sequence baseline on the shared windows.
%   RESULTS = EVALUATESPECTRALANDSEQUENCEDETECTORS() scores every window with the band-power
%   baseline, the STFT classifier and the LSTM autoencoder, then writes one
%   results table with the arms side by side.
%
%   Band power and the STFT classifier are frequency-domain. The LSTM
%   autoencoder is a raw-sequence baseline: TRAINLSTMAUTOENCODER reads the
%   raw four-channel windows, never a spectrum. Every method reuses the
%   fixed design of the time-domain arm: the same
%   windows, the same record-level split, a comparison against the record's
%   own label-zero baseline with a per-feature floor from training normal
%   windows, a threshold chosen on validation normal windows at a target
%   false-alarm rate, and the same metrics.
%
%   Each arm is checkpointed, so a run that stops after MaxBatches, or a
%   MATLAB Online session that ends, resumes where it stopped. Per-arm
%   results are kept in the interim folder, and the combined tables are
%   rebuilt from whatever arms are present.
%
%   Arms="lstm" with LstmSmokeEpochs > 0 trains a tiny network on a few
%   hundred windows and stops. That is the probe for the training call, and
%   it never writes a result.
%
%   See also WINDOWBANDPOWER, BANDPOWERSCORES, TRAINSTFTCLASSIFIER, ...
%   TRAINLSTMAUTOENCODER, LSTMSCORES, OPERATINGPOINTS.

arguments
    opts.StageBMat (1, 1) string = ...
        "data/interim/project/stage_b/windows.mat"
    opts.StageCDir (1, 1) string = "results/project/stage_c"
    opts.OutDir (1, 1) string = "results/project/stage_d"
    opts.InterimDir (1, 1) string = "data/interim/project/stage_d"
    opts.Arms (1, :) string = ["band", "stft", "lstm"]
    opts.TargetFalseAlarm (1, 1) double = 0.01
    opts.TargetFalseAlarms (1, :) double = [0.01 0.05 0.10 0.20]
    opts.GridSeconds (1, 1) double = 10
    opts.Stride (1, 1) double = 30
    opts.Seed (1, 1) double = 20261129
    opts.BatchSize (1, 1) double = 100
    opts.MaxBatches (1, 1) double = Inf
    opts.Resume (1, 1) logical = true
    opts.LstmEpochs (1, 1) double = 20
    opts.LstmMaxWindows (1, 1) double = Inf
    opts.LstmSmokeEpochs (1, 1) double = 0
end

if ~isfile(opts.StageBMat)
    error("evaluateSpectralAndSequenceDetectors:noInput", ...
        "Window data not found: %s", opts.StageBMat);
end
for d = [opts.OutDir, opts.InterimDir]
    if ~isfolder(d)
        mkdir(d);
    end
end

B = load(opts.StageBMat, "W");
W = B.W;
kinds = string({W.kind})';
splits = string({W.split})';
fprintf("windows %d, records %d\n", numel(W), ...
    numel(unique(string({W.id})')));

if opts.LstmSmokeEpochs > 0
    smokeLstm(W, opts);
    results = table();
    return
end

for arm = opts.Arms
    fprintf("\n=== arm %s ===\n", arm);
    armFile = fullfile(opts.InterimDir, "results_" + arm + ".mat");
    if opts.Resume && isfile(armFile)
        fprintf("arm already complete, see %s\n", armFile);
        continue
    end
    [row, ops, scores] = runArm(arm, W, kinds, splits, opts);
    save(armFile, "row", "ops", "-v7.3");
    T = table(string({W.id})', splits, kinds, [W.label]', ...
        [W.onsetOffset]', scores, VariableNames=["id", "split", "kind", ...
        "label", "onsetOffset", "score"]);
    writetable(T, fullfile(opts.OutDir, "scores_" + arm + ".csv"));
    disp(row);
end

results = assemble(W, opts);
end

function [row, ops, scores] = runArm(arm, W, kinds, splits, opts)
%RUNARM - Score one frequency method and select its threshold.
switch arm
    case "band"
        ckpt = fullfile(opts.InterimDir, "checkpoint_band.mat");
        [P, complete] = windowBandPower(W, Checkpoint=ckpt, ...
            BatchSize=opts.BatchSize, MaxBatches=opts.MaxBatches, ...
            Resume=opts.Resume);
        if ~complete
            error("evaluateSpectralAndSequenceDetectors:incomplete", ...
                "Band power stopped after %d batches. Rerun to continue.", ...
                opts.MaxBatches);
        end
        [scores, ~, floors] = bandPowerScores(W, P, kinds, splits);
        fprintf("band floors %s\n", mat2str(floors, 3));
        note = "spectral arm, band power against the record baseline, 12 features";
    case "stft"
        ckpt = fullfile(opts.InterimDir, "checkpoint_stft.mat");
        [F, complete] = windowStftFeatures(W, Checkpoint=ckpt, ...
            BatchSize=opts.BatchSize, MaxBatches=opts.MaxBatches, ...
            Resume=opts.Resume);
        if ~complete
            error("evaluateSpectralAndSequenceDetectors:incomplete", ...
                "STFT features stopped after %d batches. Rerun to continue.", ...
                opts.MaxBatches);
        end
        M = trainStftClassifier(W, F, Seed=opts.Seed);
        save(fullfile(opts.InterimDir, "stft_classifier.mat"), "M");
        scores = stftScores(M, F);
        note = "spectral arm, ridge logistic on STFT features, within-emergency labels, normal windows are a transfer test";
    case "lstm"
        S = trainLstmAutoencoder(W, Epochs=opts.LstmEpochs, ...
            Seed=opts.Seed, MaxWindows=opts.LstmMaxWindows, ...
            CheckpointDir=fullfile(opts.InterimDir, "lstm_checkpoints"), ...
            OutFile=fullfile(opts.InterimDir, "lstm_autoencoder.mat"), ...
            Resume=opts.Resume);
        L = lstmScores(W, S);
        save(fullfile(opts.InterimDir, "lstm_errors.mat"), "L", "-v7.3");
        floors = channelFloors(L, kinds, splits);
        baselines = recordBaselines(W, L);
        scores = baselineScores(W, L, baselines, Floors=floors);
        fprintf("autoencoder error floors %s\n", mat2str(floors, 3));
        note = "raw-sequence baseline, LSTM autoencoder trained on normal windows, reconstruction error against the record baseline";
    otherwise
        error("evaluateSpectralAndSequenceDetectors:unknownArm", "Unknown arm %s", arm);
end

valid = isfinite(scores);
fprintf("windows scored %d of %d\n", sum(valid), numel(scores));

row = operatingPoints(arm, W, scores, opts.TargetFalseAlarm, ...
    GridSeconds=opts.GridSeconds);
row = removevars(row, "target_false_alarm");
row = withContext(row, note);

ops = operatingPoints(arm, W, scores, opts.TargetFalseAlarms, ...
    GridSeconds=opts.GridSeconds);
ops = withContext(ops, note);
end

function T = withContext(T, note)
%WITHCONTEXT - Add the 2018-2020-versus-2023 and Europe-versus-worldwide context.
% Every row that carries a false-alarm number must carry the gap that makes
% the number hard to read, so the context travels with the table instead of
% living in prose. The emergency source spans 2018-2020, so the period
% column carries the full span, never the 2019 shorthand.
n = height(T);
T = addvars(T, repmat("2018-2020 worldwide", n, 1), ...
    repmat("2023 Europe", n, 1), repmat(string(note), n, 1), ...
    NewVariableNames=["emergency_period", "normal_period", "note"]);
end

function smokeLstm(W, opts)
%SMOKELSTM - Train a tiny network to prove the training call works.
fprintf("=== LSTM smoke probe: %d epochs, %d windows ===\n", ...
    opts.LstmSmokeEpochs, opts.LstmMaxWindows);
S = trainLstmAutoencoder(W, Epochs=opts.LstmSmokeEpochs, ...
    Seed=opts.Seed, MaxWindows=opts.LstmMaxWindows, Resume=false, ...
    Verbose=false);
fprintf("layers trained, parameters %d\n", S.parameterCount);
L = lstmScores(W(1:5), S, ChunkSize=5);
fprintf("error size %s, all finite %d\n", mat2str(size(L)), ...
    all(isfinite(L), "all"));
disp(L);
end

function T = assemble(W, opts)
%ASSEMBLE - Build the side-by-side table from every arm present.
timeArms = ["ar1", "ss"];
freqArms = ["band", "stft", "lstm"];
timeNote = "time arm, baseline comparison against the record pre-change median";

rowList = cell(numel(timeArms) + numel(freqArms), 1);
opsList = cell(numel(timeArms) + numel(freqArms), 1);
nFound = 0;

for arm = timeArms
    f = fullfile(opts.StageCDir, "scores_" + arm + ".csv");
    if ~isfile(f)
        fprintf("time arm %s missing at %s, skipped\n", arm, f);
        continue
    end
    s = readScores(f, W);
    row = operatingPoints(arm, W, s, opts.TargetFalseAlarm, ...
        GridSeconds=opts.GridSeconds);
    row = removevars(row, "target_false_alarm");
    o = operatingPoints(arm, W, s, opts.TargetFalseAlarms, ...
        GridSeconds=opts.GridSeconds);
    nFound = nFound + 1;
    rowList{nFound} = withContext(row, timeNote);
    opsList{nFound} = withContext(o, timeNote);
end

for arm = freqArms
    f = fullfile(opts.InterimDir, "results_" + arm + ".mat");
    if ~isfile(f)
        continue
    end
    S = load(f, "row", "ops");
    S.row = refreshMetadata(S.row);
    S.ops = refreshMetadata(S.ops);
    nFound = nFound + 1;
    rowList{nFound} = S.row;
    opsList{nFound} = S.ops;
end

rows = table();
ops = table();
if nFound > 0
    rows = vertcat(rowList{1:nFound});
    ops = vertcat(opsList{1:nFound});
end

writetable(rows, fullfile(opts.OutDir, "frequency_arm_results.csv"));
writetable(ops, fullfile(opts.OutDir, "operating_points.csv"));
fprintf("\n=== side-by-side at %.0f percent target false-alarm rate ===\n", ...
    100 * opts.TargetFalseAlarm);
disp(rows);
fprintf("wrote %s\n", fullfile(opts.OutDir, "frequency_arm_results.csv"));
fprintf("wrote %s\n", fullfile(opts.OutDir, "operating_points.csv"));

compareWithTimeArm(rows, opts);
T = rows;
end

function T = refreshMetadata(T)
%REFRESHMETADATA - Apply the approved spectral and sequence text edits to a cached table.
% Cached per-arm results carry the note text and emergency period from the
% run that wrote them. This applies RESULTMETADATAMAP so a re-assembled
% table never re-emits outdated labels. Numbers are never touched here.
[periodMap, noteMap] = resultMetadataMap();
T = replaceMappedText(T, "emergency_period", periodMap);
T = replaceMappedText(T, "note", noteMap);
end

function T = replaceMappedText(T, colName, map)
if ~any(T.Properties.VariableNames == colName)
    return
end
s = T.(colName);
for r = 1:size(map, 1)
    s(s == map(r, 1)) = map(r, 2);
end
T.(colName) = s;
end

function compareWithTimeArm(rows, opts)
%COMPAREWITHTIMEARM - Check this metric code against the committed time-domain table.
f = fullfile(opts.StageCDir, "time_arm_results.csv");
if ~isfile(f)
    return
end
ref = readtable(f, TextType="string");
for k = 1:height(ref)
    hit = rows.arm == ref.arm(k);
    if ~any(hit)
        continue
    end
    d = max(abs([rows.threshold(hit) - ref.threshold(k), ...
        rows.detection_rate(hit) - ref.detection_rate(k), ...
        rows.false_alarm_rate_window(hit) - ref.false_alarm_rate_window(k), ...
        rows.false_alarm_rate_record(hit) - ref.false_alarm_rate_record(k)]));
    fprintf("time-domain cross-check, arm %s: largest difference %.3g\n", ...
        ref.arm(k), d);
end
end

function s = readScores(f, W)
%READSCORES - Read one time-domain score file and check it matches the windows.
T = readtable(f, TextType="string");
if height(T) ~= numel(W)
    error("evaluateSpectralAndSequenceDetectors:scoreLength", ...
        "%s holds %d rows for %d windows.", f, height(T), numel(W));
end
if any(T.id ~= string({W.id})')
    error("evaluateSpectralAndSequenceDetectors:scoreOrder", ...
        "%s is not in window order; refusing to align by position.", f);
end
s = T.score;
end