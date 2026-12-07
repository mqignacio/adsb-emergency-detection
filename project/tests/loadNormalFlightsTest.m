classdef loadNormalFlightsTest < matlab.unittest.TestCase
%LOADNORMALFLIGHTSTEST - Unit tests for the normal-flight loader.
% Each test writes a small synthetic CSV so the loader is exercised on a
% known layout rather than on the real files. Every fixture row is text, so
% the fixture can mix numeric and textual fields the way the real CSV does.

    methods (Test)

        function testHexAddressSurvivesTheRead(testCase)
            rows = [ ...
                "1685968200", "3944e1", "AAL1", "49", "8", "200", "90", ...
                "0", "1000", "9000", "9000", "1685968200"
                "1685968210", "3944e1", "AAL1", "49", "8", "201", "90", ...
                "0", "1000", "9000", "9000", "1685968210"
                "1685968220", "3944e1", "AAL1", "49", "8", "202", "90", ...
                "0", "1000", "9000", "9000", "1685968220"];
            folder = writeFixture(testCase, rows);
            segments = loadNormalFlights(folder, MinSamples=2);
            testCase.verifyEqual(segments(1).icao24, "3944e1");
            testCase.verifyEqual(numel(segments), 1);
        end

        function testGroupWithSevenSevenZeroIsExcluded(testCase)
            rows = [ ...
                "1685968200", "abc123", "X1", "49", "8", "200", "90", ...
                "0", "1000", "9000", "9000", "1685968200"
                "1685968210", "abc123", "X1", "49", "8", "200", "90", ...
                "0", "7700", "9000", "9000", "1685968210"
                "1685968220", "abc123", "X1", "49", "8", "200", "90", ...
                "0", "1000", "9000", "9000", "1685968220"];
            folder = writeFixture(testCase, rows);
            [segments, summary] = loadNormalFlights(folder, MinSamples=2);
            testCase.verifyEmpty(segments);
            testCase.verifyEqual(summary.reason(1), "has7700");
        end

        function testGapSplitsOneAircraftIntoTwoSegments(testCase)
            rows = [ ...
                "1685968200", "abc123", "X1", "49", "8", "200", "90", ...
                "0", "1000", "9000", "9000", "1685968200"
                "1685968210", "abc123", "X1", "49", "8", "200", "90", ...
                "0", "1000", "9000", "9000", "1685968210"
                "1685968220", "abc123", "X1", "49", "8", "200", "90", ...
                "0", "1000", "9000", "9000", "1685968220"
                "1685969000", "abc123", "X1", "49", "8", "200", "90", ...
                "0", "1000", "9000", "9000", "1685969000"
                "1685969010", "abc123", "X1", "49", "8", "200", "90", ...
                "0", "1000", "9000", "9000", "1685969010"
                "1685969020", "abc123", "X1", "49", "8", "200", "90", ...
                "0", "1000", "9000", "9000", "1685969020"];
            folder = writeFixture(testCase, rows);
            segments = loadNormalFlights(folder, MinSamples=2);
            testCase.verifyEqual(numel(segments), 2);
        end

        function testMissingCallsignKeepsOneGroup(testCase)
            rows = [ ...
                "1685968200", "abc123", "", "49", "8", "200", "90", ...
                "0", "1000", "9000", "9000", "1685968200"
                "1685968210", "abc123", "", "49", "8", "200", "90", ...
                "0", "1000", "9000", "9000", "1685968210"
                "1685968220", "abc123", "", "49", "8", "200", "90", ...
                "0", "1000", "9000", "9000", "1685968220"];
            folder = writeFixture(testCase, rows);
            [segments, summary] = loadNormalFlights(folder, MinSamples=2);
            testCase.verifyEqual(height(summary), 1);
            testCase.verifyEqual(numel(segments), 1);
            testCase.verifyEqual(segments(1).callsign, "");
        end

        function testGeoAltitudeIsUsedWhenBaroIsMissing(testCase)
            rows = [ ...
                "1685968200", "abc123", "X1", "49", "8", "200", "90", ...
                "0", "1000", "", "9100", "1685968200"
                "1685968210", "abc123", "X1", "49", "8", "200", "90", ...
                "0", "1000", "", "9100", "1685968210"
                "1685968220", "abc123", "X1", "49", "8", "200", "90", ...
                "0", "1000", "", "9100", "1685968220"];
            folder = writeFixture(testCase, rows);
            segments = loadNormalFlights(folder, MinSamples=2);
            testCase.verifyEqual(segments(1).chan(1, 4), 9100, AbsTol=1e-9);
            testCase.verifyEqual(segments(1).nGeoAltitude, 3);
        end
    end
end

function folder = writeFixture(testCase, rows)
folder = string(tempname);
mkdir(folder);
testCase.addTeardown(@() rmdir(folder, "s"));
header = "time,icao24,callsign,lat,lon,velocity,heading,vertrate," + ...
    "squawk,baroaltitude,geoaltitude,lastcontact";
lines = header;
for k = 1:size(rows, 1)
    lines(end + 1) = strjoin(rows(k, :), ",");
end
writelines(lines, fullfile(folder, "normal_fixture.csv"));
end