# Project Pipeline — Time-Domain vs Frequency-Domain Emergency Detection

MATLAB implementation of the AI 321 mini-project (topic N6). The pipeline reads OpenSky ADS-B
data, preprocesses both sources onto one grid, and will compare a time-domain detector against a
frequency-domain detector under one protocol.

The whole pipeline is complete: data preparation, the window and flight-level split, the
time-domain arm, the spectral detectors, the evaluation figures, and the offline replay demo.
The implementation report (R1 to R5) is next.

Verified results so far, all at a one percent target window false-alarm rate chosen on validation
normal windows. Time arm: AR(1) innovation detection reaches 35 of 109 test emergency flights
(32.1 percent) at a 0.27 percent window false-alarm rate with a median delay of 0 s; the
state-space variant reaches 14 of 109 (12.8 percent) at 0.68 percent and is numerically fragile.
Frequency methods: the band-power baseline reaches 53 of 109 (48.6 percent) at 0.95 percent with a
0 s delay and the STFT classifier 1 of 109 (0.9 percent) at 2.18 percent. The raw-sequence LSTM
autoencoder reaches 33 of 109 (30.3 percent) at 1.09 percent with a 0 s delay; it reads the raw
four-channel windows, not a spectrum. The STFT arm separates pre-onset
from post-onset windows on held-out training flights at 70.6 percent and then fails to transfer
to the test flights, and it is reported as measured.

## Environment

MATLAB Online R2026b Update 2 (26.2.0.3468271, 121 products). Required toolboxes: Signal
Processing, System Identification, Deep Learning, Statistics and Machine Learning. `kalman` is
absent on this release, so the innovation recursion is written in project code.

## Run order

1. `addpath(genpath("/MATLAB Drive/ai321_project"))`
2. `runtests("tests")` — expect 79 passed, twelve of them for the demo app and four for the
   time-arm driver.
3. `prepareFlightData` — loads both sources, writes the summaries and the shift table.
4. `type results/project/stage_a/distribution_shift.csv` — the shift result.
5. `buildAnalysisWindows` — builds the windows and the split.
6. `evaluateTimeDomainDetectors` — runs the time-domain arm and writes the results table. Fitting is
   checkpointed per batch, so an interrupted run resumes where it stopped. To bound the work
   per session, pass a batch limit: `evaluateTimeDomainDetectors(MaxBatches=2)`, and repeat until it prints the
   results table. A checkpoint lives at
   `data/interim/project/stage_c/checkpoint_<arm>.mat`; delete it to start the arm again.
7. `evaluateSpectralAndSequenceDetectors` — runs the frequency and raw-sequence arms on the same windows and writes
   `results/project/stage_d/frequency_arm_results.csv` and `operating_points.csv`. Each arm is
   checkpointed and each completed arm is cached in
   `data/interim/project/stage_d/results_<arm>.mat`, so an interrupted run resumes and a
   finished arm is not recomputed. Run one arm at a time with `evaluateSpectralAndSequenceDetectors(Arms="band")`,
   `Arms="stft"` or `Arms="lstm"`. To probe the training call without training the real
   network, use `evaluateSpectralAndSequenceDetectors(Arms="lstm", LstmSmokeEpochs=2, LstmMaxWindows=300)`.
   `project/probes/probe_stage_d.m` and `probe_stage_d_lstm.m` print the function and shape
   checks the arm depends on.
8. `generateEvaluationFigures` — writes the five figures as vector `*-paper.pdf` plus 300-dpi PNG
   previews, their alt texts, a figure manifest and
   `results_table.md` under `results/project/stage_e/`. It reproduces every operating point from
   the score files before drawing, and stops if one disagrees. MATLAB Online cannot read a PNG,
   so the palette gate runs outside MATLAB:
   `.venv/bin/python scripts/check_figure_palette.py`.
9. `exportDemoBundle` — writes `results/project/stage_f/demo_bundle.mat` (116 KB, five test
   records) and its manifest. Run it where `data/interim` lives.
10. `flightReplayApp` — the demo. It reads the bundle only, so it runs on a machine with the
   repository and nothing else. `exportDemoShots` writes the five print stills and
   `checkOfflineDemo` proves the offline claim.
11. `ignacio_ai321_project` — the implementation report, in two forms. The plain script
   `ignacio_ai321_project.m` runs as-is. The Live Script `ignacio_ai321_project.mlx` holds the same
   text and is the version to read. Either one runs the whole pipeline and the test suite and
   leaves the five evaluation figures open for inline display; `generateEvaluationFigures(KeepOpen=true)`
   is the only difference from the plain stage order above.

## Inputs

| Source | Where | Notes |
| :---- | :---- | :---- |
| Emergency flights | `/MATLAB Drive/ai321_project_proposal/squawk7700_trajectories.parquet` | 4,344,359 rows, 832 flights. Found automatically under MATLAB Drive. |
| Normal flights | `/MATLAB Drive/ai321_data/normal/normal_*.csv` | Four 30 minute windows, June 2023, 431,068 rows. |

The normal files are produced on the workstation by `scripts/fetch_normal_flights.sh`, which
queries the OpenSky Trino database. They are not in git because `data/` is ignored. The query for
each file is committed at `project/sql/normal_<stamp>.sql`, and `results/project/stage_a/normal_manifest.csv`
records each file's row count, size, and sha256.

## Files

| File | Purpose |
| :---- | :---- |
| `preprocessFlight.m` | The single shared preprocessing path: sort, drop missing and impossible rows, remove repeated timestamps, unwrap the track, resample to a 10 s grid, leave a gap longer than 120 s as NaN. |
| `loadEmergencyFlights.m` | Reads the parquet, converts knots, feet per minute and feet to SI, takes the onset from the first 7700 row, and calls the preprocessing. |
| `loadNormalFlights.m` | Reads the normal CSVs with forced column types, groups by aircraft address, drops any group carrying 7700, and splits a group at a gap into separate segments. |
| `prepareFlightData.m` | Drives both loaders and writes the summaries, the shift table, and the segment MAT file. |
| `buildWindows.m` | Cuts records into fixed windows; emergency windows are aligned to the onset. |
| `splitWindows.m` | Assigns each record to train, validation, or test with a fixed seed. |
| `fitRecordModels.m` | Fits the per-record reference model: AR(1) per channel, and a standardised state-space model. |
| `windowLevels.m` | Innovation level of every window and channel. |
| `recordBaselines.m` | Median pre-change level per record and channel. |
| `channelFloors.m` | Per-channel floor from normal training windows. |
| `baselineScores.m` | The time-domain score: window level against its record baseline. |
| `evaluateTimeDomainDetectors.m` | Runs the time-domain arm, selects the threshold on validation, evaluates on test. |
| `frequencyBands.m` | The three fixed bands: 0 to 0.001, 0.001 to 0.005, 0.005 to 0.05 Hz. |
| `bandIndex.m` | The one boundary rule: which frequency bins belong to a band, with the last band taking Nyquist. |
| `bandPower.m` | Band power of one 120-by-4 window: 4 channels by 3 bands, from the Hann periodogram. |
| `windowBandPower.m` | Band power of every window as 12 channel-band features, batched and checkpointed. |
| `bandPowerScores.m` | The frequency-domain score, built on the same baseline shape as the time arm. |
| `stftFeatures.m` | 24 short-time Fourier features per window: mean and peak power in each band per channel. |
| `windowStftFeatures.m` | The same features for every window, batched and checkpointed. |
| `trainStftClassifier.m` | Ridge logistic classifier trained on within-emergency labels only. |
| `stftScores.m` | Post-onset probability of every window from the trained classifier. |
| `trainLstmAutoencoder.m` | Small sequence-to-sequence LSTM autoencoder trained on normal windows, saved to disk. |
| `lstmScores.m` | Per-channel reconstruction error of every window. |
| `detectorMetrics.m` | The shared metrics: flight detection, both false-alarm rates, median delay. |
| `operatingPoints.m` | Thresholds and metrics at several target false-alarm rates. |
| `evaluateSpectralAndSequenceDetectors.m` | Runs the frequency and raw-sequence arms, caches each arm, and writes both tables. |
| `upflightStyle.m` | The figure style: brand tokens as RGB, font resolution with a documented fallback, at least 8 pt in-figure text, the CC BY 4.0 license mark, and the axes and export helpers (vector PDF or 300-dpi PNG). |
| `generateEvaluationFigures.m` | The single figures entry point: five figures as `*-paper.pdf` plus PNG previews, alt texts, figure manifest and the results table. `KeepOpen=true` leaves the figures open for inline display. |
| `refreshResultMetadata.m` | Metadata-only text refresh of the two spectral and sequence result tables, with a numeric no-drift proof. |
| `resultMetadataMap.m` | The single approved old-to-new metadata string map both refresh paths share. |
| `ignacio_ai321_project.m` | The implementation report: one Live Script that runs the whole pipeline and the test suite, with a discussion after each result. |
| `checkFigurePalette.m` | The palette gate inside MATLAB; skips itself when the release has no PNG decoder. |
| `scripts/check_figure_palette.py` | The same gate outside MATLAB, accepting a blend of two brand tokens as legitimate antialiasing. |
| `app/exportDemoBundle.m` | Selects five test records, writes the offline bundle and its manifest. |
| `app/replayFrame.m` | All replay state and wording for one cursor position; the app only paints it. |
| `app/advanceCursor.m` | Cursor movement, clamped at the end, never wrapping. |
| `app/flightReplayApp.m` | The demo: layout, transport, timer, flag pulse, status and table. |
| `app/exportDemoShots.m` | Five print stills, one per record, at the frame that matters. |
| `app/checkOfflineDemo.m` | Runs the app from a temporary folder with no data and scans for network and development terms. |
| `tests/` | Class-based unit tests for the preprocessing and the normal loader. |
| `sql/` | The committed Trino queries for the normal pull, plus the diagnostic queries used during acquisition. |
| `probes/` | Development probes. Not part of any deliverable. |

## Seeds and determinism

Data preparation has no random step, so no seed is set. Any later step that samples, shuffles, splits, or
trains must set `rng(<fixed seed>, "twister")` at its entry point and record the value here.

| Stage | Seed | Used for |
| :---- | :---- | :---- |
| B | 20261129 | Record-level split |
| D | 20261129 | Classifier inner holdout and LSTM training split and initialisation |

## Fixed parameters

| Parameter | Value | Reason |
| :---- | :---- | :---- |
| Grid step | 10 s | Matches the documented snapshot cadence and the pilot blocks. |
| Longest bridged gap | 120 s | Longer gaps become NaN rather than an invented line. |
| Physical bounds | 0-400 m/s speed, 50 m/s vertical rate, -500 to 16000 m altitude | Rejects corrupt rows. 3,746 of 4,344,359 emergency rows fall outside. |
| Normal minimum samples | 120 (20 min) | Keeps a segment long enough to hold a 20 minute analysis window. |

## Measured detector design

The time arm compares each window's innovation level against the median level of its own
pre-change windows, with a per-channel additive floor. A rolling comparison between consecutive
windows was measured first and carried no signal: emergency post-onset windows scored a median
of 0.097 against 0.108 for normal windows. The reason is recorded in
`resources/project/data_schema.md` and the design choice follows from it.

The spectral detectors reuse that shape with band power in place of the innovation level: 12
channel-band features, each compared with the median of the record's label-zero windows, floors
from training normal windows, and the largest log ratio as the score. Measured floors span 8.26
orders of magnitude across the 12 features (9.5e7 for the highest and 0.528 for the lowest), which
is why the floor is per feature and not global.

Two frequency methods and one raw-sequence method were run on the same windows. Band power is the
strongest, the raw-sequence LSTM autoencoder matches the AR(1) arm, and the STFT classifier fails
the transfer test because its learned direction also responds to 2023 European normal windows.
All three numbers are in `results/project/stage_d/`.

## Known limits

1. The normal flights are from June 2023, about four years after the emergency set, which spans
   2018-2020. The 2019-era partitions are not readable for this account, and the weekly snapshot
   files are no longer hosted. The distribution-shift table is reported beside every false-alarm
   number because of this gap.
2. "Normal" means no observed 7700 code in the selected record. It does not mean the flight had
   no emergency.
3. The normal flights cover one region, Europe 45-52 N and 0-10 E, while the emergency flights
   are worldwide.
4. The 7700 squawk time is the onset stand-in, so every delay figure is a delay from the
   first observed code, not from the underlying failure.
5. A 30-sample STFT window resolves 0.0033 Hz, so the two lowest bands sit at or below its
   resolution limit and those features mostly carry window leakage. That limits the STFT arm
   independently of the classifier, and it is stated with the result.
6. The band-power score is a ratio against the record's own pre-change median, so a record
   whose baseline band power is already large is harder to move. The floors are taken from
   training normal windows and are not tuned per arm.
7. The interim MAT files under `data/` are the only copy of the loaded data and the windows, and
   they are not versioned. `windows.mat` became unreadable once during the spectral run while its size
   stayed at 115,994,561 bytes, so a size check is not enough to detect damage. The recovery is
   `buildAnalysisWindows`, which rebuilds it from `stage_a_segments.mat` in under a minute and reproduces
   the same split because the seed is fixed. `project/hat_checklist_frequency_domain_evaluation.md` step 10 is the
   header check to run before a long job.
8. The figures render in Arial. The brand asks for Optima and Source Sans 3 and neither is
   installed on MATLAB Online, so `upflightStyle` resolves the stack and the run prints the
   fallback every time. This is a recorded stand-in, not a silent substitution.
9. MATLAB Online cannot decode a PNG, so the palette gate is split: `checkFigurePalette.m` skips
   itself with a printed note and `scripts/check_figure_palette.py` does the work. A figure can
   therefore pass the MATLAB run and still fail the gate; run both.
10. MATLAB Online cannot capture a uifigure: `exportapp` hangs the graphics client and
   `exportgraphics` refuses a figure that holds UI components. The five demo stills are therefore
   print figures drawn from the same replay state, and the app screen is captured by hand. The
   UI automation driver also cannot lock a uifigure, so the two gesture tests call the callbacks
   directly.
11. The laptop has no MATLAB install, so the demo runs in MATLAB Online through a browser and
   needs network at the venue. `results/project/stage_f/shots/` holds five stills and two app
   screens as the fallback.