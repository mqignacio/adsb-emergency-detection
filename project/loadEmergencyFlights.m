function [flights, summary] = loadEmergencyFlights(parquetPath, opts)
%LOADEMERGENCYFLIGHTS - Read the emergency parquet and preprocess each flight.
%   [FLIGHTS, SUMMARY] = LOADEMERGENCYFLIGHTS(PARQUETPATH) reads the
%   OpenSky emergency trajectories, groups the rows by flight, converts the
%   stored aviation units to SI, takes the onset from the first row whose
%   squawk is 7700, and runs PREPROCESSFLIGHT on every flight.
%
%   FLIGHTS is a struct array with one element per flight. SUMMARY is a
%   table with one row per flight holding the identifier, the outcome, the
%   onset time, and every removal count, so nothing is dropped silently.
%
%   Name-value options are forwarded to PREPROCESSFLIGHT except MaxFlights,
%   which limits the run to the first N flights for a smoke test.
%
%   See also PREPROCESSFLIGHT, DATA_SCHEMA.

arguments
    parquetPath (1, 1) string
    opts.GridSeconds (1, 1) double = 10
    opts.MaxGapSeconds (1, 1) double = 120
    opts.MinGridPoints (1, 1) double = 60
    opts.MaxFlights (1, 1) double = Inf
end

KT_TO_MS = 1852 / 3600;
FPM_TO_MS = 0.3048 / 60;
FT_TO_M = 0.3048;
ONSET_SQUAWK = "7700";
COLUMNS = ["timestamp", "flight_id", "groundspeed", "vertical_rate", ...
    "track", "altitude", "squawk"];

tbl = readTrajectories(parquetPath, COLUMNS);
tbl = sortrows(tbl, ["flight_id", "timestamp"]);
nRow = height(tbl);
fprintf("loaded rows %d, flights %d\n", nRow, numel(unique(tbl.flight_id)));

isNew = [true; ~strcmp(tbl.flight_id(1:end - 1), tbl.flight_id(2:end))];
starts = find(isNew);
stops = [starts(2:end) - 1; nRow];
nFlight = min(numel(starts), opts.MaxFlights);

flights = struct([]);
summary = table();
for k = 1:nFlight
    rows = starts(k):stops(k);
    id = tbl.flight_id(rows(1));
    gd = tbl.timestamp(rows);
    t = seconds(gd - gd(1));

    gs = tbl.groundspeed(rows) * KT_TO_MS;
    vr = tbl.vertical_rate(rows) * FPM_TO_MS;
    tr = tbl.track(rows);
    al = tbl.altitude(rows) * FT_TO_M;
    X = [gs, vr, tr, al];

    onsetRows = find(tbl.squawk(rows) == ONSET_SQUAWK, 1);
    if isempty(onsetRows)
        onsetTime = NaN;
    else
        onsetTime = t(onsetRows);
    end

    one = preprocessFlight(t, X, GridSeconds=opts.GridSeconds, ...
        MaxGapSeconds=opts.MaxGapSeconds, OnsetTime=onsetTime, ...
        MinGridPoints=opts.MinGridPoints);
    one.id = id;
    one.source = "squawk7700";
    if isempty(flights)
        flights = one;
    else
        flights(end + 1) = one;
    end

    summary = [summary; table(id, one.ok, one.reason, onsetTime, ...
        one.nRaw, one.nMissing, one.nOutOfBounds, one.nDuplicate, ...
        one.nPieces, one.nGapPoints, one.nGrid, ...
        VariableNames=["id", "ok", "reason", "onsetTime", "nRaw", ...
        "nMissing", "nOutOfBounds", "nDuplicate", "nPieces", "nGapPoints", ...
        "nGrid"])];
end

fprintf("preprocessed %d flights, usable %d\n", height(summary), ...
    sum(summary.ok));
end

function tbl = readTrajectories(parquetPath, columns)
%READTRAJECTORIES - Read the needed columns, with a full-read fallback.
% The existence check runs first: a missing file must not be caught by the
% column fallback and reported as a read failure.
if ~isfile(parquetPath)
    error("loadEmergencyFlights:noFile", ...
        "Parquet not found: %s", parquetPath);
end
try
    tbl = parquetread(parquetPath, VariableNames=columns);
catch
    full = parquetread(parquetPath);
    tbl = full(:, columns);
end
end