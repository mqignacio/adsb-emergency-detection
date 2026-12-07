function L = lstmScores(W, S, opts)
%LSTMSCORES - Per-channel reconstruction error of every window.
%   L = LSTMSCORES(W, S) returns one row per window and one column per
%   channel, holding the mean squared reconstruction error of that channel
%   over the 120 samples. The error is computed on the standardised signal,
%   with the mean and deviation stored in the trained model.
%
%   The windows are processed in chunks so a full pass over 13,057 windows
%   does not need the whole reconstruction in memory at once.
%
%   See also TRAINLSTMAUTOENCODER, BANDPOWERSCORES, EVALUATESPECTRALANDSEQUENCEDETECTORS.

arguments
    W struct
    S struct
    opts.ChunkSize (1, 1) double = 500
end

nW = numel(W);
L = nan(nW, numel(S.mu));

for start = 1:opts.ChunkSize:nW
    stop = min(start + opts.ChunkSize - 1, nW);
    idx = start:stop;
    X = cat(3, W(idx).data);
    Z = (X - S.mu) ./ S.sd;
    R = minibatchpredict(S.net, Z);
    E = (Z - R) .^ 2;
    L(idx, :) = squeeze(mean(E, 1))';
    fprintf("scored windows %d to %d of %d\n", start, stop, nW);
end
end