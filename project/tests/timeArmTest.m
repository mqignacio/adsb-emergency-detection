classdef timeArmTest < matlab.unittest.TestCase
%TIMEARMTEST - Ground-truth tests for the time-domain arm.

    methods (Test)

        function testAr1FitRecoversKnownCoefficients(testCase)
            a = 0.8;
            b = 5;
            y = zeros(200, 1);
            y(1) = 10;
            for t = 2:200
                y(t) = a * y(t - 1) + b;
            end
            [aHat, bHat] = fitAr1PerChannel(y);
            testCase.verifyEqual(aHat, a, AbsTol=1e-12);
            testCase.verifyEqual(bHat, b, AbsTol=1e-12);
        end

        function testInnovationsMatchTheDefinition(testCase)
            y = [1; 3; 7; 15; 31];
            a = 2;
            b = 1;
            e = ar1Innovations(y, a, b);
            expected = y(2:end) - (a * y(1:end - 1) + b);
            testCase.verifyEqual(e, expected, AbsTol=1e-12);
            testCase.verifyEqual(numel(e), numel(y) - 1);
        end

        function testKalmanRecursionSettlesOnAConstantSignal(testCase)
            model = struct("A", 1, "C", 1, "K", 1);
            y = ones(10, 1);
            e = kalmanInnovations(y, model);
            testCase.verifyEqual(e(1), 1, AbsTol=1e-12);
            testCase.verifyEqual(e(2:end), zeros(9, 1), AbsTol=1e-12);
        end

        function testKalmanRecursionMatchesHandComputation(testCase)
            model = struct("A", 0.5, "C", 2, "K", 0.3);
            y = [4; 6; 5; 7];
            e = kalmanInnovations(y, model);
            x = 0;
            expected = zeros(4, 1);
            for t = 1:4
                yhat = 2 * x;
                expected(t) = y(t) - yhat;
                x = 0.5 * x + 0.3 * expected(t);
            end
            testCase.verifyEqual(e, expected, AbsTol=1e-12);
        end

    end
end