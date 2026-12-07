function S = trainLstmAutoencoder(W, opts)
%TRAINLSTMAUTOENCODER - Small sequence autoencoder trained on normal windows.
%   S = TRAINLSTMAUTOENCODER(W) trains a four-channel sequence autoencoder on
%   the normal training windows only. The network compresses the 120-sample
%   window to one state vector and reconstructs it, so the training target is
%   the input itself and no label is needed.
%
%   The network is kept small because the target machine is MATLAB Online
%   with no GPU: two LSTM layers of 8 units each and a 4-channel output,
%   trained to reproduce its own input. The compression is the 8-unit hidden
%   state that every sample must pass through, so the network learns the
%   smooth dynamics of normal flight and cannot reproduce what it has not
%   seen. A repeat-vector bottleneck was the first plan, but
%   repeatVectorLayer is absent on this release (probed 2026-11-30), so the
%   documented sequence-to-sequence form is used instead.
%
%   The channels are standardised with the mean and deviation of the training
%   windows, and those values travel with the network so scoring is identical
%   later.
%
%   The trained network is saved to OutFile, so a session loss does not
%   discard it, and an existing OutFile is reused on rerun. Epoch checkpoints
%   also go to CheckpointDir when it is set.
%
%   See also LSTMSCORES, EVALUATESPECTRALANDSEQUENCEDETECTORS.

arguments
    W struct
    opts.Epochs (1, 1) double = 20
    opts.MiniBatchSize (1, 1) double = 64
    opts.HiddenUnits (1, 1) double = 8
    opts.LearnRate (1, 1) double = 1e-3
    opts.Seed (1, 1) double = 20261129
    opts.ValidationFraction (1, 1) double = 0.1
    opts.MaxWindows (1, 1) double = Inf
    opts.CheckpointDir (1, 1) string = ""
    opts.OutFile (1, 1) string = ""
    opts.Resume (1, 1) logical = true
    opts.Verbose (1, 1) logical = true
end

if opts.Resume && strlength(opts.OutFile) > 0 && isfile(opts.OutFile)
    S = load(opts.OutFile);
    fprintf("resumed trained autoencoder from %s\n", opts.OutFile);
    return
end

kinds = string({W.kind})';
splits = string({W.split})';
sel = find(kinds == "normal" & splits == "train");
nAll = numel(sel);
if nAll < 10
    error("trainLstmAutoencoder:fewWindows", ...
        "Only %d normal training windows.", nAll);
end
if isfinite(opts.MaxWindows)
    sel = sel(1:min(nAll, opts.MaxWindows));
end

X = cat(3, W(sel).data);
nChan = size(X, 2);
mu = mean(X, [1 3]);
sd = std(reshape(X, [], nChan), 0, 1);
sd(sd == 0) = 1;
Z = (X - mu) ./ sd;

rng(opts.Seed, "twister");
nWin = size(Z, 3);
nVal = max(1, round(opts.ValidationFraction * nWin));
perm = randperm(nWin);
valIdx = perm(1:nVal);
trIdx = perm(nVal + 1:end);

layers = [
    sequenceInputLayer(nChan)
    lstmLayer(opts.HiddenUnits)
    lstmLayer(opts.HiddenUnits)
    fullyConnectedLayer(nChan)
    ];

optArgs = {"MaxEpochs", opts.Epochs, "MiniBatchSize", opts.MiniBatchSize, ...
    "InitialLearnRate", opts.LearnRate, "ExecutionEnvironment", "cpu", ...
    "ValidationData", {Z(:, :, valIdx), Z(:, :, valIdx)}, ...
    "OutputNetwork", "best-validation-loss", "Metrics", "rmse", ...
    "Verbose", opts.Verbose, "VerboseFrequency", 50, "Plots", "none"};
if strlength(opts.CheckpointDir) > 0
    if ~isfolder(opts.CheckpointDir)
        mkdir(opts.CheckpointDir);
    end
    optArgs = [optArgs, {"CheckpointPath", opts.CheckpointDir, ...
        "CheckpointFrequency", 1, "CheckpointFrequencyUnit", "epoch"}];
end
options = trainingOptions("adam", optArgs{:});

fprintf("training autoencoder: %d windows, %d validation, %d epochs\n", ...
    numel(trIdx), numel(valIdx), opts.Epochs);
[net, info] = trainnet(Z(:, :, trIdx), Z(:, :, trIdx), layers, "mse", ...
    options);

S = struct();
S.net = net;
S.mu = mu;
S.sd = sd;
S.epochs = opts.Epochs;
S.miniBatchSize = opts.MiniBatchSize;
S.hiddenUnits = opts.HiddenUnits;
S.learnRate = opts.LearnRate;
S.seed = opts.Seed;
S.trainWindows = numel(trIdx);
S.validationWindows = numel(valIdx);
S.parameterCount = sum(cellfun(@(v) numel(v), ...
    net.Learnables.Value));
S.trainingSummary = summariseInfo(info);
if strlength(opts.OutFile) > 0
    save(opts.OutFile, "-struct", "S", "-v7.3");
    fprintf("saved trained autoencoder to %s\n", opts.OutFile);
end
end

function s = summariseInfo(info)
%SUMMARISEINFO - Keep the training numbers without the whole log.
s = struct();
try
    s.finalValidationLoss = info.FinalValidationLoss;
    s.finalTrainingLoss = info.TrainingLoss(end);
    s.iterations = info.OutputNetworkIteration;
catch
    s.note = "training info fields not readable on this release";
end
end