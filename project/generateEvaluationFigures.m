function out = generateEvaluationFigures(opts)
%GENERATEEVALUATIONFIGURES - Build the evaluation figures and the results table.
%   OUT = GENERATEEVALUATIONFIGURES() reads the committed time-domain and spectral score files and
%   writes five figures as vector PDFs named *-paper.pdf plus 300-dpi PNG
%   previews, one alt-text line per figure, a figure manifest and a results
%   table under results/project/stage_e.
%
%   No model is trained and no score is recomputed. Before any figure is
%   drawn, every operating point in operating_points.csv is reproduced from
%   the score files, so a figure cannot show a number the tables do not
%   support.
%
%   The five figures answer five questions: how detection trades against the
%   false-alarm rate, how quickly the flights are caught, what a detected
%   emergency looks like, what a normal record that raises a false flag looks
%   like, and how far the 2018-2020 emergency set sits from the 2023 normal set.
%
%   With KeepOpen=true each figure is exported and then left open and
%   visible, so a Live Script caller such as the implementation report shows
%   it inline. The default closes each figure after export.
%
%   See also UPFLIGHTSTYLE, DETECTORMETRICS, EVALUATESPECTRALANDSEQUENCEDETECTORS.

arguments
    opts.StageAMat (1, 1) string = ...
        "data/interim/project/stage_a/stage_a_segments.mat"
    opts.StageBMat (1, 1) string = ...
        "data/interim/project/stage_b/windows.mat"
    opts.StageADir (1, 1) string = "results/project/stage_a"
    opts.StageCDir (1, 1) string = "results/project/stage_c"
    opts.StageDDir (1, 1) string = "results/project/stage_d"
    opts.OutDir (1, 1) string = "results/project/stage_e"
    opts.GridSeconds (1, 1) double = 10
    opts.TargetFalseAlarm (1, 1) double = 0.01
    opts.CheckPalette (1, 1) logical = true
    opts.KeepOpen (1, 1) logical = false
end

figDir = fullfile(opts.OutDir, "figures");
if ~isfolder(figDir)
    mkdir(figDir);
end

S = upflightStyle();
fprintf("fonts: body %s (requested %s), display %s (requested %s)\n", ...
    S.fonts.body, S.fonts.requestedBody, S.fonts.display, ...
    S.fonts.requestedDisplay);

B = load(opts.StageBMat, "W");
W = B.W;
A = load(opts.StageAMat, "emg", "nrm");
arms = armTable();
scores = struct();
for k = 1:height(arms)
    a = arms.arm(k);
    scores.(a) = readScores(scorePath(a, opts), W);
end
ops = readtable(fullfile(opts.StageDDir, "operating_points.csv"), ...
    TextType="string");
shift = readtable(fullfile(opts.StageADir, "distribution_shift.csv"), ...
    TextType="string");

assertScoresMatchTable(W, scores, ops, arms);

thr = targetThresholds(ops, arms, opts.TargetFalseAlarm);
ex = pickExamples(W, scores, thr);
fprintf("example detected %s\n", ex.detected);
fprintf("example false flag %s\n", ex.falseNormal);
fprintf("example clean %s\n", ex.cleanNormal);

paths = strings(0, 1);
alts = strings(0, 1);
[fig, alt] = figDetectionVsFalseAlarm(ops, arms, opts, S);
[paths, alts] = saveFigure(fig, figDir, "fig1_detection_vs_false_alarm", ...
    alt, S, paths, alts, opts);

[fig, alt] = figDetectionWithinDelay(W, scores, thr, arms, opts, S);
[paths, alts] = saveFigure(fig, figDir, "fig2_detection_within_delay", ...
    alt, S, paths, alts, opts);

[fig, alt] = figEmergencyTrace(W, A.emg, scores, thr, ex.detected, S);
[paths, alts] = saveFigure(fig, figDir, "fig3_detected_emergency", ...
    alt, S, paths, alts, opts);

[fig, alt] = figNormalTrace(W, A.nrm, scores, thr, ex, S);
[paths, alts] = saveFigure(fig, figDir, "fig4_normal_records", ...
    alt, S, paths, alts, opts);

[fig, alt] = figShift(shift, S);
[paths, alts] = saveFigure(fig, figDir, "fig5_distribution_shift", ...
    alt, S, paths, alts, opts);

writeManifest(fullfile(opts.OutDir, "figure_manifest.csv"), paths, ex);
writeResultsTable(fullfile(opts.OutDir, "results_table.md"), ops, shift, ...
    arms, opts);
if opts.CheckPalette
    pngs = replace(paths, "-paper.pdf", ".png");
    disp(checkFigurePalette(pngs));
end
out = struct("paths", paths, "alts", alts, "examples", ex);
fprintf("wrote %d figures to %s\n", numel(paths), figDir);
end

function T = armTable()
%ARMTABLE - The five arms with their label, family and plot style.
% Family is the reader-facing input group from the paper: AR(1), state
% space and the LSTM autoencoder take raw sequences; band power and the
% STFT classifier take spectral features. ColorKey maps each arm to the
% brand family colour: raw sequences lead with Radar Navy, spectral
% methods with Steel Blue, so the LSTM is coloured with the raw-sequence
% family while keeping its own marker and line style.
T = table( ...
    ["ar1"; "ss"; "band"; "stft"; "lstm"], ...
    ["AR(1)"; "State space"; "Band power"; "STFT logistic"; ...
    "LSTM autoencoder"], ...
    ["time"; "time"; "frequency"; "frequency"; "raw-sequence"], ...
    ["time"; "time"; "frequency"; "frequency"; "raw"], ...
    ["o"; "s"; "^"; "v"; "d"], ...
    ["-"; "--"; "-"; "--"; "-."], ...
    VariableNames=["arm", "label", "family", "colorKey", "marker", "style"]);
end

function p = scorePath(arm, opts)
%SCOREPATH - Where an arm's score file lives.
if arm == "ar1" || arm == "ss"
    p = fullfile(opts.StageCDir, "scores_" + arm + ".csv");
else
    p = fullfile(opts.StageDDir, "scores_" + arm + ".csv");
end
end

function s = readScores(f, W)
%READSCORES - Read a score file and check it is still in window order.
T = readtable(f, TextType="string");
if height(T) ~= numel(W)
    error("generateEvaluationFigures:scoreLength", ...
        "%s holds %d rows for %d windows.", f, height(T), numel(W));
end
if any(T.id ~= string({W.id})')
    error("generateEvaluationFigures:scoreOrder", ...
        "%s is not in window order.", f);
end
s = T.score;
end

function assertScoresMatchTable(W, scores, ops, arms)
%ASSERTSCORESMATCHTABLE - Every operating point must come from the scores.
for k = 1:height(arms)
    a = arms.arm(k);
    rows = ops(ops.arm == a, :);
    for j = 1:height(rows)
        r = detectorMetrics(a, W, scores.(a), rows.threshold(j));
        d = abs([r.detected_flights - rows.detected_flights(j), ...
            r.detection_rate - rows.detection_rate(j), ...
            r.false_alarm_rate_window - rows.false_alarm_rate_window(j), ...
            r.false_alarm_rate_record - rows.false_alarm_rate_record(j)]);
        if max(d) > 1e-12
            error("generateEvaluationFigures:tableMismatch", ...
                "Arm %s at threshold %.6g differs from the table by %g.", ...
                a, rows.threshold(j), max(d));
        end
    end
end
fprintf("table check: %d operating points reproduce from the scores\n", ...
    height(ops));
end

function thr = targetThresholds(ops, arms, target)
%TARGETTHRESHOLDS - The threshold of each arm at the target rate.
thr = struct();
for k = 1:height(arms)
    a = arms.arm(k);
    r = ops(ops.arm == a & ops.target_false_alarm == target, :);
    thr.(a) = r.threshold(1);
end
end

function ex = pickExamples(W, scores, thr)
%PICKEXAMPLES - Deterministic choice of the flights the figures show.
% The detected flight is the test emergency flagged by both arms with the
% highest band-power score. The false-flag record is the test normal record
% with the most flagged windows. The clean record is the unflagged test
% normal record whose largest band score is closest to the median, so it is
% a typical quiet record and not the easiest one.
ids = string({W.id})';
splits = string({W.split})';
kinds = string({W.kind})';
labels = [W.label]';
test = splits == "test";
emgPost = test & kinds == "emergency" & labels == 1;
nrmTest = test & kinds == "normal";
flagTime = scores.ar1 > thr.ar1;
flagFreq = scores.band > thr.band;

ex = struct();
ex.detected = "";
best = -Inf;
emgIds = unique(ids(emgPost));
for k = 1:numel(emgIds)
    here = emgPost & ids == emgIds(k);
    if any(here & flagTime) && any(here & flagFreq)
        s = max(scores.band(here));
        if s > best
            best = s;
            ex.detected = emgIds(k);
        end
    end
end

ex.falseNormal = "";
ex.cleanNormal = "";
bestCount = -Inf;
nrmIds = unique(ids(nrmTest));
cleanIds = strings(numel(nrmIds), 1);
cleanMax = zeros(numel(nrmIds), 1);
nClean = 0;
for k = 1:numel(nrmIds)
    here = nrmTest & ids == nrmIds(k);
    nFlag = sum(here & (flagTime | flagFreq));
    if nFlag > 0 && nFlag > bestCount
        bestCount = nFlag;
        ex.falseNormal = nrmIds(k);
    end
    if nFlag == 0
        nClean = nClean + 1;
        cleanIds(nClean) = nrmIds(k);
        cleanMax(nClean) = max(scores.band(here));
    end
end
if nClean > 0
    [~, j] = min(abs(cleanMax(1:nClean) - median(cleanMax(1:nClean))));
    ex.cleanNormal = cleanIds(j);
end
ex.why = sprintf("detected %s, false flag %s, clean %s", ...
    ex.detected, ex.falseNormal, ex.cleanNormal);
end

function [paths, alts] = saveFigure(fig, dir, name, alt, S, paths, alts, opts)
%SAVEFIGURE - Export one figure as vector PDF and PNG, with its alt text.
%   The paper deliverable is NAME + "-paper.pdf"; the PNG preview feeds the
%   palette gate and the visual checks. With OPTS.KEEPOPEN the figure is
%   left open and visible, so a caller such as the implementation report can
%   show it inline. Both exports happen either way.
p = fullfile(dir, name + "-paper.pdf");
png = fullfile(dir, name + ".png");
S.export(fig, png, S);
S.export(fig, p, S);
if opts.KeepOpen
    fig.Visible = "on";
    drawnow;
else
    close(fig);
end
writelines(alt, fullfile(dir, name + "_alt.txt"));
paths(end + 1, 1) = p;
alts(end + 1, 1) = alt;
fprintf("wrote %s and %s\n", p, png);
end

function [fig, alt] = figDetectionVsFalseAlarm(ops, arms, opts, S)
%FIGDETECTIONVSFALSEALARM - Detection against the realized false-alarm rate.
fig = figure(Visible="off", Units="inches", Position=[0 0 3.5 2.8]);
ax = axes(fig);
hold(ax, "on");
h = gobjects(height(arms), 1);
for k = 1:height(arms)
    a = arms.arm(k);
    r = ops(ops.arm == a, :);
    col = S.arm.(arms.colorKey(k));
    h(k) = semilogx(ax, r.false_alarm_rate_window * 100, ...
        r.detection_rate * 100, arms.marker(k) + arms.style(k), ...
        Color=col, MarkerSize=S.markerSize, LineWidth=S.lineWidth, ...
        MarkerFaceColor=S.colors.background);
end
xline(ax, 100 * opts.TargetFalseAlarm, "--", Color=S.colors.gold, ...
    LineWidth=1.3);
set(ax, XScale="log", YLim=[0 100], XLim=[0.2 30]);
% Explicit tick labels: MATLAB log axes render the exponent as a superscript
% at about 72 percent of the tick size, which lands below the 8 pt floor.
set(ax, XTick=[0.2 1 5 20], XTickLabel=["0.2"; "1"; "5"; "20"]);
xlabel(ax, "Window false-alarm rate (%)");
ylabel(ax, "Test flights detected (%)");
r = ops(ops.target_false_alarm == opts.TargetFalseAlarm, :);
[~, j] = max(r.detection_rate);
bestLabel = arms.label(arms.arm == r.arm(j));
bestAr1 = r.detected_flights(r.arm == "ar1");
title(ax, sprintf("%s detects %d of %d flights\nat a %g %% false-alarm budget", ...
    bestLabel, r.detected_flights(j), r.test_emergency_flights(j), ...
    100 * opts.TargetFalseAlarm), FontSize=S.titleSize);
lg = legend(ax, h, arms.label, Location="southoutside", NumColumns=2, ...
    Box="off", FontSize=S.legendSize);
lg.TextColor = S.colors.ink;
S.apply(ax, S);
alt = sprintf("Detection against the false-alarm rate for five detectors; %s is highest at the 1 percent budget with %d of %d flights, against %d for AR(1).", ...
    bestLabel, r.detected_flights(j), r.test_emergency_flights(j), ...
    bestAr1);
end

function [fig, alt] = figDetectionWithinDelay(W, scores, thr, arms, opts, S)
%FIGDETECTIONWITHDINLAY - Share of all test flights caught within a delay.
fig = figure(Visible="off", Units="inches", Position=[0 0 3.5 2.6]);
ax = axes(fig);
hold(ax, "on");
tGrid = 0:1:30;
share = zeros(numel(tGrid), height(arms));
nFlights = 0;
h = gobjects(height(arms), 1);
for k = 1:height(arms)
    a = arms.arm(k);
    [row, delays] = detectorMetrics(a, W, scores.(a), thr.(a), ...
        GridSeconds=opts.GridSeconds);
    nFlights = row.test_emergency_flights;
    dm = delays / 60;
    for j = 1:numel(tGrid)
        share(j, k) = 100 * sum(dm <= tGrid(j)) / nFlights;
    end
    col = S.arm.(arms.colorKey(k));
    h(k) = stairs(ax, tGrid, share(:, k), arms.style(k), Color=col, ...
        LineWidth=S.lineWidth);
end
xlabel(ax, "Detection delay from the first observed 7700 code (min)");
ylabel(ax, sprintf("Test flights detected (%% of %d)", nFlights));
at5 = share(tGrid == 5, arms.arm == "band");
title(ax, sprintf("Band power catches %.0f %% of flights within 5 min\nat a %g %% false-alarm budget", ...
    at5, 100 * opts.TargetFalseAlarm), FontSize=S.titleSize);
lg = legend(ax, h, arms.label, Location="northwest", Box="on", ...
    Color=S.colors.background, EdgeColor=S.colors.hairline, ...
    FontSize=S.legendSize);
lg.TextColor = S.colors.ink;
set(ax, YLim=[0 100], XLim=[0 30]);
% Raise the plot box so the tick labels and the x-label clear the license
% mark's band at the bottom of the canvas.
ax.Units = "inches";
ax.Position(2) = ax.Position(2) + 0.16;
ax.Position(4) = ax.Position(4) - 0.16;
ax.Units = "normalized";
S.apply(ax, S);
alt = sprintf("Share of all %d test flights detected within a delay budget; band power reaches %.0f percent within 5 minutes and AR(1) reaches %.0f percent immediately.", ...
    nFlights, at5, share(1, arms.arm == "ar1"));
end

function [fig, alt] = figEmergencyTrace(W, emg, scores, thr, id, S)
%FIGEMERGENCYTRACE - Channels and both arm scores of one detected flight.
idx = find(string({W.id})' == id);
[~, order] = sort(-[W(idx).onsetOffset]);
idx = idx(order);
t = -[W(idx).onsetOffset]' * 10 / 60;
k = find(string({emg.id}) == id, 1);
if isempty(k)
    error("generateEvaluationFigures:noRecord", "Record %s not found.", id);
end
r = emg(k);
tt = (0:size(r.chan, 1) - 1)' * 10 / 60 - r.onsetIndex * 10 / 60;

fig = figure(Visible="off", Units="inches", Position=[0 0 6.8333 5.0]);
% Manual grid, computed from these constants only. The bottom bandY inches
% stay free for the license mark; labelY is the room under a panel box for
% its tick labels and x-label.
bandY = 0.16;
% Measured from the rendered PDFs: the bottom panel's tick row and x-label
% stack reach about 0.30 in below its box, and the x-label's descenders need
% clear air above the mark's cap height, so reserve 0.44 in.
labelY = 0.44;
topY = 4.62;
gapY = 0.12;
scoreX = 0.55;
scoreW = 2.75;
chanX = 3.95;
chanW = 2.70;
chanH = (topY - bandY - labelY - 3 * gapY) / 4;
axS = axes(fig, Units="inches", ...
    Position=[scoreX bandY + labelY scoreW topY - bandY - labelY]);
hold(axS, "on");
y1 = scores.ar1(idx) / thr.ar1;
y2 = scores.band(idx) / thr.band;
h1 = plot(axS, t, y1, "-o", Color=S.arm.time, MarkerSize=3, ...
    LineWidth=S.lineWidth);
h2 = plot(axS, t, y2, "--^", Color=S.arm.frequency, MarkerSize=3, ...
    LineWidth=S.lineWidth);
yline(axS, 1, "--", Color=S.colors.gold, LineWidth=1.3);
post = [W(idx).label]' == 1;
f1 = find(y1 > 1 & post, 1);
f2 = find(y2 > 1 & post, 1);
markFlags(axS, t, y1, f1, "v", 6, S);
markFlags(axS, t, y2, f2, "v", 6, S);
xline(axS, 0, "-.", Color=S.colors.orange, LineWidth=1.2);
ylabel(axS, "Score \div threshold");
xlabel(axS, "Time from first observed 7700 code (min)");
lg = legend(axS, [h1 h2], ["AR(1)", "Band power"], ...
    Location="northwest", Box="on", Color=S.colors.background, ...
    EdgeColor=S.colors.hairline, FontSize=S.legendSize);
lg.TextColor = S.colors.ink;
d1 = nan;
d2 = nan;
if ~isempty(f1)
    d1 = -[W(idx(f1)).onsetOffset] * 10 / 60;
end
if ~isempty(f2)
    d2 = -[W(idx(f2)).onsetOffset] * 10 / 60;
end
t1 = delayWords(d1, "AR(1)");
t2 = delayWords(d2, "band power");
title(axS, sprintf("%s: %s, %s", strrep(id, "_", "\_"), t1, t2), ...
    FontSize=S.titleSize);
xr = [min([tt; t]) max([tt; t])];
set(axS, XLim=xr);

names = ["Ground speed (m/s)", "Vertical rate (m/s)", "Track (deg)", ...
    "Altitude (m)"];
for c = 1:4
    ax = axes(fig, Units="inches", ...
        Position=[chanX bandY + labelY + (4 - c) * (chanH + gapY), ...
        chanW, chanH]);
    plot(ax, tt, r.chan(:, c), "-", Color=S.colors.ink, LineWidth=0.8);
    xline(ax, 0, "-.", Color=S.colors.orange, LineWidth=1);
    ylabel(ax, names(c));
    ax.YLabel.FontSize = S.legendSize;
    if c < 4
        ax.XTick = [];
    else
        xlabel(ax, "Time from first observed 7700 code (min)");
    end
    set(ax, XLim=xr);
    S.apply(ax, S);
end
S.apply(axS, S);
alt = sprintf("One detected test emergency flight, %s: %s and %s after the first observed 7700 code. A maroon triangle marks each arm's first post-onset flag, which is the detection the table counts, and the four channel panels show the change in flight that produced it.", ...
    id, t1, t2);
end

function s = delayWords(d, armName)
%DELAYWORDS - One clause naming an arm's detection delay.
if isnan(d)
    s = sprintf("%s never flags a post-onset window", armName);
else
    if d == 0
        d = 0;
    end
    s = sprintf("%s at %.0f min", armName, d);
end
end

function markFlags(ax, t, y, idx, marker, size, S)
%MARKFLAGS - Maroon markers on the windows a detector flagged.
if isempty(idx)
    return
end
plot(ax, t(idx), y(idx), marker, MarkerFaceColor=S.colors.maroon, ...
    MarkerEdgeColor=S.colors.maroon, MarkerSize=size);
end

function [fig, alt] = figNormalTrace(W, ~, scores, thr, ex, S)
%FIGNORMALTRACE - A normal record that raises a false flag, and a clean one.
% The second input (the prepared normal records) is unused: the panels plot
% scores over windows, not channel traces.
fig = figure(Visible="off", Units="inches", Position=[0 0 3.5 3.4]);
tl = tiledlayout(fig, 2, 1, TileSpacing="compact", Padding="compact");
ids = {ex.falseNormal, ex.cleanNormal};
titles = ["Normal record with a false flag", "Normal record with no flag"];
who = "";
for p = 1:2
    ax = nexttile(tl);
    hold(ax, "on");
    idx = find(string({W.id})' == ids{p});
    if isempty(idx)
        continue
    end
    t = (0:numel(idx) - 1)' * 30 * 10 / 60;
    y1 = scores.ar1(idx) / thr.ar1;
    y2 = scores.band(idx) / thr.band;
    plot(ax, t, y1, "-o", Color=S.arm.time, MarkerSize=3, ...
        LineWidth=S.lineWidth);
    plot(ax, t, y2, "--^", Color=S.arm.frequency, MarkerSize=3, ...
        LineWidth=S.lineWidth);
    yline(ax, 1, "--", Color=S.colors.gold, LineWidth=1.3);
    markFlags(ax, t, y1, find(y1 > 1), "v", 5, S);
    markFlags(ax, t, y2, find(y2 > 1), "v", 5, S);
    if p == 1
        who = flagWords(any(y1 > 1), any(y2 > 1));
    end
    title(ax, sprintf("%s\n%s", titles(p), ...
        strrep(shortId(string(ids{p})), "_", "\_")), ...
        FontSize=S.titleSize);
    ylabel(ax, "Score \div threshold");
    if p == 2
        xlabel(ax, "Elapsed time (min)");
    end
    set(ax, YLim=[0 max(2, 1.1 * max([y1; y2]))]);
    S.apply(ax, S);
end
alt = sprintf("Two real 2023 normal test records: %s is flagged by %s and is a false alarm, while %s stays below both thresholds.", ...
    ex.falseNormal, who, ex.cleanNormal);
end

function s = shortId(id)
%SHORTID - The aircraft and callsign part of a record identifier.
parts = split(id, "_normal_");
s = parts(1);
end

function s = flagWords(byTime, byFrequency)
%FLAGWORDS - Which arms flagged a normal record.
if byTime && byFrequency
    s = "both arms";
elseif byTime
    s = "AR(1)";
elseif byFrequency
    s = "band power";
else
    s = "no arm";
end
end

function [fig, alt] = figShift(shift, S)
%FIGSHIFT - 2018-2020 emergency pre-onset against 2023 normal, three channels.
% The two sources are not the two arms, so this figure uses Slate Teal and
% Light Steel rather than the navy and steel that mark the arms. Values are
% printed on the bars, so the comparison does not rest on colour.
fig = figure(Visible="off", Units="inches", Position=[0 0 6.8333 2.4]);
tl = tiledlayout(fig, 1, 3, TileSpacing="compact", Padding="compact");
cols = ["median_groundspeed_mps", "median_abs_vertrate_mps", ...
    "median_altitude_m"];
names = ["Ground speed (m/s)", "Median |vertical rate| (m/s)", ...
    "Median altitude (m)"];
labels = ["2018-2020", "2023"];
formats = ["%.1f", "%.4f", "%.0f"];
for j = 1:3
    ax = nexttile(tl);
    v = [shift.(cols(j))(1), shift.(cols(j))(2)];
    b = bar(ax, v, FaceColor="flat", EdgeColor=S.colors.ink, ...
        LineWidth=0.5);
    b.CData = [S.colors.slate; S.colors.lightSteel];
    for i = 1:2
        text(ax, i, v(i), sprintf(formats(j), v(i)), ...
            HorizontalAlignment="center", VerticalAlignment="bottom", ...
            FontSize=S.legendSize, FontName=S.fonts.body, ...
            Color=S.colors.ink);
    end
    set(ax, XTick=1:2, XTickLabel=labels, YLim=[0 1.18 * max(v)]);
    ylabel(ax, names(j));
    S.apply(ax, S);
    ax.XAxis.FontSize = S.legendSize;
end
ttl = title(tl, sprintf("The two sources differ little in the median channel\nground speed %.1f against %.1f m/s", ...
    shift.median_groundspeed_mps(1), shift.median_groundspeed_mps(2)), ...
    FontSize=S.titleSize);
ttl.Color = S.colors.ink;
ttl.FontName = S.fonts.display;
alt = sprintf("Median ground speed, absolute vertical rate and altitude for %d emergency pre-onset segments and %d normal segments. The medians are close, while the record lengths differ (median %.0f against %.0f grid points) and the gap fraction differs (%.1f against %.1f percent), so the two sources are not identical in coverage.", ...
    shift.n(1), shift.n(2), shift.median_points(1), ...
    shift.median_points(2), 100 * shift.fraction_with_gap(1), ...
    100 * shift.fraction_with_gap(2));
end

function writeManifest(path, paths, ex)
%WRITEMANIFEST - Which record each figure shows, and why.
n = numel(paths);
fig = strings(n, 1);
id = strings(n, 1);
why = strings(n, 1);
for k = 1:n
    [~, fig(k)] = fileparts(paths(k));
    fig(k) = replace(fig(k), "-paper", "");
    switch fig(k)
        case "fig1_detection_vs_false_alarm"
            why(k) = "all five arms on the same operating points";
        case "fig2_detection_within_delay"
            why(k) = "share of all test flights detected within a delay budget";
        case "fig3_detected_emergency"
            id(k) = ex.detected;
            why(k) = "test emergency flagged by both arms with the highest band score";
        case "fig4_normal_records"
            id(k) = ex.falseNormal + " and " + ex.cleanNormal;
            why(k) = "test normal record with the most false flags, and a typical unflagged one";
        case "fig5_distribution_shift"
            why(k) = "distribution shift between the 2018-2020 emergency and 2023 normal sets";
        otherwise
            why(k) = "unspecified";
    end
end
writetable(table(fig, id, why), path);
end

function writeResultsTable(path, ops, shift, arms, opts)
%WRITERESULTSTABLE - The markdown tables the report quotes.
fid = fopen(path, "w");
if fid < 0
    error("generateEvaluationFigures:write", "Cannot write %s", path);
end
cleaner = onCleanup(@() fclose(fid));
fprintf(fid, "# Evaluation results\n\n");
fprintf(fid, "Generated by `generateEvaluationFigures.m` from the committed score files. ");
fprintf(fid, "Every false-alarm number is measured on 2023 European normal ");
fprintf(fid, "flights while the emergencies are 2018-2020 worldwide, and every ");
fprintf(fid, "delay is measured from the first observed 7700 code.\n\n");
fprintf(fid, "## Side by side at the %g percent target\n\n", ...
    100 * opts.TargetFalseAlarm);
r = ops(ops.target_false_alarm == opts.TargetFalseAlarm, :);
fprintf(fid, "| Arm | Family | Threshold | Detected | Window FAR | Record FAR | Median delay |\n");
fprintf(fid, "| :---- | :---- | :---- | :---- | :---- | :---- | :---- |\n");
for k = 1:height(r)
    fam = arms.family(arms.arm == r.arm(k));
    d = r.median_delay_s(k);
    if d == 0
        d = 0;
    end
    fprintf(fid, "| %s | %s | %.4f | %d of %d (%.1f %%) | %.2f %% | %.2f %% | %.0f s |\n", ...
        r.arm(k), fam, r.threshold(k), r.detected_flights(k), ...
        r.test_emergency_flights(k), 100 * r.detection_rate(k), ...
        100 * r.false_alarm_rate_window(k), ...
        100 * r.false_alarm_rate_record(k), d);
end
fprintf(fid, "\n## Operating points\n\n");
fprintf(fid, "| Target FAR | Arm | Threshold | Detected | Window FAR | Record FAR | Median delay |\n");
fprintf(fid, "| :---- | :---- | :---- | :---- | :---- | :---- | :---- |\n");
for k = 1:height(ops)
    d = ops.median_delay_s(k);
    if d == 0
        d = 0;
    end
    fprintf(fid, "| %g %% | %s | %.4f | %d of %d (%.1f %%) | %.2f %% | %.2f %% | %.0f s |\n", ...
        100 * ops.target_false_alarm(k), ops.arm(k), ops.threshold(k), ...
        ops.detected_flights(k), ops.test_emergency_flights(k), ...
        100 * ops.detection_rate(k), ...
        100 * ops.false_alarm_rate_window(k), ...
        100 * ops.false_alarm_rate_record(k), d);
end
fprintf(fid, "\n## Distribution shift\n\n");
fprintf(fid, "| Source | Records | Median points | 90th pct points | Ground speed (m/s) | Median abs vert rate (m/s) | Median altitude (m) | Fraction with gap |\n");
fprintf(fid, "| :---- | :---- | :---- | :---- | :---- | :---- | :---- | :---- |\n");
for k = 1:height(shift)
    fprintf(fid, "| %s | %d | %.0f | %.0f | %.2f | %.5f | %.0f | %.2f %% |\n", ...
        shift.source(k), shift.n(k), shift.median_points(k), ...
        shift.p90_points(k), shift.median_groundspeed_mps(k), ...
        shift.median_abs_vertrate_mps(k), shift.median_altitude_m(k), ...
        100 * shift.fraction_with_gap(k));
end
end