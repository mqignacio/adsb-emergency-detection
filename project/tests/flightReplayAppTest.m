classdef flightReplayAppTest < matlab.uitest.TestCase
%FLIGHTREPLAYAPPTEST - UI tests for the replay demo.

    properties
        App
        BundlePath
    end

    methods (TestMethodSetup)
        function openApp(testCase)
            testCase.BundlePath = string(fullfile(tempdir, ...
                "demo_bundle_test.mat"));
            bundle = demoTestBundle();
            save(testCase.BundlePath, "bundle", "-v7.3");
            testCase.addTeardown(@() deleteFile(testCase.BundlePath));
            testCase.App = flightReplayApp(testCase.BundlePath);
            testCase.addTeardown(@() delete(testCase.App));
        end
    end

    methods (Test)

        function testEveryRecordIsListed(testCase)
            testCase.verifyEqual(numel(testCase.App.FlightList.Items), ...
                numel(testCase.App.Bundle.flights));
        end

        function testChoosingARecordUpdatesTheStatus(testCase)
            % The list box callback is invoked directly. A gesture through
            % testCase.choose needs the UI automation driver, which cannot
            % lock the figure in MATLAB Online and fails inside the driver
            % rather than in the app. The callback is what the gesture
            % triggers, so the wiring is still covered.
            app = testCase.App;
            before = app.ObservedLabel.Text;
            item = app.FlightList.Items(4);
            app.FlightList.Value = item;
            app.FlightList.ValueChangedFcn(app.FlightList, struct("Value", item));
            testCase.verifyNotEqual(app.ObservedLabel.Text, before);
            testCase.verifyEqual(app.FlightIndex, 4);
        end

        function testPlayAndPauseSetTheState(testCase)
            app = testCase.App;
            app.PlayButton.ButtonPushedFcn(app.PlayButton, []);
            testCase.verifyTrue(app.Playing);
            app.PauseButton.ButtonPushedFcn(app.PauseButton, []);
            testCase.verifyFalse(app.Playing);
        end

        function testTickAdvancesTheCursor(testCase)
            testCase.App.selectFlight(1);
            start = testCase.App.Cursor;
            testCase.App.tick();
            testCase.verifyGreaterThan(testCase.App.Cursor, start);
        end

        function testStepAdvancesOneSampleAndStopsAtTheEnd(testCase)
            testCase.App.selectFlight(1);
            n = testCase.App.Bundle.flights(1).nSamples;
            testCase.App.seek(n);
            testCase.App.step();
            testCase.verifyEqual(testCase.App.Cursor, n);
            testCase.verifyFalse(testCase.App.Playing);
        end

        function testResetReturnsToTheFirstSample(testCase)
            testCase.App.selectFlight(1);
            testCase.App.tick();
            testCase.App.reset();
            testCase.verifyEqual(testCase.App.Cursor, 1);
        end

        function testFlagAppearsExactlyAtTheCrossingSample(testCase)
            testCase.App.selectFlight(1);
            testCase.App.seek(10);
            testCase.verifyEqual(string(testCase.App.BadgeLabel.Text), "NO FLAG");
            testCase.App.seek(11);
            testCase.verifyEqual(string(testCase.App.BadgeLabel.Text), "FLAG");
        end

        function testMissedEmergencyShowsNoFlagAndNotNormal(testCase)
            testCase.App.selectFlight(3);
            testCase.App.seek(testCase.App.Bundle.flights(3).nSamples);
            testCase.verifyEqual(string(testCase.App.BadgeLabel.Text), "NO FLAG");
            testCase.verifyTrue(contains(testCase.App.DetectorLabel.Text, ...
                "no flag"));
            testCase.verifyFalse(contains(testCase.App.DetectorLabel.Text, ...
                "normal"));
            testCase.verifyTrue(contains(testCase.App.ObservedLabel.Text, ...
                "7700"));
        end

        function testNormalRecordShowsObservedStateWithoutACode(testCase)
            testCase.App.selectFlight(4);
            testCase.App.seek(testCase.App.Bundle.flights(4).nSamples);
            testCase.verifyTrue(contains(testCase.App.ObservedLabel.Text, ...
                "no 7700 code"));
            testCase.verifyTrue(contains(testCase.App.DelayLabel.Text, ...
                "not applicable"));
        end

        function testScoreOnScreenEqualsTheBundle(testCase)
            testCase.App.selectFlight(1);
            testCase.App.seek(testCase.App.Bundle.flights(1).nSamples);
            shown = testCase.App.ReplayTable.Data;
            b = testCase.App.Bundle.flights(1);
            testCase.verifyEqual(shown.("Band score"), ...
                round(b.winScoreBand, 3), AbsTol=1e-12);
            testCase.verifyEqual(shown.("AR(1) score"), ...
                round(b.winScoreAr1, 3), AbsTol=1e-12);
        end

        function testMissingBundleShowsAMessageInsteadOfAnError(testCase)
            missing = string(fullfile(tempdir, "no_such_bundle_here.mat"));
            app = flightReplayApp(missing);
            testCase.addTeardown(@() delete(app));
            testCase.verifyTrue(contains(app.MessageLabel.Text, ...
                "No demo bundle"));
            testCase.verifyTrue(contains(app.RoleLabel.Text, ...
                "exportDemoBundle"));
            testCase.verifyEqual(string(app.PlayButton.Enable), "off");
        end

        function testTheBundleFileIsNotModified(testCase)
            before = checksum(testCase.BundlePath);
            testCase.App.selectFlight(1);
            testCase.App.tick();
            testCase.App.reset();
            testCase.App.selectFlight(5);
            testCase.App.render();
            testCase.verifyEqual(checksum(testCase.BundlePath), before);
        end

    end
end

function h = checksum(path)
%CHECKSUM - A byte sum, enough to prove a file was not rewritten.
fid = fopen(path, "r");
b = fread(fid, Inf, "uint8");
fclose(fid);
h = sum(double(b));
end

function deleteFile(path)
%DELETEFILE - Remove a temporary fixture if it is still there.
if isfile(path)
    delete(path);
end
end