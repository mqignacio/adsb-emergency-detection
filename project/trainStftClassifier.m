function M = trainStftClassifier(W, F, opts)
%TRAINSTFTCLASSIFIER - Logistic classifier on within-emergency labels.
%   M = TRAINSTFTCLASSIFIER(W, F) trains a ridge-regularised logistic
%   classifier on the STFT features F of the emergency training flights
%   only. The label is the window's own label: zero before the onset, one
%   after it.
%
%   The classifier is deliberately not trained on emergency-versus-normal
%   labels. Emergency flights are 2019 and worldwide while normal flights
%   are 2023 and European, so an emergency-versus-normal classifier can learn
%   the source of the data instead of the emergency. Normal windows are
%   therefore used only as a transfer test, never as training data.
%
%   The regularisation strength is chosen by one holdout split inside the
%   training flights, by record, so no validation or test flight takes part.
%   The features are standardised with the mean and deviation of the
%   training windows, and those values travel with the model.
%
%   See also STFTFEATURES, WINDOWSTFTFEATURES, EVALUATESPECTRALANDSEQUENCEDETECTORS.

arguments
    W struct
    F double
    opts.Seed (1, 1) double = 20261129
    opts.Lambdas (1, :) double = [1e-4 1e-3 1e-2]
    opts.InnerHoldoutFraction (1, 1) double = 0.25
end

ids = string({W.id})';
kinds = string({W.kind})';
splits = string({W.split})';
labels = [W.label]';

trainSel = kinds == "emergency" & splits == "train" & isfinite(labels);
if any(~isfinite(F(trainSel, :)), "all")
    error("trainStftClassifier:missingFeatures", ...
        "%d training windows carry a nonfinite feature.", ...
        sum(any(~isfinite(F(trainSel, :)), 2)));
end

mu = mean(F(trainSel, :), 1);
sd = std(F(trainSel, :), 0, 1);
sd(sd == 0) = 1;
Z = (F - mu) ./ sd;

y = labels(trainSel);
Ztr = Z(trainSel, :);
idsTr = ids(trainSel);

rng(opts.Seed, "twister");
flightIds = unique(idsTr);
order = flightIds(randperm(numel(flightIds)));
nHold = max(1, round(opts.InnerHoldoutFraction * numel(order)));
holdIds = order(1:nHold);
innerTest = ismember(idsTr, holdIds);
innerTrain = ~innerTest;

bestLambda = opts.Lambdas(1);
bestAccuracy = -Inf;
for lambda = opts.Lambdas
    mdl = fitStftModel(Ztr(innerTrain, :), y(innerTrain), lambda);
    acc = mean(predictLabels(mdl, Ztr(innerTest, :)) == y(innerTest));
    fprintf("  lambda %g: inner accuracy %.4f\n", lambda, acc);
    if acc > bestAccuracy
        bestAccuracy = acc;
        bestLambda = lambda;
    end
end

M = struct();
M.model = fitStftModel(Ztr, y, bestLambda);
M.mu = mu;
M.sd = sd;
M.lambda = bestLambda;
M.innerAccuracy = bestAccuracy;
M.innerHoldoutFlights = numel(holdIds);
M.trainWindows = sum(trainSel);
M.trainFlights = numel(flightIds);
M.features = size(F, 2);
M.seed = opts.Seed;
fprintf("classifier: lambda %g, inner accuracy %.4f on %d flights\n", ...
    M.lambda, M.innerAccuracy, M.innerHoldoutFlights);
end

function mdl = fitStftModel(Z, y, lambda)
%FITSTFTMODEL - One ridge logistic fit.
mdl = fitclinear(Z, y, Learner="logistic", Regularization="ridge", ...
    Lambda=lambda, Solver="lbfgs");
end

function yhat = predictLabels(mdl, Z)
%PREDICTLABELS - Predicted class label as a double vector.
[label, ~] = predict(mdl, Z);
yhat = double(label);
end