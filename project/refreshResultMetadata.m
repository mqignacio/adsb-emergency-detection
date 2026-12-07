function T = refreshResultMetadata(opts)
%REFRESHRESULTMETADATA - Apply approved metadata text edits to the spectral and sequence tables.
%   T = REFRESHRESULTMETADATA() rewrites the emergency_period and note text
%   columns of results/project/stage_d/frequency_arm_results.csv and
%   operating_points.csv with the approved replacements from
%   RESULTMETADATAMAP, then proves that every numeric cell read back equals
%   the cell read first. No detector score, threshold, split, or model is
%   recomputed, and the score CSV files are never written.
%
%   The returned table has one row per file with the replaced cell counts
%   and the numeric verification result. The run errors out if any numeric
%   column drifts, so a failed metadata pass cannot silently rewrite a
%   result value.
%
%   See also RESULTMETADATAMAP, EVALUATESPECTRALANDSEQUENCEDETECTORS.

arguments
    opts.StageDDir (1, 1) string = "results/project/stage_d"
end

[periodMap, noteMap] = resultMetadataMap();
names = ["frequency_arm_results.csv"; "operating_points.csv"];
file = strings(numel(names), 1);
periodCells = zeros(numel(names), 1);
noteCells = zeros(numel(names), 1);
numericUnchanged = false(numel(names), 1);

for k = 1:numel(names)
    f = fullfile(opts.StageDDir, names(k));
    if ~isfile(f)
        error("refreshResultMetadata:noFile", "Not found: %s", f);
    end
    T = readtable(f, TextType="string");
    before = numericSnapshot(T);
    [T, periodCells(k)] = replaceMappedText(T, "emergency_period", ...
        periodMap);
    [T, noteCells(k)] = replaceMappedText(T, "note", noteMap);
    writetable(T, f);
    after = numericSnapshot(readtable(f, TextType="string"));
    numericUnchanged(k) = isequal(before, after);
    file(k) = names(k);
    fprintf("refreshed %s: %d period cells, %d note cells, numerics equal %d\n", ...
        names(k), periodCells(k), noteCells(k), numericUnchanged(k));
end

if ~all(numericUnchanged)
    error("refreshResultMetadata:numericDrift", ...
        "A numeric column changed while rewriting metadata; refusing the result.");
end

T = table(file, periodCells, noteCells, numericUnchanged, ...
    VariableNames=["file", "period_cells_replaced", ...
    "note_cells_replaced", "numeric_columns_unchanged"]);
end

function v = numericSnapshot(T)
%NUMERICSNAPSHOT - All numeric columns of a table as one column vector.
vars = T.Properties.VariableNames;
parts = cell(1, numel(vars));
for j = 1:numel(vars)
    if isnumeric(T.(vars{j}))
        parts{j} = reshape(double(T.(vars{j})), [], 1);
    else
        parts{j} = zeros(0, 1);
    end
end
v = vertcat(parts{:});
end

function [T, nChanged] = replaceMappedText(T, colName, map)
%REPLACEMAPPEDTEXT - Replace exact approved old values in one text column.
if ~any(T.Properties.VariableNames == colName)
    error("refreshResultMetadata:missingColumn", ...
        "Column %s not found in the table.", colName);
end
s = T.(colName);
updated = s;
for r = 1:size(map, 1)
    updated(updated == map(r, 1)) = map(r, 2);
end
nChanged = sum(updated ~= s);
T.(colName) = updated;
end
