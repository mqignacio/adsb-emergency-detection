function [F, complete] = windowStftFeatures(W, opts)
%WINDOWSTFTFEATURES - STFT features of every window, with a checkpoint.
%   F = WINDOWSTFTFEATURES(W) returns one row per window and 24 columns, in
%   the order defined by STFTFEATURES. The rows are computed in batches of
%   records and saved after each batch, so an interrupted run resumes.
%   COMPLETE is false when MaxBatches stopped the run before the last
%   record, which is the same contract as WINDOWBANDPOWER.
%
%   See also STFTFEATURES, TRAINSTFTCLASSIFIER, EVALUATESPECTRALANDSEQUENCEDETECTORS.

arguments
    W struct
    opts.SampleRate (1, 1) double = 0.1
    opts.Checkpoint (1, 1) string = ""
    opts.BatchSize (1, 1) double = 100
    opts.MaxBatches (1, 1) double = Inf
    opts.Resume (1, 1) logical = true
end

nW = numel(W);
nFeat = 24;
ids = string({W.id})';

F = nan(nW, nFeat);
done = strings(0, 1);

if opts.Resume && strlength(opts.Checkpoint) > 0 && isfile(opts.Checkpoint)
    S = load(opts.Checkpoint, "F", "done");
    F = S.F;
    done = string(S.done);
    fprintf("resumed checkpoint: %d records already featurised\n", ...
        numel(done));
end

todo = setdiff(unique(ids), done);
fprintf("records to featurise %d\n", numel(todo));

nDone = numel(done);
doneBuf = strings(nDone + numel(todo), 1);
doneBuf(1:nDone) = done;

nBatch = 0;
complete = true;
for start = 1:opts.BatchSize:numel(todo)
    if nBatch >= opts.MaxBatches
        complete = false;
        return
    end
    stop = min(start + opts.BatchSize - 1, numel(todo));
    batch = todo(start:stop);
    nBatch = nBatch + 1;

    idx = find(ismember(ids, batch));
    for k = 1:numel(idx)
        F(idx(k), :) = stftFeatures(W(idx(k)).data, ...
            SampleRate=opts.SampleRate);
    end
    doneBuf(nDone + 1:nDone + numel(batch)) = batch;
    nDone = nDone + numel(batch);
    done = doneBuf(1:nDone);

    if strlength(opts.Checkpoint) > 0
        save(opts.Checkpoint, "F", "done", "-v7.3");
    end
    fprintf("batch %d done: %d of %d records featurised\n", nBatch, ...
        nDone, numel(todo));
end
end