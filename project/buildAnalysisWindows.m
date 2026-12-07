function [W, assignment, summary] = buildAnalysisWindows(opts)
%BUILDANALYSISWINDOWS - Build the analysis windows and the flight-level split.
%   BUILDANALYSISWINDOWS() reads the prepared segments, cuts both sources into fixed
%   windows, assigns each record to train, validation, or test, and writes
%   the window manifest and the assignment. The window data itself goes to
%   the ignored interim folder because it is large.
%
%   Both arms read the same manifest and the same window data, so neither
%   arm can choose its own windows or its own split.
%
%   See also BUILDWINDOWS, SPLITWINDOWS, PREPAREFLIGHTDATA.

arguments
    opts.StageAMat (1, 1) string = ...
        "data/interim/project/stage_a/stage_a_segments.mat"
    opts.OutDir (1, 1) string = "results/project/stage_b"
    opts.InterimDir (1, 1) string = "data/interim/project/stage_b"
    opts.WindowLength (1, 1) double = 120
    opts.Stride (1, 1) double = 30
    opts.Seed (1, 1) double = 20261129
end

if ~isfile(opts.StageAMat)
    error("buildAnalysisWindows:noInput", ...
        "Prepared data not found: %s", opts.StageAMat);
end
if ~isfolder(opts.OutDir)
    mkdir(opts.OutDir);
end
if ~isfolder(opts.InterimDir)
    mkdir(opts.InterimDir);
end

S = load(opts.StageAMat, "emg", "nrm");
records = collectRecords(S.emg, S.nrm);
fprintf("records %d\n", numel(records));

W = buildWindows(records, WindowLength=opts.WindowLength, ...
    Stride=opts.Stride);
fprintf("windows %d\n", numel(W));

[W, assignment] = splitWindows(W, Seed=opts.Seed);

manifest = table(string({W.id})', string({W.source})', string({W.kind})', ...
    [W.label]', [W.startIndex]', [W.onsetOffset]', string({W.split})', ...
    VariableNames=["id", "source", "kind", "label", "startIndex", ...
    "onsetOffset", "split"]);
writetable(manifest, fullfile(opts.OutDir, "windows_manifest.csv"));
writetable(assignment, fullfile(opts.OutDir, "split_assignment.csv"));

summary = groupsummary(manifest, ["kind", "split", "label"]);
writetable(summary, fullfile(opts.OutDir, "window_counts.csv"));
disp(summary);

save(fullfile(opts.InterimDir, "windows.mat"), "W", "assignment", ...
    "manifest", "-v7.3");
fprintf("saved %s\n", fullfile(opts.InterimDir, "windows.mat"));
end

function records = collectRecords(emg, nrm)
records = struct([]);
for k = 1:numel(emg)
    if ~emg(k).ok
        continue
    end
    r = struct();
    r.id = emg(k).id;
    r.source = "emergency";
    r.kind = "emergency";
    r.chan = emg(k).chan;
    r.onsetIndex = emg(k).onsetIndex;
    records = appendRecord(records, r);
end
for k = 1:numel(nrm)
    r = struct();
    r.id = nrm(k).id;
    r.source = nrm(k).source;
    r.kind = "normal";
    r.chan = nrm(k).chan;
    r.onsetIndex = 0;
    records = appendRecord(records, r);
end
end

function records = appendRecord(records, r)
if isempty(records)
    records = r;
else
    records(end + 1) = r;
end
end