function c = advanceCursor(cursor, nSamples, opts)
%ADVANCECURSOR - Move the replay position and report when it reaches the end.
%   C = ADVANCECURSOR(CURSOR, NSAMPLES) moves one sample forward. The
%   position stops at the last sample and never wraps, so a replay that is
%   left playing stops at the end of the record instead of looping.
%
%   C.ATEND is true once the position is on the last sample, which is what
%   the app uses to stop its timer.
%
%   See also REPLAYFRAME, FLIGHTREPLAYAPP.

arguments
    cursor (1, 1) double
    nSamples (1, 1) double
    opts.Step (1, 1) double = 1
    opts.Reset (1, 1) logical = false
end

if opts.Reset
    index = 1;
else
    index = min(nSamples, cursor + opts.Step);
end
c = struct("index", index, "atEnd", index >= nSamples);
end