function [T, thresholds] = operatingPoints(name, W, scores, targets, opts)
%OPERATINGPOINTS - Detection and false alarms at several target rates.
%   T = OPERATINGPOINTS(NAME, W, SCORES, TARGETS) returns one row per target
%   false-alarm rate. Each threshold is the quantile of the validation
%   normal window scores that leaves the target fraction above it, and the
%   threshold is then applied unchanged to the test split.
%
%   Only validation normal windows set the threshold. No emergency window
%   and no test window takes part, so the test numbers are not fitted.
%
%   Reporting several rates shows the trade a reader needs: one point can
%   make a detector look better or worse than it is.
%
%   See also DETECTORMETRICS, EVALUATESPECTRALANDSEQUENCEDETECTORS.

arguments
    name (1, 1) string
    W struct
    scores (:, 1) double
    targets (1, :) double = [0.01 0.05 0.10 0.20]
    opts.GridSeconds (1, 1) double = 10
    opts.MinValidationWindows (1, 1) double = 10
end

kinds = string({W.kind})';
splits = string({W.split})';
valNormal = isfinite(scores) & kinds == "normal" & splits == "validation";

if sum(valNormal) < opts.MinValidationWindows
    error("operatingPoints:fewValidation", ...
        "Only %d validation normal windows for arm %s", ...
        sum(valNormal), name);
end

n = numel(targets);
rows = cell(1, n);
thresholds = zeros(1, n);
for k = 1:n
    thresholds(k) = quantile(scores(valNormal), 1 - targets(k));
    row = detectorMetrics(name, W, scores, thresholds(k), ...
        GridSeconds=opts.GridSeconds);
    rows{k} = addvars(row, targets(k), Before=1, ...
        NewVariableNames="target_false_alarm");
end
T = vertcat(rows{:});
end