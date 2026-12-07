#!/usr/bin/env python3
"""Check exported stage E figures against the upflight palette.

Reads every PNG under results/project/stage_e/figures, confirms the canvas is
white, and reports any colour that covers more than one percent of an image
but sits outside the brand tokens in brands/upflight/tokens.json.

This is an internal harness, not part of the MATLAB pipeline. It exists
because MATLAB Online has no PNG decoder in imread, so the palette gate that
project/checkFigurePalette.m applies in MATLAB cannot run there.

Usage: .venv/bin/python scripts/check_figure_palette.py [figure-dir]
Exit code 0 means every figure passed, 1 means at least one failed.
"""

from __future__ import annotations

import json
import sys
from collections import Counter
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_DIR = ROOT / "results" / "project" / "stage_e" / "figures"
TOKENS = ROOT / "brands" / "upflight" / "tokens.json"
TOLERANCE = 12.0
DOMINANT_SHARE = 0.5
REPORTED_SHARE = 0.01
# The CC BY 4.0 license mark required by the figure-version rules renders in
# gray #999999, which is not a brand token. It is an allowed colour, not a
# brand token: the gate still rejects any other off-palette colour.
LICENSE_GRAY = (0x99, 0x99, 0x99)


def hex_to_rgb(value: str) -> tuple[int, int, int]:
    value = value.lstrip("#")
    return tuple(int(value[i : i + 2], 16) for i in (0, 2, 4))


def load_tokens() -> list[tuple[int, int, int]]:
    data = json.loads(TOKENS.read_text())
    colours: list[tuple[int, int, int]] = []

    def walk(node):
        if isinstance(node, dict):
            if node.get("$type") == "color":
                colours.append(hex_to_rgb(node["$value"]))
                return
            for child in node.values():
                walk(child)

    walk(data)
    if not colours:
        raise SystemExit(f"no colours found in {TOKENS}")
    return colours


def distance(a, b) -> float:
    return sum((x - y) ** 2 for x, y in zip(a, b)) ** 0.5


def segment_distance(c, a, b) -> float:
    """Distance from colour C to the line segment joining A and B."""
    ab = [b[i] - a[i] for i in range(3)]
    denom = sum(v * v for v in ab)
    if denom == 0:
        return distance(c, a)
    t = sum((c[i] - a[i]) * ab[i] for i in range(3)) / denom
    t = max(0.0, min(1.0, t))
    return distance(c, [a[i] + t * ab[i] for i in range(3)])


def on_palette(colour, tokens, tolerance: float) -> bool:
    """True when a colour is a token or a blend of two tokens.

    Antialiasing produces blends: a hairline grid line over white lands halfway
    between two palette colours. A blend of two tokens is therefore legitimate
    while a colour from outside the palette, such as a framework default grey,
    is not.
    """
    if min(distance(colour, t) for t in tokens) <= tolerance:
        return True
    for i in range(len(tokens)):
        for j in range(i + 1, len(tokens)):
            if segment_distance(colour, tokens[i], tokens[j]) <= tolerance:
                return True
    return False


def check(path: Path, tokens) -> dict:
    with Image.open(path) as image:
        rgb = image.convert("RGB")
        raw = rgb.tobytes()
        corner = rgb.getpixel((0, 0))
    counts = Counter(zip(raw[0::3], raw[1::3], raw[2::3]))
    total = sum(counts.values())
    top = counts.most_common()
    white_share = sum(c for px, c in top if all(v >= 253 for v in px)) / total
    dominant_is_white = all(v >= 253 for v in top[0][0])
    off_palette = []
    for colour, count in top:
        if count / total <= REPORTED_SHARE:
            continue
        if not on_palette(colour, tokens + [LICENSE_GRAY], TOLERANCE):
            off_palette.append((colour, count / total))
    return {
        "figure": path.stem,
        "pixels": total,
        "white_share": white_share,
        "white_dominant": dominant_is_white,
        "distinct_colours": len(counts),
        "off_palette": off_palette,
        "corner": corner,
    }


def main(argv: list[str]) -> int:
    directory = Path(argv[1]) if len(argv) > 1 else DEFAULT_DIR
    files = sorted(directory.glob("*.png"))
    if not files:
        print(f"no PNG files in {directory}")
        return 1
    tokens = load_tokens()
    print(f"tokens: {len(tokens)} colours, tolerance {TOLERANCE}")
    failed = 0
    for path in files:
        row = check(path, tokens)
        verdict = "PASS"
        if not row["white_dominant"] or row["off_palette"]:
            verdict = "FAIL"
            failed += 1
        print(
            f"{verdict} {row['figure']}: {row['pixels']} px, "
            f"white {row['white_share'] * 100:.1f} %, "
            f"{row['distinct_colours']} distinct colours, "
            f"corner {row['corner']}"
        )
        for colour, share in row["off_palette"]:
            print(f"      off-palette {colour} at {share * 100:.1f} %")
    print(f"{len(files) - failed} of {len(files)} figures passed")
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))