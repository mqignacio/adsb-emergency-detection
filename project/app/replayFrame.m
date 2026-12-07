function frame = replayFrame(bundle, flightIndex, cursor)
%REPLAYFRAME - Everything the screen shows at one replay position.
%   FRAME = REPLAYFRAME(BUNDLE, FLIGHTINDEX, CURSOR) returns the state of one
%   bundled record at sample CURSOR: the samples up to the cursor, the window
%   scores that have started, whether each arm has raised a flag, and the
%   text the screen prints.
%
%   The flag rule is the paper's rule, not a second one: a flag counts only
%   for a post-onset window whose score is above the arm's threshold, and the
%   onset is the first observed 7700 code. A window before the onset can
%   score high and is shown as a score, but it never counts as a detection.
%
%   All of the text lives here rather than in the app, so the wording is
%   covered by tests and the app only paints what it is given. In particular
%   the observed label and the detector state are separate fields: an
%   emergency the detector misses reads "flag: none", never "normal".
%
%   See also ADVANCECURSOR, FLIGHTREPLAYAPP, EXPORTDEMOBUNDLE.

arguments
    bundle struct
    flightIndex (1, 1) double
    cursor (1, 1) double
end

f = bundle.flights(flightIndex);
nSamples = numel(f.tSeconds);
cursor = min(max(1, round(cursor)), nSamples);

frame = struct();
frame.id = f.id;
frame.role = f.role;
frame.kind = f.kind;
frame.cursor = cursor;
frame.nSamples = nSamples;
frame.t = f.tSeconds(cursor);
frame.chanTime = f.tSeconds(1:cursor);
frame.chan = f.chan(1:cursor, :);
frame.onsetSeconds = f.onsetSeconds;
frame.isEmergency = f.kind == "emergency";

shown = f.winTime <= frame.t;
frame.winTime = f.winTime(shown);
frame.winScoreAr1 = f.winScoreAr1(shown);
frame.winScoreBand = f.winScoreBand(shown);
frame.winLabel = f.winLabel(shown);
frame.rangeMinutes = [min(f.winTime) max(f.winTime)] / 60;
if ~all(isfinite(frame.rangeMinutes)) || diff(frame.rangeMinutes) <= 0
    frame.rangeMinutes = [0 1];
end

thr = bundle.threshold;
if frame.isEmergency
    post = frame.winLabel == 1;
else
    post = true(size(frame.winLabel));
end
hitAr1 = frame.winScoreAr1 > thr.ar1 & post;
hitBand = frame.winScoreBand > thr.band & post;
frame.flagAr1 = any(hitAr1);
frame.flagBand = any(hitBand);
frame.flagAny = frame.flagAr1 || frame.flagBand;
frame.firstFlagAr1 = firstTime(frame.winTime, hitAr1);
frame.firstFlagBand = firstTime(frame.winTime, hitBand);
frame.onsetPassed = frame.isEmergency && frame.t >= f.onsetSeconds;

frame.observedText = observedWords(frame);
frame.detectorText = detectorWords(frame, thr);
frame.delayText = delayWords(frame);
frame.roleText = "Role: " + f.role + ". " + f.why;
frame.tableData = tableData(frame, thr);
end

function t = firstTime(times, hit)
%FIRSTTIME - Earliest time among the flagged windows, in seconds.
t = nan;
if any(hit)
    t = min(times(hit));
end
end

function s = observedWords(frame)
%OBSERVEDWORDS - What was observed, kept apart from what was detected.
if ~frame.isEmergency
    s = "Observed: no 7700 code in this record";
elseif frame.onsetPassed
    s = "Observed: 7700 code set";
else
    s = "Observed: 7700 code not yet set";
end
end

function s = detectorWords(frame, thr)
%DETECTORWORDS - The detector state on its own.
if isempty(frame.winScoreBand) || all(isnan(frame.winScoreAr1) & ...
        isnan(frame.winScoreBand))
    s = "Detector: no scores for this record";
elseif frame.flagAr1 && frame.flagBand
    s = "Detector: flag raised by both arms";
elseif frame.flagAr1
    s = sprintf("Detector: flag raised by AR(1) (score above %.2f)", thr.ar1);
elseif frame.flagBand
    s = sprintf("Detector: flag raised by band power (score above %.2f)", ...
        thr.band);
else
    s = "Detector: no flag";
end
end

function s = delayWords(frame)
%DELAYWORDS - The delay, always named from the observed code.
if ~frame.isEmergency
    s = "Detection delay: not applicable, this record has no 7700 code";
    return
end
t = min([frame.firstFlagAr1, frame.firstFlagBand], [], "omitnan");
if isnan(t)
    if frame.cursor >= frame.nSamples
        s = "Detection delay from the first observed 7700 code: not detected in this record";
    else
        s = "Detection delay from the first observed 7700 code: not detected yet";
    end
else
    s = sprintf("Detection delay from the first observed 7700 code: %.0f min", ...
        t / 60);
end
end

function T = tableData(frame, thr)
%TABLEDATA - The replay table: time, both scores, squawk state, flag state.
n = numel(frame.winTime);
squawk = strings(n, 1);
flag = strings(n, 1);
for k = 1:n
    if frame.isEmergency
        if frame.winLabel(k) == 1
            squawk(k) = "7700 set";
        else
            squawk(k) = "before 7700";
        end
    else
        squawk(k) = "no 7700";
    end
    a = frame.winScoreAr1(k) > thr.ar1;
    b = frame.winScoreBand(k) > thr.band;
    if a && b
        flag(k) = "both arms";
    elseif a
        flag(k) = "AR(1)";
    elseif b
        flag(k) = "band power";
    else
        flag(k) = "none";
    end
end
T = table(frame.winTime / 60, round(frame.winScoreAr1, 3), ...
    round(frame.winScoreBand, 3), squawk, flag, ...
    VariableNames=["Time (min)", "AR(1) score", "Band score", ...
    "Squawk state", "Flag state"]);
end