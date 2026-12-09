classdef timeArmDriverTest < matlab.unittest.TestCase
%TIMEARMDRIVERTEST - The time-arm driver's batch, checkpoint and trim paths.
% The public entry point runs on six tiny synthetic records, so the
% preallocated buffers are exercised end to end. A batch-limited run must stop
% without a results table, a resume must finish the run without refitting, the
% checkpoint must keep the records in input order, and the trimmed delay array
% must report the hand-computed median instead of the zero filler that an
% untrimmed buffer would report.
%
% The fixture makes every normal window carry the same repeatable pattern, so
% each window's innovation level equals its own record baseline and its score
% is exactly zero. The threshold therefore lands on zero and only a window
% whose pattern changes is ever flagged, which makes the expected numbers
% properties of the fixture rather than of the detector's constants.

    methods (Test)

        function testBatchLimitedRunWritesCheckpointOnly(testCase)
            ctx = makeContext(testCase);
            evaluateTimeDomainDetectors(ctx.args{:}, "Arms", "ar1", ...
                "BatchSize", 2, "MaxBatches", 1, "Resume", false);
            testCase.verifyFalse(isfile(fullfile(ctx.outDir, ...
                "time_arm_results.csv")));
            testCase.verifyTrue(isfile(fullfile(ctx.interimDir, ...
                "checkpoint_ar1.mat")));
        end

        function testResumeCompletesWithTheHandComputedMedian(testCase)
            ctx = makeContext(testCase);
            evaluateTimeDomainDetectors(ctx.args{:}, "Arms", "ar1", ...
                "BatchSize", 2, "MaxBatches", 1, "Resume", false);
            evaluateTimeDomainDetectors(ctx.args{:}, "Arms", "ar1", ...
                "BatchSize", 2, "Resume", true);

            T = readtable(fullfile(ctx.outDir, "time_arm_results.csv"), ...
                TextType="string");
            testCase.verifyEqual(height(T), 1);
            testCase.verifyEqual(T.test_emergency_flights, 3);
            testCase.verifyEqual(T.detected_flights, 2);
            % Two detected flights, at 0 s and at one stride (300 s). A
            % zero-filled third slot would make the median 0 s instead.
            testCase.verifyEqual(T.median_delay_s, 150, AbsTol=1e-12);
            testCase.verifyEqual(T.false_alarm_rate_window, 0, AbsTol=1e-12);
            testCase.verifyEqual(T.false_alarm_rate_record, 0, AbsTol=1e-12);
        end

        function testCheckpointKeepsRecordOrder(testCase)
            ctx = makeContext(testCase);
            evaluateTimeDomainDetectors(ctx.args{:}, "Arms", "ar1", ...
                "BatchSize", 2);

            S = load(fullfile(ctx.interimDir, "checkpoint_ar1.mat"), ...
                "models", "nModels", "done");
            testCase.verifyEqual(string({S.models.id})', ctx.recordOrder);
            testCase.verifyEqual(S.nModels, numel(ctx.recordOrder));
            testCase.verifyEqual(numel(S.done), numel(ctx.recordOrder));
        end

        function testSecondRunRefitsNothing(testCase)
            ctx = makeContext(testCase);
            evaluateTimeDomainDetectors(ctx.args{:}, "Arms", "ar1", ...
                "BatchSize", 2);
            first = readtable(fullfile(ctx.outDir, ...
                "time_arm_results.csv"), TextType="string");
            evaluateTimeDomainDetectors(ctx.args{:}, "Arms", "ar1", ...
                "BatchSize", 2);
            second = readtable(fullfile(ctx.outDir, ...
                "time_arm_results.csv"), TextType="string");

            testCase.verifyEqual(second, first);
        end

    end
end

function ctx = makeContext(testCase)
%MAKECONTEXT - Six tiny records, their windows, and a temporary output root.
tmp = tempname;
mkdir(tmp);
testCase.addTeardown(@() rmdir(tmp, "s"));

% One window of a repeatable pattern, and the same pattern with a change that
% dwarfs it. Every window holds one or the other.
t = (0:119)';
base = 0.5 * sin(2 * pi * t / 40) * ones(1, 4);
changed = base + 100 * t * ones(1, 4);

% e1 is flagged at its first post-onset window, e2 only at its second, and e3
% never. Two delays from three emergency records is what separates a trimmed
% delay array from a zero-filled one.
emg = struct("id", "e1", "chan", base, "onsetIndex", 61, "ok", true);
emg(2) = struct("id", "e2", "chan", base, "onsetIndex", 61, "ok", true);
emg(3) = struct("id", "e3", "chan", base, "onsetIndex", 61, "ok", true);
nrm = struct("id", {"n1", "n2", "v1"}, "chan", {base, base, base}, ...
    "onsetIndex", 0, "ok", true);

W = repmat(emptyWindow(), 1, 23);
n = 0;
n = n + 1; W(n) = makeWindow("e1", "emergency", 0, 120, "test", base);
n = n + 1; W(n) = makeWindow("e1", "emergency", 1, 0, "test", changed);
n = n + 1; W(n) = makeWindow("e2", "emergency", 0, 120, "test", base);
n = n + 1; W(n) = makeWindow("e2", "emergency", 1, 0, "test", base);
n = n + 1; W(n) = makeWindow("e2", "emergency", 1, -30, "test", changed);
n = n + 1; W(n) = makeWindow("e3", "emergency", 0, 120, "test", base);
n = n + 1; W(n) = makeWindow("e3", "emergency", 1, 0, "test", base);
for k = 1:2
    n = n + 1; W(n) = makeWindow("n1", "normal", 0, NaN, "train", base);
end
for k = 1:2
    n = n + 1; W(n) = makeWindow("n2", "normal", 0, NaN, "test", base);
end
for k = 1:12
    n = n + 1; W(n) = makeWindow("v1", "normal", 0, NaN, "validation", base);
end

stageAMat = fullfile(tmp, "stage_a.mat");
stageBMat = fullfile(tmp, "stage_b.mat");
save(stageAMat, "emg", "nrm");
save(stageBMat, "W");

ctx = struct();
ctx.outDir = fullfile(tmp, "out");
ctx.interimDir = fullfile(tmp, "interim");
ctx.args = {"StageAMat", stageAMat, "StageBMat", stageBMat, ...
    "OutDir", ctx.outDir, "InterimDir", ctx.interimDir};
ctx.recordOrder = ["e1"; "e2"; "e3"; "n1"; "n2"; "v1"];
end

function w = emptyWindow()
w = struct("id", "", "source", "synthetic", "kind", "", "label", 0, ...
    "startIndex", 0, "onsetOffset", NaN, "data", zeros(120, 4), ...
    "split", "");
end

function w = makeWindow(id, kind, label, onsetOffset, split, data)
w = emptyWindow();
w.id = id;
w.kind = kind;
w.label = label;
w.onsetOffset = onsetOffset;
w.split = split;
w.data = data;
end