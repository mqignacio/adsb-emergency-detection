function [periodMap, noteMap] = resultMetadataMap()
%RESULTMETADATAMAP - Approved metadata-only text replacements for the spectral and sequence tables.
%   [PERIODMAP, NOTEMAP] = RESULTMETADATAMAP() returns two Nx2 string
%   arrays. Column 1 is the approved old value and column 2 its
%   replacement, for the emergency_period and note columns of
%   results/project/stage_d/frequency_arm_results.csv and
%   operating_points.csv. Only these exact strings may be replaced, by
%   REFRESHRESULTMETADATA or by the cached-arm path of EVALUATESPECTRALANDSEQUENCEDETECTORS.
%
%   The emergency source is the OpenSky reference dataset, which spans
%   2018-2020, so the period column carries the full span and never the
%   2019 shorthand. The LSTM autoencoder reads raw four-channel windows, so
%   its note calls it a raw-sequence baseline and never frequency-domain or
%   spectral. The band-power and STFT notes name their family "spectral", to
%   match the manuscript's two spectral models. A row whose old value is no
%   longer present replaces nothing and is not an error. No numeric field is
%   covered by this map.
%
%   See also REFRESHRESULTMETADATA, EVALUATESPECTRALANDSEQUENCEDETECTORS.

periodMap = ["2019 worldwide", "2018-2020 worldwide"];

noteMap = [ ...
    "frequency arm, LSTM autoencoder trained on normal windows, " + ...
    "reconstruction error against the record baseline", ...
    "raw-sequence baseline, LSTM autoencoder trained on normal windows, " + ...
    "reconstruction error against the record baseline"; ...
    "frequency arm, band power against the record baseline, 12 features", ...
    "spectral arm, band power against the record baseline, 12 features"; ...
    "frequency arm, ridge logistic on STFT features, within-emergency " + ...
    "labels, normal windows are a transfer test", ...
    "spectral arm, ridge logistic on STFT features, within-emergency " + ...
    "labels, normal windows are a transfer test"];
end