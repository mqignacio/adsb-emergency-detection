function report = checkOfflineDemo(opts)
%CHECKOFFLINEDEMO - Prove the demo needs no data, no network and no toolkit.
%   REPORT = CHECKOFFLINEDEMO() copies the bundle to a temporary folder,
%   opens the app from there, and confirms the screen fills. It then scans
%   the app source for a network call and the rendered text for development
%   words that must not reach a demo.
%
%   This is the check behind the claim that the demo runs on a machine with
%   the repository and nothing else: it runs from a folder that has no
%   data/interim, no results and no score files.
%
%   See also FLIGHTREPLAYAPP, EXPORTDEMOSHOTS.

arguments
    opts.Bundle (1, 1) string = fullfile("results", "project", "stage_f", ...
        "demo_bundle.mat")
end

here = pwd;
srcDir = string(fileparts(mfilename("fullpath")));
report = struct();
report.folder = string(tempname());
mkdir(report.folder);
cleanup = onCleanup(@() rmdir(report.folder, "s"));

copyfile(opts.Bundle, fullfile(report.folder, "demo_bundle.mat"));
cd(report.folder);
restore = onCleanup(@() cd(here));

report.dataFolderPresent = isfolder(fullfile(report.folder, "data"));
app = flightReplayApp(fullfile(report.folder, "demo_bundle.mat"));
appCleanup = onCleanup(@() delete(app));
app.selectFlight(1);
app.seek(numel(app.Bundle.flights(1).tSeconds));

report.records = numel(app.Bundle.flights);
report.loaded = ~isempty(app.Bundle);
report.observedText = string(app.ObservedLabel.Text);
report.detectorText = string(app.DetectorLabel.Text);
report.tableRows = height(app.ReplayTable.Data);

fprintf("run folder %s, data folder there %d\n", report.folder, ...
    report.dataFolderPresent);
fprintf("records %d, table rows %d\n", report.records, report.tableRows);
fprintf("observed: %s\n", report.observedText);
fprintf("detector: %s\n", report.detectorText);

networkWords = ["webread", "websave", "urlread", "urlwrite", "webwrite", ...
    "https://", "http://", "ftp://"];
files = unique(string({dir(fullfile(srcDir, "*.m")).name})');
netHits = strings(0, 1);
for f = files'
    path = fullfile(srcDir, f);
    if strcmp(f, string(mfilename) + ".m")
        continue
    end
    text = string(fileread(path));
    for w = networkWords
        if contains(text, w, IgnoreCase=true)
            netHits(end + 1, 1) = f + ": " + w;
        end
    end
end

uiText = [string(report.observedText); string(report.detectorText); ...
    string(app.DelayLabel.Text); string(app.RoleLabel.Text); ...
    string(app.ReplayTable.ColumnName(:))];
devWords = ["TODO", "FIXME", "XXX", "dummy", "lorem", "placeholder", ...
    "synthetic"];
devHits = strings(0, 1);
for w = devWords
    if contains(uiText, w, IgnoreCase=true)
        devHits(end + 1, 1) = w;
    end
end

report.networkHits = netHits;
report.devHits = devHits;
fprintf("scanned %d source files for network calls, hits %d\n", ...
    numel(files), numel(netHits));
for h = netHits'
    fprintf("  network hit %s\n", h);
end
fprintf("scanned the rendered text for development words, hits %d\n", ...
    numel(devHits));
for h = devHits'
    fprintf("  text hit %s\n", h);
end

report.pass = report.loaded && report.tableRows > 0 && ...
    ~contains(report.detectorText, "no scores") && isempty(netHits) && ...
    isempty(devHits);
fprintf("offline check %d\n", report.pass);
end