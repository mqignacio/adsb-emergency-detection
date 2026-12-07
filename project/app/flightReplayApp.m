classdef flightReplayApp < handle
%FLIGHTREPLAYAPP - Offline replay of the two detectors on held-out records.
%   APP = FLIGHTREPLAYAPP() opens the demo using the bundle committed at
%   results/project/stage_f/demo_bundle.mat. APP = FLIGHTREPLAYAPP(PATH)
%   opens a bundle from anywhere else.
%
%   The window has three areas: the record list, the channel traces of the
%   selected record, and one score panel per arm. Under them sit the
%   transport controls, three status lines and the replay table. The table
%   repeats what the plots show in numbers, which is the accessible reading
%   of the same state.
%
%   All of the state and wording come from REPLAYFRAME, so the screen cannot
%   disagree with the bundle and the wording is covered by tests. This class
%   only builds the components, moves the cursor and paints the frame.
%
%   The app reads one MAT file and nothing else. It never opens the score
%   CSVs, never reads data/interim and never touches the network, so the
%   demo runs on a machine that has the repository and nothing more.
%
%   See also REPLAYFRAME, ADVANCECURSOR, EXPORTDEMOBUNDLE.

    properties (SetAccess = private)
        UIFigure
        Bundle
        BundlePath = ""
        FlightIndex = 1
        Cursor = 1
        Playing = false
        FlagShown = false
        FlightList
        ChannelAxes = gobjects(0, 1)
        Ar1Axes
        BandAxes
        ReplayTable
        ObservedLabel
        DetectorLabel
        DelayLabel
        RoleLabel
        BadgeLabel
        PlayButton
        PauseButton
        StepButton
        ResetButton
        SpeedDrop
        MessageLabel
    end

    properties (Access = private)
        Style
        Timer
        PulseTimer
        SpeedMultiplier = 1
        SamplesPerTick = 8
        PulseCount = 0
    end

    methods

        function app = flightReplayApp(bundlePath)
            if nargin < 1 || strlength(string(bundlePath)) == 0
                bundlePath = app.defaultBundlePath();
            end
            app.BundlePath = string(bundlePath);
            app.Style = upflightStyle();
            app.Timer = timer(Period=0.1, ExecutionMode="fixedSpacing", ...
                BusyMode="drop", TimerFcn=@(~, ~) app.tick());
            app.buildFigure();
            app.loadBundle();
            if ~isempty(app.Bundle)
                app.selectFlight(1);
            end
        end

        function delete(app)
            app.stopTimers();
            if ~isempty(app.UIFigure) && isvalid(app.UIFigure)
                delete(app.UIFigure);
            end
        end

        function selectFlight(app, index)
            if isempty(app.Bundle)
                return
            end
            app.FlightIndex = min(max(1, index), numel(app.Bundle.flights));
            app.Cursor = 1;
            app.FlagShown = false;
            app.render();
        end

        function play(app)
            if isempty(app.Bundle) || app.Playing
                return
            end
            if app.Cursor >= app.frame().nSamples
                app.Cursor = 1;
                app.FlagShown = false;
            end
            app.Playing = true;
            app.Timer.Period = 0.1;
            start(app.Timer);
            app.setTransport(true);
        end

        function pause(app)
            app.Playing = false;
            if ~isempty(app.Timer) && isvalid(app.Timer)
                stop(app.Timer);
            end
            app.setTransport(false);
        end

        function step(app)
            app.pause();
            app.move(1);
        end

        function seek(app, index)
            %SEEK - Move the cursor to a sample and paint that frame.
            if isempty(app.Bundle)
                return
            end
            app.pause();
            app.Cursor = min(max(1, round(index)), app.frame().nSamples);
            app.render();
        end

        function reset(app)
            app.pause();
            c = advanceCursor(1, app.frame().nSamples, Reset=true);
            app.Cursor = c.index;
            app.FlagShown = false;
            app.render();
        end

        function tick(app, ~, ~)
            app.move(round(app.SamplesPerTick * app.SpeedMultiplier));
        end

        function render(app)
            if isempty(app.Bundle)
                return
            end
            f = app.frame();
            app.paintChannels(f);
            app.paintScores(f);
            app.ObservedLabel.Text = char(f.observedText);
            app.DetectorLabel.Text = char(f.detectorText);
            app.DelayLabel.Text = char(f.delayText);
            app.RoleLabel.Text = char(f.roleText);
            app.ReplayTable.Data = f.tableData;
            app.paintBadge(f);
        end

    end

    methods (Access = private)

        function move(app, stepSamples)
            f = app.frame();
            c = advanceCursor(app.Cursor, f.nSamples, Step=stepSamples);
            app.Cursor = c.index;
            app.render();
            if c.atEnd
                app.pause();
            end
        end

        function f = frame(app)
            f = replayFrame(app.Bundle, app.FlightIndex, app.Cursor);
        end

        function loadBundle(app)
            if ~isfile(app.BundlePath)
                fprintf("flightReplayApp: no bundle at %s\n", app.BundlePath);
                app.fail("No demo bundle");
                return
            end
            try
                S = load(app.BundlePath, "bundle");
                app.Bundle = S.bundle;
            catch err
                fprintf("flightReplayApp: bundle unreadable: %s\n", ...
                    err.message);
                app.fail("The demo bundle could not be read");
                return
            end
            items = strings(numel(app.Bundle.flights), 1);
            for k = 1:numel(app.Bundle.flights)
                f = app.Bundle.flights(k);
                items(k) = sprintf("%s  -  %s", app.shortId(f.id), f.role);
            end
            app.FlightList.Items = items;
            app.MessageLabel.Text = "";
            app.setTransport(false);
        end

        function fail(app, message)
            app.Bundle = [];
            app.MessageLabel.Text = char(message);
            app.MessageLabel.FontColor = app.Style.colors.maroon;
            app.BadgeLabel.Text = "NO BUNDLE";
            app.BadgeLabel.BackgroundColor = app.Style.colors.muted;
            app.BadgeLabel.FontColor = app.Style.colors.background;
            app.FlightList.Items = "no bundle loaded";
            app.ObservedLabel.Text = "Observed: -";
            app.DetectorLabel.Text = "Detector: -";
            app.DelayLabel.Text = "Detection delay: -";
            app.RoleLabel.Text = char( ...
                "Run exportDemoBundle in the project folder, then reopen the app.");
            app.setTransport(true);
            app.PauseButton.Enable = "off";
        end

        function setTransport(app, disabled)
            state = "on";
            if disabled
                state = "off";
            end
            for h = [app.PlayButton, app.StepButton, app.ResetButton, ...
                    app.SpeedDrop]
                h.Enable = state;
            end
            app.PauseButton.Enable = "on";
        end

        function paintBadge(app, f)
            badge = app.BadgeLabel;
            if isempty(f.winScoreBand)
                badge.Text = "NO SCORES";
                badge.BackgroundColor = app.Style.colors.muted;
                badge.FontColor = app.Style.colors.background;
                app.FlagShown = false;
                return
            end
            if f.flagAny
                badge.Text = "FLAG";
                badge.BackgroundColor = app.Style.colors.maroon;
                badge.FontColor = app.Style.colors.background;
                if ~app.FlagShown
                    app.FlagShown = true;
                    app.pulse();
                end
            else
                badge.Text = "NO FLAG";
                badge.BackgroundColor = app.Style.colors.forest;
                badge.FontColor = app.Style.colors.background;
                app.FlagShown = false;
            end
        end

        function pulse(app)
            if isempty(app.PulseTimer) || ~isvalid(app.PulseTimer)
                app.PulseTimer = timer(Period=0.05, ExecutionMode="fixedRate", ...
                    BusyMode="drop", TasksToExecute=12, ...
                    TimerFcn=@(~, ~) app.pulseStep());
            end
            stop(app.PulseTimer);
            app.PulseCount = 0;
            start(app.PulseTimer);
        end

        function pulseStep(app)
            app.PulseCount = app.PulseCount + 1;
            base = app.Style.colors.maroon;
            if mod(app.PulseCount, 2) == 1
                base = 0.55 * base + 0.45 * app.Style.colors.background;
            end
            app.BadgeLabel.BackgroundColor = base;
            if app.PulseCount >= 12
                stop(app.PulseTimer);
                app.BadgeLabel.BackgroundColor = app.Style.colors.maroon;
            end
        end

        function paintChannels(app, f)
            names = ["Ground speed (m/s)", "Vertical rate (m/s)", ...
                "Track (deg)", "Altitude (m)"];
            for c = 1:4
                ax = app.ChannelAxes(c);
                cla(ax);
                hold(ax, "on");
                plot(ax, f.chanTime / 60, f.chan(:, c), "-", ...
                    Color=app.Style.colors.ink, LineWidth=0.9);
                if f.isEmergency
                    xline(ax, 0, "-.", Color=app.Style.colors.orange, ...
                        LineWidth=1);
                end
                if c == 4
                    xlabel(ax, "Time from first observed 7700 code (min)");
                else
                    ax.XTick = [];
                end
                ylabel(ax, names(c));
                app.styleAxes(ax);
                xlim(ax, f.rangeMinutes);
            end
        end

        function paintScores(app, f)
            app.paintScore(app.Ar1Axes, f, f.winScoreAr1, ...
                app.Bundle.threshold.ar1, "AR(1)", app.Style.arm.time, "-o");
            app.paintScore(app.BandAxes, f, f.winScoreBand, ...
                app.Bundle.threshold.band, "Band power", ...
                app.Style.arm.frequency, "--^");
        end

        function paintScore(app, ax, frame, scores, threshold, name, colour, spec)
            cla(ax);
            hold(ax, "on");
            times = frame.winTime;
            if ~isempty(times)
                plot(ax, times / 60, scores, spec, Color=colour, ...
                    MarkerSize=3, LineWidth=1.1);
                hit = scores > threshold;
                if any(hit)
                    plot(ax, times(hit) / 60, scores(hit), "v", ...
                        MarkerFaceColor=app.Style.colors.maroon, ...
                        MarkerEdgeColor=app.Style.colors.maroon, MarkerSize=5);
                end
                yline(ax, threshold, "--", Color=app.Style.colors.gold, ...
                    LineWidth=1.1);
            end
            ylabel(ax, sprintf("%s score (threshold %.2f)", name, threshold));
            app.styleAxes(ax);
            xlim(ax, frame.rangeMinutes);
        end

        function styleAxes(app, ax)
            S = app.Style;
            ax.Color = S.colors.background;
            ax.XColor = S.colors.muted;
            ax.YColor = S.colors.muted;
            ax.Box = "off";
            ax.FontName = S.fonts.body;
            ax.FontSize = 9;
            ax.Title.Color = S.colors.ink;
            ax.XLabel.Color = S.colors.ink;
            ax.YLabel.Color = S.colors.ink;
            if isprop(ax, "GridColor")
                ax.GridColor = S.colors.hairline;
                ax.GridAlpha = 1;
            end
            grid(ax, "on");
        end

        function buildFigure(app)
            S = app.Style;
            app.UIFigure = uifigure(Name="Flight Replay - Emergency Detection", ...
                Position=[80 80 1240 800], Color=S.colors.background, ...
                KeyPressFcn=@(~, e) app.onKey(e));
            app.UIFigure.CloseRequestFcn = @(~, ~) delete(app);

            main = uigridlayout(app.UIFigure, [5 1]);
            main.RowHeight = {54, "1x", 42, 54, 168};
            main.Padding = [12 12 12 12];
            main.RowSpacing = 8;
            main.BackgroundColor = S.colors.background;

            header = uigridlayout(main, [1 3]);
            header.ColumnWidth = {"1x", 150, 150};
            header.BackgroundColor = S.colors.background;
            header.Padding = [0 0 0 0];
            uilabel(header, Text="Flight Replay", FontName=S.fonts.display, ...
                FontSize=20, FontWeight="bold", FontColor=S.colors.ink);
            app.MessageLabel = uilabel(header, Text="", ...
                FontName=S.fonts.body, FontSize=10, ...
                FontColor=S.colors.muted, HorizontalAlignment="right");
            app.BadgeLabel = uilabel(header, Text="NO FLAG", ...
                FontName=S.fonts.body, FontSize=13, FontWeight="bold", ...
                FontColor=S.colors.background, ...
                BackgroundColor=S.colors.forest, ...
                HorizontalAlignment="center");

            body = uigridlayout(main, [1 3]);
            body.ColumnWidth = {230, "1.15x", "1x"};
            body.BackgroundColor = S.colors.background;
            body.Padding = [0 0 0 0];
            body.ColumnSpacing = 10;

            listPanel = uigridlayout(body, [2 1]);
            listPanel.RowHeight = {22, "1x"};
            listPanel.BackgroundColor = S.colors.background;
            listPanel.Padding = [0 0 0 0];
            uilabel(listPanel, Text="Held-out test records", ...
                FontName=S.fonts.body, FontSize=11, FontColor=S.colors.muted);
            app.FlightList = uilistbox(listPanel, Items="loading", ...
                FontName=S.fonts.body, FontSize=11, ...
                ValueChangedFcn=@(~, e) app.onSelect(e));

            chanGrid = uigridlayout(body, [4 1]);
            chanGrid.RowHeight = {"1x", "1x", "1x", "1x"};
            chanGrid.BackgroundColor = S.colors.background;
            chanGrid.Padding = [0 0 0 0];
            chanGrid.RowSpacing = 6;
            for c = 1:4
                app.ChannelAxes(c) = uiaxes(chanGrid);
            end

            scoreGrid = uigridlayout(body, [2 1]);
            scoreGrid.RowHeight = {"1x", "1x"};
            scoreGrid.BackgroundColor = S.colors.background;
            scoreGrid.Padding = [0 0 0 0];
            scoreGrid.RowSpacing = 6;
            app.Ar1Axes = uiaxes(scoreGrid);
            app.BandAxes = uiaxes(scoreGrid);

            transport = uigridlayout(main, [1 6]);
            transport.ColumnWidth = {90, 90, 130, 90, 90, "1x"};
            transport.BackgroundColor = S.colors.background;
            transport.Padding = [0 0 0 0];
            app.PlayButton = app.button(transport, "Play", @(~, ~) app.play());
            app.PauseButton = app.button(transport, "Pause", ...
                @(~, ~) app.pause());
            app.StepButton = app.button(transport, "Step 10 s", ...
                @(~, ~) app.step());
            app.ResetButton = app.button(transport, "Reset", @(~, ~) app.reset());
            app.SpeedDrop = uidropdown(transport, ...
                Items=["1x", "2x", "5x", "10x"], Value="1x", ...
                FontName=S.fonts.body, FontSize=11, ...
                ValueChangedFcn=@(~, e) app.onSpeed(e));
            uilabel(transport, Text="Space plays or pauses, S steps, R resets", ...
                FontName=S.fonts.body, FontSize=10, FontColor=S.colors.muted);

            status = uigridlayout(main, [2 2]);
            status.RowHeight = {24, 24};
            status.ColumnWidth = {"1x", "1x"};
            status.BackgroundColor = S.colors.background;
            status.Padding = [0 0 0 0];
            app.ObservedLabel = app.statusLabel(status, "Observed: -");
            app.DelayLabel = app.statusLabel(status, "Detection delay: -");
            app.DetectorLabel = app.statusLabel(status, "Detector: -");
            app.RoleLabel = app.statusLabel(status, "");

            app.ReplayTable = uitable(main, Data=table(), ...
                FontName=S.fonts.body, FontSize=10, ...
                ColumnWidth={90, 100, 110, 110, 100});
        end

        function s = shortId(~, id)
            %SHORTID - The aircraft and callsign part of a record identifier.
            parts = split(string(id), "_normal_");
            s = parts(1);
        end

        function b = button(app, parent, text, callback)
            b = uibutton(parent, Text=text, ButtonPushedFcn=callback, ...
                FontName=app.Style.fonts.body, FontSize=11, ...
                BackgroundColor=app.Style.colors.navy, ...
                FontColor=app.Style.colors.background);
        end

        function l = statusLabel(app, parent, text)
            l = uilabel(parent, Text=text, FontName=app.Style.fonts.body, ...
                FontSize=11, FontColor=app.Style.colors.ink);
        end

        function onSelect(app, event)
            app.pause();
            items = string(app.FlightList.Items);
            app.selectFlight(find(items == string(event.Value), 1));
        end

        function onSpeed(app, event)
            app.SpeedMultiplier = str2double(erase(event.Value, "x"));
        end

        function onKey(app, event)
            switch event.Key
                case "space"
                    if app.Playing
                        app.pause();
                    else
                        app.play();
                    end
                case "s"
                    app.step();
                case "r"
                    app.reset();
            end
        end

        function stopTimers(app)
            for t = [app.Timer, app.PulseTimer]
                if ~isempty(t) && isvalid(t)
                    stop(t);
                    delete(t);
                end
            end
        end

    end

    methods (Static, Access = private)

        function p = defaultBundlePath()
            % The app lives in project/app in the repository and flat in the
            % project folder on MATLAB Drive, so the bundle is found by
            % walking up from this file instead of assuming one layout.
            folder = fileparts(mfilename("fullpath"));
            rel = fullfile("results", "project", "stage_f", ...
                "demo_bundle.mat");
            p = "";
            for k = 1:5
                candidate = fullfile(folder, rel);
                if isfile(candidate)
                    p = candidate;
                    return
                end
                if strlength(p) == 0
                    p = candidate;
                end
                parent = fileparts(folder);
                if strcmp(parent, folder)
                    break
                end
                folder = parent;
            end
        end

    end
end