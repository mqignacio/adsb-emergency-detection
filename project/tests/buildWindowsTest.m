classdef buildWindowsTest < matlab.unittest.TestCase
%BUILDWINDOWSTEST - Unit tests for window construction and the split.

    properties (Constant)
        L = 120
        Stride = 30
    end

    methods (Test)

        function testNormalRecordUsesPlainGrid(testCase)
            r = makeRecord("n1", 300, 0);
            W = cut(r);
            testCase.verifyEqual(numel(W), 7);
            testCase.verifyEqual([W.startIndex], 1:30:181);
            testCase.verifyTrue(all([W.label] == 0));
        end

        function testEmergencyWindowsAlignToOnsetAndExcludeIt(testCase)
            r = makeRecord("e1", 300, 121);
            W = cut(r);
            starts = [W.startIndex];
            labels = [W.label];
            testCase.verifyEqual(sum(labels == 1), 3);
            testCase.verifyEqual(starts(labels == 1), [121, 151, 181]);
            testCase.verifyEqual(starts(labels == 0), 1);
            preStop = starts(labels == 0) + testCase.L - 1;
            testCase.verifyLessThan(preStop, 121, ...
                "no window may contain the onset");
        end

        function testWindowTouchingGapIsDropped(testCase)
            r = makeRecord("e1", 300, 121);
            r.chan(10, 1) = NaN;
            W = cut(r);
            testCase.verifyEqual(numel(W), 3);
            testCase.verifyTrue(all([W.label] == 1));
        end

        function testRecordShorterThanWindowGivesNothing(testCase)
            r = makeRecord("n1", 119, 0);
            W = cut(r);
            testCase.verifyEmpty(W);
        end

        function testOnsetOffsetIsZeroForFirstPostWindow(testCase)
            r = makeRecord("e1", 300, 121);
            W = cut(r);
            post = W([W.label] == 1);
            testCase.verifyEqual(post(1).onsetOffset, 0);
            testCase.verifyEqual(post(2).onsetOffset, -testCase.Stride);
        end

        function testSplitKeepsEachRecordInOneSplit(testCase)
            W = makeManyRecords(30);
            [W, assignment] = splitWindows(W, Seed=20261129);
            ids = string({W.id});
            parts = string({W.split});
            u = unique(ids);
            for k = 1:numel(u)
                inId = parts(ids == u(k));
                testCase.verifyEqual(numel(unique(inId)), 1, ...
                    "record " + u(k) + " appears in more than one split");
            end
            testCase.verifyEqual(sort(unique(assignment.split))', ...
                ["test", "train", "validation"]);
        end

        function testSplitIsReproducibleWithTheSameSeed(testCase)
            W = makeManyRecords(30);
            [~, a] = splitWindows(W, Seed=20261129);
            [~, b] = splitWindows(W, Seed=20261129);
            testCase.verifyEqual(a.split, b.split);
        end

        function testSplitFollowsTheConfiguredRatio(testCase)
            W = makeManyRecords(30);
            [~, assignment] = splitWindows(W, Seed=20261129);
            counts = groupsummary(assignment, "split");
            train = counts.GroupCount(counts.split == "train");
            val = counts.GroupCount(counts.split == "validation");
            testCase.verifyEqual(train, 18);
            testCase.verifyEqual(val, 6);
        end
    end
end

function W = cut(r)
W = buildWindows(r, WindowLength=120, Stride=30);
end

function r = makeRecord(id, n, onset)
t = (0:(n - 1))';
r = struct();
r.id = string(id);
r.source = "synthetic";
r.kind = "emergency";
if onset == 0
    r.kind = "normal";
end
r.chan = [200 + 0 * t, 0 * t, 90 + 0 * t, 9000 + 0 * t];
r.onsetIndex = onset;
end

function W = makeManyRecords(n)
records = struct([]);
for k = 1:n
    r = makeRecord("r" + k, 200, 0);
    if isempty(records)
        records = r;
    else
        records(end + 1) = r;
    end
end
W = buildWindows(records, WindowLength=120, Stride=30);
end