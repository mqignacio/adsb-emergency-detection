function [scores, P, floors, baselines] = bandPowerScores(W, P, kinds, splits)
%BANDPOWERSCORES - Frequency-domain change score of every window.
%   SCORES = BANDPOWERSCORES(W, P, KINDS, SPLITS) scores each window by its
%   band power against the median band power of its own record's label-zero
%   windows, with a per-feature floor from the training normal windows.
%   The score is the largest log ratio over the 12 channel-band features, so
%   one band that departs from the record's earlier state raises the score.
%
%   This is the same shape as the time arm's detector, which is what makes
%   the two arms comparable: a comparison against the record's own
%   pre-change baseline, with an additive per-feature floor, and the floor
%   taken from training normal windows only.
%
%   The floor is needed for the same reason as in the time arm. A band can
%   read almost zero in the baseline, for example a level vertical rate in
%   the lowest band, and a plain ratio then divides by almost nothing.
%
%   See also WINDOWBANDPOWER, RECORDBASELINES, CHANNELFLOORS, BASELINESCORES.

arguments
    W struct
    P double
    kinds (:, 1) string
    splits (:, 1) string
end

if size(P, 2) ~= 12
    error("bandPowerScores:featureCount", ...
        "Expected 12 channel-band features, got %d.", size(P, 2));
end

floors = channelFloors(P, kinds, splits);
baselines = recordBaselines(W, P);
scores = baselineScores(W, P, baselines, Floors=floors);
end