function L = windowLevels(W, models, opts)
%WINDOWLEVELS - Innovation level of every window and channel.
%   L = WINDOWLEVELS(W, MODELS) returns one row per window and one column
%   per canonical channel, holding the root-mean-square innovation of that
%   window under the record's own reference model. A channel whose model is
%   missing returns NaN, so an unusable channel is visible rather than
%   silently scored.
%
%   Arm="ss" uses the state-space model and the Kalman recursion. Arm="ar1"
%   uses the first-order predictor.
%
%   See also FITRECORDMODELS, ROLLINGSCORES.

arguments
    W struct
    models struct
    opts.Arm (1, 1) string = "ar1"
end

n = numel(W);
L = nan(n, 4);
for k = 1:n
    m = models([models.id] == string(W(k).id));
    if isempty(m)
        continue
    end
    X = W(k).data;
    for c = 1:4
        if opts.Arm == "ss"
            if ~isfield(m, "ss") || isempty(m.ss{c})
                continue
            end
            sm = m.ss{c};
            e = kalmanInnovations((X(:, c) - sm.mu) / sm.sd, sm);
        else
            e = ar1Innovations(X(:, c), m.a(c), m.b(c));
        end
        e = e(isfinite(e));
        if ~isempty(e)
            L(k, c) = sqrt(mean(e .^ 2));
        end
    end
end
end