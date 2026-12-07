function B = frequencyBands()
%FREQUENCYBANDS - The three fixed frequency bands of the project, in Hz.
%   B = FREQUENCYBANDS() returns a 3-by-2 matrix. Row b holds the lower and
%   upper edge of band b. The bands are fixed by the task file and are used
%   by every frequency-domain method, so no method chooses its own.
%
%   With a 10 s grid the sampling rate is 0.1 Hz and Nyquist is 0.05 Hz. A
%   120-sample window resolves about 0.00083 Hz, so the first two bands are
%   narrow and the third covers most of the spectrum.
%
%   See also BANDPOWER, BANDINDEX, STFTFEATURES.

B = [0 0.001; 0.001 0.005; 0.005 0.05];
end