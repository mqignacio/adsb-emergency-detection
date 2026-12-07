# Stage E — evaluation

Written 2026-12-01. Updated 2026-12-04 (task 05.2): corrected the detector family labels, the
2018-2020 emergency period, and the RYR77FJ timing narrative. Detector numbers are unchanged.
Every number below comes from a generated file, not from a reading of the
code: `results/project/stage_d/operating_points.csv` and
`results/project/stage_d/frequency_arm_results.csv` for the detector numbers,
`results/project/stage_a/distribution_shift.csv` for the source comparison, and
`results/project/stage_e/results_table.md` for the same numbers in report form. The detector
numbers were recomputed a second time outside MATLAB from the five score files, and the two
readings agree to the last printed digit.

## What was compared

Five detectors ran on one set of windows and one record-level split. The windows are 120
samples at the 10 s grid with a stride of 30, cut by `buildWindows.m`; the first post-onset
window of an emergency flight starts exactly at the onset, so no window contains the onset. The
split is 60/20/20 by record, stratified by source and kind, seed 20261129. There are 13,057
windows from 2,445 records, of which 109 test emergency flights carry a post-onset window and
341 test normal records supply the false-alarm measurement.

Three detectors come from the time-domain arm: an AR(1) innovation level per channel, and a
standardised state-space model scored through a Kalman recursion written in project code
because `kalman` is absent on this release. Two come from the frequency-domain arm: band power
in three fixed bands per channel and a ridge logistic classifier on short-time Fourier features.
The LSTM autoencoder is a raw-sequence baseline trained on normal windows only; it reads the
raw four-channel windows, not a spectrum.

Every threshold is the quantile of the validation normal window scores that leaves the target
fraction above it, and the same threshold is then applied to the test split unchanged. Detection
is counted per flight, a flight counts once however many of its windows cross, and the delay is
measured from the first observed 7700 code, quantised by the 300 s stride.

## Result at the one percent budget

| Arm | Family | Threshold | Detected | Window FAR | Record FAR | Median delay |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| AR(1) | time | 1.5975 | 35 of 109 (32.1 %) | 0.27 % | 0.59 % | 0 s |
| State space | time | 2.2339 | 14 of 109 (12.8 %) | 0.68 % | 1.17 % | 300 s |
| Band power | frequency | 2.6106 | 53 of 109 (48.6 %) | 0.95 % | 2.05 % | 0 s |
| STFT logistic | frequency | 0.9602 | 1 of 109 (0.9 %) | 2.18 % | 2.93 % | 2100 s |
| LSTM autoencoder | raw-sequence | 0.7662 | 33 of 109 (30.3 %) | 1.09 % | 2.35 % | 0 s |

The band-power baseline detects 53 of 109 test flights, which is 18 flights and about 1.5 times
the AR(1) count, at a window false-alarm rate of 0.95 percent against 0.27 percent. Both arms
flag at zero delay, so the extra detections are not bought with a slower response.

The lead holds only at this budget. At a five percent target AR(1) overtakes band power with 66
flights against 58, and it stays ahead at ten percent with 69 against 66. Band power is therefore
the better detector when a low false-alarm rate is the requirement, and AR(1) is the better one
when a higher false-alarm rate is acceptable. That trade is the reason the table below reports
four budgets rather than one.

The LSTM autoencoder detects 33 flights, within two of AR(1), and it does not underfit: on 2,003
normal training windows the validation loss fell from 0.142 to 0.0056 over 20 epochs, with 996
parameters. An underfit autoencoder would have produced a flat error surface and a poor score;
this one separates the classes about as well as a first-order linear predictor does.

The state-space arm remains the weakest time-domain detector and is numerically fragile. Its
channel floors reach 8e11 because the Kalman levels explode on some records, so 12.8 percent is
reported as a lower bound from a model that is not trustworthy on this data.

## The trade, not one point

| Target | AR(1) | State space | Band power | STFT | LSTM |
| :---- | :---- | :---- | :---- | :---- | :---- |
| 1 % | 35 (32.1 %) | 14 (12.8 %) | 53 (48.6 %) | 1 (0.9 %) | 33 (30.3 %) |
| 5 % | 66 (60.6 %) | 43 (39.4 %) | 58 (53.2 %) | 14 (12.8 %) | 54 (49.5 %) |
| 10 % | 69 (63.3 %) | 59 (54.1 %) | 66 (60.6 %) | 61 (56.0 %) | 62 (56.9 %) |
| 20 % | 71 (65.1 %) | 65 (59.6 %) | 68 (62.4 %) | 89 (81.7 %) | 67 (61.5 %) |

Three readings matter here. Band power leads at the one percent budget and nowhere else, and it
is the only detector that reaches near half the flights while the window false-alarm rate stays
below one percent. AR(1) gains the most between one and five percent, from 35 to 66 flights, so
its one percent threshold sits in a steep part of its own curve and it becomes the best detector
above that point. The STFT classifier is the only arm whose curve is steep at the top: it
detects 1 flight at one percent and 89 at twenty percent, so its ranking puts most emergency
windows above most normal windows only when the threshold is pushed far down.

## Delay

Share of all 109 test flights detected within a delay, at the one percent budget:

| Arm | 0 min | 5 min | 10 min | 20 min | 30 min |
| :---- | :---- | :---- | :---- | :---- | :---- |
| AR(1) | 16.5 % | 20.2 % | 22.0 % | 25.7 % | 26.6 % |
| State space | 2.8 % | 7.3 % | 11.0 % | 11.0 % | 11.9 % |
| Band power | 27.5 % | 32.1 % | 33.9 % | 36.7 % | 40.4 % |
| STFT | 0 % | 0 % | 0 % | 0 % | 0 % |
| LSTM | 17.4 % | 19.3 % | 21.1 % | 23.9 % | 25.7 % |

Band power is ahead at every delay, not only at the median. Thirty of the 109 flights are
flagged on the first post-onset window, against 18 for AR(1) and 19 for the autoencoder. The
curves flatten after 20 minutes for four of the five arms, so the remaining detections arrive
late or not at all.

## Two real records

`RYR77FJ_20190807` is the test emergency flagged by both arms with the highest band-power score.
Band power crosses its threshold on the first post-onset window and AR(1) crosses 20 minutes
later, and the channel panels show a ground speed falling from about 250 to 110 m/s, a vertical
rate that turns negative, and an altitude falling through 6,000 m. This is the case the paper
should show, because the change is visible in the raw channels and in both scores.

`3c56e6_EWG46T` is a 2023 normal record whose band-power score rises through its threshold in
the last ten minutes while AR(1) stays near zero. It is a real false alarm on a real normal
record, and it shows the cost of the band-power arm: a normal flight whose frequency content
drifts can look like a change. `4ca9bc_EIN525` is a typical unflagged record, included so the
figure does not show only the failure.

## The source gap

| Source | Records | Median points | 90th pct points | Ground speed | Median abs vert rate | Median altitude | Gap fraction |
| :---- | :---- | :---- | :---- | :---- | :---- | :---- | :---- |
| 2018-2020 emergency pre-onset | 818 | 239 | 683 | 217.0 m/s | 0.3251 m/s | 9,670 m | 1.96 % |
| 2023 normal | 1,699 | 176 | 180 | 221.1 m/s | 0.3251 m/s | 9,342 m | 0 % |

The medians of the three channels are close: 4 m/s apart on ground speed, 328 m on altitude, and
identical on absolute vertical rate. The identical vertical rate is an artefact of quantisation,
not a coincidence to celebrate: 0.32512 m/s is exactly 64 ft/min, the stored unit is feet per
minute, and both sources land on the same quantum [Inference].

What does differ is the shape of the records. The median emergency pre-onset segment holds 239
grid points and its 90th percentile holds 683, against 176 and 180 for the normal segments, and
two percent of the emergency segments contain a gap against none of the normal segments. So the
two sources are not interchangeable samples of the same distribution: they differ in length,
in coverage, and in the era of the flight.

This matters for every false-alarm number in this document. The false alarms are measured on
2023 European normal flights, and the detections on 2018-2020 worldwide emergencies. The number that
would answer the fair question, a 2019 normal set, cannot be built on this account: the 2019
partitions are not readable and the weekly snapshot files are no longer hosted. The gap is
therefore reported beside the numbers rather than argued away.

## What these numbers do not show

- They do not show that a frequency-domain detector is better in general. They show that, on
  this window length and this band set, a band-power comparison against the record's own
  pre-change median beats an AR(1) innovation comparison and matches or beats two learned
  frequency models.
- They do not show that the STFT arm is a bad idea. They show that this feature set, with a
  30-sample window, fails to transfer from held-out emergency flights to normal flights. Its
  resolution limit is a candidate cause: a 30-sample window resolves 0.0033 Hz, so the first
  band lies entirely below that limit and the second is comparable to it, which leaves those
  features carrying window leakage rather than content.
- They do not show the delay from a failure. The 7700 code is the onset stand-in, so every delay
  is measured from the moment the crew set the code.
- They do not separate a real emergency signature from a change of regime. A diversion, a
  holding pattern and an engine failure all change the channels, and this design flags any of
  them.

## Figures

| Figure | Claim |
| :---- | :---- |
| `fig1_detection_vs_false_alarm` | Band power detects 53 of 109 flights at a one percent budget, against 35 for AR(1). |
| `fig2_detection_within_delay` | Band power is ahead at every delay, not only at the median. |
| `fig3_detected_emergency` | Band power crosses on the first post-onset window of a real emergency and AR(1) 20 minutes later; the channels show why. |
| `fig4_normal_records` | A real normal record can cross the band-power threshold, which is the cost of the arm. |
| `fig5_distribution_shift` | The channel medians are close while the record shapes differ, so the two sources are not interchangeable. |

All five are drawn on the white canvas of the `upflight` brand, with Radar Navy for the
raw-sequence detectors (AR(1), state space, LSTM autoencoder), Steel Blue for the spectral
methods (band power, STFT) and UP Maroon only where a detector raises a flag. Every figure
exports as a vector `*-paper.pdf` at its final LaTeX placement size plus a 300-dpi PNG preview,
and carries the CC BY 4.0 license mark in gray at the bottom right. Every figure has a one-line
alt text beside it. The brand asks for Optima and Source Sans 3; neither is
installed on MATLAB Online, so the figures render in Arial and the run prints that fallback.

## Reproducing this

`run_stage_e` reads the committed score files and writes the five figures, the alt texts, the
figure manifest and `results_table.md`. It reproduces all 20 operating points from the scores
before drawing anything and stops if one disagrees. `scripts/check_figure_palette.py` is the
pixel gate, because MATLAB Online has no PNG decoder: it confirms the white canvas and rejects
any colour covering more than one percent of a figure that is not a brand token or a blend of
two tokens.