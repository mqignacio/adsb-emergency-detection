function e = kalmanInnovations(y, model)
%KALMANINNOVATIONS - Innovations of a state-space model in innovations form.
%   E = KALMANINNOVATIONS(Y, MODEL) runs the steady-state Kalman recursion
%       x(t+1) = A*x(t) + K*e(t)
%       e(t)   = y(t) - C*x(t)
%   and returns one innovation per sample of Y. The model is the struct
%   returned by the fitter, holding A, C, and K, so the recursion is
%   explicit here instead of hidden in a toolbox call. KALMAN is absent on
%   the target release, which is why this is written out.
%
%   See also FITRECORDMODELS, TIMEARMSCORES.

arguments
    y (:, 1) double
    model struct
end

A = model.A;
C = model.C;
K = model.K;
nState = size(A, 1);

e = nan(size(y));
x = zeros(nState, 1);
for t = 1:numel(y)
    yhat = C * x;
    e(t) = y(t) - yhat(1);
    if isfinite(e(t))
        x = A * x + K * e(t);
    else
        x = A * x;
    end
end
end