function scores = baselineScores(W, L, baselines, opts)
%BASELINESCORES - Score a window against its record's pre-change baseline.
%   SCORES = BASELINESCORES(W, L, BASELINES) compares each window with the
%   median innovation level of its own record before the change, and returns
%   the largest per-channel logarithm of the two levels. A window that
%   behaves like the record's earlier state scores near zero, and a window
%   whose motion departs from it scores above zero.
%
%   This is the detector the proposal describes: fit on the pre-emergency
%   segment, then flag a rise in the innovation level. A rolling comparison
%   between consecutive windows was tried first and carried no signal on this
%   data, because an emergency is a persistent shift rather than an abrupt
%   transition, so the window after the first one already looks like the new
%   normal.
%
%   The floor is added to both sides per feature. Without it a feature that
%   reads exactly zero in the baseline, such as a level vertical rate, divides
%   by almost nothing and dominates the score with a meaningless jump.
%
%   The score accepts any number of feature columns, so the spectral detectors can
%   reuse it with 12 channel-band features and the time arm keeps its four.
%
%   See also RECORDBASELINES, CHANNELFLOORS, EVALUATETIMEDOMAINDETECTORS.

arguments
    W struct
    L double
    baselines struct
    opts.Floors (1, :) double = zeros(1, 4)
    opts.Epsilon (1, 1) double = 1e-6
end

n = numel(W);
scores = nan(n, 1);
for k = 1:n
    b = baselines([baselines.id] == string(W(k).id));
    if isempty(b)
        continue
    end
    num = L(k, :) + opts.Floors;
    den = b.level + opts.Floors;
    ratio = num ./ max(den, opts.Epsilon);
    if all(isnan(ratio))
        continue
    end
    scores(k) = max(log(max(ratio, opts.Epsilon)));
end
end