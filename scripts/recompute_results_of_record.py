#!/usr/bin/env python3
"""Recompute every load-bearing paper number from the primary stage CSVs.

Reads only files under results/project/ (never results_table.md or prose reports)
and prints the numbers that doc/results_of_record.md publishes. Exit code 1 when a
cross-check between independent files disagrees.

Usage: .venv/bin/python scripts/recompute_results_of_record.py
"""

from __future__ import annotations

import csv
import hashlib
import math
import statistics
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
R = ROOT / "results" / "project"


def read_csv(path: Path) -> list[dict]:
    with path.open(newline="") as fh:
        return list(csv.DictReader(fh))


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()[:16]


def score_value(row: dict) -> float:
    try:
        return float(row["score"])
    except ValueError:
        return float("nan")


def flagged(row: dict, threshold: float) -> bool:
    # Match detectorMetrics.m exactly: NaN comparisons are false, but +Inf is
    # above every finite threshold and therefore raises a flag.
    return score_value(row) > threshold


def hazen_quantile(values: list[float], q: float) -> float:
    # MATLAB quantile uses plotting positions (i - 0.5) / n.
    ordered = sorted(values)
    if not ordered:
        raise ValueError("finite quantile input is empty")
    h = len(ordered) * q - 0.5
    h = min(max(h, 0.0), len(ordered) - 1.0)
    lo = math.floor(h)
    hi = math.ceil(h)
    return ordered[lo] + (h - lo) * (ordered[hi] - ordered[lo])


def main() -> int:
    ok = True

    # --- Stage A: emergency flights -----------------------------------------
    emg = read_csv(R / "stage_a" / "emergency_summary.csv")
    total = len(emg)
    usable = sum(1 for r in emg if r["ok"] == "1")
    with_onset = sum(1 for r in emg if r["ok"] == "1" and r["onsetTime"].strip() != "")
    print(f"[stage_a] emergency flights loaded: {total}")
    print(f"[stage_a] usable (ok=1): {usable}")
    print(f"[stage_a] usable with onset: {with_onset}")
    assert total == 832 and usable == 818 and with_onset == 818, "stage A counts drifted"
    print(f"[stage_a] emergency_summary.csv sha256[:16] = {sha256(R / 'stage_a' / 'emergency_summary.csv')}")

    # --- Stage A: normal records --------------------------------------------
    nrm = read_csv(R / "stage_a" / "normal_summary.csv")
    records = len(nrm)
    distinct_aircraft = len({r["icao24"] for r in nrm})
    segments = sum(int(r["nSegments"]) for r in nrm)
    sources = len({r["source"] for r in nrm})
    print(f"[stage_a] normal records (aircraft x snapshot): {records}")
    print(f"[stage_a] normal distinct aircraft: {distinct_aircraft}")
    print(f"[stage_a] normal snapshots: {sources}, usable segments: {segments}")
    assert records == 4462 and distinct_aircraft == 3306 and segments == 1699 and sources == 4, "normal counts drifted"
    print(f"[stage_a] normal_summary.csv sha256[:16] = {sha256(R / 'stage_a' / 'normal_summary.csv')}")
    normal_manifest = read_csv(R / "stage_a" / "normal_manifest.csv")
    normal_raw_rows = sum(int(r["rows"]) for r in normal_manifest)
    print(f"[stage_a] normal raw rows from acquisition manifest: {normal_raw_rows}")
    assert normal_raw_rows == 431068, "normal raw-row count drifted"
    print(f"[stage_a] normal_manifest.csv sha256[:16] = {sha256(R / 'stage_a' / 'normal_manifest.csv')}")

    # --- Stage A: distribution shift (pre-aggregated medians) ---------------
    shift = read_csv(R / "stage_a" / "distribution_shift.csv")
    for row in shift:
        print(
            "[shift] "
            + ", ".join(f"{k}={row[k]}" for k in row)
        )
    assert len(shift) == 2

    # --- Stage B: windows ----------------------------------------------------
    wc = read_csv(R / "stage_b" / "window_counts.csv")
    by_kind: Counter = Counter()
    test_label1 = Counter()
    for r in wc:
        by_kind[r["kind"]] += int(r["GroupCount"])
        if r["split"] == "test" and r["label"] == "1":
            test_label1[r["kind"]] += int(r["GroupCount"])
    print(f"[stage_b] windows by kind: {dict(by_kind)}")
    print(f"[stage_b] post-onset (label=1) test windows: {dict(test_label1)}")
    print(f"[stage_b] window_counts.csv sha256[:16] = {sha256(R / 'stage_b' / 'window_counts.csv')}")

    # Emergency test records: 149 carry windows; the arm tables score only the 109
    # records that hold at least one post-onset (label=1) test window.
    wm = read_csv(R / "stage_b" / "windows_manifest.csv")
    test_emg_ids = {r["id"] for r in wm if r["kind"] == "emergency" and r["split"] == "test"}
    with_post = {
        i
        for i in test_emg_ids
        if any(r["id"] == i and r["label"] == "1" for r in wm)
    }
    emg_test = len(test_emg_ids)
    emg_test_post = len(with_post)
    nrm_test = len({r["id"] for r in wm if r["kind"] == "normal" and r["split"] == "test"})
    recs_with_windows = {
        (r["kind"]): len({x["id"] for x in wm if x["kind"] == r["kind"]}) for r in wm
    }
    print(f"[stage_b] emergency test records: {emg_test}, with post-onset windows: {emg_test_post}")
    print(f"[stage_b] normal test records: {nrm_test}")
    print(f"[stage_b] records with windows: {recs_with_windows}")
    assert emg_test == 149 and emg_test_post == 109 and nrm_test == 341, "test-set counts drifted"
    assert recs_with_windows == {"emergency": 746, "normal": 1699}, "records-with-windows drifted"

    # Repeated normal aircraft can cross record-ID splits. Quantify that loss of
    # independence instead of calling the split aircraft-independent.
    assignment = read_csv(R / "stage_b" / "split_assignment.csv")
    normal_assignment = [r for r in assignment if r["kind"] == "normal"]
    aircraft_splits: dict[str, set[str]] = {}
    for r in normal_assignment:
        aircraft = r["id"].split("_", 1)[0]
        aircraft_splits.setdefault(aircraft, set()).add(r["split"])
    multi_split = {a for a, splits in aircraft_splits.items() if len(splits) > 1}
    train_test = {a for a in multi_split if {"train", "test"} <= aircraft_splits[a]}
    validation_test = {a for a in multi_split if {"validation", "test"} <= aircraft_splits[a]}
    train_validation = {a for a in multi_split if {"train", "validation"} <= aircraft_splits[a]}
    affected_records = sum(1 for r in normal_assignment if r["id"].split("_", 1)[0] in multi_split)
    test_normal_windows = sum(1 for r in wm if r["kind"] == "normal" and r["split"] == "test")
    validation_normal_windows = sum(1 for r in wm if r["kind"] == "normal" and r["split"] == "validation")
    post_with_pre = len(with_post & {r["id"] for r in wm if r["kind"] == "emergency" and r["label"] == "0"})
    post_without_pre = emg_test_post - post_with_pre
    print(f"[stage_b] normal distinct aircraft with windows: {len(aircraft_splits)}")
    print(f"[stage_b] normal aircraft in multiple splits: {len(multi_split)}; affected records: {affected_records}")
    print(f"[stage_b] aircraft in train+test: {len(train_test)}; validation+test: {len(validation_test)}; train+validation: {len(train_validation)}")
    print(f"[stage_b] normal windows: test={test_normal_windows}; validation={validation_normal_windows}")
    print(f"[stage_b] post-onset test records with pre-onset windows: {post_with_pre}; without: {post_without_pre}")
    assert len(normal_assignment) == 1699 and len(aircraft_splits) == 1456, "normal aircraft counts drifted"
    assert (len(multi_split), len(train_test), len(validation_test), len(train_validation), affected_records) == (133, 59, 13, 65, 279), "aircraft split-overlap counts drifted"
    assert (test_normal_windows, validation_normal_windows) == (734, 750), "normal window totals drifted"
    assert (post_with_pre, post_without_pre) == (78, 31), "baseline-coverage counts drifted"

    # --- Operating points (stage D authoritative table) ----------------------
    ops = read_csv(R / "stage_d" / "operating_points.csv")
    print(f"[stage_e] operating points rows: {len(ops)}")
    for r in ops:
        print(
            f"[op] target={r['target_false_alarm']} arm={r['arm']:5s} "
            f"thr={float(r['threshold']):.4f} detected={r['detected_flights']}/"
            f"{r['test_emergency_flights']} ({100 * float(r['detection_rate']):.1f}%) "
            f"winFAR={100 * float(r['false_alarm_rate_window']):.2f}% "
            f"recFAR={100 * float(r['false_alarm_rate_record']):.2f}% "
            f"delay={r['median_delay_s']}s"
        )
    assert len(ops) == 20, "operating point count drifted"

    # Cross-checks between independent files.
    arm_files = [R / "stage_c" / "time_arm_results.csv", R / "stage_d" / "frequency_arm_results.csv"]
    for arm_file in arm_files:
        for r in read_csv(arm_file):
            match = [
                o
                for o in ops
                if o["arm"] == r["arm"] and abs(float(o["threshold"]) - float(r["threshold"])) < 1e-9
            ]
            if not match:
                print(f"[cross] arm {r['arm']} in {arm_file.name} has no operating-point row")
                ok = False
                continue
            o = match[0]
            for field in ("detected_flights", "false_alarm_rate_window", "false_alarm_rate_record"):
                if float(o[field]) != float(r[field]):
                    print(f"[cross] MISMATCH {r['arm']}.{field}: op={o[field]} armfile={r[field]}")
                    ok = False
    if emg_test_post != int(ops[0]["test_emergency_flights"]):
        print(
            f"[cross] MISMATCH test emergency flights: split-with-post-onset={emg_test_post} ops={ops[0]['test_emergency_flights']}"
        )
        ok = False

    # Score coverage and missing-score policy. A missing score is never flagged,
    # but it remains in the same detector and false-alarm denominators.
    score_paths = {
        "ar1": R / "stage_c" / "scores_ar1.csv",
        "ss": R / "stage_c" / "scores_ss.csv",
        "band": R / "stage_d" / "scores_band.csv",
        "stft": R / "stage_d" / "scores_stft.csv",
        "lstm": R / "stage_d" / "scores_lstm.csv",
    }
    expected_coverage = {
        "ar1": (423, 181, 78, 0),
        "ss": (421, 183, 77, 26),
        "band": (423, 181, 78, 0),
        "stft": (604, 0, 109, 0),
        "lstm": (423, 181, 78, 0),
    }
    score_rows = {}
    for arm, path in score_paths.items():
        rows = read_csv(path)
        score_rows[arm] = rows
        post = [r for r in rows if r["split"] == "test" and r["kind"] == "emergency" and r["label"] == "1"]
        normal = [r for r in rows if r["split"] == "test" and r["kind"] == "normal"]

        def finite(row: dict) -> bool:
            try:
                return float(row["score"]) == float(row["score"]) and abs(float(row["score"])) != float("inf")
            except ValueError:
                return False

        post_finite = sum(finite(r) for r in post)
        normal_missing = sum(not finite(r) for r in normal)
        scored_post_ids = {r["id"] for r in post if finite(r)}
        validation = [r for r in rows if r["split"] == "validation" and r["kind"] == "normal"]
        validation_finite = sum(finite(r) for r in validation)
        validation_nan = sum(math.isnan(score_value(r)) for r in validation)
        validation_pos_inf = sum(score_value(r) == float("inf") for r in validation)
        normal_nan = sum(math.isnan(score_value(r)) for r in normal)
        normal_pos_inf = sum(score_value(r) == float("inf") for r in normal)
        print(
            f"[coverage] {arm}: post-onset finite={post_finite}; missing={len(post) - post_finite}; "
            f"records with any finite post score={len(scored_post_ids)}; test-normal nonfinite={normal_missing} "
            f"(NaN={normal_nan}, +Inf={normal_pos_inf})"
        )
        print(
            f"[validation] {arm}: finite={validation_finite}/{len(validation)}; "
            f"NaN={validation_nan}; +Inf={validation_pos_inf}"
        )
        assert (post_finite, len(post) - post_finite, len(scored_post_ids), normal_missing) == expected_coverage[arm], f"{arm} score coverage drifted"
        expected_validation = {
            "ar1": (750, 750, 0, 0),
            "ss": (750, 710, 40, 0),
            "band": (750, 750, 0, 0),
            "stft": (750, 750, 0, 0),
            "lstm": (750, 750, 0, 0),
        }
        expected_normal_nonfinite = {
            "ar1": (0, 0),
            "ss": (24, 2),
            "band": (0, 0),
            "stft": (0, 0),
            "lstm": (0, 0),
        }
        assert (len(validation), validation_finite, validation_nan, validation_pos_inf) == expected_validation[arm], f"{arm} validation coverage drifted"
        assert (normal_nan, normal_pos_inf) == expected_normal_nonfinite[arm], f"{arm} test-normal nonfinite classes drifted"

    # Rebuild every published threshold and operating metric directly from the
    # per-window scores. Summary-table agreement alone cannot catch a shared error.
    independent_mismatches = 0
    for arm, rows in score_rows.items():
        post = [r for r in rows if r["split"] == "test" and r["kind"] == "emergency" and r["label"] == "1"]
        normal = [r for r in rows if r["split"] == "test" and r["kind"] == "normal"]
        validation_scores = [
            score_value(r)
            for r in rows
            if r["split"] == "validation" and r["kind"] == "normal" and math.isfinite(score_value(r))
        ]
        emergency_ids = sorted({r["id"] for r in post})
        normal_ids = {r["id"] for r in normal}
        for op in (x for x in ops if x["arm"] == arm):
            threshold = float(op["threshold"])
            expected_threshold = hazen_quantile(validation_scores, 1.0 - float(op["target_false_alarm"]))
            if not math.isclose(expected_threshold, threshold, rel_tol=1e-12, abs_tol=1e-12):
                print(f"[independent] MISMATCH {arm} {op['target_false_alarm']} threshold: scores={expected_threshold} op={threshold}")
                independent_mismatches += 1
            delays = []
            for record_id in emergency_ids:
                hits = [
                    -float(r["onsetOffset"]) * 10.0
                    for r in post
                    if r["id"] == record_id and flagged(r, threshold)
                ]
                if hits:
                    delays.append(min(hits))
            false_normal_ids = {r["id"] for r in normal if flagged(r, threshold)}
            computed = {
                "detected_flights": len(delays),
                "detection_rate": len(delays) / len(emergency_ids),
                "false_alarm_rate_window": sum(flagged(r, threshold) for r in normal) / len(normal),
                "false_alarm_rate_record": len(false_normal_ids) / len(normal_ids),
                "median_delay_s": statistics.median(delays),
            }
            for field, value in computed.items():
                if not math.isclose(value, float(op[field]), rel_tol=1e-12, abs_tol=1e-12):
                    print(f"[independent] MISMATCH {arm} {op['target_false_alarm']} {field}: scores={value} op={op[field]}")
                    independent_mismatches += 1
        print(f"[independent] {arm}: four thresholds and all operating fields rebuilt from window scores")
    print(f"[independent] mismatches={independent_mismatches}")
    if independent_mismatches:
        ok = False

    # Case-study timing at the one-percent target comes directly from the scores.
    case_id = "RYR77FJ_20190807"
    case_delays = {}
    for arm in ("ar1", "band"):
        threshold = next(float(r["threshold"]) for r in ops if r["arm"] == arm and r["target_false_alarm"] == "0.01")
        candidates = []
        for r in score_rows[arm]:
            if r["id"] == case_id and r["split"] == "test" and r["label"] == "1" and float(r["score"]) > threshold:
                candidates.append(-float(r["onsetOffset"]) * 10)
        case_delays[arm] = min(candidates) if candidates else None
    print(f"[case] {case_id}: first flag delays (s) = {case_delays}")
    assert case_delays == {"ar1": 1200.0, "band": 0.0}, "case-study timing drifted"

    # --- Demo bundle manifest -------------------------------------------------
    demo = read_csv(R / "stage_f" / "demo_manifest.csv")
    print(f"[stage_f] demo records: {len(demo)}")

    print("RESULT:", "PASS" if ok else "FAIL")
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
