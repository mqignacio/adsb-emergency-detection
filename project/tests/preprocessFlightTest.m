classdef preprocessFlightTest < matlab.unittest.TestCase
%PREPROCESSFLIGHTTEST - Unit tests for the shared flight preprocessing.

    properties (Constant)
        GridSeconds = 10
        MaxGapSeconds = 120
        % Synthetic records are short, so the 60 point default would reject
        % them. Every test except the rejection test passes this floor.
        MinPts = 4
    end

    methods (Test)

        function testLinearRampIsReproducedExactly(testCase)
            t = (0:3:300)';
            chan = makeChannels(t, 0.5);
            out = preprocessFlight(t, chan, ...
                GridSeconds=testCase.GridSeconds, ...
                MinGridPoints=testCase.MinPts);
            expected = 100 + 0.5 * out.tGrid;
            testCase.verifyEqual(out.chan(:, 1), expected, AbsTol=1e-12);
            testCase.verifyEqual(numel(out.tGrid), 31);
        end

        function testUnsortedInputIsSortedByTime(testCase)
            t = [0; 30; 10; 20; 40; 50];
            chan = makeChannels(t, 0);
            out = preprocessFlight(t, chan, ...
                GridSeconds=testCase.GridSeconds, ...
                MinGridPoints=testCase.MinPts);
            testCase.verifyEqual(out.tGrid, (0:10:50)', AbsTol=1e-12);
            testCase.verifyTrue(all(diff(out.tGrid) > 0));
        end

        function testRepeatedTimestampIsRemovedAndCounted(testCase)
            t = [0; 10; 10; 20; 30];
            chan = makeChannels(t, 0);
            out = preprocessFlight(t, chan, ...
                GridSeconds=testCase.GridSeconds, ...
                MinGridPoints=testCase.MinPts);
            testCase.verifyEqual(out.nDuplicate, 1);
            testCase.verifyEqual(numel(out.tGrid), 4);
        end

        function testTrackWrapIsUnwrapped(testCase)
            t = (0:10:60)';
            track = [355; 358; 359; 1; 3; 6; 9];
            chan = makeChannels(t, 0);
            chan(:, 3) = track;
            out = preprocessFlight(t, chan, ...
                GridSeconds=testCase.GridSeconds, ...
                MinGridPoints=testCase.MinPts);
            step = diff(out.chan(:, 3));
            testCase.verifyTrue(all(step > 0), "unwrapped track must rise");
            testCase.verifyTrue(max(abs(step)) < 5, "no 360 degree jump");
        end

        function testMissingRowIsDroppedAndCounted(testCase)
            t = (0:10:100)';
            chan = makeChannels(t, 0);
            chan(5, 2) = NaN;
            out = preprocessFlight(t, chan, ...
                GridSeconds=testCase.GridSeconds, ...
                MinGridPoints=testCase.MinPts);
            testCase.verifyEqual(out.nMissing, 1);
            testCase.verifyEqual(out.nGrid, 11);
            testCase.verifyTrue(all(isfinite(out.chan(:))));
        end

        function testOutOfBoundsRowIsDroppedAndCounted(testCase)
            t = (0:10:100)';
            chan = makeChannels(t, 0);
            chan(3, 1) = 3000;
            out = preprocessFlight(t, chan, ...
                GridSeconds=testCase.GridSeconds, ...
                MinGridPoints=testCase.MinPts);
            testCase.verifyEqual(out.nOutOfBounds, 1);
            testCase.verifyEqual(out.nMissing, 0);
        end

        function testLongGapBecomesNaNNotInterpolated(testCase)
            t = [0; 10; 20; 30; 400; 410; 420; 430];
            chan = makeChannels(t, 0);
            out = preprocessFlight(t, chan, ...
                GridSeconds=testCase.GridSeconds, ...
                MaxGapSeconds=testCase.MaxGapSeconds, ...
                MinGridPoints=testCase.MinPts);
            testCase.verifyEqual(out.nPieces, 2);
            gapIdx = out.tGrid > 30 & out.tGrid < 400;
            testCase.verifyTrue(all(isnan(out.chan(gapIdx, 1))));
            testCase.verifyTrue(all(isfinite(out.chan(~gapIdx, 1))));
        end

        function testOnsetIndexPointsAtFirstGridSampleAfterOnset(testCase)
            t = (0:10:300)';
            chan = makeChannels(t, 0);
            out = preprocessFlight(t, chan, ...
                GridSeconds=testCase.GridSeconds, OnsetTime=105, ...
                MinGridPoints=testCase.MinPts);
            firstAfter = out.tGrid(out.onsetIndex);
            testCase.verifyEqual(firstAfter, 110, AbsTol=1e-12);
        end

        function testAbsentOnsetGivesZeroIndex(testCase)
            t = (0:10:300)';
            chan = makeChannels(t, 0);
            out = preprocessFlight(t, chan, ...
                GridSeconds=testCase.GridSeconds, ...
                MinGridPoints=testCase.MinPts);
            testCase.verifyEqual(out.onsetIndex, 0);
            testCase.verifyTrue(isnan(out.onsetTime));
        end

        function testShortRecordIsRejected(testCase)
            t = (0:10:100)';
            chan = makeChannels(t, 0);
            out = preprocessFlight(t, chan, ...
                GridSeconds=testCase.GridSeconds, MinGridPoints=60);
            testCase.verifyFalse(out.ok);
            testCase.verifyEqual(out.reason, "tooShort");
        end

        function testLengthMismatchIsRejected(testCase)
            t = (0:10:100)';
            chan = makeChannels(t, 0);
            out = preprocessFlight(t(1:5), chan, ...
                GridSeconds=testCase.GridSeconds, ...
                MinGridPoints=testCase.MinPts);
            testCase.verifyFalse(out.ok);
            testCase.verifyEqual(out.reason, "lengthMismatch");
        end
    end
end

function chan = makeChannels(t, slope)
chan = [100 + slope * t, zeros(size(t)), 90 * ones(size(t)), ...
    10000 * ones(size(t))];
end