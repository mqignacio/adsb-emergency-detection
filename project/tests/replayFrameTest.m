classdef replayFrameTest < matlab.unittest.TestCase
%REPLAYFRAMETEST - Tests for the replay state and its wording.

    methods (Test)

        function testFlagRaisesExactlyAtTheCrossingWindow(testCase)
            b = makeBundle();
            before = replayFrame(b, 1, sampleAt(b, 1, 60));
            at = replayFrame(b, 1, sampleAt(b, 1, 100));
            testCase.verifyFalse(before.flagBand);
            testCase.verifyTrue(at.flagBand);
        end

        function testPreOnsetWindowNeverCountsAsADetection(testCase)
            b = makeBundle();
            f = replayFrame(b, 2, b.flights(2).nSamples);
            testCase.verifyTrue(max(f.winScoreBand) > b.threshold.band);
            testCase.verifyFalse(f.flagBand);
        end

        function testMissedEmergencyNeverReadsNormal(testCase)
            b = makeBundle();
            f = replayFrame(b, 3, b.flights(3).nSamples);
            testCase.verifyTrue(contains(f.observedText, "7700"));
            testCase.verifyTrue(contains(f.detectorText, "no flag"));
            testCase.verifyFalse(contains(f.detectorText, "normal"));
            testCase.verifyTrue(contains(f.delayText, "not detected"));
        end

        function testNormalRecordSaysNoCodeObserved(testCase)
            b = makeBundle();
            f = replayFrame(b, 4, b.flights(4).nSamples);
            testCase.verifyTrue(contains(f.observedText, "no 7700 code"));
            testCase.verifyTrue(contains(f.delayText, "not applicable"));
        end

        function testNormalRecordWithAFlagKeepsBothStatesSeparate(testCase)
            b = makeBundle();
            f = replayFrame(b, 5, b.flights(5).nSamples);
            testCase.verifyTrue(f.flagBand);
            testCase.verifyTrue(contains(f.detectorText, "band power"));
            testCase.verifyTrue(contains(f.observedText, "no 7700 code"));
        end

        function testRecordWithoutScoresSaysSo(testCase)
            b = makeBundle();
            b.flights(3).winScoreAr1(:) = NaN;
            b.flights(3).winScoreBand(:) = NaN;
            f = replayFrame(b, 3, b.flights(3).nSamples);
            testCase.verifyTrue(contains(f.detectorText, "no scores"));
        end

        function testDelayIsNamedFromTheObservedCode(testCase)
            b = makeBundle();
            f = replayFrame(b, 1, b.flights(1).nSamples);
            testCase.verifyTrue(contains(f.delayText, ...
                "from the first observed 7700 code"));
        end

        function testTableShowsOneRowPerStartedWindow(testCase)
            b = makeBundle();
            f = replayFrame(b, 1, b.flights(1).nSamples);
            testCase.verifyEqual(height(f.tableData), numel(f.winTime));
            testCase.verifyTrue(all(f.tableData.("Squawk state")(f.winLabel == 1) ...
                == "7700 set"));
        end

        function testCursorIsClampedToTheRecord(testCase)
            b = makeBundle();
            f = replayFrame(b, 1, 1e6);
            testCase.verifyEqual(f.cursor, f.nSamples);
            f = replayFrame(b, 1, -5);
            testCase.verifyEqual(f.cursor, 1);
        end

        function testCursorStopsAtTheEndAndNeverWraps(testCase)
            c = advanceCursor(98, 100, Step=5);
            testCase.verifyEqual(c.index, 100);
            testCase.verifyTrue(c.atEnd);
            c = advanceCursor(100, 100, Step=5);
            testCase.verifyEqual(c.index, 100);
        end

        function testResetReturnsToTheFirstSample(testCase)
            c = advanceCursor(70, 100, Reset=true);
            testCase.verifyEqual(c.index, 1);
            testCase.verifyFalse(c.atEnd);
        end

    end
end

function b = makeBundle()
%MAKEBUNDLE - Five synthetic records, one per role the demo shows.
b = struct();
b.gridSeconds = 10;
b.threshold = struct("ar1", 1.6, "band", 2.6);
b.arms = ["ar1", "band"];
b.created = "test";
b.flights = struct([]);
b.flights = addFlight(b.flights, "emg_detected", "emergency", 0, ...
    [0 60 100 160], [1 1 1 1], [0.5 1.0 3.0 3.2], [0.4 0.9 2.7 2.9]);
b.flights = addFlight(b.flights, "emg_preonly", "emergency", 0, ...
    [-60 0 60], [0 1 1], [0.2 0.5 0.6], [2.9 1.1 1.2]);
b.flights = addFlight(b.flights, "emg_missed", "emergency", 0, ...
    [0 60 120], [1 1 1], [0.3 0.4 0.5], [0.5 0.6 0.7]);
b.flights = addFlight(b.flights, "nrm_clean", "normal", NaN, ...
    [0 300 600], [0 0 0], [0.1 0.2 0.3], [0.4 0.5 0.6]);
b.flights = addFlight(b.flights, "nrm_falseflag", "normal", NaN, ...
    [0 300 600], [0 0 0], [0.1 0.2 0.3], [0.5 1.4 2.9]);
end

function s = addFlight(s, id, kind, onset, winTime, winLabel, ar1, band)
%ADDFLIGHT - One bundle entry with a synthetic trace.
n = 181;
f = struct();
f.id = id;
f.kind = kind;
f.role = "test";
f.why = "synthetic record for the unit test";
f.tSeconds = (0:n - 1)' * 10;
f.chan = repmat((1:n)', 1, 4) / 10;
f.onsetSeconds = onset;
f.winTime = winTime';
f.winLabel = winLabel';
f.winScoreAr1 = ar1';
f.winScoreBand = band';
f.nSamples = n;
if isempty(s)
    s = f;
else
    s(end + 1) = f;
end
end

function k = sampleAt(b, flightIndex, seconds)
%SAMPLEAT - Cursor of the sample at a given time in a synthetic record.
[~, k] = min(abs(b.flights(flightIndex).tSeconds - seconds));
end