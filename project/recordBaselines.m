function B = recordBaselines(W, L)
%RECORDBASELINES - Median innovation level of each record before its change.
%   B = RECORDBASELINES(W, L) returns a struct array with one entry per
%   record, holding the identifier and the median innovation level per
%   channel over that record's pre-change windows, which are the windows
%   whose label is zero.
%
%   For an emergency flight those are the pre-onset windows. For a normal
%   segment every window is label zero, so its baseline is its own median.
%
%   See also BASELINESCORES, EVALUATETIMEDOMAINDETECTORS.

arguments
    W struct
    L double
end

ids = string({W.id})';
labels = [W.label]';
u = unique(ids);
B = struct("id", {}, "level", {});
for k = 1:numel(u)
    idx = ids == u(k) & labels == 0;
    if ~any(idx)
        continue
    end
    v = L(idx, :);
    level = nan(1, size(L, 2));
    for c = 1:size(L, 2)
        col = v(:, c);
        col = col(isfinite(col));
        if ~isempty(col)
            level(c) = median(col);
        end
    end
    B(end + 1) = struct("id", u(k), "level", level);
end
end