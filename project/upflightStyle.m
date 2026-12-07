function S = upflightStyle()
%UPFLIGHTSTYLE - Figure style for the project, taken from the upflight brand.
%   S = UPFLIGHTSTYLE() returns the brand tokens as RGB triplets, the
%   resolved font names, and two helpers: S.apply styles an axes and
%   S.export writes a figure to a vector PDF or a 300-dpi PNG preview.
%
%   Paper-figure rules this function enforces: every in-figure text element
%   is at least 8 pt at final placement, and every export carries the
%   CC BY 4.0 license mark in license gray at the bottom right.
%
%   The brand fixes four rules that this function exists to enforce. The
%   canvas is white. Raw-sequence detectors (AR(1), state space, the LSTM
%   autoencoder) lead with Radar Navy and spectral detectors (band power,
%   STFT) with Steel Blue, so the two input groups stay visually distinct.
%   UP Maroon appears only where a detector raises a flag. Every figure
%   takes its colours from here, so a colour cannot drift into a plot by
%   hand.
%
%   Fonts follow the brand stack in order and fall back to a named stand-in,
%   because Optima and Source Sans 3 are usually absent on MATLAB Online.
%   S.fonts records both the request and the result, and the caller prints
%   them, which is the documented fallback the brand's QC gate asks for.
%
%   See also GENERATEEVALUATIONFIGURES.

S = struct();
S.colors = struct( ...
    "background", hex2rgb("FFFFFF"), ...
    "surface", hex2rgb("F2F6FA"), ...
    "ink", hex2rgb("1B2836"), ...
    "muted", hex2rgb("52657A"), ...
    "hairline", hex2rgb("D5DFE8"), ...
    "navy", hex2rgb("1F3A5F"), ...
    "steel", hex2rgb("4A7BA6"), ...
    "maroon", hex2rgb("78223C"), ...
    "forest", hex2rgb("235641"), ...
    "gold", hex2rgb("E9B34C"), ...
    "lightSteel", hex2rgb("8BADCB"), ...
    "orange", hex2rgb("F08634"), ...
    "slate", hex2rgb("395A57"), ...
    "licenseGray", hex2rgb("999999"));
% Raw-sequence detectors (AR(1), state space, LSTM autoencoder) share Radar
% Navy; spectral detectors (band power, STFT) share Steel Blue. Marker and
% line style always distinguish the arms beyond colour.
S.arm = struct("time", S.colors.navy, "frequency", S.colors.steel, ...
    "raw", S.colors.navy);
S.fonts = resolveFonts();
% Text floors for paper figures: every element at least 8 pt at final
% placement. MATLAB print -dpdf writes integer Tf sizes in a 0.72-scaled
% text space, so an 8 pt font lands at 7.92 pt; sizes here are chosen so
% every effective placed size is 8.64 pt or more (8.7/0.72 rounds to 12).
S.fontSize = 8.7;
S.titleSize = 9.6;
S.labelSize = 8.7;
S.legendSize = 8.7;
S.lineWidth = 1.1;
S.hairWidth = 0.6;
S.markerSize = 4;
S.apply = @applyAxes;
S.export = @exportFigure;
end

function rgb = hex2rgb(hex)
%HEX2RGB - Three channel colour from a six digit hex string.
rgb = reshape(sscanf(hex, "%2x", 3), 1, 3) / 255;
end

function f = resolveFonts()
%RESOLVEFONTS - The first available font of each brand stack.
avail = string(listfonts);
f = struct();
f.requestedBody = "Source Sans 3";
f.requestedDisplay = "Optima";
f.body = firstAvailable(avail, ...
    ["Source Sans 3", "Source Sans Pro", "Segoe UI", "Arial", ...
    "Helvetica", "DejaVu Sans"]);
f.display = firstAvailable(avail, ...
    ["Optima", "Marcellus", "Candara", "Arial", "Helvetica", ...
    "DejaVu Sans"]);
end

function name = firstAvailable(avail, wanted)
%FIRSTAVAILABLE - The first name in WANTED that the system reports.
name = wanted(end);
for k = 1:numel(wanted)
    if any(strcmpi(avail, wanted(k)))
        name = wanted(k);
        return
    end
end
end

function applyAxes(ax, S)
%APPLYAXES - Hairline spines, white canvas, small labels, dashed grid.
ax.Color = S.colors.background;
ax.XColor = S.colors.muted;
ax.YColor = S.colors.muted;
ax.GridColor = S.colors.hairline;
ax.GridAlpha = 1;
ax.GridLineStyle = "-";
ax.Box = "off";
ax.FontName = S.fonts.body;
ax.FontSize = S.fontSize;
ax.TickDir = "out";
ax.TickLength = [0.008 0.008];
ax.Layer = "bottom";
ax.Title.FontName = S.fonts.display;
ax.Title.FontWeight = "bold";
ax.Title.Color = S.colors.ink;
ax.XLabel.Color = S.colors.ink;
ax.YLabel.Color = S.colors.ink;
ax.LabelFontSizeMultiplier = 1.05;
grid(ax, "on");
end

function exportFigure(fig, path, S)
%EXPORTFIGURE - Write one figure to a vector PDF or a PNG preview.
%   A .pdf path is the paper deliverable: print renders the whole figure
%   canvas at its on-screen size, so the natural PDF size equals the size
%   used at the final LaTeX placement and no text is scaled. A .png path is
%   a 300-dpi preview for the pixel gates and visual checks.
fig.Color = S.colors.background;
fig.InvertHardcopy = "off";
addLicenseMark(fig, S);
drawnow;
[~, ~, ext] = fileparts(path);
if ext == ".pdf"
    fig.Units = "inches";
    sizeIn = fig.Position(3:4);
    fig.PaperUnits = "inches";
    fig.PaperSize = sizeIn;
    fig.PaperPosition = [0 0 sizeIn(1) sizeIn(2)];
    try
        print(fig, path, "-dpdf");
    catch
        exportgraphics(fig, path, ContentType="vector");
    end
    info = dir(path);
    if isempty(info) || info.bytes == 0
        % A silent zero-byte print output is a failed export, not a small
        % one. Retry through the vector exporter so the failure is loud.
        exportgraphics(fig, path, ContentType="vector");
    end
else
    try
        exportgraphics(fig, path, Resolution=300, BackgroundColor="white");
    catch
        print(fig, path, "-dpng", "-r300");
    end
end
end

function addLicenseMark(fig, S)
%ADDLICENSEMARK - CC BY 4.0 in license gray at the bottom right.
%   The paper-figure version rules require the license mark on every figure
%   the author owns: gray #999999, at least 8 pt, bottom right. findall is
%   required because annotations live in a hidden container that findobj
%   does not search; the tag guard keeps repeat exports from stacking a
%   second copy.
if ~isempty(findall(fig, "Tag", "licenseMark"))
    return
end
annotation(fig, "textbox", [0.70 0.004 0.29 0.06], ...
    String="CC BY 4.0", FontSize=8.7, FontName=S.fonts.body, ...
    Color=S.colors.licenseGray, EdgeColor="none", Tag="licenseMark", ...
    VerticalAlignment="bottom", HorizontalAlignment="right");
end
