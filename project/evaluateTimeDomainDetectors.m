function results = evaluateTimeDomainDetectors(opts)
%EVALUATETIMEDOMAINDETECTORS - Score every window with the time-domain arm.
%   RESULTS = EVALUATETIMEDOMAINDETECTORS() fits a reference model per record, computes the
%   innovation level of every window, and scores each window against the
%   median level of its own record before the change. The threshold is chosen
%   on validation normal windows only and then applied to the held-out test
%   set.
%
%   The fitting is the slow part, so it is checkpointed. Each arm keeps its
%   own checkpoint file holding the models fitted so far and the innovation
%   levels of their windows. A run that is interrupted, or that stops after
%   MaxBatches, resumes from the checkpoint instead of starting again.
%
%   Two sub-arms run on the same windows and the same rule: Arm="ar1" is the
%   first-order innovation detector, Arm="ss" is the second-order state-space
%   detector with Kalman innovations.
%
%   See also FITRECORDMODELS, WINDOWLEVELS, RECORDBASELINES, BASELINESCORES.

arguments
    opts.StageAMat (1, 1) string = ...
        "data/interim/project/stage_a/stage_a_segments.mat"
    opts.StageBMat (1, 1) string = ...
        "data/interim/project/stage_b/windows.mat"
    opts.OutDir (1, 1) string = "results/project/stage_c"
    opts.InterimDir (1, 1) string = "data/interim/project/stage_c"
    opts.TargetFalseAlarm (1, 1) double = 0.01
    opts.GridSeconds (1, 1) double = 10
    opts.Stride (1, 1) double = 30
    opts.Arms (1, :) string = ["ar1", "ss"]
    opts.BatchSize (1, 1) double = 100
    opts.MaxBatches (1, 1) double = Inf
    opts.Resume (1, 1) logical = true
end

if ~isfolder(opts.OutDir)
    mkdir(opts.OutDir);
end
if ~isfolder(opts.InterimDir)
    mkdir(opts.InterimDir);
end

A = load(opts.StageAMat, "emg", "nrm");
B = load(opts.StageBMat, "W");
W = B.W;
records = collectRecords(A.emg, A.nrm);
fprintf("records %d, windows %d\n", numel(records), numel(W));

ids = string({W.id})';
splits = string({W.split})';
labels = [W.label]';
kinds = string({W.kind})';
offsets = [W.onsetOffset]';

rows = cell(1, numel(opts.Arms));
nRows = 0;
for arm = opts.Arms
    fprintf("\n=== arm %s ===\n", arm);
    [models, L, complete] = ensureLevels(W, records, arm, opts);
    fprintf("models %d, windows with any channel level %d of %d\n", ...
        numel(models), sum(any(isfinite(L), 2)), numel(W));
    if ~complete
        fprintf("stopping after %d batches; rerun to continue\n", ...
            opts.MaxBatches);
        return
    end

    floors = channelFloors(L, kinds, splits);
    fprintf("channel floors %s\n", mat2str(floors, 4));

    baselines = recordBaselines(W, L);
    scores = baselineScores(W, L, baselines, Floors=floors);
    valid = isfinite(scores);
    fprintf("windows scored %d of %d\n", sum(valid), numel(scores));

    valNormal = valid & kinds == "normal" & splits == "validation";
    if sum(valNormal) < 10
        warning("evaluateTimeDomainDetectors:fewValidation", ...
            "Only %d validation normal windows for arm %s", ...
            sum(valNormal), arm);
    end
    thr = quantile(scores(valNormal), 1 - opts.TargetFalseAlarm);
    fprintf("threshold %.4f from %d validation normal windows\n", ...
        thr, sum(valNormal));

    nRows = nRows + 1;
    rows{nRows} = summarise(arm, thr, scores, ids, splits, labels, ...
        kinds, offsets, opts);

    T = table(ids, splits, kinds, labels, offsets, scores, ...
        VariableNames=["id", "split", "kind", "label", ...
        "onsetOffset", "score"]);
    writetable(T, fullfile(opts.OutDir, "scores_" + arm + ".csv"));
end

results = vertcat(rows{1:nRows});
writetable(results, fullfile(opts.OutDir, "time_arm_results.csv"));
disp(results);
fprintf("wrote %s\n", fullfile(opts.OutDir, "time_arm_results.csv"));
end

function [models, L, complete] = ensureLevels(W, records, arm, opts)
%ENSURELEVELS - Fit the missing records in batches and keep a checkpoint.
ckptPath = fullfile(opts.InterimDir, "checkpoint_" + arm + ".mat");
nW = numel(W);
nChan = 4;
nRecords = numel(records);

L = nan(nW, nChan);
done = strings(0, 1);
models = struct([]);
nModels = 0;

if opts.Resume && isfile(ckptPath)
    S = load(ckptPath);
    models = S.models;
    L = S.L;
    done = string(S.done);
    if isfield(S, "nModels")
        nModels = S.nModels;
    else
        nModels = numel(models);
    end
    fprintf("resumed checkpoint: %d records already fitted\n", numel(done));
end

allIds = string({records.id})';
todo = records(~ismember(allIds, done));
fprintf("records to fit %d\n", numel(todo));

% The fitted-model array is held at the largest size it can reach and the
% fitted count is tracked beside it, so no assignment inside the loop changes
% the array size. The count travels in the checkpoint, because the fitter can
% skip a record and that leaves the array partly filled.
if nRecords > 0
    if isempty(models)
        models = modelBuffer(arm, nRecords);
    elseif numel(models) < nRecords
        models(nRecords) = models(1);
    end
end
doneBuf = strings(numel(done) + numel(todo), 1);
doneBuf(1:numel(done)) = done;
nDone = numel(done);

nBatch = 0;
complete = true;
for start = 1:opts.BatchSize:numel(todo)
    if nBatch >= opts.MaxBatches
        complete = false;
        models = models(1:nModels);
        return
    end
    stop = min(start + opts.BatchSize - 1, numel(todo));
    batch = todo(start:stop);
    nBatch = nBatch + 1;

    [mb, nWarn] = fitRecordModels(batch, Arm=arm);
    if ~isempty(mb) && nRecords > 0
        models = alignModels(models, mb);
        mb = orderfields(mb, models);
        models(nModels + 1:nModels + numel(mb)) = mb;
        nModels = nModels + numel(mb);
        L = fillLevels(W, mb, L, arm);
    end
    doneBuf(nDone + 1:nDone + numel(batch)) = string({batch.id})';
    nDone = nDone + numel(batch);
    done = doneBuf(1:nDone);

    save(ckptPath, "models", "nModels", "L", "done", "-v7.3");
    fprintf("batch %d done: %d of %d records fitted, %d fits warned\n", ...
        nBatch, nDone, nRecords, nWarn);
end
models = models(1:nModels);
end

function buf = modelBuffer(arm, n)
%MODELBUFFER - An empty model struct array with the fields this arm writes.
% The field order matches FITRECORDMODELS, so a fitted batch can be assigned
% into the buffer once the batch has been reordered to match.
buf = struct("id", "", "refLength", 0, "a", nan(1, 4), "b", nan(1, 4), ...
    "ref", nan(1, 4));
if arm == "ss"
    buf.ss = cell(1, 4);
end
buf = repmat(buf, 1, n);
end

function models = alignModels(models, mb)
%ALIGNMODELS - Drop checkpoint fields that the current fitter no longer sets.
% A checkpoint written by an earlier version can carry an extra field, and
% concatenation then fails. A field the current fitter needs but the
% checkpoint lacks is a real incompatibility, so that is reported instead.
newFields = string(fieldnames(mb));
oldFields = string(fieldnames(models));
extra = setdiff(oldFields, newFields);
if ~isempty(extra)
    models = rmfield(models, cellstr(extra));
    fprintf("checkpoint carried extra fields, dropped: %s\n", ...
        strjoin(extra, ", "));
end
missing = setdiff(newFields, string(fieldnames(models)));
if ~isempty(missing)
    error("evaluateTimeDomainDetectors:checkpointMismatch", ...
        "Checkpoint lacks fields the fitter needs: %s. Delete it.", ...
        strjoin(missing, ", "));
end
end

function L = fillLevels(W, mb, L, arm)
%FILLLEVELS - Compute levels only for the windows of these records.
ids = string({W.id})';
sel = ismember(ids, string({mb.id}));
if ~any(sel)
    return
end
L(sel, :) = windowLevels(W(sel), mb, Arm=arm);
end

function row = summarise(arm, thr, scores, ids, splits, labels, kinds, ...
    offsets, opts)
test = splits == "test";
flag = scores > thr;

emgTest = test & kinds == "emergency" & labels == 1;
nrmTest = test & kinds == "normal";

emgIds = unique(ids(emgTest));
detected = 0;
delays = zeros(1, numel(emgIds));
nDelays = 0;
for k = 1:numel(emgIds)
    here = emgTest & ids == emgIds(k);
    hit = here & flag;
    if any(hit)
        detected = detected + 1;
        firstHit = find(hit, 1);
        nDelays = nDelays + 1;
        delays(nDelays) = -offsets(firstHit) * opts.GridSeconds;
    end
end
delays = delays(1:nDelays);

nrmIds = unique(ids(nrmTest));
falseRecords = 0;
for k = 1:numel(nrmIds)
    if any(nrmTest & ids == nrmIds(k) & flag)
        falseRecords = falseRecords + 1;
    end
end

row = table(string(arm), thr, numel(emgIds), detected, ...
    detected / max(numel(emgIds), 1), ...
    sum(nrmTest & flag) / max(sum(nrmTest), 1), ...
    falseRecords / max(numel(nrmIds), 1), ...
    median(delays, "omitnan"), ...
    VariableNames=["arm", "threshold", "test_emergency_flights", ...
    "detected_flights", "detection_rate", "false_alarm_rate_window", ...
    "false_alarm_rate_record", "median_delay_s"]);
end

function records = collectRecords(emg, nrm)
records = struct([]);
for k = 1:numel(emg)
    if ~emg(k).ok
        continue
    end
    r = struct("id", string(emg(k).id), "chan", emg(k).chan, ...
        "onsetIndex", emg(k).onsetIndex);
    records = appendRecord(records, r);
end
for k = 1:numel(nrm)
    r = struct("id", string(nrm(k).id), "chan", nrm(k).chan, ...
        "onsetIndex", 0);
    records = appendRecord(records, r);
end
end

function records = appendRecord(records, r)
if isempty(records)
    records = r;
else
    records(end + 1) = r;
end
end