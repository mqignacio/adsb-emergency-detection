function W = buildWindows(records, opts)
%BUILDWINDOWS - Cut every record into fixed-length analysis windows.
%   W = BUILDWINDOWS(RECORDS) takes a struct array with fields id, source,
%   kind, chan, and onsetIndex, and returns a struct array of windows with
%   fields id, source, kind, label, startIndex, onsetOffset, and data.
%
%   A window is used only when all of its samples are finite, so a window
%   that touches a gap is dropped rather than filled.
%
%   An emergency record is cut on a grid aligned to its onset: the first
%   post-onset window starts exactly at the onset index, later ones step by
%   Stride, and pre-onset windows step backwards from the sample before the
%   onset. No window therefore contains the onset, so no label is ambiguous.
%   The detection delay is quantised by Stride for this reason.
%
%   A record with no onset is cut on a plain grid from its first sample.
%
%   See also SPLITWINDOWS, BUILDANALYSISWINDOWS.

arguments
    records struct
    opts.WindowLength (1, 1) double = 120
    opts.Stride (1, 1) double = 30
end

L = opts.WindowLength;
W = struct([]);
for k = 1:numel(records)
    r = records(k);
    n = size(r.chan, 1);
    if n < L
        continue
    end

    if r.onsetIndex > 0
        post = (r.onsetIndex:opts.Stride:(n - L + 1))';
        pre = (r.onsetIndex - L:-opts.Stride:1)';
        starts = [pre; post];
        label = double(starts >= r.onsetIndex);
        offset = r.onsetIndex - starts;
    else
        starts = (1:opts.Stride:(n - L + 1))';
        label = zeros(numel(starts), 1);
        offset = nan(numel(starts), 1);
    end

    for j = 1:numel(starts)
        a = starts(j);
        b = a + L - 1;
        if a < 1 || b > n
            continue
        end
        block = r.chan(a:b, :);
        if any(isnan(block(:, 1)))
            continue
        end
        w = struct();
        w.id = string(r.id);
        w.source = string(r.source);
        w.kind = string(r.kind);
        w.label = label(j);
        w.startIndex = a;
        w.onsetOffset = offset(j);
        w.data = block;
        if isempty(W)
            W = w;
        else
            W(end + 1) = w;
        end
    end
end
end