classdef bandPowerTest < matlab.unittest.TestCase
%BANDPOWERTEST - Ground-truth tests for the band-power baseline.

    methods (Test)

        function testBandsPartitionEveryBin(testCase)
            B = frequencyBands();
            nBin = 61;
            f = (0:nBin - 1)' * 0.1 / 120;
            counts = zeros(1, 3);
            for b = 1:3
                counts(b) = sum(bandIndex(f, B(b, :), b == 3));
            end
            testCase.verifyEqual(counts, [2 4 55]);
            testCase.verifyEqual(sum(counts), nBin);
        end

        function testBandBoundaryIsOwnedOnce(testCase)
            B = frequencyBands();
            f = [0.000833; 0.001; 0.004167; 0.005; 0.05];
            testCase.verifyEqual(sum(bandIndex(f, B(1, :), false)), 1);
            testCase.verifyEqual(sum(bandIndex(f, B(2, :), false)), 2);
            testCase.verifyEqual(sum(bandIndex(f, B(3, :), true)), 2);
        end

        function testKnownToneRatioRecoversToMachinePrecision(testCase)
            % Gate from the task file: a synthetic signal with a known
            % band-energy change must recover the expected ratio to 1e-10.
            % Tone 1 sits on bin 3 at unit amplitude, tone 2 on bin 24 at
            % twice the amplitude, so band 3 over band 2 must be exactly 4.
            [x1, x2] = makeTones(1, 2);
            P1 = bandPower(x1);
            P2 = bandPower(x2);
            testCase.verifyEqual(P1(1, 3) / P1(1, 2), 4, RelTol=1e-10);
            testCase.verifyEqual(P2(1, 3) / P1(1, 3), 4, RelTol=1e-10);
            testCase.verifyEqual(P2(1, 2), P1(1, 2), RelTol=1e-10);
        end

        function testEqualTonesGiveUnitRatio(testCase)
            [x1, ~] = makeTones(1, 1);
            P = bandPower(x1);
            testCase.verifyEqual(P(1, 3) / P(1, 2), 1, RelTol=1e-10);
        end

        function testBandPowerSumsToMeanSquare(testCase)
            [x, ~] = makeTones(1, 2);
            P = bandPower(x);
            expected = mean(x(:, 1) .^ 2);
            testCase.verifyEqual(sum(P(1, :)), expected, RelTol=1e-9);
        end

        function testToneLandsInItsOwnBand(testCase)
            t = (0:119)' * 10;
            x = repmat(sin(2 * pi * 0.02 * t), 1, 4);
            P = bandPower(x);
            testCase.verifyGreaterThan(P(1, 3), 1e6 * P(1, 2));
            testCase.verifyLessThan(P(1, 1), 1e-12 * P(1, 3));
        end

        function testNonfiniteChannelReturnsNaN(testCase)
            [x, ~] = makeTones(1, 2);
            X = repmat(x, 1, 4);
            X(7, 3) = NaN;
            P = bandPower(X);
            testCase.verifyTrue(all(isnan(P(3, :))));
            testCase.verifyTrue(all(isfinite(P(1, :))));
        end

        function testBandPowerScoresUsesTheRecordBaseline(testCase)
            W = makeWindows(3, "r1", "normal", "train");
            L = ones(3, 12);
            L(3, 5) = 100;
            kinds = string({W.kind})';
            splits = string({W.split})';
            [s, ~, floors] = bandPowerScores(W, L, kinds, splits);
            testCase.verifyEqual(floors, ones(1, 12), AbsTol=1e-12);
            testCase.verifyEqual(s(1), 0, AbsTol=1e-12);
            testCase.verifyEqual(s(3), log((100 + 1) / (1 + 1)), AbsTol=1e-12);
        end

        function testBandPowerScoresRejectsWrongFeatureCount(testCase)
            W = makeWindows(2, "r1", "normal", "train");
            kinds = string({W.kind})';
            splits = string({W.split})';
            testCase.verifyError(@() bandPowerScores(W, ones(2, 4), kinds, ...
                splits), "bandPowerScores:featureCount");
        end

    end
end

function [x1, x2] = makeTones(a1, a2)
%MAKETONES - Two bin-centered tones, the second scaled by a2 over a1.
t = (0:119)' * 10;
x1 = a1 * sin(2 * pi * 0.0025 * t) + a2 * sin(2 * pi * 0.02 * t);
x2 = a1 * sin(2 * pi * 0.0025 * t) + 2 * a2 * sin(2 * pi * 0.02 * t);
x1 = repmat(x1, 1, 4);
x2 = repmat(x2, 1, 4);
end

function W = makeWindows(n, id, kind, split)
template = struct("id", id, "source", "synthetic", "kind", kind, ...
    "label", 0, "startIndex", 0, "onsetOffset", NaN, ...
    "data", zeros(120, 4), "split", split);
W = repmat(template, n, 1);
for k = 1:n
    W(k).startIndex = 1 + 30 * (k - 1);
end
end