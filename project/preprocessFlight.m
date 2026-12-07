function out = preprocessFlight(t, X, opts)
%PREPROCESSFLIGHT - Clean one flight record and resample it to a fixed grid.
%   OUT = PREPROCESSFLIGHT(T, X) takes a time vector T in seconds and a
%   matrix X with one row per sample and four columns in this canonical
%   order: groundspeed (m/s), vertical rate (m/s), track (deg), altitude
%   (m). The function sorts by time, drops missing and physically
%   impossible rows, removes repeated timestamps, unwraps the track angle,
%   and resamples every channel onto a uniform grid. A gap longer than
%   MaxGapSeconds is left as NaN instead of being bridged.
%
%   OUT.tGrid is the grid in seconds from the first sample, OUT.chan the
%   resampled channels, and OUT.onsetIndex the first grid index at or after
%   the onset time, or 0 when the record carries no onset.
%
%   Name-value options:
%     GridSeconds   grid step in seconds, default 10
%     MaxGapSeconds longest gap bridged by interpolation, default 120
%     OnsetTime     onset time in seconds, NaN when absent, default NaN
%     MinGridPoints shortest usable grid, default 60
%
%   See also PREPROCESSFLIGHTTEST, DATA_SCHEMA.

arguments
    t (:, 1) double
    X (:, 4) double
    opts.GridSeconds (1, 1) double = 10
    opts.MaxGapSeconds (1, 1) double = 120
    opts.OnsetTime (1, 1) double = NaN
    opts.MinGridPoints (1, 1) double = 60
end

% Physical bounds used to reject corrupt rows. They are deliberately wide:
% 400 m/s is about 777 kt ground speed, 50 m/s is about 9840 ft/min, and
% 16000 m is about 52,500 ft. Real airliners stay well inside them.
GS_MIN = 0;
GS_MAX = 400;
VR_MIN = -50;
VR_MAX = 50;
ALT_MIN = -500;
ALT_MAX = 16000;

out = struct("ok", false, "reason", "unset", "tGrid", zeros(0, 1), ...
    "chan", zeros(0, 4), "onsetIndex", 0, "onsetTime", opts.OnsetTime, ...
    "nRaw", numel(t), "nMissing", 0, "nOutOfBounds", 0, "nDuplicate", 0, ...
    "nPieces", 0, "nGapPoints", 0, "nGrid", 0, "spanSeconds", 0);

if numel(t) ~= size(X, 1)
    out.reason = "lengthMismatch";
    return
end
if numel(t) < 2
    out.reason = "tooFewRows";
    return
end

[t, order] = sort(t);
X = X(order, :);

finiteRow = all(isfinite(X), 2);
inBounds = X(:, 1) >= GS_MIN & X(:, 1) <= GS_MAX ...
    & X(:, 2) >= VR_MIN & X(:, 2) <= VR_MAX ...
    & X(:, 4) >= ALT_MIN & X(:, 4) <= ALT_MAX;
out.nMissing = sum(~finiteRow);
out.nOutOfBounds = sum(finiteRow & ~inBounds);
usable = finiteRow & inBounds;

t = t(usable);
X = X(usable, :);
if numel(t) < 2
    out.reason = "noUsableRows";
    return
end

keep = [true; diff(t) > 0];
out.nDuplicate = sum(~keep);
t = t(keep);
X = X(keep, :);
X(:, 3) = rad2deg(unwrap(deg2rad(X(:, 3))));

out.spanSeconds = t(end) - t(1);
nStep = floor(out.spanSeconds / opts.GridSeconds);
if nStep + 1 < opts.MinGridPoints
    out.reason = "tooShort";
    return
end

out.tGrid = (0:nStep)' * opts.GridSeconds;
tAbs = t(1) + out.tGrid;
out.chan = nan(nStep + 1, 4);

pieceStart = [1; find(diff(t) > opts.MaxGapSeconds) + 1];
pieceStop = [pieceStart(2:end) - 1; numel(t)];
out.nPieces = numel(pieceStart);
for k = 1:numel(pieceStart)
    a = pieceStart(k);
    b = pieceStop(k);
    if b - a + 1 < 2
        continue
    end
    inPiece = tAbs >= t(a) & tAbs <= t(b);
    piece = interp1(t(a:b), X(a:b, :), tAbs(inPiece), "linear");
    out.chan(inPiece, :) = piece;
end

out.nGapPoints = sum(any(isnan(out.chan), 2));
if isfinite(opts.OnsetTime)
    idx = find(tAbs >= opts.OnsetTime, 1);
    if ~isempty(idx)
        out.onsetIndex = idx;
    end
end
out.nGrid = numel(out.tGrid);
out.ok = true;
out.reason = "ok";
end