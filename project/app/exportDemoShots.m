function files = exportDemoShots(opts)
%EXPORTDEMOSHOTS - One still frame per bundled record, drawn for print.
%   FILES = EXPORTDEMOSHOTS() writes a PNG per bundled record under
%   results/project/stage_f/shots, showing the four channels and both arm
%   scores at the frame that matters: the moment of detection where there is
%   one, and the last sample where there is not.
%
%   These stills are drawn with a regular figure from the same REPLAYFRAME
%   state the app paints, not captured from the app window. MATLAB Online
%   cannot capture a uifigure: exportgraphics refuses a figure that holds UI
%   components, print cannot render them, and exportapp hangs the graphics
%   client. The stills therefore serve the slide and the offline fallback,
%   and the app screen itself is captured by hand.
%
%   See also FLIGHTREPLAYAPP, REPLAYFRAME, UPFLIGHTSTYLE.

arguments
    opts.Bundle (1, 1) string = fullfile("results", "project", "stage_f", ...
        "demo_bundle.mat")
    opts.OutDir (1, 1) string = fullfile("results", "project", "stage_f", ...
        "shots")
end

if ~isfolder(opts.OutDir)
    mkdir(opts.OutDir);
end
S = load(opts.Bundle, "bundle");
bundle = S.bundle;
S = upflightStyle();

n = numel(bundle.flights);
files = strings(n, 1);
for k = 1:n
    f = bundle.flights(k);
    cursor = shotCursor(bundle, k);
    frame = replayFrame(bundle, k, cursor);
    fig = drawFrame(frame, bundle, S);
    name = fullfile(opts.OutDir, sprintf("%d_%s", k, ...
        erase(string(f.role), " ")));
    files(k) = name + ".png";
    S.export(fig, files(k), S);
    close(fig);
    fprintf("%-10s %-40s cursor %d of %d, %d KB\n", f.role, f.id, ...
        cursor, frame.nSamples, round(fileSize(files(k)) / 1024));
end
fprintf("wrote %d stills to %s\n", numel(files), opts.OutDir);
end

function b = fileSize(p)
%FILESIZE - Bytes of a written file, or zero when it is missing.
if isfile(p)
    b = dir(p).bytes;
else
    b = 0;
end
end

function k = shotCursor(bundle, flightIndex)
%SHOTCURSOR - The sample of the first counted flag, or the last sample.
f = bundle.flights(flightIndex);
thr = bundle.threshold;
if f.kind == "emergency"
    hit = (f.winScoreAr1 > thr.ar1 | f.winScoreBand > thr.band) & ...
        f.winLabel == 1;
else
    hit = f.winScoreAr1 > thr.ar1 | f.winScoreBand > thr.band;
end
k = numel(f.tSeconds);
if any(hit)
    [~, j] = min(abs(f.tSeconds - min(f.winTime(hit))));
    k = j;
end
end

function fig = drawFrame(frame, bundle, S)
%DRAWFRAME - The replay state as a print figure.
thr = bundle.threshold;
fig = figure(Visible="off", Units="inches", Position=[0 0 7.2 4.8]);
tl = tiledlayout(fig, 4, 3, TileSpacing="compact", Padding="compact");
axC = gobjects(4, 1);
names = ["Ground speed (m/s)", "Vertical rate (m/s)", "Track (deg)", ...
    "Altitude (m)"];
for c = 1:4
    axC(c) = nexttile(tl, 3 * (c - 1) + 1, [1 2]);
    hold(axC(c), "on");
    plot(axC(c), frame.chanTime / 60, frame.chan(:, c), "-", ...
        Color=S.colors.ink, LineWidth=0.9);
    if frame.isEmergency
        xline(axC(c), 0, "-.", Color=S.colors.orange, LineWidth=1);
    end
    ylabel(axC(c), names(c));
    axC(c).YLabel.FontSize = S.legendSize;
    if c < 4
        axC(c).XTick = [];
    else
        xlabel(axC(c), "Time from first observed 7700 code (min)");
    end
    S.apply(axC(c), S);
end
xr = [min(frame.chanTime) max(frame.chanTime)] / 60;
for c = 1:4
    set(axC(c), XLim=xr);
end

axS = nexttile(tl, 3, [4 1]);
hold(axS, "on");
if ~isempty(frame.winTime)
    plot(axS, frame.winTime / 60, frame.winScoreAr1, "-o", ...
        Color=S.arm.time, MarkerSize=3, LineWidth=1.1);
    plot(axS, frame.winTime / 60, frame.winScoreBand, "--^", ...
        Color=S.arm.frequency, MarkerSize=3, LineWidth=1.1);
    yline(axS, thr.ar1, "--", Color=S.colors.gold, LineWidth=1.1);
    yline(axS, thr.band, ":", Color=S.colors.gold, LineWidth=1.1);
end
ylabel(axS, "Arm score (gold: thresholds)");
xlabel(axS, "Time from first observed 7700 code (min)");
S.apply(axS, S);

ttl = title(tl, sprintf("%s  -  %s\n%s | %s\n%s", ...
    strrep(frame.id, "_", "\\_"), frame.role, frame.observedText, ...
    frame.detectorText, frame.delayText), FontSize=S.titleSize);
ttl.Color = S.colors.ink;
ttl.FontName = S.fonts.display;
end