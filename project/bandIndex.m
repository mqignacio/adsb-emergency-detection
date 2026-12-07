function sel = bandIndex(f, band, isLastBand)
%BANDINDEX - Which frequency bins belong to one band.
%   SEL = BANDINDEX(F, BAND, ISLASTBAND) returns a logical vector the same
%   size as F. A bin belongs to the band when its center is at or above the
%   lower edge and below the upper edge. The last band also takes the
%   Nyquist bin, so the bands partition the one-sided spectrum with no gap
%   and no overlap.
%
%   One boundary rule lives here, so the band-power baseline and the STFT
%   features cannot disagree about which bin owns an edge.
%
%   See also FREQUENCYBANDS, BANDPOWER, STFTFEATURES.

arguments
    f double
    band (1, 2) double
    isLastBand (1, 1) logical
end

if isLastBand
    sel = f >= band(1) & f <= band(2);
else
    sel = f >= band(1) & f < band(2);
end
end