classdef baselineScoresTest < matlab.unittest.TestCase
%BASELINESCORESTEST - Unit tests for the baseline change score.

    methods (Test)

        function testWindowAtItsBaselineScoresZero(testCase)
            W = makeWindows(3);
            L = [1 1 1 1; 1 1 1 1; 1 1 1 1];
            B = recordBaselines(W, L);
            s = baselineScores(W, L, B, Floors=zeros(1, 4));
            testCase.verifyEqual(s(2), 0, AbsTol=1e-12);
        end

        function testTenfoldRiseScoresLogTen(testCase)
            W = makeWindows(3);
            L = [1 1 1 1; 1 1 1 1; 10 1 1 1];
            B = recordBaselines(W, L);
            s = baselineScores(W, L, B, Floors=zeros(1, 4));
            testCase.verifyEqual(s(3), log(10), AbsTol=1e-9);
        end

        function testFloorStopsAZeroChannelFromDominating(testCase)
            W = makeWindows(2);
            W(2).label = 1;
            L = [0 1 1 1; 2 1 1 1];
            B = recordBaselines(W, L);
            s = baselineScores(W, L, B, Floors=[1 1 1 1]);
            testCase.verifyEqual(s(2), log(3), AbsTol=1e-9);
        end

        function testBaselineUsesOnlyPreChangeWindows(testCase)
            W = makeWindows(3);
            W(3).label = 1;
            L = [1 1 1 1; 3 1 1 1; 100 1 1 1];
            B = recordBaselines(W, L);
            testCase.verifyEqual(B(1).level(1), 2, AbsTol=1e-12);
        end

        function testRecordWithoutABaselineScoresNaN(testCase)
            W = makeWindows(2);
            L = [1 1 1 1; 5 1 1 1];
            B = recordBaselines(W(1), L(1, :));
            W(2).id = "other";
            s = baselineScores(W, L, B);
            testCase.verifyTrue(isfinite(s(1)));
            testCase.verifyTrue(isnan(s(2)));
        end
    end
end

function W = makeWindows(n)
W = struct([]);
for k = 1:n
    w = struct("id", "r1", "source", "synthetic", "kind", "normal", ...
        "label", 0, "startIndex", 1 + 30 * (k - 1), "onsetOffset", NaN, ...
        "data", zeros(120, 4), "split", "train");
    if isempty(W)
        W = w;
    else
        W(end + 1) = w;
    end
end
end