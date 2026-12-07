function [bundle, manifest] = exportDemoBundle(opts)
%EXPORTDEMOBUNDLE - Build the offline bundle the replay demo reads.
%   [BUNDLE, MANIFEST] = EXPORTDEMOBUNDLE() selects held-out test records,
%   copies their channel traces and both arms' window scores into one small
%   MAT file, and writes a manifest naming each record and the rule that
%   chose it.
%
%   Only test-split records enter the bundle. A training or validation
%   record would let a demo show a result the paper does not claim, so the
%   selection reads the split field and refuses anything else.
%
%   Five roles are attempted: an emergency both arms flag, an emergency
%   neither arm flags, an emergency the spectral arm flags late, a normal
%   record that raises a false flag, and a normal record that stays clean. A
%   role with no matching record is reported and left out; nothing is forced
%   to fill a slot.
%
%   The bundle is small on purpose. It holds the five records' samples and
%   their windows, not the 13,057-window file, so the demo needs no interim
%   data and no network.
%
%   See also FLIGHTREPLAYAPP, REPLAYFRAME, EVALUATESPECTRALANDSEQUENCEDETECTORS.

arguments
    opts.StageAMat (1, 1) string = ...
        "data/interim/project/stage_a/stage_a_segments.mat"
    opts.StageBMat (1, 1) string = ...
        "data/interim/project/stage_b/windows.mat"
    opts.StageCDir (1, 1) string = "results/project/stage_c"
    opts.StageDDir (1, 1) string = "results/project/stage_d"
    opts.OutDir (1, 1) string = "results/project/stage_f"
    opts.GridSeconds (1, 1) double = 10
    opts.DelayedMinSeconds (1, 1) double = 600
    opts.DelayedMaxSeconds (1, 1) double = 1500
end

if ~isfolder(opts.OutDir)
    mkdir(opts.OutDir);
end

B = load(opts.StageBMat, "W");
W = B.W;
A = load(opts.StageAMat, "emg", "nrm");
ops = readtable(fullfile(opts.StageDDir, "operating_points.csv"), ...
    TextType="string");
thr = struct();
for a = ["ar1", "band"]
    r = ops(ops.arm == a & ops.target_false_alarm == 0.01, :);
    thr.(a) = r.threshold(1);
end

ids = string({W.id})';
splits = string({W.split})';
kinds = string({W.kind})';
labels = [W.label]';
offsets = [W.onsetOffset]';
sAr1 = readScores(fullfile(opts.StageCDir, "scores_ar1.csv"), W);
sBand = readScores(fullfile(opts.StageDDir, "scores_band.csv"), W);

post = labels == 1;
flagAr1 = sAr1 > thr.ar1 & post;
flagBand = sBand > thr.band & post;
flagPost = flagAr1 | flagBand;
flagAny = sAr1 > thr.ar1 | sBand > thr.band;

test = splits == "test";
emgPost = test & kinds == "emergency" & post;
nrmTest = test & kinds == "normal";

sel = struct("index", {}, "role", {}, "why", {});

[sel] = tryAdd(sel, pickDetected(ids, emgPost, flagAr1, flagBand, sBand), ...
    ids, "detected", ...
    "test emergency flagged by both arms; the highest band-power score wins");
[sel] = tryAdd(sel, pickMissed(ids, emgPost, flagPost, sBand), ...
    ids, "missed", ...
    "test emergency with post-onset windows that neither arm flags; the lowest band score wins");
[sel] = tryAdd(sel, pickDelayed(ids, emgPost, offsets, flagAr1, flagBand, ...
    opts), ids, "delayed", ...
    "test emergency the band-power arm first flags at least 10 minutes after the onset");
[sel] = tryAdd(sel, pickFalseFlag(ids, nrmTest, flagAny), ...
    ids, "false flag", ...
    "test normal record with the most flagged windows");
[sel] = tryAdd(sel, pickClean(ids, nrmTest, flagAny, sBand), ...
    ids, "clean", ...
    "test normal record with no flag whose band score is nearest the median");

bundle = struct();
bundle.created = string(datetime("now", Format="yyyy-MM-dd HH:mm"));
bundle.gridSeconds = opts.GridSeconds;
bundle.threshold = thr;
bundle.arms = ["ar1", "band"];
bundle.flights = struct([]);
manifest = table(strings(0, 1), strings(0, 1), strings(0, 1), ...
    zeros(0, 1), zeros(0, 1), zeros(0, 1), ...
    VariableNames=["role", "id", "why", "samples", "windows", "detected"]);

for k = 1:numel(sel)
    f = buildFlight(W, sel(k).index, A, sAr1, sBand, opts.GridSeconds);
    f.role = sel(k).role;
    f.why = sel(k).why;
    if isempty(bundle.flights)
        bundle.flights = f;
    else
        bundle.flights(end + 1) = f;
    end
    manifest = [manifest; table(sel(k).role, f.id, sel(k).why, ...
        numel(f.tSeconds), numel(f.winTime), ...
        double(any(f.winScoreBand > thr.band & f.winLabel == 1)), ...
        VariableNames=["role", "id", "why", "samples", "windows", ...
        "detected"])];
end

save(fullfile(opts.OutDir, "demo_bundle.mat"), "bundle", "-v7.3");
writetable(manifest, fullfile(opts.OutDir, "demo_manifest.csv"));
fprintf("bundle: %d records, %.1f KB\n", numel(bundle.flights), ...
    dir(fullfile(opts.OutDir, "demo_bundle.mat")).bytes / 1024);
disp(manifest);
end

function s = readScores(f, W)
%READSCORES - One score column, checked against the window order.
T = readtable(f, TextType="string");
if height(T) ~= numel(W) || any(T.id ~= string({W.id})')
    error("exportDemoBundle:scoreOrder", "%s is not in window order.", f);
end
s = T.score;
end

function sel = tryAdd(sel, index, ids, role, why)
%TRYADD - Add a role when a record was found, or say it was not.
if isempty(index)
    fprintf("role %-10s no record matched, left out\n", role);
    return
end
fprintf("role %-10s %s\n", role, ids(index));
sel(end + 1) = struct("index", index, "role", role, "why", why);
end

function w = pickDetected(ids, mask, flagAr1, flagBand, sBand)
%PICKDETECTED - Both arms flag, highest band score.
w = [];
best = -Inf;
for id = unique(ids(mask))'
    here = mask & ids == id;
    if any(here & flagAr1) && any(here & flagBand)
        v = max(sBand(here));
        if v > best
            best = v;
            w = find(here, 1);
        end
    end
end
end

function w = pickMissed(ids, mask, flagPost, sBand)
%PICKMISSED - Neither arm flags, lowest band score.
w = [];
worst = Inf;
for id = unique(ids(mask))'
    here = mask & ids == id;
    if ~any(here & flagPost)
        v = max(sBand(here));
        if v < worst
            worst = v;
            w = find(here, 1);
        end
    end
end
end

function w = pickDelayed(ids, mask, offsets, flagAr1, flagBand, opts)
%PICKDELAYED - Band power flags late, closest to the median of such delays.
cand = [];
delay = [];
for id = unique(ids(mask))'
    here = mask & ids == id;
    if any(here & flagAr1)
        continue
    end
    hit = find(here & flagBand, 1);
    if isempty(hit)
        continue
    end
    d = -offsets(hit) * opts.GridSeconds;
    if d >= opts.DelayedMinSeconds && d <= opts.DelayedMaxSeconds
        cand(end + 1) = find(here, 1);
        delay(end + 1) = d;
    end
end
w = [];
if isempty(cand)
    return
end
[~, j] = min(abs(delay - median(delay)));
w = cand(j);
end

function w = pickFalseFlag(ids, mask, flagAny)
%PICKFALSEFLAG - Normal record with the most flagged windows.
w = [];
best = 0;
for id = unique(ids(mask))'
    here = mask & ids == id;
    n = sum(here & flagAny);
    if n > best
        best = n;
        w = find(here, 1);
    end
end
end

function w = pickClean(ids, mask, flagAny, sBand)
%PICKCLEAN - Unflagged normal record with a typical band score.
cand = [];
v = [];
for id = unique(ids(mask))'
    here = mask & ids == id;
    if ~any(here & flagAny)
        cand(end + 1) = find(here, 1);
        v(end + 1) = max(sBand(here));
    end
end
w = [];
if isempty(cand)
    return
end
[~, j] = min(abs(v - median(v)));
w = cand(j);
end

function f = buildFlight(W, wi, A, sAr1, sBand, gridSeconds)
%BUILDFLIGHT - One bundle entry with its trace and its windows.
id = string(W(wi).id);
wmask = find(string({W.id}) == id);
if string(W(wi).kind) == "emergency"
    k = find(string({A.emg.id}) == id, 1);
    rec = A.emg(k);
    t = ((0:size(rec.chan, 1) - 1)' - rec.onsetIndex) * gridSeconds;
    onset = 0;
    winTime = -[W(wmask).onsetOffset]' * gridSeconds;
else
    k = find(string({A.nrm.id}) == id, 1);
    rec = A.nrm(k);
    t = (0:size(rec.chan, 1) - 1)' * gridSeconds;
    onset = NaN;
    winTime = ([W(wmask).startIndex]' - 1) * gridSeconds;
end
f = struct();
f.id = id;
f.kind = string(W(wi).kind);
f.tSeconds = t;
f.chan = rec.chan;
f.onsetSeconds = onset;
f.winTime = winTime;
f.winLabel = [W(wmask).label]';
f.winScoreAr1 = sAr1(wmask);
f.winScoreBand = sBand(wmask);
end