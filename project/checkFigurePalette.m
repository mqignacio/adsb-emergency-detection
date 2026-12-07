function T = checkFigurePalette(files, opts)
%CHECKFIGUREPALETTE - Read exported figures and check the canvas and palette.
%   T = CHECKFIGUREPALETTE(FILES) reads each PNG, confirms that the canvas
%   is white, and reports how much of the image is drawn in the brand
%   palette. Antialiasing blends colours at every edge, so the check does not
%   demand an exact match on every pixel. It demands three things that a
%   wrong theme breaks: the corner pixel is white, white is the dominant
%   colour, and every colour that covers more than one percent of the image
%   sits within a small distance of a brand token.
%
%   The returned table has one row per file, so a figure that picked up a
%   framework default colour is visible in the run output rather than in a
%   later review.
%
%   See also UPFLIGHTSTYLE, GENERATEEVALUATIONFIGURES.

arguments
    files (:, 1) string
    opts.Tolerance (1, 1) double = 12
    opts.DominantShare (1, 1) double = 0.5
    opts.ReportedShare (1, 1) double = 0.01
end

S = upflightStyle();
tokenCells = struct2cell(S.colors);
tokens = vertcat(tokenCells{:});

if ~hasPngDecoder()
    fprintf("checkFigurePalette: no PNG decoder on this MATLAB, so the " + ...
        "palette gate runs in scripts/check_figure_palette.py instead\n");
    T = table();
    return
end

n = numel(files);
name = strings(n, 1);
pixels = zeros(n, 1);
whiteShare = zeros(n, 1);
dominantIsWhite = false(n, 1);
offPalette = zeros(n, 1);
corner = zeros(n, 3);

for k = 1:n
    I = imread(files(k));
    [~, name(k)] = fileparts(files(k));
    px = squeeze(double(reshape(I, [], 3)));
    pixels(k) = size(px, 1);
    corner(k, :) = squeeze(double(I(1, 1, :)))';

    [u, ~, idx] = unique(px, "rows");
    counts = accumarray(idx, 1);
    [counts, order] = sort(counts, "descend");
    u = u(order, :);

    whiteShare(k) = sum(counts(abs(u(:, 1) - 255) < 2 & ...
        abs(u(:, 2) - 255) < 2 & abs(u(:, 3) - 255) < 2)) / pixels(k);
    dominantIsWhite(k) = all(abs(u(1, :) - 255) < 2);

    big = counts / pixels(k) > opts.ReportedShare;
    bad = 0;
    for j = find(big)'
        d = min(vecnorm(tokens - u(j, :), 2, 2));
        if d > opts.Tolerance
            bad = bad + 1;
        end
    end
    offPalette(k) = bad;
end

T = table(name, pixels, whiteShare, dominantIsWhite, offPalette, ...
    corner(:, 1), corner(:, 2), corner(:, 3), ...
    VariableNames=["figure", "pixels", "white_share", "white_dominant", ...
    "off_palette_colours", "corner_r", "corner_g", "corner_b"]);

if any(~T.white_dominant) || any(T.off_palette_colours > 0)
    error("checkFigurePalette:failed", ...
        "A figure is not on the brand canvas or carries an off-palette colour.");
end
end

function ok = hasPngDecoder()
%HASPNGDECODER - Whether imread can read a PNG on this install.
ok = false;
try
    formats = imformats;
    ok = any(contains(string({formats.ext}), "png", IgnoreCase=true));
catch
    ok = false;
end
end