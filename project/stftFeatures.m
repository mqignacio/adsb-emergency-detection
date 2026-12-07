function F = stftFeatures(X, opts)
%STFTFEATURES - Short-time Fourier features of one window.
%   F = STFTFEATURES(X) returns a 1-by-24 row for a 120-by-4 window. The
%   short-time Fourier transform is taken per channel with a 30-sample Hann
%   window, 15 samples of overlap and a 128-point transform, which gives 7
%   time frames and 65 one-sided frequency bins.
%
%   Each of the three project bands contributes two numbers per channel: the
%   mean power over its bins and frames, and the largest power in it. Both
%   are stored as base-10 logarithms. The feature order is channel-major,
%   then band, then statistic, so feature (c-1)*6 + (b-1)*2 + 1 is the mean
%   and (c-1)*6 + (b-1)*2 + 2 is the peak.
%
%   The count is kept small on purpose. A 120-sample window does not support
%   a long feature vector, and 24 features for 5,413 training windows is a
%   ratio of about 225 windows per feature.
%
%   Resolution limit, measured: a 30-sample window resolves 0.1/30 Hz, about
%   0.0033 Hz. Band 3 is therefore well resolved, band 2 sits at the limit
%   and band 1 below it. The two low-band features mostly carry window
%   leakage, which is why the band-power baseline stays the primary
%   frequency detector and this arm is the learned alternative.
%
%   A channel with a nonfinite sample returns NaN in its six features.
%
%   See also FREQUENCYBANDS, BANDINDEX, TRAINSTFTCLASSIFIER.

arguments
    X double
    opts.SampleRate (1, 1) double = 0.1
    opts.WindowLength (1, 1) double = 30
    opts.OverlapLength (1, 1) double = 15
    opts.FftLength (1, 1) double = 128
    opts.Bands (:, 2) double = frequencyBands()
end

nChan = size(X, 2);
nBand = size(opts.Bands, 1);
F = nan(1, nChan * nBand * 2);

for c = 1:nChan
    x = X(:, c);
    if any(~isfinite(x))
        continue
    end
    [s, f] = stft(x, opts.SampleRate, ...
        Window=hann(opts.WindowLength, "periodic"), ...
        OverlapLength=opts.OverlapLength, FFTLength=opts.FftLength, ...
        FrequencyRange="onesided");
    if size(s, 1) ~= numel(f)
        s = s.';
    end
    p = abs(s) .^ 2;
    for b = 1:nBand
        sel = bandIndex(f, opts.Bands(b, :), b == nBand);
        block = p(sel, :);
        j = (c - 1) * nBand * 2 + (b - 1) * 2;
        F(j + 1) = log10(mean(block, "all") + realmin);
        F(j + 2) = log10(max(block, [], "all") + realmin);
    end
end
end