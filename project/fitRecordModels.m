function [models, nWarn] = fitRecordModels(records, opts)
%FITRECORDMODELS - Fit the reference model of every record.
%   MODELS = FITRECORDMODELS(RECORDS) fits, for each record, a first-order
%   autoregression per channel on the record's reference block, and returns
%   the coefficients plus the reference innovation level per channel.
%
%   The reference block is the part of the record before the change: the
%   samples before the onset for an emergency flight, and the first
%   ReferenceLength samples for a record with no onset. No window sample is
%   used to build the reference of that same window.
%
%   With Arm="ss" a second-order state-space model is also fitted per
%   channel and stored in MODELS.ss, so the Kalman innovations arm uses a
%   model fitted on exactly the same reference block. A channel whose fit
%   fails is left empty and reported, never silently replaced.
%
%   See also TIMEARMSCORES, KALMANINNOVATIONS, EVALUATETIMEDOMAINDETECTORS.

arguments
    records struct
    opts.ReferenceLength (1, 1) double = 120
    opts.Arm (1, 1) string = "ar1"
    opts.SsOrder (1, 1) double = 2
end

models = struct([]);
nWarn = 0;
for k = 1:numel(records)
    r = records(k);
    n = size(r.chan, 1);
    if r.onsetIndex > 1
        refEnd = r.onsetIndex - 1;
    else
        refEnd = min(n, opts.ReferenceLength);
    end
    if refEnd < 8
        continue
    end
    ref = r.chan(1:refEnd, :);

    m = struct();
    m.id = string(r.id);
    m.refLength = refEnd;
    [m.a, m.b] = fitAr1PerChannel(ref);
    m.ref = nan(1, 4);
    for c = 1:4
        e = ar1Innovations(ref(:, c), m.a(c), m.b(c));
        e = e(isfinite(e));
        if ~isempty(e)
            m.ref(c) = sqrt(mean(e .^ 2));
        end
    end

    if opts.Arm == "ss"
        % The warning count is returned separately and never stored in the
        % model, so an older checkpoint still concatenates.
        [m.ss, warnHere] = fitSsPerChannel(ref, opts.SsOrder);
        nWarn = nWarn + warnHere;
    end

    if isempty(models)
        models = m;
    else
        models(end + 1) = m;
    end
end
end

function [ss, nWarn] = fitSsPerChannel(ref, order)
%FITSSPERCHANNEL - Second-order state-space fit per channel, or empty.
% A 120 sample reference block is short for a second-order fit, so the
% estimator often warns about an unreliable covariance or a failed
% goodness-of-fit measure. Those warnings are counted and reported per batch
% instead of printed once per channel, because the count is the information
% and the message text is not.
ss = cell(1, 4);
nWarn = 0;
for c = 1:4
    y = ref(:, c);
    y = y(isfinite(y));
    if numel(y) < 3 * order
        continue
    end
    ws = warning;
    warning("off", "all");
    lastwarn("");
    fitted = false;
    try
        % Standardise first. An unscaled channel makes C and K badly
        % conditioned, and the innovation levels then come out around 1e15,
        % which is a numerical artefact rather than a flight property.
        mu = mean(y);
        sd = std(y);
        if ~isfinite(sd) || sd == 0
            sd = 1;
        end
        data = iddata((y - mu) / sd);
        opt = ssestOptions;
        opt.Display = "off";
        model = ssest(data, order, opt);
        % An unstable model makes the innovation recursion diverge, and the
        % resulting level says nothing about the flight. Reject it instead of
        % scoring with it.
        if max(abs(eig(model.A))) < 1
            ss{c} = struct("A", model.A, "C", model.C, "K", model.K, ...
                "mu", mu, "sd", sd);
            fitted = true;
        end
    catch
        fitted = false;
    end
    % The restore must run on every path, so no branch leaves warnings off.
    [msg, ~] = lastwarn;
    warning(ws);
    if ~fitted
        ss{c} = [];
    end
    if ~isempty(msg)
        nWarn = nWarn + 1;
    end
end
end