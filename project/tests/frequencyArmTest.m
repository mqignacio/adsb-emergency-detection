classdef frequencyArmTest < matlab.unittest.TestCase
%FREQUENCYARMTEST - Tests for the frequency-arm features and metrics.

    methods (Test)

        function testStftFeatureCountAndFiniteness(testCase)
            t = (0:119)' * 10;
            X = repmat(sin(2 * pi * 0.02 * t), 1, 4);
            F = stftFeatures(X);
            testCase.verifySize(F, [1 24]);
            testCase.verifyTrue(all(isfinite(F)));
        end

        function testStftToneFeaturesFavourItsBand(testCase)
            % A 30-sample STFT window resolves 0.1/30 Hz, about 0.0033 Hz,
            % so bands 1 and 2 sit at or below the resolution limit and the
            % low-band features carry window leakage rather than content.
            % The tone must still dominate its own band by a wide margin.
            t = (0:119)' * 10;
            X = repmat(sin(2 * pi * 0.02 * t), 1, 4);
            F = stftFeatures(X);
            band2Mean = F(3);
            band3Mean = F(5);
            testCase.verifyGreaterThan(band3Mean, band2Mean + 2);
        end

        function testStftNonfiniteChannelReturnsNaN(testCase)
            X = ones(120, 4);
            X(4, 2) = Inf;
            F = stftFeatures(X);
            testCase.verifyTrue(all(isnan(F(7:12))));
            testCase.verifyTrue(all(isfinite(F(1:6))));
        end

        function testDetectionIsCountedPerFlight(testCase)
            W = makeSyntheticWindows();
            scores = zeros(numel(W), 1);
            scores(3) = 5;
            row = detectorMetrics("t", W, scores, 1);
            testCase.verifyEqual(row.test_emergency_flights, 2);
            testCase.verifyEqual(row.detected_flights, 1);
            testCase.verifyEqual(row.detection_rate, 0.5);
            testCase.verifyEqual(row.median_delay_s, 300);
            testCase.verifyEqual(row.false_alarm_rate_window, 0);
        end

        function testFirstPostOnsetWindowGivesZeroDelay(testCase)
            W = makeSyntheticWindows();
            scores = zeros(numel(W), 1);
            scores(2) = 5;
            row = detectorMetrics("t", W, scores, 1);
            testCase.verifyEqual(row.median_delay_s, 0);
        end

        function testFalseAlarmCountedPerWindowAndRecord(testCase)
            W = makeSyntheticWindows();
            scores = zeros(numel(W), 1);
            scores(5) = 5;
            scores(6) = 5;
            row = detectorMetrics("t", W, scores, 1);
            testCase.verifyEqual(row.false_alarm_rate_window, 2 / 3);
            testCase.verifyEqual(row.false_alarm_rate_record, 1);
        end

        function testNaNScoresAreNeverFlagged(testCase)
            W = makeSyntheticWindows();
            scores = nan(numel(W), 1);
            row = detectorMetrics("t", W, scores, -Inf);
            testCase.verifyEqual(row.detected_flights, 0);
            testCase.verifyEqual(row.false_alarm_rate_window, 0);
        end

        function testThresholdComesFromValidationNormalOnly(testCase)
            W = makeSyntheticWindows();
            scores = (1:numel(W))';
            T1 = operatingPoints("t", W, scores, [0.1 0.5]);
            scores(1:4) = 1000;
            T2 = operatingPoints("t", W, scores, [0.1 0.5]);
            testCase.verifyEqual(T1.threshold, T2.threshold);
            testCase.verifyEqual(T1.threshold(2), ...
                quantile((8:17)', 0.5), AbsTol=1e-12);
        end

        function testOperatingPointTargetIsFirstColumn(testCase)
            W = makeSyntheticWindows();
            scores = (1:numel(W))';
            T = operatingPoints("t", W, scores, [0.1 0.2]);
            testCase.verifyEqual( ...
                string(T.Properties.VariableNames{1}), ...
                "target_false_alarm");
            testCase.verifyEqual(T.target_false_alarm, [0.1; 0.2]);
        end

        function testDetectionRejectsScoreLengthMismatch(testCase)
            W = makeSyntheticWindows();
            testCase.verifyError(@() detectorMetrics("t", W, [1; 2], 0), ...
                "detectorMetrics:lengthMismatch");
        end

    end
end

function W = makeSyntheticWindows()
%MAKESYNTHETICWINDOWS - Two emergency test flights, one normal test record
% and ten normal validation windows. Window 1 is a pre-onset window of e1,
% windows 2 and 3 are its two post-onset windows, window 4 is the only
% post-onset window of e2, windows 5 to 7 are the normal test record, and
% windows 8 to 17 are the validation normal windows.
specs = [
    "e1", "emergency", "0", "120", "test"
    "e1", "emergency", "1", "0", "test"
    "e1", "emergency", "1", "-30", "test"
    "e2", "emergency", "1", "0", "test"
    "n1", "normal", "0", "NaN", "test"
    "n1", "normal", "0", "NaN", "test"
    "n1", "normal", "0", "NaN", "test"
    ];
nVal = 10;
W = repmat(emptyWindow(), size(specs, 1) + nVal, 1);
for k = 1:size(specs, 1)
    W(k) = makeWindow(specs(k, :));
end
for k = 1:nVal
    W(size(specs, 1) + k) = makeWindow( ...
        ["v1", "normal", "0", "NaN", "validation"]);
end
end

function w = emptyWindow()
w = struct("id", "", "source", "synthetic", "kind", "", "label", 0, ...
    "startIndex", 0, "onsetOffset", NaN, "data", zeros(120, 4), ...
    "split", "");
end

function w = makeWindow(spec)
w = emptyWindow();
w.id = spec(1);
w.kind = spec(2);
w.label = str2double(spec(3));
w.onsetOffset = str2double(spec(4));
w.split = spec(5);
end