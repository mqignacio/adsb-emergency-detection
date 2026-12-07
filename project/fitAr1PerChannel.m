function [a, b] = fitAr1PerChannel(X)
%FITAR1PERCHANNEL - Least-squares first-order autoregression per channel.
%   [A, B] = FITAR1PERCHANNEL(X) fits x(t) = a*x(t-1) + b + e(t) on each
%   column of X by least squares and returns the coefficients as columns.
%   A channel with fewer than two finite pairs returns NaN for both, so a
%   degenerate channel is visible instead of silently fitted.
%
%   See also AR1INNOVATIONS, TIMEARMSCORES.

arguments
    X (:, :) double
end

nChan = size(X, 2);
a = nan(nChan, 1);
b = nan(nChan, 1);
for c = 1:nChan
    y = X(:, c);
    prev = y(1:end - 1);
    nxt = y(2:end);
    ok = isfinite(prev) & isfinite(nxt);
    if sum(ok) < 2
        continue
    end
    % A constant channel makes the design rank deficient. The exact fit for
    % constant past values is a = 1 with the intercept carrying the shift, so
    % it is computed directly and the warning is never raised.
    if max(prev(ok)) - min(prev(ok)) == 0
        a(c) = 1;
        b(c) = mean(nxt(ok)) - mean(prev(ok));
        continue
    end
    coef = [prev(ok), ones(sum(ok), 1)] \ nxt(ok);
    a(c) = coef(1);
    b(c) = coef(2);
end
end