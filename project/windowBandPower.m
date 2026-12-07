function [P, complete] = windowBandPower(W, opts)
%WINDOWBANDPOWER - Band power of every window, batched and checkpointed.
%   P = WINDOWBANDPOWER(W) returns one row per window and 12 columns: for
%   each channel, its power in band 1, band 2 and band 3, in channel-major
%   order. The column index of channel c and band b is (c-1)*3 + b.
%
%   The work is done one batch of records at a time and saved after each
%   batch, so a run that stops after MaxBatches resumes from the checkpoint
%   instead of starting again. COMPLETE is false when the batch limit
%   stopped the run early.
%
%   See also BANDPOWER, BANDPOWERSCORES, EVALUATESPECTRALANDSEQUENCEDETECTORS.

arguments
    W struct
    opts.SampleRate (1, 1) double = 0.1
    opts.Bands (:, 2) double = frequencyBands()
    opts.Checkpoint (1, 1) string = ""
    opts.BatchSize (1, 1) double = 100
    opts.MaxBatches (1, 1) double = Inf
    opts.Resume (1, 1) logical = true
end

nW = numel(W);
nFeat = size(opts.Bands, 1) * 4;
ids = string({W.id})';

P = nan(nW, nFeat);
done = strings(0, 1);

if opts.Resume && strlength(opts.Checkpoint) > 0 && isfile(opts.Checkpoint)
    S = load(opts.Checkpoint, "P", "done", "nFeat");
    if S.nFeat ~= nFeat
        error("windowBandPower:checkpointMismatch", ...
            "Checkpoint holds %d features but this run builds %d. " + ...
            "Delete %s to rebuild it.", S.nFeat, nFeat, opts.Checkpoint);
    end
    P = S.P;
    done = string(S.done);
    fprintf("resumed checkpoint: %d records already scored\n", numel(done));
end

todo = setdiff(unique(ids), done);
fprintf("records to score %d\n", numel(todo));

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

    sel = ismember(ids, batch);
    idx = find(sel);
    for k = 1:numel(idx)
        B = bandPower(W(idx(k)).data, SampleRate=opts.SampleRate, ...
            Bands=opts.Bands);
        P(idx(k), :) = reshape(B', 1, nFeat);
    end
    doneBuf(nDone + 1:nDone + numel(batch)) = batch;
    nDone = nDone + numel(batch);
    done = doneBuf(1:nDone);

    if strlength(opts.Checkpoint) > 0
        save(opts.Checkpoint, "P", "done", "nFeat", "-v7.3");
    end
    fprintf("batch %d done: %d of %d records scored\n", nBatch, ...
        nDone, numel(todo));
end
end