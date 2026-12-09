# Time-Domain versus Frequency-Domain Detection of In-Flight Emergencies from ADS-B Flight Tracks

Michael Q. Ignacio, Artificial Intelligence Program, University of the Philippines Diliman.

This repository holds the MATLAB pipeline and the recorded results for a comparison of
time-domain and frequency-domain detectors. The detectors watch ADS-B flight tracks and look for
the moment a flight starts to depart from its own normal motion. The comparison runs five
detectors on the same flights, the same analysis windows, the same split, and the same metrics.

## What this repository contains

- The MATLAB pipeline that loads both flight sources, preprocesses them onto one 10 s grid, builds
  analysis windows, splits the records, and scores five detectors.
- The unit test suite for the pipeline and the offline demo.
- The offline replay demo app and its data bundle.
- The recorded result tables, the figures, the figure alt text, and the evaluation reports.
- The implementation report source, `project/ignacio_ai321_project.m`, and its exported Live
  Script when present.
- The project figure style, `brands/upflight/`, which the figures use.
- Two Python checkers: one recomputes every published number from the recorded score files, and
  one checks the figure colours.

## What this repository does not contain

- Raw or intermediate flight data. The emergency set and the normal set are large third-party
  data. See Data below.
- The manuscript, its LaTeX sources, and its compiled PDFs. The manuscript is a separate
  deliverable.
- The IEEE class and bibliography style files. They are third-party assets and are not
  redistributed here.
- Credentials, access tokens, and the private working files of the author.

## Directory map

| Path | Contents |
| :---- | :---- |
| `project/` | The MATLAB pipeline, the tests, the demo app, the SQL queries, and the checklists. |
| `project/app/` | The offline replay demo and its export and check functions. |
| `project/tests/` | The class-based unit tests. |
| `project/sql/` | The Trino queries that produced the normal-flight extracts. |
| `results/project/` | The recorded result tables, figures, and evaluation reports. |
| `brands/upflight/` | The figure style tokens and the style rules. |
| `scripts/` | The Python checkers and the data acquisition helpers. |

The result folders keep the original working labels `stage_a` to `stage_f`. The table below gives
the task each label stands for, because the labels come from the author's internal plan.

| Folder | Task |
| :---- | :---- |
| `results/project/stage_a/` | Load both sources, preprocess, and record the distribution shift. |
| `results/project/stage_b/` | Build the analysis windows and the flight-level split. |
| `results/project/stage_c/` | Score the time-domain detectors. |
| `results/project/stage_d/` | Score the spectral detectors and the raw-sequence baseline. |
| `results/project/stage_e/` | Draw the evaluation figures and write the results table. |
| `results/project/stage_f/` | Export the offline demo bundle and the demo stills. |

## Requirements

MATLAB Online R2026b Update 2, version 26.2.0.3468271, with 121 products installed. The pipeline
needs the Signal Processing Toolbox, the System Identification Toolbox, the Deep Learning Toolbox,
and the Statistics and Machine Learning Toolbox. The `kalman` function is absent on this release,
so the innovation recursion is written in project code.

The Python checkers need Python 3.11 or newer. This repository pins the environment in
`pyproject.toml` and `uv.lock`. The checks were last run on Python 3.12.13.

## Quickstart in MATLAB

Run the steps in this order. Each step writes its output under `results/project/` and its large
intermediate data under `data/interim/project/`.

1. Put the code on the path and run the tests.

   ```
   addpath(genpath("/MATLAB Drive/ai321_project"))
   runtests("tests")
   ```

   Expected result: 79 passed, 0 failed, 0 incomplete.

2. `prepareFlightData` loads the emergency parquet and the normal CSV files, converts the units,
   preprocesses both sources, and writes the summaries, the distribution-shift table, and the
   segment MAT file.

3. `buildAnalysisWindows` cuts both sources into 120-sample windows on a 10 s grid and assigns
   every record to train, validation, or test with a fixed seed.

4. `evaluateTimeDomainDetectors` fits the per-record reference models, scores every window, selects
   the threshold on validation normal windows, and evaluates on the test records. Fitting is
   checkpointed per batch, so an interrupted run resumes. Pass `MaxBatches=2` to bound the work
   per session, and repeat until it prints the results table.

5. `evaluateSpectralAndSequenceDetectors` runs the band-power detector, the STFT classifier, and the
   LSTM autoencoder on the same windows. Run one detector at a time with `Arms="band"`,
   `Arms="stft"`, or `Arms="lstm"`. Each finished detector is cached.

6. `generateEvaluationFigures` reads the recorded score files, reproduces every operating point
   before it draws, and writes the five figures as vector PDF plus 300 dpi PNG, their alt text, the
   figure manifest, and the results table. It stops if a reproduced number disagrees with the
   recorded table.

7. `exportDemoBundle` writes the offline demo bundle and its manifest. `flightReplayApp` runs the
   demo. `checkOfflineDemo` proves the demo reads the bundle only.

8. `ignacio_ai321_project` is the implementation report, and it ships in two forms. The MATLAB
   script `ignacio_ai321_project.m` runs as a plain script. The Live Script
   `ignacio_ai321_project.mlx` holds the same text and is the version to open for reading. Both run
   the whole pipeline and the test suite and leave the five evaluation figures open for inline
   display.

The two data paths are the only inputs you set. The report finds the project root by looking for
`prepareFlightData.m`, and it accepts both the repository layout and the flat MATLAB Drive layout.

## Run the checks in Python

The first checker recomputes every published number from the recorded score files. It rebuilds all
20 operating points from the window scores, checks the score coverage, and rebuilds the case-study
delays.

```
uv sync
uv run python scripts/recompute_results_of_record.py
```

Expected result: `RESULT: PASS` and `[independent] mismatches=0`.

The second checker reads every figure PNG and confirms that each colour sits on the project
palette, allowing a blend of two brand colours as legitimate antialiasing.

```
uv run python scripts/check_figure_palette.py
```

MATLAB Online cannot decode a PNG on this release, so this check must run outside MATLAB. The
in-MATLAB gate, `project/checkFigurePalette.m`, skips itself with a printed note.

## Data

The pipeline reads two flight sources. Neither is in this repository.

The emergency set is the OpenSky squawk 7700 trajectory set used in the OpenSky Report 2020. It
holds 832 flights and 4,344,359 ADS-B points. The reference is M. Olive et al., "OpenSky Report
2020," in the proceedings of the 2020 IEEE/AIAA Digital Avionics Systems Conference. Request the
data from OpenSky through their official channel. This repository does not redistribute it.

The normal set is four 30 minute OpenSky state-vector extracts from June 2023, over Europe between
45 and 52 degrees north and 0 and 10 degrees east. They hold 431,068 rows. You can rebuild them
with `scripts/fetch_normal_flights.sh`, which queries the OpenSky Trino endpoint. The query for
each extract is committed under `project/sql/`, and `results/project/stage_a/normal_manifest.csv`
records each file's row count, byte size, and SHA-256. You need your own OpenSky account and your
own Trino credentials. The helper scripts read the credentials from files outside this repository.

## Results of record

All numbers below are recorded from MATLAB Online runs and are reproduced by the Python checker
from the committed score files. All are at a 1 percent target window false-alarm rate, chosen on
validation normal windows, and scored on the same 109 test emergency flights.

| Detector | Domain | Detected | Window false-alarm rate | Median delay |
| :---- | :---- | ----: | ----: | ----: |
| AR(1) innovation floor | time | 35 of 109 (32.1 percent) | 0.27 percent | 0 s |
| State-space Kalman floor | time | 14 of 109 (12.8 percent) | 0.68 percent | 300 s |
| Band-power floor | frequency | 53 of 109 (48.6 percent) | 0.95 percent | 0 s |
| STFT logistic classifier | frequency | 1 of 109 (0.9 percent) | 2.18 percent | 2100 s |
| LSTM autoencoder | raw sequence | 33 of 109 (30.3 percent) | 1.09 percent | 0 s |

Two readings matter. Band power detects the most flights at this budget, but its realized window
false-alarm rate is higher than the AR(1) arm, so this is not a win at an equal realized
false-alarm rate. AR(1) detects more flights at the 5 percent and 10 percent budgets, at 66
against 58 and 69 against 66. The full set of operating points is in
`results/project/stage_d/operating_points.csv` and in `results/project/stage_e/results_table.md`.

## The offline demo

`flightReplayApp` reads one 116 KB bundle, `results/project/stage_f/demo_bundle.mat`, and nothing
else. It replays five held-out test records: one flagged by both arms, one missed by both, one
flagged 20 minutes late by the frequency arm, one normal record with a false flag, and one clean
record. Start it from the repository root with the code on the path:

```
addpath(genpath("project"))
flightReplayApp
```

`project/checkOfflineDemo.m` copies the app and the bundle into a temporary folder, runs the app
with no data folder present, and fails if it finds a network call or a development term.

## How this repository was verified

The two Python checks were re-run inside the packaged tree on 2026-12-09, and both passed. The
results recomputation printed `RESULT: PASS` with `[independent] mismatches=0` over all 20 operating
points. The figure palette gate printed `5 of 5 figures passed`. The content scan covered 119 files
and found no credential, private-path, or identity match; its 45 long-hexadecimal hits are all
64-character artifact hashes, 4 in `results/project/stage_a/normal_manifest.csv` and 41 in
`results/project/stage_e/paper_export_validation.md`, and each was read by hand. `checkcode` reports
no messages on `prepareFlightData.m`, `evaluateTimeDomainDetectors.m`, or
`ignacio_ai321_project.m`, in either report form.

The MATLAB numbers were re-executed from this code in MATLAB Online on 2026-12-08, through a
copy-and-paste relay, because this machine has no MATLAB installation. The suite printed 79 passed,
0 failed, 0 incomplete. The eleven result files the re-run rewrote are byte-identical to the
previously released copies: the three stage A tables, both stage C score files with the time-arm
table, and the three stage D score files with both of its tables. The alt texts, the figure manifest
and the results table are byte-identical as well. The figures were re-rendered from the same scores:
their PNG pixels are identical, and the PDFs differ only in the export timestamp and document
identifier that MATLAB writes into every export.

## Known limits

1. The normal flights are from June 2023. The emergency flights span 2018 to 2020. The older
   OpenSky partitions are no longer readable for this account, and the weekly snapshot files are no
   longer hosted. The distribution-shift table is reported beside every false-alarm number because
   of this gap.
2. A normal record means a record with no observed 7700 code. It does not mean the flight had no
   emergency.
3. The normal flights cover one region, Europe, while the emergency flights are worldwide.
4. The 7700 squawk time stands in for the onset, so every delay is measured from the first observed
   code and not from the underlying failure.
5. A 30-sample STFT window resolves 0.0033 Hz. The two lowest frequency bands sit at or below that
   limit, so those features mostly carry window leakage. This limits the STFT detector on its own,
   independently of the classifier.
6. The band-power score is a ratio against the record's own pre-change median. A record whose
   baseline band power is already large is harder to move.
7. The figures render in Arial. The style asks for Optima and Source Sans 3, and neither font is
   installed on MATLAB Online, so the style helper falls back and prints the fallback on every run.

## License

The MATLAB and Python code is released under the MIT License. See `LICENSE`.

The documentation, the figures, and the result tables are released under the Creative Commons
Attribution 4.0 International License. See `LICENSE-docs.md`.

Third-party material keeps its own terms. The OpenSky data is not redistributed here. The IEEE
class and bibliography style files are not redistributed here.

## Citation

Cite the repository with the metadata in `CITATION.cff`. If you use the results, cite the
manuscript as well.

```
https://github.com/mqignacio/adsb-emergency-detection
```