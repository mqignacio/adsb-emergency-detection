function prepareFlightData(parquetPath, normalFolder, opts)
%PREPAREFLIGHTDATA - Load both sources, preprocess, and run the shift check.
%   PREPAREFLIGHTDATA(PARQUETPATH, NORMALFOLDER) loads the emergency flights from
%   the parquet, loads the normal segments from the CSV folder, writes one
%   summary per source, an initial distribution-shift table, and a MAT file
%   holding the preprocessed segments for later stages.
%
%   Default paths point at the MATLAB Drive copies. Outputs go to
%   results/project/stage_a for the small tables, which are committed, and
%   to data/interim/project/stage_a for the large MAT file, which is not.
%
%   See also LOADEMERGENCYFLIGHTS, LOADNORMALFLIGHTS, PREPROCESSFLIGHT.

arguments
    parquetPath (1, 1) string = ...
        "/MATLAB Drive/squawk7700_trajectories.parquet"
    normalFolder (1, 1) string = "/MATLAB Drive/ai321_data/normal"
    opts.GridSeconds (1, 1) double = 10
    opts.MaxGapSeconds (1, 1) double = 120
    opts.MinNormalSamples (1, 1) double = 120
    opts.OutDir (1, 1) string = "results/project/stage_a"
    opts.InterimDir (1, 1) string = "data/interim/project/stage_a"
end

if ~isfolder(opts.OutDir)
    mkdir(opts.OutDir);
end
if ~isfolder(opts.InterimDir)
    mkdir(opts.InterimDir);
end

parquetPath = resolveParquet(parquetPath);
fprintf("=== emergency flights ===\n");
[emg, emgSummary] = loadEmergencyFlights(parquetPath, ...
    GridSeconds=opts.GridSeconds, MaxGapSeconds=opts.MaxGapSeconds);
writetable(emgSummary, fullfile(opts.OutDir, "emergency_summary.csv"));

fprintf("\n=== normal flights ===\n");
[nrm, nrmSummary] = loadNormalFlights(normalFolder, ...
    MinSamples=opts.MinNormalSamples, GridSeconds=opts.GridSeconds, ...
    MaxGapSeconds=opts.MaxGapSeconds);
writetable(nrmSummary, fullfile(opts.OutDir, "normal_summary.csv"));

emgPre = preOnsetBlocks(emg);
shift = shiftTable(emgPre, "emergency_pre_onset", nrm, "normal_2023");
writetable(shift, fullfile(opts.OutDir, "distribution_shift.csv"));

fprintf("\n=== counts ===\n");
fprintf("emergency flights loaded %d, usable %d, with onset %d\n", ...
    numel(emg), sum([emg.ok]), sum([emg.onsetIndex] > 0));
fprintf("emergency pre-onset blocks %d\n", numel(emgPre));
fprintf("normal segments %d\n", numel(nrm));
fprintf("normal groups by reason:\n");
disp(groupsummary(nrmSummary, "reason", "sum", "nSegments"));

save(fullfile(opts.InterimDir, "stage_a_segments.mat"), ...
    "emg", "nrm", "emgSummary", "nrmSummary", "shift", "-v7.3");
fprintf("saved %s\n", fullfile(opts.InterimDir, "stage_a_segments.mat"));
end

function path = resolveParquet(path)
%RESOLVEPARQUET - Find the emergency parquet anywhere under MATLAB Drive.
if isfile(path)
    return
end
hits = dir(fullfile(string(userpath), "**", ...
    "squawk7700_trajectories.parquet"));
if isempty(hits)
    error("prepareFlightData:noParquet", ...
        "No squawk7700_trajectories.parquet under %s", string(userpath));
end
path = string(fullfile(hits(1).folder, hits(1).name));
fprintf("resolved parquet: %s\n", path);
end

function blocks = preOnsetBlocks(flights)
%PREONSETBLOCKS - The pre-onset part of every usable flight, in input order.
% The result is preallocated to the flight count and then cut to the number of
% usable flights, so the contents and the order match a growing array.
nFlights = numel(flights);
template = struct("id", "", "chan", [], "nGrid", 0, "hasGap", false);
blocks = repmat(template, 1, nFlights);
nUsed = 0;
for k = 1:nFlights
    f = flights(k);
    if ~f.ok
        continue
    end
    if f.onsetIndex > 1
        idx = 1:(f.onsetIndex - 1);
    else
        idx = 1:size(f.chan, 1);
    end
    nUsed = nUsed + 1;
    blocks(nUsed).id = f.id;
    blocks(nUsed).chan = f.chan(idx, :);
    blocks(nUsed).nGrid = numel(idx);
    blocks(nUsed).hasGap = any(isnan(blocks(nUsed).chan(:, 1)));
end
blocks = blocks(1:nUsed);
end

function tbl = shiftTable(blocksA, labelA, segmentsB, labelB)
tbl = table();
tbl = [tbl; describeBlocks(blocksA, labelA)];
tbl = [tbl; describeBlocks(segmentsB, labelB)];
end

function row = describeBlocks(blocks, label)
n = numel(blocks);
nGrid = zeros(n, 1);
gs = nan(n, 1);
vr = nan(n, 1);
alt = nan(n, 1);
gappy = false(n, 1);
for k = 1:n
    c = blocks(k).chan;
    nGrid(k) = size(c, 1);
    gs(k) = median(c(:, 1), "omitnan");
    vr(k) = median(abs(c(:, 2)), "omitnan");
    alt(k) = median(c(:, 4), "omitnan");
    gappy(k) = any(isnan(c(:, 1)));
end
row = table(string(label), n, median(nGrid), prctile(nGrid, 90), ...
    median(gs, "omitnan"), median(vr, "omitnan"), median(alt, "omitnan"), ...
    mean(gappy), VariableNames=["source", "n", "median_points", ...
    "p90_points", "median_groundspeed_mps", "median_abs_vertrate_mps", ...
    "median_altitude_m", "fraction_with_gap"]);
end