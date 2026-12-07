function floors = channelFloors(L, kinds, splits, opts)
%CHANNELFLOORS - Per-channel scale taken from normal training windows.
%   FLOORS = CHANNELFLOORS(L, KINDS, SPLITS) returns one floor per channel,
%   equal to the median innovation level of that channel over the normal
%   training windows. The floor is the scale below which a difference is not
%   meaningful, so a channel that reads exactly zero in one window cannot
%   dominate a change score.
%
%   Only training normal windows are used, so the floor never sees a test
%   window or an emergency window.
%
%   See also ROLLINGSCORES, EVALUATETIMEDOMAINDETECTORS.

arguments
    L double
    kinds (:, 1) string
    splits (:, 1) string
    opts.Quantile (1, 1) double = 0.5
end

use = kinds == "normal" & splits == "train";
nChan = size(L, 2);
floors = zeros(1, nChan);
for c = 1:nChan
    v = L(use, c);
    v = v(isfinite(v));
    if isempty(v)
        continue
    end
    floors(c) = quantile(v, opts.Quantile);
end
end