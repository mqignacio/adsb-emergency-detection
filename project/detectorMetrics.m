function [row, delays] = detectorMetrics(name, W, scores, threshold, opts)
%DETECTORMETRICS - Detection and false-alarm numbers for one score vector.
%   ROW = DETECTORMETRICS(NAME, W, SCORES, THRESHOLD) returns a one-row
%   table. A window is flagged when its score is above the threshold, and a
%   NaN score is never flagged.
%
%   [ROW, DELAYS] = DETECTORMETRICS(...) also returns the delay of every
%   detected test flight, in seconds, in the order the flights are found. A
%   figure that plots a delay distribution takes it from here, so the figure
%   cannot disagree with the table.
%
%   Detection is counted per flight: a test emergency flight counts as
%   detected when any of its post-onset test windows is flagged. The delay
%   is measured from the first observed 7700 code to the first flagged
%   window, and it is quantised by the 30-sample stride.
%
%   False alarms are counted on test normal windows, once per window and
%   once per record, because a record with one bad window and a record with
%   twenty are different failures.
%
%   This is the same rule the time-domain arm used, so both arms are compared on
%   identical terms.
%
%   See also OPERATINGPOINTS, EVALUATESPECTRALANDSEQUENCEDETECTORS, EVALUATETIMEDOMAINDETECTORS.

arguments
    name (1, 1) string
    W struct
    scores (:, 1) double
    threshold (1, 1) double
    opts.GridSeconds (1, 1) double = 10
end

if numel(scores) ~= numel(W)
    error("detectorMetrics:lengthMismatch", ...
        "Got %d scores for %d windows.", numel(scores), numel(W));
end

ids = string({W.id})';
splits = string({W.split})';
kinds = string({W.kind})';
labels = [W.label]';
offsets = [W.onsetOffset]';

flag = scores > threshold;

test = splits == "test";
emgTest = test & kinds == "emergency" & labels == 1;
nrmTest = test & kinds == "normal";

emgIds = unique(ids(emgTest));
detected = 0;
delays = zeros(numel(emgIds), 1);
nDelay = 0;
for k = 1:numel(emgIds)
    here = emgTest & ids == emgIds(k);
    hit = find(here & flag, 1);
    if ~isempty(hit)
        detected = detected + 1;
        nDelay = nDelay + 1;
        delays(nDelay) = -offsets(hit) * opts.GridSeconds;
    end
end
delays = delays(1:nDelay);
delays(delays == 0) = 0;

nrmIds = unique(ids(nrmTest));
falseRecords = 0;
for k = 1:numel(nrmIds)
    if any(nrmTest & ids == nrmIds(k) & flag)
        falseRecords = falseRecords + 1;
    end
end

row = table(name, threshold, numel(emgIds), detected, ...
    detected / max(numel(emgIds), 1), ...
    sum(nrmTest & flag) / max(sum(nrmTest), 1), ...
    falseRecords / max(numel(nrmIds), 1), ...
    median(delays, "omitnan"), ...
    VariableNames=["arm", "threshold", "test_emergency_flights", ...
    "detected_flights", "detection_rate", "false_alarm_rate_window", ...
    "false_alarm_rate_record", "median_delay_s"]);
end