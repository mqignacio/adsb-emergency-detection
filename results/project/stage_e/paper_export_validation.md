# Paper figure export validation — task 05.2

Created: 2026-12-04 11:07 PST

Purpose: baseline hashes and verification evidence for tasks/05.2-paper_figure_exports.md.
Detector score CSVs must remain byte-identical. Stage D result tables may change only in
approved metadata text columns (emergency_period, note). Stage E figures are regenerated as
vector -paper.pdf plus 300-dpi PNG previews.

## Pre-change secret and git checks

- Secret-path check: project/private/ and .firecrawl/ are untracked and ignored (git ls-files empty; check-ignore rules .gitignore:183 and .gitignore:170).
- Content scan: credential keyword hits inspected in credential-handling scripts and docs — all keyword/env-var references, no literal values. Long-run hits in machine_exercises/me04,me05 .m files classified as embedded figure payload data (base64-shaped, no jwt/hex64/key-id patterns). No leaks found.
- Working tree clean before first change commit (git status --porcelain empty at session start).

## Baseline sha256 (pre-change)

```
6bc3649753f521fa713bba555ea0048f4f92dc78fc23d3e7c9dbce65bee40da2  results/project/stage_a/distribution_shift.csv
d0803e759e147b3c60514b3d6cc64813b1ea1b28b62a635d07898b50c2fe7873  results/project/stage_b/windows_manifest.csv
d2b48b0fbe6b5a976d07405cc4fa3a12a112b7a1335f99afac0ba6930479877e  results/project/stage_c/scores_ar1.csv
242076559a99acf50312be8256168147f173f39af45c9d38cc575f7d13530b27  results/project/stage_c/scores_ss.csv
aa20b97cce6957103a9aa11be8102f14b7e0fc7b0e7770755ff13fd2231584cf  results/project/stage_c/time_arm_results.csv
e99da7285180556463985d8a2843431a1a902a862effd45bfd3463da9d290f30  results/project/stage_d/frequency_arm_results.csv
4716906d0699a9209354ead43b3ed6defa02d5a2489e43de5b80872b80977936  results/project/stage_d/operating_points.csv
9f4dd0b52fdef1a5c1beb148164d5e2530e99def919703478ee09846219da3ea  results/project/stage_d/scores_band.csv
6534386c45feeef7e9bb20a4e2dc707344830d920bb01e9977b1614b707887cb  results/project/stage_d/scores_lstm.csv
2bce6b769651835fef250e68cfb7c37405877962bb16eff4f195f659bfc6643f  results/project/stage_d/scores_stft.csv
b70a41d2eecf72ce6bb9ffc817553e466f19f66d50fb592ad71b297136f1d330  results/project/stage_e/figure_manifest.csv
87cf2296b1817a5154c6b92773266a95e2c4ae454d79901c02e6bbc0ff33e07b  results/project/stage_e/results_table.md
d4fddbe24a96c0c89cf77d6bc4f09c797cf267b46e549b07afde30644ffd5c01  results/project/stage_e/stage_e_report.md
0016ae575f331fb76ae86254e12502cc6b97d9711e9be9389e3084466ea3b415  results/project/stage_e/figures/fig1_detection_vs_false_alarm.png
2338f42e436b9ffb88ba8a10587c9ff3dd2b4a3f3ce38e68efebedfaeadfec38  results/project/stage_e/figures/fig2_detection_within_delay.png
5a8a8d8764a80f7af2968ffd7cd317b425f3cb56fa8805a515c053397f86ffc4  results/project/stage_e/figures/fig3_detected_emergency.png
ac4b6968f929d3d3503507d96d295093c81f209fd2fd4634995f146e5d66f6d5  results/project/stage_e/figures/fig4_normal_records.png
30a4ceef80df6a3fbdd2bd41ff6187188e75ed374b03651e14360c83c7cca727  results/project/stage_e/figures/fig5_distribution_shift.png
c1be0abcc45e4cc3552f8ce577e796fd01aacaca859c62370b55aa6a992dcfb8  results/project/stage_e/figures/fig1_detection_vs_false_alarm_alt.txt
94cae0f1f2c1bd476fe477b1e6b6001f102a6c04b0e4fc74b8bcb8c22c4ba9ac  results/project/stage_e/figures/fig2_detection_within_delay_alt.txt
337f022487921e3a0bbcbc1d81b3953d3b90b9a4588081e63113c90211dbf32e  results/project/stage_e/figures/fig3_detected_emergency_alt.txt
e6040b3ead598af009d3346822b726c9f84bfec7ef4b521f43542c7737cd03bc  results/project/stage_e/figures/fig4_normal_records_alt.txt
8ae8717d0e70e4e346cbfaaeaeccbad8183cb6313ffc9a0f388d181872803855  results/project/stage_e/figures/fig5_distribution_shift_alt.txt
a9a71b5e57846e09132b216728b3a4f26bc9f71e698798043dff4dbd0d76715b  doc/generated/delay_coverage_ieee.tex
f855f1df26d2e1e1b82e83f6f2f7f64a932cef4ee62c0ea3152ce2062b8cf40b  doc/generated/distribution_shift_ieee.tex
c448e118245c61d4f62dcae9c9b53bb5b1fecc6ed1ee89efde9453cb8f9f2bd5  doc/generated/results_table_ieee.tex
965dfa8a1aef18350a5bd07543c8de252d0f1a7df64f7071b2254e93d3d6b11f  doc/generated/score_coverage_ieee.tex
9b8c294fba099c2875af9bbdd25d310410c9b4201b1ce3f928309f89ee00166c  doc/generated/supplement_operating_points.tex
291d5e237772c9058b9346dd116ff1454f2098b4f03f162908222d1395126e2d  doc/figures/fig0_pipeline.svg
5c319897bb399639d9835ac96206bbb4a2f022bc4f5cce9c7b41b1548dc4c906  doc/figures/fig0_pipeline.pdf
b380deae7b8c6bb1761a90e7e421da51f9baf87327851a42db47f97172fe2f23  doc/figures/fig0_pipeline.png
d0c9c9b0c292a553b9056ecbf04d4321b39848bd8704551e4d2690a31b0cdff8  doc/figures/fig0_pipeline_alt.txt
d403faabdddafad2ea02d4690a7549bb4ac52b98ff2cedc2d9922935f99d4934  doc/main.pdf
970891fddd96c62abaf18bb67676857ea42ae3859f82f002adf383ec66fd2355  doc/supplement.pdf
5c0973237823464691596f73d9906273ee00f7ed306e9df211f033544146675a  project/run_stage_d.m
631fc6b1d468f59d2323b6e248dd6785456d62c8ddb6b4b311a2c6caad477253  project/run_stage_e.m
68d602db07ca3657f968997ad65adf9aa6e809c7ebb6f1d16b69db43a3bd742b  project/upflightStyle.m
e1d13e6b02fbcf11a1485c2ade8d8e943d36445612adb597a6793074ae81891b  scripts/make_pipeline_diagram.py
618eb4091a77a943761d9bfc4c168f68b99ec795e028d9fac9509f98ee5c0bd2  scripts/check_figure_palette.py
08255f13abd090671af74f3df01bc7c69aa7789f7ab7cf364420da98f4a29c94  doc/main.tex
b9e7cdd05494b32fae05316cc421ff58c0fde823de380d68d5f6b6d07048da21  doc/supplement.tex
```

## Final verification (2026-12-04 15:59 PST)

Relay rounds (MATLAB Online R2026b Update 2, 121 products, raw console output relayed
by Mike each round):

1. Round 1 — checkcode 0 messages on all five files; `refreshStageDMetadata` replaced
   5 period + 1 note cells (frequency_arm_results.csv) and 20 + 4 cells
   (operating_points.csv) with `numeric_columns_unchanged` true on both; `run_stage_e`
   table check passed; 75 of 75 tests. fig3/fig4 PDFs arrived 0-byte — the MATLAB-side
   `dir` probe showed 43,809 and 20,480 bytes, so the loss was in the download transfer.
2. Round 2 — the probe proved `findobj` cannot see annotations (hidden container);
   license guard switched to `findall`; PDF font quantization measured (8 pt -> 7.92 pt,
   log-tick exponents 5.76 pt); design sizes raised to 8.7/9.6 pt; fig1 log ticks
   replaced with explicit labels; exportFigure retries a zero-byte print via
   `exportgraphics` vector.
3. Round 3 — license mark design size 8.7 pt; a graphics-client timeout was cleared by
   reloading the MATLAB Online tab; final run clean, 75 of 75 tests.
4. Round 4 — corner-crop review found the mark crowding axis text in fig2/fig3; fig2
   plot box raised 0.16 in; fig3 rebuilt on a computed manual grid; license-crowding
   gate added to `verify_paper_figures.py`, validated against all five figures.
5. Rounds 5-6 — fig3 reservation measured from the rendered PDF and raised to 0.44 in;
   final regeneration; 75 of 75 tests.

Final gate results (all pass):

- `verify_paper_figures.py`: 6 figures, both papers, score drift and metadata gates
  clean — placed text >= 8 pt everywhere, exactly one license mark per figure at
  >= 8 pt bottom right with no crowding, natural widths cover the LaTeX placement,
  alt-text sidecars present, zero retained rasters (`pdfimages -list`), main paper
  <= 10 pages, the five score CSVs byte-identical to the baseline, and the regenerated
  stage tables carry only approved text.
- `check_figure_palette.py`: 5 of 5 figures pass (license gray is an allowed colour).
- `validate_brand.py brands/upflight`: PASS.
- `recompute_results_of_record.py`: RESULT: PASS — RYR77FJ band 0 min, AR(1) 20 min.
- MATLAB tests: 75 of 75 on the final code; checkcode 0 messages on all five files.
- `doc/main.pdf`: 6 pages, 0 errors, 0 undefined references/citations, 0 overfull
  boxes, zero embedded rasters, all fonts embedded.
- `doc/supplement.pdf`: 5 pages, 0 errors, 0 undefined, 0 overfull, zero rasters,
  inline references (`fix_bbl_newblock.py` now takes main|supplement).
- Visual inspection: contact sheets of all 6 main pages and 5 supplement pages; full
  reads of fig1, fig2, the new fig3 layout, and corner crops of fig2/fig3/fig4/fig5.
- `make_paper_tables.py` regenerated: all five generated tables are numerically
  identical to their previous content (diff of non-comment lines is empty); only the
  source-hash comments changed.

Metadata-only differences (the complete list, per the acceptance criteria):

- `emergency_period`: "2019 worldwide" -> "2018-2020 worldwide" (5 rows in
  frequency_arm_results.csv, 20 rows in operating_points.csv).
- `note` on the lstm rows: "frequency arm, LSTM autoencoder trained on normal windows,
  reconstruction error against the record baseline" -> "raw-sequence baseline, LSTM
  autoencoder trained on normal windows, reconstruction error against the record
  baseline" (1 row in frequency_arm_results.csv, 4 rows in operating_points.csv).
- Everything else, including every detector numeric field, is unchanged; the five score
  CSVs are byte-identical (sha256 verified against the baseline table above).

Documented side effects outside this task's scope:

- `exportDemoShots` stills will carry the license mark when regenerated for task 06.5.
- `venture_artifact.md` refresh remains a minor 06.1 reconciliation item (not a blocker).
- `ignacio_ai321_project.m` prose reconciliation remains with task 06.1 (F23).

## Addendum (2026-12-09 08:13 PST, task 06.7)

Task 06.7 cleared the six Code Analyzer preallocation suggestions and re-ran the pipeline from the
cleaned code. Its effect on this record:

- Eleven result files were rewritten by that re-run and every one is byte-identical to the copy
  shipped in the 2026-12-08 release: the three stage A tables, both stage C score files with the
  time-arm table, and the three stage D score files with both of its tables. No detector number moved.
- The five stage E figures were re-rendered from the same scores. Their PNG pixel data is identical,
  their PDF visible text is identical, and the PDF bytes differ only in the creation timestamp, the
  document UUID, and the file identifier that MATLAB writes into every export.
- The alt texts, `figure_manifest.csv` and `results_table.md` are byte-identical.

The hashes recorded above therefore describe the 2026-12-04 export. They are history, not a live
check of the current figure files.
