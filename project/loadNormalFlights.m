function [segments, summary] = loadNormalFlights(folder, opts)
%LOADNORMALFLIGHTS - Read normal-flight CSVs and preprocess each segment.
%   [SEGMENTS, SUMMARY] = LOADNORMALFLIGHTS(FOLDER) reads every
%   normal_*.csv in FOLDER, groups the rows by aircraft and callsign within
%   one file, drops a whole group when any of its rows carries squawk 7700,
%   and runs PREPROCESSFLIGHT on each group.
%
%   A group can contain a data gap. Each contiguous stretch of the uniform
%   grid that holds real values becomes one segment, so a gap splits a
%   group instead of being bridged. Segments shorter than MinSamples are
%   dropped and counted.
%
%   SEGMENTS is a struct array with the grid, the four canonical channels,
%   and provenance. SUMMARY has one row per group with every removal count.
%
%   The CSV stores squawk as a decimal number, so the 7700 test compares
%   numbers. Altitude uses baroaltitude and falls back to geoaltitude.
%
%   See also PREPROCESSFLIGHT, LOADEMERGENCYFLIGHTS, DATA_SCHEMA.

arguments
    folder (1, 1) string
    opts.MinSamples (1, 1) double = 120
    opts.GridSeconds (1, 1) double = 10
    opts.MaxGapSeconds (1, 1) double = 120
    opts.MaxFiles (1, 1) double = Inf
end

ONSET_SQUAWK = 7700;
files = dir(fullfile(folder, "normal_*.csv"));
if isempty(files)
    error("loadNormalFlights:noFiles", "No normal_*.csv in %s", folder);
end
nFile = min(numel(files), opts.MaxFiles);

segments = struct([]);
summary = table();
for f = 1:nFile
    name = string(files(f).name);
    tbl = readNormalCsv(fullfile(folder, name));
    tbl = sortrows(tbl, ["icao24", "time"]);
    fprintf("%s rows %d aircraft %d\n", name, height(tbl), ...
        numel(unique(tbl.icao24)));

    % Group by aircraft address alone. A missing callsign must not create a
    % group, because MISSING ~= MISSING is true and would split one aircraft
    % into one group per row.
    isNew = [true; tbl.icao24(1:end - 1) ~= tbl.icao24(2:end)];
    starts = find(isNew);
    stops = [starts(2:end) - 1; height(tbl)];

    for k = 1:numel(starts)
        rows = starts(k):stops(k);
        icao = tbl.icao24(rows(1));
        call = firstPresent(tbl.callsign(rows));
        squawk = tbl.squawk(rows);

        if any(squawk == ONSET_SQUAWK)
            summary = addRow(summary, icao, call, name, "has7700", 0, 0, 0);
            continue
        end

        alt = tbl.baroaltitude(rows);
        altIsGeo = isnan(alt);
        alt(altIsGeo) = tbl.geoaltitude(rows(altIsGeo));
        X = [tbl.velocity(rows), tbl.vertrate(rows), tbl.heading(rows), alt];
        t = double(tbl.time(rows)) - double(tbl.time(rows(1)));

        one = preprocessFlight(t, X, GridSeconds=opts.GridSeconds, ...
            MaxGapSeconds=opts.MaxGapSeconds, MinGridPoints=opts.MinSamples);
        if ~one.ok
            summary = addRow(summary, icao, call, name, one.reason, ...
                one.nMissing, one.nOutOfBounds, 0);
            continue
        end

        runs = nonNanRuns(one.chan(:, 1));
        kept = 0;
        for r = 1:size(runs, 1)
            a = runs(r, 1);
            b = runs(r, 2);
            if b - a + 1 < opts.MinSamples
                continue
            end
            seg = struct();
            seg.id = icao + "_" + call + "_" + name;
            seg.source = name;
            seg.icao24 = icao;
            seg.callsign = call;
            seg.tGrid = one.tGrid(a:b);
            seg.chan = one.chan(a:b, :);
            seg.startTime = double(tbl.time(rows(1))) + seg.tGrid(1);
            seg.nGeoAltitude = sum(altIsGeo);
            seg.onsetIndex = 0;
            if isempty(segments)
                segments = seg;
            else
                segments(end + 1) = seg;
            end
            kept = kept + 1;
        end
        summary = addRow(summary, icao, call, name, "ok", ...
            one.nMissing, one.nOutOfBounds, kept);
    end
end

fprintf("segments %d from %d groups\n", numel(segments), height(summary));
end

function s = firstPresent(x)
%FIRSTPRESENT - First non-missing entry, trimmed, or an empty string.
idx = find(~ismissing(x), 1);
if isempty(idx)
    s = "";
else
    s = strtrim(x(idx));
end
end

function tbl = readNormalCsv(path)
%READNORMALCSV - Read one normal CSV with explicit column types.
% The type is forced, not inferred. An aircraft address such as 3944e1 looks
% like scientific notation, and an inferred read turns it into the number
% 3.944e4, which destroys the identity and the grouping.
NAMES = ["time", "icao24", "callsign", "lat", "lon", "velocity", ...
    "heading", "vertrate", "squawk", "baroaltitude", "geoaltitude", ...
    "lastcontact"];
TYPES = ["double", "string", "string", "double", "double", "double", ...
    "double", "double", "double", "double", "double", "double"];
opts = delimitedTextImportOptions("NumVariables", numel(NAMES));
opts.VariableNames = NAMES;
opts.VariableTypes = TYPES;
opts.DataLines = [2, Inf];
opts.Delimiter = ",";
tbl = readtable(path, opts);
end

function summary = addRow(summary, icao, call, name, reason, ...
    nMiss, nOob, nSeg)
row = table(icao, call, name, string(reason), nMiss, nOob, nSeg, ...
    VariableNames=["icao24", "callsign", "source", "reason", "nMissing", ...
    "nOutOfBounds", "nSegments"]);
summary = [summary; row];
end

function runs = nonNanRuns(x)
mask = ~isnan(x);
d = diff([false; mask; false]);
starts = find(d == 1);
stops = find(d == -1) - 1;
runs = [starts, stops];
end