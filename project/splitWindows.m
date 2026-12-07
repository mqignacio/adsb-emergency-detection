function [W, assignment] = splitWindows(W, opts)
%SPLITWINDOWS - Assign every record to train, validation, or test.
%   [W, ASSIGNMENT] = SPLITWINDOWS(W) assigns each record identifier to one
%   split, so no window from a record can appear in two splits. The split is
%   stratified by source and kind, which keeps normal and emergency records
%   in the same proportion across splits.
%
%   ASSIGNMENT is a table with one row per record holding its split, which
%   makes the split auditable without rebuilding the windows.
%
%   The seed is fixed so the assignment is reproducible. See BUILDANALYSISWINDOWS.

arguments
    W struct
    opts.Seed (1, 1) double = 20261129
    opts.TrainFraction (1, 1) double = 0.6
    opts.ValidationFraction (1, 1) double = 0.2
end

rng(opts.Seed, "twister");

ids = string({W.id})';
sources = string({W.source})';
kinds = string({W.kind})';
[uniqueIds, firstAt] = unique(ids, "first");
idSource = sources(firstAt);
idKind = kinds(firstAt);

strata = idSource + "|" + idKind;
part = strings(numel(uniqueIds), 1);

groups = unique(strata);
for g = 1:numel(groups)
    idx = find(strata == groups(g));
    idx = idx(randperm(numel(idx)));
    n = numel(idx);
    nTrain = round(opts.TrainFraction * n);
    nVal = round(opts.ValidationFraction * n);
    part(idx(1:nTrain)) = "train";
    part(idx(nTrain + 1:nTrain + nVal)) = "validation";
    part(idx(nTrain + nVal + 1:end)) = "test";
end

assignment = table(uniqueIds, idSource, idKind, part, ...
    VariableNames=["id", "source", "kind", "split"]);

[found, where] = ismember(ids, uniqueIds);
if ~all(found)
    error("splitWindows:unassigned", ...
        "Some windows have no record assignment.");
end
% The field must exist on every element before any element is set.
[W.split] = deal("");
for k = 1:numel(W)
    W(k).split = part(where(k));
end
end