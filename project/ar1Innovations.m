function e = ar1Innovations(y, a, b)
%AR1INNOVATIONS - One-step prediction errors of a fitted first-order model.
%   E = AR1INNOVATIONS(Y, A, B) returns y(t) - (a*y(t-1) + b) for t from 2
%   to the end, so E has one fewer sample than Y.
%
%   See also FITAR1PERCHANNEL.

arguments
    y (:, 1) double
    a (1, 1) double
    b (1, 1) double
end

e = y(2:end) - (a * y(1:end - 1) + b);
end