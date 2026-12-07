function P = bandPower(X, opts)
%BANDPOWER - Power of each channel in each of the three project bands.
%   P = BANDPOWER(X) returns a 4-by-3 matrix for a 120-by-4 window. Row c is
%   channel c and column b is the power in band b, in the squared units of
%   the channel.
%
%   The estimate is the Hann-windowed periodogram at the window length, so
%   the resolution is 0.1/120 Hz, about 0.00083 Hz. The window is periodic,
%   which makes a tone that sits on a bin center occupy exactly three bins,
%   so the ratio between two tones is recovered to machine precision. The
%   power of a band is the sum of its bins. The one-sided spectrum has 61
%   bins, and the three bands take 2, 4 and 55 of them, so every bin belongs
%   to exactly one band.
%
%   A channel with a nonfinite sample returns NaN in all three bands. A
%   window that touches a gap is therefore visible as a missing value, not
%   as a number built from an invented sample.
%
%   Example:
%       t = (0:119)' * 10;
%       X = repmat(sin(2*pi*0.02*t), 1, 4);
%       P = bandPower(X);
%       P(1, 3)                       % almost all power in band 3
%
%   See also FREQUENCYBANDS, BANDINDEX, WINDOWBANDPOWER.

arguments
    X double
    opts.SampleRate (1, 1) double = 0.1
    opts.Bands (:, 2) double = frequencyBands()
end

nChan = size(X, 2);
nBand = size(opts.Bands, 1);
P = nan(nChan, nBand);
win = hann(size(X, 1), "periodic");
df = opts.SampleRate / size(X, 1);

for c = 1:nChan
    x = X(:, c);
    if any(~isfinite(x))
        continue
    end
    [pxx, f] = periodogram(x, win, size(X, 1), opts.SampleRate);
    for b = 1:nBand
        sel = bandIndex(f, opts.Bands(b, :), b == nBand);
        P(c, b) = sum(pxx(sel)) * df;
    end
end
end