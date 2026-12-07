function s = stftScores(M, F)
%STFTSCORES - Post-onset score of every window from the STFT classifier.
%   S = STFTSCORES(M, F) standardises the features with the values stored in
%   the model and returns the predicted probability of the post-onset class.
%   The probability is the anomaly score: a window that looks like a
%   post-onset window scores high.
%
%   The model is never refitted here, so a score on a test window uses only
%   the training flights.
%
%   See also TRAINSTFTCLASSIFIER, EVALUATESPECTRALANDSEQUENCEDETECTORS.

arguments
    M struct
    F double
end

Z = (F - M.mu) ./ M.sd;
[~, score] = predict(M.model, Z);
if size(score, 2) == 2
    s = score(:, 2);
else
    s = score(:, 1);
end
s = s(:);
end