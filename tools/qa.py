#!/usr/bin/env python3
"""Build, launch, and validate Cozy Hollow Farm using only Python's stdlib."""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
import re
import shutil
import stat
import struct
import subprocess
import sys
import tempfile
import time
import zlib
from collections import Counter
from dataclasses import asdict, dataclass
from datetime import datetime, timezone
from pathlib import Path

sys.dont_write_bytecode = True
from qa_guard import (QA_LOG_LIMIT, LogBudgetExceeded, atomic_json, cap_log_evidence,
                      guarded, qa_results_directory, run_tracked_to_log, tracked_child)
from qa_json import load_json_bound
import qa_asset_gate
from release_provenance import candidate_snapshot
from source_layout import NESTED_ODIN, SourceLayoutError, read_odin_sources
from playtest_report import (
    NATIVE_IMAGES as PLAYTEST_IMAGES,
    NATIVE_STAGES as PLAYTEST_STAGES,
    R6_STAGE_NOTE,
    SMOKE_DEFAULT_SECONDS,
    SMOKE_MARKER_BYTES,
    SMOKE_MARKER_NAME,
    SMOKE_MAX_SECONDS,
    SMOKE_MIN_SECONDS,
    SMOKE_SIZE,
    evidence_scope as playtest_evidence_scope,
    missing_stages as playtest_missing_stages,
    relative_tree as playtest_relative_tree,
    stages_from_log as playtest_stages_from_log,
    validate_stages as playtest_validate_stages,
)

ROOT = Path(__file__).resolve().parents[1]
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"
FAILURE_LINE = re.compile(
    r"(?:\b(?:ERROR|FATAL|PANIC|assertion failure|assertion failed|access violation)\s*:)"
    r"|(?:\bassertion (?:failure|failed)\b)"
    r"|(?:\bQA_(?:TEST_)?FAIL(?:\b|:))"
    r"|(?:\b(?:failed to export image|screenshot could not be saved)\b)"
    r"|(?:^Traceback \(most recent call last\):)",
    re.IGNORECASE | re.MULTILINE,
)
FPS_LINE = re.compile(r"^.*?\bQA_FPS\s*=\s*(\d+(?:\.\d+)?)(?=\s|$)", re.MULTILINE)
MEDIAN_LINE = re.compile(r"^.*?\bQA_MEDIAN_MS\s*=\s*(\d+(?:\.\d+)?)(?=\s|$)", re.MULTILINE)
VIEWPORT_LINE = re.compile(r"\bQA_VIEWPORT=(\d+)x(\d+)\b")
P95_LINE = re.compile(r"^.*?\bQA_P95_MS\s*=\s*(\d+(?:\.\d+)?)(?=\s|$)", re.MULTILINE)
P99_LINE = re.compile(r"^.*?\bQA_P99_MS\s*=\s*(\d+(?:\.\d+)?)(?=\s|$)", re.MULTILINE)
MAX_FRAME_LINE = re.compile(r"^.*?\bQA_MAX_MS\s*=\s*(\d+(?:\.\d+)?)(?=\s|$)", re.MULTILINE)
PASS_LINE = re.compile(r"^PASS\s+\S.*$", re.MULTILINE)
PASS_MARKER = re.compile(r"^\s*QA_TEST_PASS\b", re.MULTILINE)
CASE_IMAGES = {
    "farm": "qa-farm.png", "town": "qa-town.png",
    "farm-night": "qa-farm-night.png", "stress": "qa-stress.png",
    "panorama": "qa-panorama.png", "weather": "qa-weather.png", "snow": "qa-snow.png",
    "rare": "qa-rare.png", "paced": "qa-paced.png", "paced-long": "qa-paced-long.png",
}
COMPACT_RESOLUTION = (960, 600)
DEMO_SAVE_FIXTURE = b"COZY FARM ISOLATED DEMO SAVE FIXTURE\n"
DIAGNOSTIC_FIXTURES = {
    "persistence": ("qa-persistence-synthetic.marker", b"cozy-fixture-persistence-v1"),
    "localized-ui": ("qa-localized-ui-synthetic.marker", b"cozy-fixture-localized-ui-v1"),
    "photo": ("qa-photo-synthetic.marker", b"cozy-fixture-photo-v1"),
}
PERSISTENCE_FIXTURE_SAVE = "qa-persistence-save.json"
PANEL_IMAGES = ("qa-shop.png", "qa-inventory.png", "qa-map.png")
NIGHT_PANEL_IMAGES = ("qa-night-shop.png", "qa-night-help.png")
RARE_BAG_IMAGES = ("qa-rare-bag.png",)
DAYBOOK_IMAGES = ("qa-daybook.png", "qa-daybook-vi.png", "qa-daybook-filter-vi.png",
                  "qa-daybook-quests-vi.png", "qa-daily-guide-chest-order.png",
                  "qa-daybook-controller-vi.png")
DUSK_IMAGES = ("qa-dusk-review.png", "qa-dusk-festival-vi.png", "qa-dusk-blocked-vi.png",
               "qa-dusk-final-day-vi.png", "qa-dusk-final-day-en.png",
               "qa-dusk-optional-courier-en.png", "qa-dusk-optional-courier-vi.png")
PAUSE_IMAGES = ("qa-pause.png",)
OVERNIGHT_PANEL_IMAGES = ("qa-calendar.png", "qa-save-health.png", "qa-calendar-planning-vi.png",
                          "qa-calendar-spring-vi.png", "qa-farm-batch-space.png",
                          "qa-calendar-final-day-vi.png")
COMFORT_PANEL_IMAGES = ("qa-options.png", "qa-compost.png", "qa-compost-vi.png", "qa-compost-vi-made.png")
ARTISAN_PANEL_IMAGES = ("qa-artisan-pantry.png", "qa-artisan-workshop.png", "qa-artisan-pantry-short.png",
                        "qa-pantry-shared-fertilizer-vi.png", "qa-pantry-shared-livestock-en.png",
                        "qa-pantry-shared-plots-vi.png", "qa-pantry-final-day-vi.png",
                        "qa-pantry-shared-feed-en.png", "qa-pantry-feed-held-vi.png",
                        "qa-pantry-shared-amendment-vi.png")
HOTBAR_PANEL_IMAGES = ("qa-custom-hotbar.png", "qa-hotbar-controller-target.png")
PROFILE_IMAGES = ("qa-profile-world.png", "qa-profile-overview.png")
VI_GUIDE_IMAGES = ("qa-vi-ngay-dau.png", "qa-vi-cho.png", "qa-vi-luu.png")
STUDIO_IMAGES = ("qa-studio-overlay.png", "qa-studio-clean.png")
FESTIVAL_IMAGES = ("qa-festival-plaza.png", "qa-festival-board.png", "qa-festival-winter.png",
                   "qa-festival-next-after-close.png", "qa-festival-countdown-vi.png",
                   "qa-quest-stock.png", "qa-quest-wallet.png", "qa-quest-wallet-exact.png",
                   "qa-festival-final-closed-vi.png", "qa-festival-farm-route-vi.png",
                   "qa-festival-map-pin-vi.png")
ORDER_IMAGES = ("qa-orders-ready.png", "qa-orders-confirm.png", "qa-orders-claimed.png")
ROUTE_IMAGES = ("qa-route-town.png", "qa-route-farm.png", "qa-route-disabled.png")
CHEST_IMAGES = ("qa-chest-world.png", "qa-chest-store.png", "qa-chest-take.png",
                "qa-chest-exact-source-vi.png", "qa-chest-full-vi.png")
FOCUS_IMAGES = ("qa-focus-first.png", "qa-focus-next.png", "qa-focus-cancelled.png")
VIEW_PARITY_SCENES = ("farm", "town", "night")
ANIMAL_CARE_IMAGES = ("qa-care-ready.png", "qa-care-dawn.png", "qa-care-locked.png",
                      "qa-care-vi.png", "qa-care-vi-feed.png", "qa-care-vi-partial.png",
                      "qa-care-rehome-preview.png", "qa-care-rehome-confirm-vi.png")
LOCALIZED_IMAGES = ("qa-locale-options-en.png", "qa-locale-options-vi.png", "qa-locale-hud-vi.png",
                    "qa-locale-pause-vi.png", "qa-locale-market-vi.png", "qa-locale-calendar-vi.png")
PRACTICE_WORLD_IMAGES = ("qa-practice-field.png", "qa-practice-market.png", "qa-practice-rest.png", "qa-practice-care.png")
PRACTICE_IMAGES = ("qa-practice-board.png", *PRACTICE_WORLD_IMAGES,
                   "qa-practice-preview-vi.png", "qa-practice-preferences-vi.png")
CONTROLS_IMAGES = ("qa-controls-explore.png", "qa-controls-farm.png", "qa-controls-town.png", "qa-controls-save.png")
WINDOW_PAUSE_IMAGES = ("qa-window-away.png", "qa-window-ready.png", "qa-window-resumed.png")
FOCUS_PRECISION_IMAGES = ("qa-focus-precision-single.png", "qa-focus-precision-off.png",
                          "qa-focus-fertilizer-eta.png", "qa-focus-fertilizer-today-vi.png",
                          "qa-focus-fertilizer-unavailable-vi.png", "qa-focus-residue-vi.png")
PANEL_PIN_IMAGES = ('qa-pin-orders.png', 'qa-pin-care.png', 'qa-pin-pantry.png',
                    'qa-pin-calendar-controller.png', 'qa-pin-care-controller-vi.png', 'qa-pin-pantry-controller-vi.png')
CHEST_REVIEW_IMAGES = ('qa-chest-warning.png', 'qa-chest-warning-confirm.png',
                       'qa-disposition-chest-cofit-vi.png', 'qa-disposition-courier-stock-vi.png',
                       'qa-disposition-courier-pouch.png', 'qa-disposition-market-single.png',
                       'qa-disposition-market-batch.png', 'qa-disposition-workshop-vi.png',
                       'qa-disposition-duck-feed-vi.png', 'qa-disposition-deed.png')
STUDIO_WEATHER_IMAGES = ('qa-studio-sky-clear.png', 'qa-studio-sky-rain.png', 'qa-studio-sky-flurries.png')
BAG_SEARCH_IMAGES = ('qa-bag-search-results.png', 'qa-bag-search-highlighted.png', 'qa-bag-search-empty.png')
VI_GUIDE_LARGE_IMAGES = ('qa-vi-large-first.png', 'qa-vi-large-next.png', 'qa-vi-large-save.png')
READ_DISMISS_IMAGES = ("qa-read-close-controls.png", "qa-read-close-calendar.png", "qa-read-close-guide.png",
                       "qa-read-close-market.png", "qa-read-close-save.png")
JOURNAL_SUMMARY_IMAGES = ("qa-journal-summary-today.png", "qa-journal-summary-yesterday.png", "qa-journal-summary-empty.png",
                          "qa-journal-summary-controller-vi.png")
START_LOCALE_IMAGES = ("qa-vi-lesson.png", "qa-vi-order.png", "qa-vi-festival.png",
                       "qa-vi-health.png", "qa-vi-picker.png")
SECONDARY_LOCALE_IMAGES = ("qa-vi-chest.png", "qa-vi-care.png", "qa-vi-controls.png",
                           "qa-vi-save-compare.png", "qa-vi-outlook.png")
OUTLOOK_IMAGES = ("qa-outlook-harvest.png", "qa-outlook-season.png", "qa-outlook-livestock.png",
                  "qa-outlook-three-dates.png", "qa-outlook-final-day-vi.png",
                  "qa-outlook-actual-wallet-vi.png", "qa-outlook-actual-wallet.png",
                  "qa-outlook-attainable-wallet-en.png", "qa-outlook-attainable-wallet-vi.png",
                  "qa-outlook-attainable-wallet-empty-space-vi.png")
SAVE_REVIEW_IMAGES = ("qa-review-compare.png", "qa-review-missing.png", "qa-review-demo.png",
                      "qa-review-profile-controller-vi.png", "qa-health-profile-controller-vi.png",
                      "qa-profile-controller-vi.png")
PROFILE_PICKER_IMAGES = ("qa-picker-main.png", "qa-picker-named.png", "qa-picker-typed.png")
FOCUS_GOLD = bytes((232, 163, 61))
CANONICAL_V4_SHA = "882911f7ed421113b30ee72ca17d70938f4aeceda3cd97580afad8d3f66fe612"
CANONICAL_V3_SHA = "9e3e39e50cf11c2967e44a31c1fc3b7710dc8076899ca0b4baf4d2d5c846e8ca"
PROFILE_MARKER = b"COZY FARM ISOLATED PROFILE PAIR\n"
CANONICAL_V2_SHA = "279335f691146bf2cda21edb46689252cb41ec7db5817391190faf233ccd9309"
MIGRATION_FIXTURE_SHA = {
    1: "56a2449a4766350a02545cad2a269f15de55e6e96fd48e4cf09cb073a605e481",
    2: CANONICAL_V2_SHA,
    3: CANONICAL_V3_SHA,
    4: CANONICAL_V4_SHA,
}

LIGHTING_IMAGES = ("qa-dawn.png", "qa-noon.png", "qa-dusk.png", "qa-midnight.png")
DUSK_CONFLICT_MARKER = b"COZY QA SLEEP REVIEW CONFLICT\n"
BED_MARKER = b"COZY FARM ISOLATED BED SAVE\n"
PACED_MIN_FPS = 57.0
PACED_MAX_P95_MS = 24.0
EXIT_MARKERS = {
    "normal-main-exit": b"COZY QA NORMAL EXIT MISSING\n",
    "normal-main-exit-protected": b"COZY QA NORMAL EXIT PROTECTED\n",
    "stale-close-auto-copy": b"COZY QA EXIT CONFLICT COPY\n",
    "stale-close-f6-copy": b"COZY QA EXIT MANUAL COPY\n",
}
EXIT_CORRUPT = b"NOT A SAVE, ISOLATED QA FIXTURE\n"
RAYLIB_REF = re.compile(r"\b(?:rl|raylib)\s*\.\s*([A-Za-z][A-Za-z0-9_]*)")
DRAW_ALLOWED = frozenset({
    "DrawRectangle", "DrawRectangleRec", "DrawRectangleRounded", "DrawRectangleGradientV",
    "DrawRectangleGradientH", "DrawCircle", "DrawCircleGradient", "DrawTriangle",
    "DrawLine", "DrawLineEx", "DrawRing", "DrawText",
})
RESOLUTIONS = ((1280, 720), (1920, 1080))


class QAFailure(Exception):
    pass


def start_diagnostic_fixture(work: Path, kind: str) -> None:
    """Mark an owned, fresh workspace for one native diagnostic."""
    marker, payload = DIAGNOSTIC_FIXTURES[kind]
    if work.resolve(strict=True) != work or any(work.iterdir()):
        raise QAFailure("Diagnostic fixture requires a fresh, unredirected case directory")
    with (work / marker).open("xb") as handle:
        handle.write(payload)


def check_diagnostic_contents(folder: Path, files: set[str], directories: set[str] = frozenset()) -> None:
    if folder.resolve(strict=True) != folder:
        raise QAFailure("Diagnostic output directory was redirected")
    children = {entry.name: entry for entry in folder.iterdir()}
    if children.keys() != files | directories:
        raise QAFailure("Diagnostic left an unexpected file tree")
    for name, path in children.items():
        expected = stat.S_IFDIR if name in directories else stat.S_IFREG
        if stat.S_IFMT(path.lstat().st_mode) != expected or path.resolve(strict=True) != path:
            raise QAFailure("Diagnostic output was redirected or not an ordinary file")


def check_diagnostic_fixture(work: Path, kind: str, files: set[str],
                             directories: set[str] = frozenset()) -> None:
    marker, payload = DIAGNOSTIC_FIXTURES[kind]
    check_diagnostic_contents(work, files | {marker}, directories)
    with (work / marker).open("rb") as handle:
        if handle.read(len(payload) + 1) != payload:
            raise QAFailure("Diagnostic changed its synthetic marker")


def one_diagnostic_photo(work: Path, pattern: str) -> Path:
    check_diagnostic_fixture(work, "photo", {"runtime.log"}, {"screenshots"})
    folder = work / "screenshots"
    names = [path.name for path in folder.iterdir()]
    if len(names) != 1 or re.fullmatch(pattern, names[0]) is None:
        raise QAFailure("Diagnostic must produce exactly one expected PNG")
    check_diagnostic_contents(folder, set(names))
    return folder / names[0]


@dataclass
class ImageMetrics:
    width: int
    height: int
    sample_pixels: int
    dark_percent: float
    opaque_percent: float
    quantized_colors: int
    luminance_range: float
    median_luminance: int
    central_median_luminance: int
    edge_median_luminance: int
    central_cream_percent: float
    min_edge_lit_percent: float
    pixel_sha256: str
    studio_card_medians: tuple[int, int]


def paeth(a: int, b: int, c: int) -> int:
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    if pb <= pc:
        return b
    return c


def unfilter(kind: int, row: bytearray, previous: bytearray, stride: int) -> None:
    if kind == 0:
        return
    if kind == 1:
        for i in range(stride, len(row)):
            row[i] = (row[i] + row[i - stride]) & 255
    elif kind == 2:
        for i, up in enumerate(previous):
            row[i] = (row[i] + up) & 255
    elif kind == 3:
        for i, up in enumerate(previous):
            left = row[i - stride] if i >= stride else 0
            row[i] = (row[i] + (left + up) // 2) & 255
    elif kind == 4:
        for i, up in enumerate(previous):
            left = row[i - stride] if i >= stride else 0
            diagonal = previous[i - stride] if i >= stride else 0
            row[i] = (row[i] + paeth(left, up, diagonal)) & 255
    else:
        raise QAFailure(f"Invalid PNG row filter {kind}")


PNG_MAX_PIXELS = 16 * 1024 * 1024
PNG_EXTRA_BYTES = 1024 * 1024


def png_encoded_budget(expected: tuple[int, int]) -> int:
    w, h = expected
    if type(w) is not int or type(h) is not int or w <= 0 or h <= 0 or w * h > PNG_MAX_PIXELS:
        raise QAFailure("PNG expected viewport exceeds the capture dimensions budget")
    # RGBA scanlines plus zlib overhead, chunk framing and bounded metadata.
    return h * (4 * w + 1) + PNG_EXTRA_BYTES


def png_payload(path: Path, expected: tuple[int, int]) -> bytes:
    maximum = png_encoded_budget(expected)
    try:
        known = path.lstat()
        if not stat.S_ISREG(known.st_mode) or path.is_symlink():
            raise QAFailure(f"Screenshot is not a regular file: {path.name}")
        if not 0 < known.st_size <= maximum:
            raise QAFailure(f"Screenshot exceeds encoded byte budget or is empty: {path.name}")
        with path.open("rb") as handle:
            current = os.fstat(handle.fileno())
            if not stat.S_ISREG(current.st_mode) or not 0 < current.st_size <= maximum:
                raise QAFailure(f"Screenshot is not a bounded regular file: {path.name}")
            payload = handle.read(maximum + 1)
        if len(payload) != current.st_size or len(payload) > maximum:
            raise QAFailure(f"Screenshot changed or exceeded its encoded byte budget: {path.name}")
        return payload
    except OSError as exc:
        raise QAFailure(f"Cannot read screenshot {path.name}: {exc}") from exc


def read_png_file(path: Path, expected: tuple[int, int]) -> tuple[int, int, int, bytes]:
    return read_png(png_payload(path, expected), expected)


def read_png(blob: bytes, expected: tuple[int, int]) -> tuple[int, int, int, bytes]:
    if len(blob) > png_encoded_budget(expected):
        raise QAFailure("PNG exceeds encoded byte budget")
    if not blob.startswith(PNG_SIGNATURE):
        raise QAFailure("Missing PNG signature")
    at = len(PNG_SIGNATURE)
    width = height = bpp = 0
    parts = []
    ended = False
    data_closed = False
    has_palette = False
    while at + 12 <= len(blob):
        count, kind = struct.unpack_from(">I4s", blob, at)
        end = at + count + 12
        if end > len(blob):
            raise QAFailure("Truncated PNG chunk")
        tag_and_data = blob[at + 4 : end - 4]
        if zlib.crc32(tag_and_data) != struct.unpack_from(">I", blob, end - 4)[0]:
            raise QAFailure(f"Bad PNG CRC for {kind.decode('ascii', errors='replace')}")
        data = tag_and_data[4:]
        if at == len(PNG_SIGNATURE) and kind != b"IHDR":
            raise QAFailure("PNG does not start with IHDR")
        if kind == b"IHDR":
            if width or count != 13:
                raise QAFailure("Invalid PNG header")
            width, height, depth, mode, compress, filt, interlace = struct.unpack(">IIBBBBB", data)
            if (width, height) != expected:
                raise QAFailure(f"Expected {expected[0]}x{expected[1]}, got {width}x{height}")
            if depth != 8 or mode not in (2, 6) or compress or filt or interlace:
                raise QAFailure("Expected non-interlaced 8-bit RGB/RGBA from raylib")
            bpp = 3 if mode == 2 else 4
        elif kind == b"IDAT":
            if data_closed:
                raise QAFailure("PNG IDAT chunks must be consecutive")
            parts.append(data)
        elif kind == b"IEND":
            ended = end == len(blob) and count == 0
            break
        elif kind == b"PLTE":
            if has_palette or parts or count == 0 or count > 768 or count % 3:
                raise QAFailure("Invalid PNG palette")
            has_palette = True
        elif kind[0] & 0x20 == 0:
            raise QAFailure(f"Unknown critical PNG chunk {kind!r}")
        if parts and kind != b"IDAT":
            data_closed = True
        at = end
    if not ended or not parts:
        raise QAFailure("PNG has incomplete image data or missing/invalid IEND")
    length = height * (1 + width * bpp)
    decoder = zlib.decompressobj()
    try:
        raw = decoder.decompress(b"".join(parts), length + 1)
    except zlib.error as exc:
        raise QAFailure(f"Unreadable PNG image data: {exc}") from exc
    if not decoder.eof or decoder.unused_data or len(raw) != length:
        raise QAFailure("PNG has wrong number of image bytes")
    return width, height, bpp, raw


def inspect_png(path: Path, expected: tuple[int, int]) -> ImageMetrics:
    if not path.is_file():
        raise QAFailure(f"Missing screenshot: {path.name}")
    width, height, stride, raw = read_png_file(path, expected)
    scan = width * stride
    previous = bytearray(scan)
    pixels = hashlib.sha256()
    colors: set[int] = set()
    luminances: list[int] = []
    center_light: list[int] = []
    studio_cards: tuple[list[int], list[int]] = ([], [])
    edge_light: list[int] = []
    opaque = center = cream = 0
    edge_total = [0, 0, 0, 0]
    edge_lit = [0, 0, 0, 0]
    # Sample a uniform grid so a few bright UI characters cannot hide a blank scene.
    step = max(1, min(width, height) // 120)
    for y in range(height):
        at = y * (scan + 1)
        row = bytearray(raw[at + 1 : at + scan + 1])
        unfilter(raw[at], row, previous, stride)
        pixels.update(row)
        previous = row
        if y % step:
            continue
        for x in range(0, scan, step * stride):
            red, green, blue = row[x], row[x + 1], row[x + 2]
            alpha = row[x + 3] if stride == 4 else 255
            opaque += alpha >= 240
            px = x // stride
            light = ((54 * red + 183 * green + 19 * blue) * alpha) // 65280
            if width * 0.30 <= px < width * 0.70 and height * 0.28 <= y < height * 0.72:
                center += 1
                center_light.append(light)
                cream += red >= 223 and green >= 210 and 176 <= blue <= 238 and red >= green >= blue and alpha >= 240
            luminances.append(light)
            if width * 0.5 - 190 <= px <= width * 0.5 + 190:
                if 23 <= y <= 64:
                    studio_cards[0].append(light)
                elif height - 55 <= y <= height - 23:
                    studio_cards[1].append(light)
            touching_edges = (px < width * 0.04, px >= width * 0.96, y < height * 0.04, y >= height * 0.96)
            if any(touching_edges):
                edge_light.append(light)
            for edge, touching in enumerate(touching_edges):
                if touching:
                    edge_total[edge] += 1
                    edge_lit[edge] += light >= 16
            colors.add((red >> 4) * 256 + (green >> 4) * 16 + (blue >> 4))
    luminances.sort()
    samples = len(luminances)
    dark = 100 * sum(value < 20 for value in luminances) / samples
    opacity = 100 * opaque / samples
    contrast = luminances[int(0.95 * (samples - 1))] - luminances[int(0.05 * (samples - 1))]
    if dark >= 92 or opacity < 95 or len(colors) < 12 or contrast < 20:
        raise QAFailure(
            f"Blank or low-content frame (dark {dark:.1f}%, opaque {opacity:.1f}%, "
            f"{len(colors)} color bins, luminance range {contrast})"
        )
    light_edges = [100 * lit / max(1, total) for lit, total in zip(edge_lit, edge_total)]
    if min(light_edges) < 70:
        sides = ("left", "right", "top", "bottom")
        i = min(range(4), key=light_edges.__getitem__)
        raise QAFailure(f"Black edge on {sides[i]} ({light_edges[i]:.1f}% lit); check viewport/DPI crop")
    center_light.sort()
    edge_light.sort()
    return ImageMetrics(width, height, samples, dark, opacity, len(colors), contrast, luminances[samples // 2],
                        center_light[len(center_light) // 2] if center_light else 0,
                        edge_light[len(edge_light) // 2] if edge_light else 0,
                        100 * cream / max(1, center), min(light_edges), pixels.hexdigest(),
                         tuple(sorted(values)[len(values) // 2] if values else 0 for values in studio_cards))


def ensure_clean_log(output: str) -> None:
    for line in output.splitlines():
        if FAILURE_LINE.search(line):
            raise QAFailure(f"Failure in logs despite process return status: {line.strip()}")


def run_logged(command: list[str], cwd: Path, log: Path, timeout: float,
               expected_returncode: int = 0, *, check_runtime_logs: bool = True) -> tuple[str, float]:
    started = time.perf_counter()
    try:
        returncode = run_tracked_to_log(command, cwd=cwd, log=log, timeout=timeout)
    except subprocess.TimeoutExpired as exc:
        cap_log_evidence(log, f"timed out after {timeout:g}s")
        raise QAFailure(f"Timed out after {timeout:g}s (see {log.name})") from exc
    except LogBudgetExceeded as exc:
        cap_log_evidence(log, str(exc))
        raise QAFailure(f"Log budget exceeded (see {log.name})") from exc
    except OSError as exc:
        log.write_text(f"{exc}\n", encoding="utf-8")
        raise QAFailure(f"Could not launch {Path(command[0]).name}: {exc}") from exc
    elapsed = time.perf_counter() - started
    with log.open("rb") as stream:
        payload = stream.read(QA_LOG_LIMIT + 1)
    if len(payload) > QA_LOG_LIMIT:
        cap_log_evidence(log, "late log output exceeded the bounded evidence size")
        raise QAFailure(f"Log budget exceeded (see {log.name})")
    output = payload.decode("utf-8", errors="replace").replace("\r\n", "\n").replace("\r", "\n")
    if returncode != expected_returncode:
        raise QAFailure(f"Process exit code {returncode}, expected {expected_returncode} (see {log.name})")
    if check_runtime_logs:
        ensure_clean_log(output)
    return output, elapsed


def verify_viewports(stdout: str, expected: tuple[int, int], count: int) -> None:
    reported = [(int(w), int(h)) for w, h in VIEWPORT_LINE.findall(stdout)]
    if reported != [expected] * count:
        raise QAFailure(f"Expected {count} viewport log(s) at {expected[0]}x{expected[1]}, got {reported}")


_BENCHMARK_TAGS = ("FPS", "MEDIAN_MS", "P95_MS", "P99_MS", "MAX_MS")
_BENCHMARK_FLAGS = frozenset((*_BENCHMARK_TAGS, "MEASURED_FRAMES", "MEASURED_ELAPSED_S"))
_BENCHMARK_LINE = re.compile(r"^QA_([A-Z0-9_]+)=(.*)$", re.M)


def benchmark_metrics(output: str, frames: int, *, legacy_diagnostic: bool = False) -> dict[str, float]:
    values: dict[str, float] = {}
    for key, value in _BENCHMARK_LINE.findall(output):
        if key not in _BENCHMARK_FLAGS:
            continue
        if key in values or re.fullmatch(r"[0-9]+(?:\.[0-9]+)?", value) is None:
            raise QAFailure(f"Duplicate or malformed benchmark metric QA_{key}")
        if key == "MEASURED_FRAMES" and not value.isdecimal():
            raise QAFailure("Benchmark frame count must be an integer")
        number = float(value)
        if not math.isfinite(number) or number <= 0:
            raise QAFailure(f"Benchmark metric QA_{key} must be finite and positive")
        values[key] = number
    legacy = legacy_diagnostic and set(values) == set(_BENCHMARK_TAGS)
    if not legacy and (set(values) != _BENCHMARK_FLAGS or values["MEASURED_FRAMES"] != frames):
        raise QAFailure(f"Incomplete benchmark metrics or wrong sample count (expected {frames})")
    rank = tuple(values[key] for key in _BENCHMARK_TAGS[1:])
    if rank != tuple(sorted(rank)):
        raise QAFailure("Benchmark percentiles are not ordered")
    if not legacy:
        computed = frames / values["MEASURED_ELAPSED_S"]
        # FPS is published to 0.01; the elapsed field uses microseconds.
        if abs(values["FPS"] - computed) > max(0.02, computed * 1e-5):
            raise QAFailure("Benchmark elapsed/sample count does not match reported FPS")
    return values


def visual_case(executable: Path, workspace: Path, scene: str, expected: tuple[int, int],
                timeout: float, min_fps: float | None = None, max_p95: float | None = None,
                *, require_pacer: bool = False, legacy_diagnostic: bool = False) -> dict:
    width, height = expected
    output, elapsed = run_logged(
        [str(executable), f"--qa-{scene}", f"--width={width}", f"--height={height}"],
        workspace, workspace / "runtime.log", timeout,
    )
    verify_viewports(output, expected, 1)
    image = workspace / CASE_IMAGES[scene]
    result = asdict(inspect_png(image, expected))
    matches = FPS_LINE.findall(output)
    fps = float(matches[-1]) if matches else None
    median_matches, p95_matches = MEDIAN_LINE.findall(output), P95_LINE.findall(output)
    median = float(median_matches[-1]) if median_matches else None
    p95 = float(p95_matches[-1]) if p95_matches else None
    p99_matches, max_matches = P99_LINE.findall(output), MAX_FRAME_LINE.findall(output)
    p99 = float(p99_matches[-1]) if p99_matches else None
    max_frame = float(max_matches[-1]) if max_matches else None
    if scene in ("stress", "paced", "paced-long"):
        metrics = benchmark_metrics(output, 600 if scene == "paced-long" else 240,
                                    legacy_diagnostic=legacy_diagnostic)
        fps, median, p95, p99, max_frame = (metrics[key] for key in _BENCHMARK_TAGS)
        result["telemetry_protocol"] = "window-verified" if "MEASURED_FRAMES" in metrics else "legacy-diagnostic"
        if "MEASURED_FRAMES" in metrics:
            result["measured_frames"] = int(metrics["MEASURED_FRAMES"])
            result["measured_interval_seconds"] = metrics["MEASURED_ELAPSED_S"]
    if (p99 is not None and p95 is not None and p99 < p95) or (
        max_frame is not None and p99 is not None and max_frame < p99
    ):
        raise QAFailure("Invalid telemetry: tail percentile exceeds its next upper bound")
    if median is not None and p95 is not None and p95 < median:
        raise QAFailure("Invalid frame-time telemetry: p95 is lower than median")
    if min_fps is not None:
        if fps is None:
            raise QAFailure("FPS threshold requested, but QA_FPS was not reported")
        if fps < min_fps:
            raise QAFailure(f"Average reported FPS {fps:g} is below requested {min_fps:g}")
    if max_p95 is not None:
        if p95 is None:
            raise QAFailure("Frame-time threshold requested, but QA_P95_MS was not reported")
        if p95 > max_p95:
            raise QAFailure(f"Reported p95 frame time {p95:g} ms exceeds requested {max_p95:g} ms")
    result.update(elapsed_seconds=round(elapsed, 3), image=image.name,
                  fps_reported=fps, frame_median_ms=median, frame_p95_ms=p95,
                  frame_p99_ms=p99, frame_max_ms=max_frame)
    paced = scene in ("paced", "paced-long")
    result["benchmark_mode"] = "paced" if paced else "uncapped"
    if scene == "stress" or paced:
        expected_fixture = {"PLOTS": "36", "ANIMALS": "20", "CAMERA": "pan"}
        for key, expected_value in expected_fixture.items():
            marker = f"QA_STRESS_{key}={expected_value}"
            if marker not in output.split():
                raise QAFailure(f"Stress scenario missing expected runtime marker {marker}")
        result.update(stress_plots=36, stress_animals=20, stress_camera="pan")
    if paced:
        frames = 600 if scene == "paced-long" else 240
        tokens = output.split()
        if "QA_PACED_CAP=60" not in tokens or f"QA_PACED_FRAMES={frames}" not in tokens:
            raise QAFailure(f"Paced benchmark did not report cap=60 and {frames} measured frames")
        backend = [token.split("=", 1)[1] for token in tokens if token.startswith("QA_PACER_BACKEND=")]
        if backend and (len(backend) != 1 or backend[0] not in ("win32-highres", "raylib-cap")):
            raise QAFailure("Invalid or ambiguous paced benchmark backend")
        if require_pacer and not backend:
            raise QAFailure("Paced benchmark did not name the selected backend")
        result.update(paced_backend=backend[0] if backend else None,
                      paced_target_fps=60, paced_measured_frames=frames, paced_fps_gate=PACED_MIN_FPS,
                      paced_p95_ms_gate=PACED_MAX_P95_MS,
                      paced_measured_seconds=round(frames/fps, 3) if fps else None)
    return result


def vi_guide_page_evidence(output: str, workspace: Path, size: tuple[int, int]) -> dict:
    """Verify genuine second-page text, not a moved arrow or animated backdrop."""
    records = re.findall(r"(?m)^QA_VI_GUIDE_WIDTH=(\d+) QA_VI_GUIDE_PAGES=(\d+) QA_VI_GUIDE_ROWS=(\d+)[ \t]*$", output)
    if len(records) != 1:
        raise QAFailure("Large Vietnamese Guide missing one production page-plan record")
    wrap, pages, rows = map(int, records[0])
    if (wrap, pages) != (690, 2) or not 7 <= rows <= 12:
        raise QAFailure(f"Large Vietnamese Guide expected 690-pixel wrap and two real pages, got {wrap}/{pages}/{rows}")
    w, h = size
    # Only the inset body; exclude the header/tabs, page counter/arrows and world.
    px, py = (w - 856) // 2, (h - 446) // 2
    x0, x1 = px + 35, px + 35 + wrap
    y0, y1 = py + 145, py + 374
    first, second = (workspace / name for name in VI_GUIDE_LARGE_IMAGES[:2])
    _, _, bpp, a = read_png_file(first, size)
    _, _, bpp_b, b = read_png_file(second, size)
    if bpp != bpp_b:
        raise QAFailure("Large Guide pages use different pixel formats")
    scan = w * bpp
    ap, bp = bytearray(scan), bytearray(scan)
    ink = [0, 0]
    dark = bytes((59, 47, 42))  # production native BAG_INK, not tab or world
    changed = 0
    bounds = [w, h, -1, -1]
    for y in range(y1):
        at = y * (scan + 1)
        ar, br = bytearray(a[at + 1:at + 1 + scan]), bytearray(b[at + 1:at + 1 + scan])
        unfilter(a[at], ar, ap, bpp)
        unfilter(b[at], br, bp, bpp)
        ap, bp = ar, br
        if y < y0:
            continue
        for x in range(x0, x1):
            p = x * bpp
            q1, q2 = ar[p:p + 3], br[p:p + 3]
            if q1 == dark:
                ink[0] += 1
            if q2 == dark:
                ink[1] += 1
            if q1 != q2:
                changed += 1
                if x < bounds[0]:
                    bounds[0] = x
                if x > bounds[2]:
                    bounds[2] = x
                if y < bounds[1]:
                    bounds[1] = y
                if y > bounds[3]:
                    bounds[3] = y
    if min(ink) < 32 or changed < 128 or bounds[2] - bounds[0] < 24 or bounds[3] - bounds[1] < 14:
        raise QAFailure(f"Large Vietnamese Guide must show different readable body text on page two: ink {ink}, RGB delta {changed}, bounds {bounds}")
    return {"vi_large_wrap_width": wrap, "vi_large_pages": pages, "vi_large_rows": rows,
            "vi_large_body_ink_pixels": ink, "vi_large_body_rgb_delta": changed,
            "vi_large_body_rgb_bounds": bounds}


def panel_case(executable: Path, workspace: Path, expected: tuple[int, int], timeout: float,
               background_hashes: set[str], night: bool = False, rare: bool = False,
               daybook: bool = False, dusk: bool = False, pause: bool = False, overnight: bool = False,
               comfort: bool = False, artisan: bool = False, hotbar: bool = False,
               profile: bool = False, vi_guide: bool = False, festival: bool = False, orders: bool = False, chest: bool = False, care: bool = False,
               localized: bool = False, practice: bool = False, controls: bool = False, picker: bool = False, review: bool = False, outlook: bool = False, locale_secondary: bool = False, locale_start: bool = False, panel_pin: bool = False, chest_review: bool = False, studio_weather: bool = False, bag_search: bool = False, vi_guide_large: bool = False, journal_summary: bool = False, read_dismiss: bool = False) -> dict:
    width, height = expected
    if read_dismiss:
        names, flag = READ_DISMISS_IMAGES, "--qa-read-panel-dismiss"
    elif journal_summary:
        names, flag = JOURNAL_SUMMARY_IMAGES, "--qa-journal-summary"
    elif vi_guide_large:
        names, flag = VI_GUIDE_LARGE_IMAGES, "--qa-vi-guide-large"
    elif bag_search:
        names, flag = BAG_SEARCH_IMAGES, "--qa-bag-search"
    elif studio_weather:
        names, flag = STUDIO_WEATHER_IMAGES, "--qa-studio-weather"
    elif chest_review:
        names, flag = CHEST_REVIEW_IMAGES, "--qa-chest-review"
    elif panel_pin:
        names, flag = PANEL_PIN_IMAGES, "--qa-panel-pins"
    elif locale_start:
        names, flag = START_LOCALE_IMAGES, "--qa-localized-start"
    elif locale_secondary:
        names, flag = SECONDARY_LOCALE_IMAGES, "--qa-localized-panels"
    elif outlook:
        names, flag = OUTLOOK_IMAGES, "--qa-market-outlook"
    elif review:
        names, flag = SAVE_REVIEW_IMAGES, "--qa-save-review"
    elif picker:
        names, flag = PROFILE_PICKER_IMAGES, "--qa-profile-picker"
    elif controls:
        names, flag = CONTROLS_IMAGES, "--qa-controls-reference"
    elif practice:
        names, flag = PRACTICE_IMAGES, "--qa-practice"
    elif localized:
        names, flag = LOCALIZED_IMAGES, "--qa-localized-ui"
    elif care:
        names, flag = ANIMAL_CARE_IMAGES, "--qa-animal-care"
    elif chest:
        names, flag = CHEST_IMAGES, "--qa-farm-chest"
    elif orders:
        names, flag = ORDER_IMAGES, "--qa-courier-orders"
    elif festival:
        names, flag = FESTIVAL_IMAGES, "--qa-festival"
    elif vi_guide:
        names, flag = VI_GUIDE_IMAGES, "--qa-vietnamese-guide"
    elif profile:
        names, flag = PROFILE_IMAGES, "--qa-profile"
    elif hotbar:
        names, flag = HOTBAR_PANEL_IMAGES, "--qa-hotbar"
    elif artisan:
        names, flag = ARTISAN_PANEL_IMAGES, "--qa-artisan"
    elif comfort:
        names, flag = COMFORT_PANEL_IMAGES, "--qa-comfort"
    elif overnight:
        names, flag = OVERNIGHT_PANEL_IMAGES, "--qa-overnight-panels"
    elif pause:
        names, flag = PAUSE_IMAGES, "--qa-pause"
    elif dusk:
        names, flag = DUSK_IMAGES, "--qa-dusk"
    elif daybook:
        names, flag = DAYBOOK_IMAGES, "--qa-daybook"
    elif rare:
        names, flag = RARE_BAG_IMAGES, "--qa-rare-bag"
    elif night:
        names, flag = NIGHT_PANEL_IMAGES, "--qa-night-panels"
    else:
        names, flag = PANEL_IMAGES, "--qa-panels"
    output, elapsed = run_logged(
        [str(executable), flag, f"--width={width}", f"--height={height}"],
        workspace, workspace / "runtime.log", timeout,
    )
    verify_viewports(output, expected, len(names))
    results = {}
    seen = set(background_hashes)
    for name in names:
        try:
            metrics = inspect_png(workspace / name, expected)
        except QAFailure as exc:
            raise QAFailure(f"{name}: {exc}") from exc
        if metrics.pixel_sha256 in seen:
            raise QAFailure(f"{name}: emitted the same frame as another capture")
        # A screenshot may differ because of animation alone even if its panel is
        # missing. Overlays are intentionally centered on warm cream.
        world_only = ((profile and name == PROFILE_IMAGES[0]) or (festival and name == FESTIVAL_IMAGES[0]) or
                      (chest and name == CHEST_IMAGES[0]) or (localized and name == LOCALIZED_IMAGES[2]) or
                      (practice and name in PRACTICE_WORLD_IMAGES) or
                      (overnight and name == "qa-farm-batch-space.png"))
        if world_only and metrics.central_cream_percent >= 18:
            raise QAFailure(f"{name}: expected unobstructed world, not a cream overlay")
        if not world_only and metrics.central_cream_percent < 18:
            raise QAFailure(f"{name}: expected the cream panel, found only {metrics.central_cream_percent:.1f}% of center")
        if not world_only and (night or dusk or pause or overnight or comfort or artisan or hotbar or profile or vi_guide or festival or orders or chest or care or localized or practice or controls or picker) and metrics.central_median_luminance < 195:
            raise QAFailure(f"{name}: center UI looks dimmed (median luminance {metrics.central_median_luminance})")
        seen.add(metrics.pixel_sha256)
        results[name] = asdict(metrics)
    if (profile or vi_guide or festival or orders or chest or care or localized or practice or controls or picker or review or outlook or locale_secondary or locale_start or panel_pin or chest_review or studio_weather or bag_search or vi_guide_large or journal_summary or read_dismiss) and {p.name for p in workspace.iterdir()} != {"runtime.log", *names}:
        raise QAFailure("Read-only panel preview created unexpected save or settings files")
    evidence = vi_guide_page_evidence(output, workspace, expected) if vi_guide_large else {}
    return {"elapsed_seconds": round(elapsed, 3), "images": results, **evidence}


def main_exit_case(executable: Path, work: Path, name: str, timeout: float, *, save_schema: int = 2) -> dict:
    marker = work / "qa-normal-exit.marker"
    primary = work / "cozy-save.json"
    marker.write_bytes(EXIT_MARKERS[name])
    conflict = name.startswith("stale-close-")
    protected = name == "normal-main-exit-protected"
    if protected:
        primary.write_bytes(EXIT_CORRUPT)
    entry = "--test-exit-conflict-copy" if conflict else "--test-normal-exit"
    def turn(flag: str, log: str) -> tuple[str, float]:
        output, elapsed = run_logged([str(executable), flag], work, work / log, timeout)
        if not PASS_MARKER.search(output):
            raise QAFailure(f"{flag} missing QA_TEST_PASS marker")
        return output, elapsed
    def document(path: Path) -> dict:
        try:
            return json.loads(path.read_bytes())
        except ValueError as exc:
            raise QAFailure(f"Invalid JSON save {path.name}") from exc
    output, seconds = turn(entry, "runtime.log")
    detail = {"reported_passes": len(PASS_LINE.findall(output)), "elapsed_seconds": round(seconds, 3)}
    names = {"runtime.log", marker.name, primary.name}
    if marker.read_bytes() != EXIT_MARKERS[name]:
        raise QAFailure("Normal exit changed the explicit isolation marker")
    if protected:
        if primary.read_bytes() != EXIT_CORRUPT:
            raise QAFailure("Normal protected exit overwrote the malformed isolated save bytes")
        detail["protected_primary_unchanged"] = True
    elif conflict:
        copies = list(work.glob("cozy-save.snapshot-*.json"))
        if len(copies) != 1:
            raise QAFailure(f"Expected one and only one conflict snapshot, got {len(copies)}")
        snapshot = copies[0]
        primary_doc, snapshot_doc = document(primary), document(snapshot)
        if primary_doc.get("version") != save_schema or snapshot_doc.get("version") != save_schema:
            raise QAFailure(f"Expected normal V{save_schema} payloads in primary and independent copy")
        if primary_doc.get("farm", {}).get("coins") != 808 or snapshot_doc.get("farm", {}).get("coins") != 405:
            raise QAFailure("Conflict case did not preserve primary 808 and snapshot 405")
        names.add(snapshot.name)
        detail.update(primary_coins=808, snapshot_coins=405, snapshot_count=1, snapshot=snapshot.name,
                      explicit_f6=name == "stale-close-f6-copy")
    else:
        payload = primary.read_bytes()
        data = document(primary)
        if data.get("version") != save_schema or data.get("farm", {}).get("slot") != 1:
            raise QAFailure(f"Expected a normal V{save_schema} autosave with the input-selected hotbar slot")
        output, seconds = turn("--test-normal-exit-read", "reload.log")
        if primary.read_bytes() != payload or marker.read_bytes() != EXIT_MARKERS[name]:
            raise QAFailure("Fresh normal-exit reader altered the saved primary or isolation marker")
        names.add("reload.log")
        detail.update(read_reported_passes=len(PASS_LINE.findall(output)), read_seconds=round(seconds, 3),
                      autosave_created=True, fresh_process_reload=True,
                      primary_sha256=hashlib.sha256(payload).hexdigest())
    if {file.name for file in work.iterdir()} != names:
        raise QAFailure("Expected only isolated markers, case logs, primary, and allowed snapshot")
    return detail


def persistence_case(executable: Path, work: Path, timeout: float) -> dict:
    start_diagnostic_fixture(work, "persistence")
    result = {}
    names = {PERSISTENCE_FIXTURE_SAVE}
    prior = None
    for step in ("write", "read"):
        log = f"{step}.log"
        output, duration = run_logged([str(executable), f"--test-save-{step}"], work, work / log, timeout)
        if not PASS_MARKER.search(output):
            raise QAFailure(f"Missing QA_TEST_PASS marker (see {log})")
        names.add(log)
        check_diagnostic_fixture(work, "persistence", names)
        try:
            document, raw = load_json_bound(work / PERSISTENCE_FIXTURE_SAVE, limit=128 * 1024)
        except ValueError as exc:
            raise QAFailure(str(exc)) from exc
        farm = document.get("farm")
        if not isinstance(farm, dict) or (
            document.get("version"), farm.get("day"), farm.get("clock"), farm.get("coins")
        ) != (6, 3, 512, 303) or farm.get("market_supply_day") != 0:
            raise QAFailure("Persistence did not round-trip the exact isolated V6 fixture")
        if prior is not None and raw != prior:
            raise QAFailure("Fresh persistence reader changed the synthetic fixture bytes")
        prior = raw
        result[f"{step}_seconds"] = round(duration, 3)
        result[f"{step}_reported_passes"] = len(PASS_LINE.findall(output))
    return {**result, "synthetic_fixture_marker": True, "fresh_read_unchanged": True,
            "fixture_sha256": hashlib.sha256(prior).hexdigest()}


def round6_case(executable: Path, work: Path, name: str, timeout: float, virtual_min: int = 13) -> dict:
    log = work / "runtime.log"
    if name == "unknown-cli":
        bad = "--not-an-option"
        output, elapsed = run_logged([str(executable), bad], work, log, timeout, 2, check_runtime_logs=False)
        diagnostic = "Unknown option. Run --help for the supported launch options."
        if (not output.startswith(diagnostic + "\n") or bad in output or
            re.search(r"initializ(?:ed|ing) raylib", output, re.I)):
            raise QAFailure("Expected the unknown-option diagnostic without echoing input or starting Raylib")
        if {p.name for p in work.iterdir()} != {"runtime.log"}:
            raise QAFailure("Unknown option produced files before terminating")
        return {"expected_exit_code": 2, "actual_exit_code": 2, "window_not_initialized": True,
                "no_game_files_created": True, "elapsed_seconds": round(elapsed, 3)}
    expected = (1280, 720)
    flag = "--test-controller" if name == "virtual-controller" else "--test-photo"
    if flag == "--test-photo":
        start_diagnostic_fixture(work, "photo")
    output, elapsed = run_logged(
        [str(executable), flag, "--width=1280", "--height=720"], work, log, timeout,
    )
    if not PASS_MARKER.search(output):
        raise QAFailure(f"{flag} missing QA_TEST_PASS marker")
    detail = {"reported_passes": len(PASS_LINE.findall(output)), "elapsed_seconds": round(elapsed, 3)}
    if name == "virtual-controller":
        if detail["reported_passes"] < virtual_min or {p.name for p in work.iterdir()} != {"runtime.log"}:
            raise QAFailure(f"Virtual controller did not run the {virtual_min} expected checks or left a game file")
        detail.update(simulated_frame_input=True, physical_controller_verified=False, save_files_created=0)
        return detail
    if "Cozy photo saved:" not in output:
        raise QAFailure("F2 did not log the isolated screenshot")
    pattern = (r"cozy-photo-day[0-9]{6}-(farm|town)-[A-Za-z0-9_-]+[.]png" if virtual_min == 16
               else r"cozy-photo-[A-Za-z0-9_-]+[.]png")
    photo = one_diagnostic_photo(work, pattern)
    detail.update(asdict(inspect_png(photo, expected)), image=f"screenshots/{photo.name}",
                  save_files_created=0, actual_f2_input=True, synthetic_fixture_marker=True)
    return detail


def round7_case(executable: Path, work: Path, name: str, timeout: float, *, save_schema: int = 2) -> dict:
    def process(flag: str, logfile: str) -> dict:
        output, elapsed = run_logged([str(executable), flag], work, work / logfile, timeout)
        if not PASS_MARKER.search(output):
            raise QAFailure(f"{flag} missing QA_TEST_PASS marker")
        return {"reported_passes": len(PASS_LINE.findall(output)), "elapsed_seconds": round(elapsed, 3)}
    if name == "dusk-replay":
        result = process("--test-dusk", "runtime.log")
        if result["reported_passes"] < 5 or {p.name for p in work.iterdir()} != {"runtime.log"}:
            raise QAFailure("Dusk replay did not run five assertions or left a file in demo mode")
        return dict(result, actual_native_input=True, demo_save_untouched=True, save_files_created=0)
    marker = work / "qa-bed.marker"
    marker.write_bytes(BED_MARKER)
    primary = work / "cozy-save.json"
    write = process("--test-bed-save", "write.log")
    save = primary.read_bytes()
    try:
        envelope = json.loads(save)
    except ValueError as exc:
        raise QAFailure("Bed autosave did not create valid JSON") from exc
    farm = envelope.get("farm", {})
    plot = (farm.get("plots") or [{}])[0]
    if (envelope.get("version"), farm.get("day"), farm.get("clock"), farm.get("coins")) != (save_schema, 8, 0, 209):
        raise QAFailure("Bed autosave didn't preserve day 8 / dawn / 209 coins")
    if farm.get("inv", {}).get("Wheat_Seed") != 6 or plot.get("crop") != 1 or not plot.get("fertilized") or abs(plot.get("growth", 0)-0.6) > 0.00001:
        raise QAFailure("Bed autosave lost seeds, crop growth, or fertilizer")
    # The terminal-date fixture is separate from the ordinary main-farm case.
    expected_names = {"write.log", "read.log", "cozy-save.json", "qa-bed.marker", "profiles"}
    profiles = work / "profiles"
    final_name = "cozy-qa-end-day.json"
    final_backup_name = f"{final_name}.bak"
    expected_profile_names = {final_name, final_backup_name}
    if (not profiles.is_dir() or profiles.is_symlink() or profiles.resolve().parent != work.resolve() or
        {p.name for p in profiles.iterdir()} != expected_profile_names):
        raise QAFailure("The last-day bed fixture must use only its dedicated synthetic profile")
    final_path, final_backup_path = (profiles / name for name in (final_name, final_backup_name))
    if any(not p.is_file() or p.is_symlink() or p.resolve().parent != profiles.resolve()
           for p in (final_path, final_backup_path)):
        raise QAFailure("The last-day synthetic profile contains an unsafe file path")
    final_raw, final_backup_raw = final_path.read_bytes(), final_backup_path.read_bytes()
    try:
        final, final_backup = json.loads(final_raw), json.loads(final_backup_raw)
        final_farm, dawn_farm = final["farm"], final_backup["farm"]
        dawn_fields = dict(dawn_farm, clock=480)
    except (ValueError, TypeError, KeyError) as exc:
        raise QAFailure("Last-day synthetic profile and its exact previous version must be valid JSON") from exc
    if ((final.get("version"), final_backup.get("version")) != (save_schema, save_schema) or
        (final_farm.get("day"), dawn_farm.get("day"), final_farm.get("clock"), dawn_farm.get("clock")) !=
            (1_000_000, 1_000_000, 480, 0) or final_farm != dawn_fields):
        raise QAFailure("The final-night save must differ from its dawn backup only in clock")
    read = process("--test-bed-read", "read.log")
    if (primary.read_bytes() != save or marker.read_bytes() != BED_MARKER or
        final_path.read_bytes() != final_raw or final_backup_path.read_bytes() != final_backup_raw):
        raise QAFailure("Fresh bed reader modified the default or final-day fixture bytes")
    if ({p.name for p in work.iterdir()} != expected_names or
        {p.name for p in profiles.iterdir()} != expected_profile_names):
        raise QAFailure("Unexpected side file while verifying isolated bed autosave")
    return {"write_reported_passes": write["reported_passes"], "read_reported_passes": read["reported_passes"],
            "write_seconds": write["elapsed_seconds"], "read_seconds": read["elapsed_seconds"],
            "day": 8, "clock": 0, "coins": 209, "wheat_seed_stock": 6, "wheat_crop_preserved": True,
            "fresh_process_reload": True, "primary_sha256": hashlib.sha256(save).hexdigest(),
            "last_day_profile_day": final_farm["day"], "last_day_manual_clock": final_farm["clock"],
            "last_day_backup_clock": dawn_farm["clock"], "last_day_only_clock_differs": True,
            "last_day_profile_sha256": hashlib.sha256(final_raw).hexdigest(),
            "last_day_backup_sha256": hashlib.sha256(final_backup_raw).hexdigest()}


def round8_case(executable: Path, work: Path, name: str, timeout: float, *, save_schema: int = 2) -> dict:
    pause = name == "pause-replay"
    marker = work / "qa-bed.marker"
    if not pause:
        marker.write_bytes(DUSK_CONFLICT_MARKER)
    flag = "--test-pause" if pause else "--test-dusk-conflict"
    output, elapsed = run_logged([str(executable), flag], work, work / "runtime.log", timeout)
    passes = len(PASS_LINE.findall(output))
    if not PASS_MARKER.search(output) or passes < (6 if pause else 8):
        raise QAFailure(f"{flag} did not report all expected native input assertions")
    detail = {"reported_passes": passes, "elapsed_seconds": round(elapsed, 3), "native_input_replay": True}
    names = {p.name for p in work.iterdir()}
    if pause:
        if names != {"runtime.log"}:
            raise QAFailure("Pause demo replay wrote an unexpected game file")
        return dict(detail, save_files_created=0)
    if names != {"runtime.log", "qa-bed.marker", "cozy-save.json"} or marker.read_bytes() != DUSK_CONFLICT_MARKER:
        raise QAFailure("Dusk conflict wrote a backup/snapshot or changed its explicit isolation marker")
    primary = (work / "cozy-save.json").read_bytes()
    try:
        data = json.loads(primary)
    except ValueError as exc:
        raise QAFailure("Newer dusk conflict fixture is not valid JSON") from exc
    farm = data.get("farm", {})
    if (data.get("version"), farm.get("day"), farm.get("coins")) != (save_schema, 4, 907):
        raise QAFailure("Dusk conflict replaced the newer synthetic Day 4 / 907 primary")
    return dict(detail, primary_day=4, primary_coins=907, created_backup=False, created_snapshot=False,
                primary_sha256=hashlib.sha256(primary).hexdigest())


def starter_walkthrough_case(executable: Path, work: Path, timeout: float) -> dict:
    expected = (1280, 720)
    shots = ("qa-walkthrough-market.png", "qa-walkthrough-dawn.png")
    output, elapsed = run_logged(
        [str(executable), "--test-walkthrough", "--width=1280", "--height=720"],
        work, work / "runtime.log", timeout,
    )
    passes = len(PASS_LINE.findall(output))
    required = (
        "without teleporting", "six plants harvest into six wheat", "gate moves the session to Shop Town",
        "market sells one batch of five", "reinvest harvest income", "return to farm with feed",
        "first quiet night rests into the next game day",
    )
    if not PASS_MARKER.search(output) or passes < 32 or any(text not in output for text in required):
        raise QAFailure("Starter route did not report all movement/sowing/harvest/trade/return/dawn checks")
    verify_viewports(output, expected, len(shots))
    if {path.name for path in work.iterdir()} != {"runtime.log", *shots}:
        raise QAFailure("Starter demo left a save or an unexpected file")
    images = {name: asdict(inspect_png(work / name, expected)) for name in shots}
    if images[shots[0]]["pixel_sha256"] == images[shots[1]]["pixel_sha256"]:
        raise QAFailure("Market and next morning emitted duplicate frames")
    if images[shots[0]]["central_cream_percent"] < 18:
        raise QAFailure("Market walkthrough shot is missing its visible trade panel")
    return {"reported_passes": passes, "elapsed_seconds": round(elapsed, 3), "images": images,
            "native_input_route": True, "virtual_controller": True, "teleport_to_targets": False,
            "accelerated_wait_only": True, "demo_save_files_created": 0}


def overnight_panels_replay(executable: Path, work: Path, timeout: float) -> dict:
    output, elapsed = run_logged(
        [str(executable), "--test-overnight-panels", "--width=1280", "--height=720"],
        work, work / "runtime.log", timeout,
    )
    count = len(PASS_LINE.findall(output))
    if not PASS_MARKER.search(output) or count < 4 or {p.name for p in work.iterdir()} != {"runtime.log"}:
        raise QAFailure("C/F12 replay did not report four native-input checks or left a game file")
    return {"reported_passes": count, "elapsed_seconds": round(elapsed, 3),
            "native_input_replay": True, "save_files_created": 0}


def lighting_case(executable: Path, work: Path, size: tuple[int, int], timeout: float) -> dict:
    width, height = size
    output, elapsed = run_logged(
        [str(executable), "--qa-lighting", f"--width={width}", f"--height={height}"],
        work, work / "runtime.log", timeout,
    )
    verify_viewports(output, size, len(LIGHTING_IMAGES))
    if {p.name for p in work.iterdir()} != {"runtime.log", *LIGHTING_IMAGES}:
        raise QAFailure("Lighting capture left extra files or omitted a requested scene")
    images = {name: asdict(inspect_png(work / name, size)) for name in LIGHTING_IMAGES}
    if len({m["pixel_sha256"] for m in images.values()}) != len(LIGHTING_IMAGES):
        raise QAFailure("At least two lighting states emitted identical pixels")
    noon, midnight = (images[name]["median_luminance"] for name in ("qa-noon.png", "qa-midnight.png"))
    if noon - midnight < 12:
        raise QAFailure(f"Expected readable but distinct noon and midnight median luminance, got {noon} / {midnight}")
    return {"images": images, "noon_to_midnight_luminance_drop": noon - midnight,
            "elapsed_seconds": round(elapsed, 3)}


def comfort_replay_case(executable: Path, work: Path, name: str, timeout: float, *, options_schema: int = 1) -> dict:
    settings = name == "explicit-settings-json"
    flag = "--test-settings" if settings else "--test-comfort"
    output, elapsed = run_logged([str(executable), flag], work, work / "runtime.log", timeout)
    count = len(PASS_LINE.findall(output))
    if not PASS_MARKER.search(output) or count < ((45 if options_schema >= 2 else 24) if settings else 6):
        raise QAFailure(f"{flag} did not report all expected checks")
    detail = {"reported_passes": count, "elapsed_seconds": round(elapsed, 3), "save_files_created": 0}
    existing = {part.name for part in work.iterdir()}
    if not settings:
        if existing != {"runtime.log"}:
            raise QAFailure("Comfort demo replay wrote a preference or save file")
        return dict(detail, native_input_replay=True, preference_files_created=0)
    filename = "qa-ui-options.json"
    if existing != {"runtime.log", filename}:
        raise QAFailure("Explicit settings test should leave only the isolated QA preferences fixture")
    payload = (work / filename).read_bytes()
    future_version = options_schema + 1 if options_schema >= 2 else 99
    expected = ('{"version":%d,"external_value":"hold"}' % future_version).encode("ascii")
    if payload != expected:
        raise QAFailure("Future-version settings fixture was changed or did not remain byte exact")
    return dict(detail, options_schema=options_schema, future_fixture_version=future_version,
                future_preference_fixture_unchanged=True, fixture_sha256=hashlib.sha256(payload).hexdigest())


def high_contrast_case(executable: Path, work: Path, size: tuple[int, int], timeout: float,
                       known: set[str]) -> dict:
    width, height = size
    name = "qa-high-contrast.png"
    output, elapsed = run_logged([str(executable), "--qa-contrast", f"--width={width}", f"--height={height}"],
                                 work, work / "runtime.log", timeout)
    verify_viewports(output, size, 1)
    if {p.name for p in work.iterdir()} != {"runtime.log", name}:
        raise QAFailure("High contrast capture left a save, preferences, or extra file")
    frame = asdict(inspect_png(work / name, size))
    if frame["pixel_sha256"] in known:
        raise QAFailure("High contrast scene duplicates an ordinary screenshot")
    return dict(frame, image=name, elapsed_seconds=round(elapsed, 3))


def migration_fixture(root: Path, version: int) -> bytes:
    name = f"qa-migration-v{version}.json"
    raw = (root / "tools" / "fixtures" / name).read_bytes()
    expected = MIGRATION_FIXTURE_SHA[version]
    if hashlib.sha256(raw).hexdigest() != expected:
        if b"\r\n" in raw and hashlib.sha256(raw.replace(b"\r\n", b"\n")).hexdigest() == expected:
            raise QAFailure(f"{name}: Windows CRLF modified the frozen fixture; refresh from the canonical Git checkout")
        raise QAFailure(f"{name}: fixture bytes differ from the historical release SHA-256")
    return raw


def check_migration_fixtures(root: Path) -> dict:
    for version in MIGRATION_FIXTURE_SHA:
        migration_fixture(root, version)
    return {"frozen_fixture_sha256": {f"V{version}": sha for version, sha in MIGRATION_FIXTURE_SHA.items()}}


def migrate_v2_case(executable: Path, work: Path, timeout: float, *, save_schema: int = 3) -> dict:
    primary = work / "qa-migration-v2.json"
    backup = work / "qa-migration-v2.json.bak"
    fixture = migration_fixture(ROOT, 2)
    prior = json.loads(fixture)
    if prior.get("version") != 2 or prior.get("farm", {}).get("coins") != 303:
        raise QAFailure("The synthetic V2 fixture does not match its schema and identity")
    primary.write_bytes(fixture)
    info = {}
    written = None
    for stage, flag in (("write", "--test-save-migration-v2"), ("read", "--test-save-migration-v2-read")):
        stdout, elapsed = run_logged([str(executable), flag], work, work / (stage + ".log"), timeout)
        count = len(PASS_LINE.findall(stdout))
        if not PASS_MARKER.search(stdout) or not count:
            raise QAFailure(f"V2 migration {stage} did not pass")
        info[f"{stage}_reported_passes"] = count
        info[f"{stage}_seconds"] = round(elapsed, 3)
        if written is None:
            written = primary.read_bytes()
        elif primary.read_bytes() != written:
            raise QAFailure(f"Fresh V{save_schema} reader modified the primary written in the previous process")
    if {path.name for path in work.iterdir()} != {primary.name, backup.name, "write.log", "read.log"}:
        raise QAFailure("V2 migration left an unexpected copy or side file")
    if backup.read_bytes() != fixture:
        raise QAFailure(f"The first V{save_schema} save did not keep the V2 backup byte-identical")
    data = json.loads(written)
    farm = data.get("farm", {})
    if [data.get("version"), farm.get("day"), farm.get("clock"), farm.get("coins"), farm.get("level"), farm.get("slot")] != [save_schema, 3, 512, 303, 2, 5]:
        raise QAFailure(f"The V{save_schema} result lost the V2 day, time, purse, level, or hotbar")
    if save_schema >= 4 and (type(farm.get("order_claim_day")) is not int or farm["order_claim_day"] != 0):
        raise QAFailure("A V2 save must upgrade with an unclaimed courier day")
    if save_schema >= 5:
        verify_stash(farm, {})
    if save_schema >= 6 and farm.get("market_supply_day") != 0:
        raise QAFailure("A migrated V2 save must start with an unused supply day")
    goods = {"Berry_Tart": 7, "Sunflower_Crunch": 8, "Moon_Preserve": 9,
             "Moon_Plum": 3, "Egg": 11, "Wheat_Seed": 5}
    if any(farm.get("inv", {}).get(name) != value for name, value in goods.items()):
        raise QAFailure(f"V{save_schema} result did not preserve legacy values and expected new dishes")
    if save_schema >= 4:
        info["order_claim_day"] = farm["order_claim_day"]
    return dict(info, target_schema=save_schema, v2_backup_byte_identical=True, v2_fixture_sha256=CANONICAL_V2_SHA,
                v2_backup_sha256=hashlib.sha256(backup.read_bytes()).hexdigest(),
                **{f"v{save_schema}_sha256": hashlib.sha256(written).hexdigest(), f"v{save_schema}_inventory": goods},
                fresh_process_reload=True)


def artisan_replay(executable: Path, work: Path, timeout: float) -> dict:
    stdout, elapsed = run_logged([str(executable), "--test-artisan"], work, work / "runtime.log", timeout)
    count = len(PASS_LINE.findall(stdout))
    if not PASS_MARKER.search(stdout) or not count or {p.name for p in work.iterdir()} != {"runtime.log"}:
        raise QAFailure("Artisan replay did not pass or produced a save/options file")
    return {"reported_passes": count, "elapsed_seconds": round(elapsed, 3),
            "native_input_replay": True, "save_files_created": 0, "preference_files_created": 0}


def hotbar_replay_case(executable: Path, work: Path, timeout: float) -> dict:
    output, elapsed = run_logged([str(executable), "--test-hotbar"], work, work / "runtime.log", timeout)
    required = ("assigns focused rare seed", "without consumption", "bind current slot",
                "restores defaults", "after reset")
    count = len(PASS_LINE.findall(output))
    if not PASS_MARKER.search(output) or count < 5 or any(item not in output for item in required):
        raise QAFailure("Custom hotbar replay did not verify assignment/no spend/reset")
    if {p.name for p in work.iterdir()} != {"runtime.log"}:
        raise QAFailure("Custom hotbar demo wrote an options or save file")
    return {"reported_passes": count, "elapsed_seconds": round(elapsed, 3),
            "native_input_replay": True, "inventory_not_consumed": True, "save_files_created": 0,
            "preference_files_created": 0}


def scoped_qa_directory_link(work: Path, stem: str, timeout: float, *, link_name: str | None = None) -> tuple[Path, Path, set[str]]:
    target, link = work / f"qa-{stem}-dir-target", work / (link_name or f"qa-{stem}-dir-link")
    target.mkdir()
    auxiliary_logs = set()
    if sys.platform == "win32":
        bridge_log = work / f"{stem}-junction.log"
        run_logged(["powershell.exe", "-NoLogo", "-NoProfile", "-NonInteractive", "-Command",
                    '$ErrorActionPreference = "Stop"; '
                    f'New-Item -ItemType Junction -Path "{link.name}" '
                    f'-Target (Join-Path (Get-Location).Path "{target.name}") | Out-Null'],
                   work, bridge_log, timeout, check_runtime_logs=False)
        auxiliary_logs.add(bridge_log.name)
    else:
        link.symlink_to(target, target_is_directory=True)
    if link.resolve() != target.resolve() or not link.is_dir() or link == target:
        raise QAFailure("QA junction does not resolve precisely to the isolated fixture")
    return target, link, auxiliary_logs


def profile_case(executable: Path, work: Path, name: str, timeout: float, *, save_schema: int = 3) -> dict:
    log = work / "runtime.log"
    if name == "invalid-profile-cli":
        bad = "--profile=../outside"
        output, elapsed = run_logged([str(executable), bad], work, log, timeout, 2, check_runtime_logs=False)
        diagnostic = "--profile expects 1-24 characters: a-z, 0-9 or hyphen."
        if (not output.startswith(diagnostic + "\n") or "../outside" in output or
            re.search(r"initializ(?:ed|ing) raylib", output, re.I) or
            {p.name for p in work.iterdir()} != {log.name}):
            raise QAFailure("Invalid path-like profile did not fail before window initialization and file creation")
        return {"expected_exit_code": 2, "actual_exit_code": 2, "window_not_initialized": True,
                "no_game_files_created": True, "elapsed_seconds": round(elapsed, 3)}
    if name == "profile-path-validation":
        target, link, auxiliary_logs = scoped_qa_directory_link(work, "profile", timeout)
        output, elapsed = run_logged([str(executable), "--test-profile-paths"], work, log, timeout)
        count = len(PASS_LINE.findall(output))
        allowed = {log.name, target.name, link.name, "qa-profile-paths-dir", "qa-profile-paths-file"}
        if (count < 36 or not PASS_MARKER.search(output) or "refuse a directory junction fixture" not in output or
            {p.name for p in work.iterdir()} != allowed | auxiliary_logs or list(target.iterdir()) or
            list((work / "qa-profile-paths-dir").iterdir()) or
            (work / "qa-profile-paths-file").read_bytes() != b"profile-test-only"):
            raise QAFailure("Safe path, collision/junction refusal or exact scoped fixtures did not verify")
        return {"reported_passes": count, "elapsed_seconds": round(elapsed, 3),
                "isolated_directory_redirect_rejected": True, "no_save_files_created": True}

    marker = work / "qa-profile.marker"
    marker.write_bytes(PROFILE_MARKER)
    assert name == "named-profile-isolation"
    profile_dir = work / "profiles"
    alpha, beta = (profile_dir / f"cozy-{slug}.json" for slug in ("alpha", "beta"))
    alpha_backup = alpha.with_name(alpha.name + ".bak")
    logs = {marker.name}
    passes, times = {}, {}

    def step(label: str, *flags: str, min_passes: int) -> None:
        log_file = work / f"{label}.log"
        output, elapsed = run_logged([str(executable), *flags], work, log_file, timeout)
        found = len(PASS_LINE.findall(output))
        if not PASS_MARKER.search(output) or found < min_passes:
            raise QAFailure(f"Named profile {label} did not reach its pass-marker/check count")
        logs.add(log_file.name)
        passes[label], times[label] = found, round(elapsed, 3)
        if marker.read_bytes() != PROFILE_MARKER or {p.name for p in work.iterdir()} != logs | {"profiles"}:
            raise QAFailure(f"Named profile {label} altered fixture or created a default save/other root file")

    def read(f: Path, expected_coins: int) -> bytes:
        if not f.is_file() or f.is_symlink():
            raise QAFailure("Expected each isolated profile save/backup to be a regular JSON file")
        raw = f.read_bytes()
        try:
            doc = json.loads(raw)
            farm = doc["farm"]
            stamp = doc["version"], farm["day"], farm["coins"], farm["slot"]
        except (ValueError, TypeError, KeyError) as exc:
            raise QAFailure(f"Malformed named progress in {f.name}") from exc
        if stamp != (save_schema, 1, expected_coins, 1) or (save_schema >= 4 and
            (type(farm.get("order_claim_day")) is not int or farm["order_claim_day"] != 0)):
            raise QAFailure(f"Named progress state mismatch in {f.name}: {stamp}")
        if save_schema >= 5:
            verify_stash(farm, {})
        if save_schema >= 6 and farm.get("market_supply_day") != 0:
            raise QAFailure("A fresh profile must start with an unused supply day")
        return raw

    step("alpha-close", "--test-profile-close", "--profile=alpha", min_passes=5)
    if not profile_dir.is_dir() or profile_dir.resolve() != profile_dir:
        raise QAFailure("Named profile directory escaped the isolated test")
    if {p.name for p in profile_dir.iterdir()} != {alpha.name}:
        raise QAFailure("Alpha normal close created a different profile or a backup")
    first_alpha = read(alpha, 24)
    step("beta-close", "--test-profile-close", "--profile=beta", min_passes=5)
    if {p.name for p in profile_dir.iterdir()} != {alpha.name, beta.name} or read(alpha, 24) != first_alpha:
        raise QAFailure("Beta normal close changed alpha or created an unexpected profile file")
    first_beta = read(beta, 24)
    step("pair-read-update", "--test-profile-pair", min_passes=10)
    if {p.name for p in profile_dir.iterdir()} != {alpha.name, beta.name, alpha_backup.name}:
        raise QAFailure("Pair did not leave exactly alpha primary/backup and beta primary")
    new_alpha = read(alpha, 733)
    if read(alpha_backup, 24) != first_alpha or read(beta, 24) != first_beta:
        raise QAFailure("Alpha revision did not preserve exact previous alpha/beta bytes")
    return {"reported_passes": sum(passes.values()), "step_checks": passes, "step_seconds": times,
            "default_save_created": False, "schema": save_schema, "alpha_coins": 733, "beta_coins": 24,
            "alpha_backup_byte_preserved": True, "beta_byte_preserved": True,
            "alpha_sha256": hashlib.sha256(new_alpha).hexdigest(),
            "alpha_backup_sha256": hashlib.sha256(first_alpha).hexdigest(),
            "beta_sha256": hashlib.sha256(first_beta).hexdigest()}


def vi_guide_replay(executable: Path, work: Path, timeout: float) -> dict:
    output, elapsed = run_logged([str(executable), "--test-vietnamese-guide", "--width=960", "--height=600"],
                                 work, work / "runtime.log", timeout)
    required = ("V opens optional Vietnamese guide", "without consuming or clock",
                "save instructions do not change named Demo", "Escape returns to world without saving")
    count = len(PASS_LINE.findall(output))
    layout_checks = output.count("accented guide line supported and fits compact panel")
    if (not PASS_MARKER.search(output) or count < 22 or layout_checks < 18 or
        any(item not in output for item in required) or {p.name for p in work.iterdir()} != {"runtime.log"}):
        raise QAFailure("Vietnamese guide did not verify 3 tabs, compact accent layout and no disk writes")
    return {"reported_passes": count, "compact_accent_layout_checks": layout_checks,
            "native_input_replay": True, "save_files_created": 0, "preferences_created": 0,
            "elapsed_seconds": round(elapsed, 3)}


def photo_storage_case(executable: Path, work: Path, timeout: float) -> dict:
    target, link, auxiliary_logs = scoped_qa_directory_link(work, "photo", timeout)
    output, elapsed = run_logged([str(executable), "--test-photo-storage"], work, work / "runtime.log", timeout)
    expected_names = {"runtime.log", "qa-photo-storage-dir", "qa-photo-storage-file", target.name, link.name}
    count = len(PASS_LINE.findall(output))
    if (count < 14 or not PASS_MARKER.search(output) or "refuses an isolated Windows directory junction" not in output or
        {p.name for p in work.iterdir()} != expected_names | auxiliary_logs or list(target.iterdir()) or
        (work / "qa-photo-storage-file").read_bytes() != b"test file, do not replace"):
        raise QAFailure("Photo storage fixture altered prohibited path or skipped an expected check")
    storage = work / "qa-photo-storage-dir"
    if not storage.is_dir() or storage.resolve() != storage:
        raise QAFailure("Headless fixture must remain a normal directory within this test case")
    photos = sorted(storage.iterdir())
    if len(photos) != 3 or len({p.name for p in photos}) != 3:
        raise QAFailure("Photo storage did not keep exactly three non-clobbering names")
    roles = []
    for p in photos:
        match = re.fullmatch(r"cozy-photo-day000043-farm-(studio-)?[A-Za-z0-9_-]+[.]png", p.name)
        if p.is_symlink() or not p.is_file() or match is None or p.read_bytes() != PNG_SIGNATURE:
            raise QAFailure("Headless photo storage readback differs from its synthetic signature fixture")
        roles.append(bool(match[1]))
    if sum(roles) != 1:
        raise QAFailure("Headless fixtures did not verify two normal names and one composed name")
    return {"reported_passes": count, "elapsed_seconds": round(elapsed, 3), "sample_fixture_files": 3,
            "redirect_target_untouched": True, "fixtures_are_only_signature_bytes": True,
            "real_png_validated_separately": True}


def photo_studio_replay(executable: Path, work: Path, timeout: float) -> dict:
    expected = (1280, 720)
    start_diagnostic_fixture(work, "photo")
    output, elapsed = run_logged([str(executable), "--test-photo-studio", "--width=1280", "--height=720"],
                                 work, work / "runtime.log", timeout)
    needed = ("camera pans independently", "preview light does not change game clock", "F2 requests one composed capture",
              "composed capture is consumed once", "restores previous camera", "never advances farm simulation")
    count = len(PASS_LINE.findall(output))
    if (count < 14 or not PASS_MARKER.search(output) or "Cozy photo saved:" not in output or
        any(item not in output for item in needed)):
        raise QAFailure("Studio replay did not verify explicit composed capture and immutability")
    photo = one_diagnostic_photo(work, r"cozy-photo-day000001-farm-studio-[A-Za-z0-9_-]+[.]png")
    metrics = inspect_png(photo, expected)
    return {"reported_passes": count, "elapsed_seconds": round(elapsed, 3), "native_input_replay": True,
            "farm_state_unchanged": True, "save_files_created": 0, "preferences_created": 0,
            "synthetic_fixture_marker": True, "images": {photo.relative_to(work).as_posix(): asdict(metrics)}}


def photo_studio_captures(executable: Path, work: Path, expected: tuple[int, int], timeout: float) -> dict:
    width, height = expected
    output, elapsed = run_logged([str(executable), "--qa-photo-studio", f"--width={width}", f"--height={height}"],
                                 work, work / "runtime.log", timeout)
    verify_viewports(output, expected, 2)
    if {p.name for p in work.iterdir()} != {"runtime.log", *STUDIO_IMAGES}:
        raise QAFailure("Studio QA preview created files other than its two intended PNGs")
    pictures = {name: inspect_png(work / name, expected) for name in STUDIO_IMAGES}
    overlay, clean = (pictures[name] for name in STUDIO_IMAGES)
    changes = tuple(a - b for a, b in zip(clean.studio_card_medians, overlay.studio_card_medians))
    if overlay.pixel_sha256 == clean.pixel_sha256 or min(changes) < 12:
        raise QAFailure(f"Studio overlay headers/footers are not visibly distinct from clean scene: luma differences {changes}")
    return {"elapsed_seconds": round(elapsed, 3), "overlay_card_luminance_differences": changes,
            "images": {name: asdict(metrics) for name, metrics in pictures.items()}}


def festival_replay_case(executable: Path, work: Path, name: str, timeout: float) -> dict:
    schedule = name == "festival-schedule"
    if schedule:
        flag, count_min = "--test-festival-schedule", 19
        required = ("just before 120 seconds", "opening is inclusive", "closing is exclusive",
                    "each season's seventh day", "winter wrap", "invalid clock")
    else:
        flag, count_min = "--test-festival", 6
        required = ("U opens the festival board", "holds clock and player", "no trade or farm change",
                    "Escape closes board", "off day")
    output, elapsed = run_logged([str(executable), flag], work, work / "runtime.log", timeout)
    count = len(PASS_LINE.findall(output))
    if (count < count_min or not PASS_MARKER.search(output) or
        any(item not in output for item in required) or {p.name for p in work.iterdir()} != {"runtime.log"}):
        raise QAFailure("Festival schedule/view did not prove read-only state and all required transitions")
    detail = {"reported_passes": count, "elapsed_seconds": round(elapsed, 3),
              "save_files_created": 0, "preferences_created": 0}
    if schedule:
        detail.update(four_seasons_verified=True, first_day=7, open_inclusive_seconds=120,
                      close_exclusive_seconds=420, winter_wrap_verified=True)
    else:
        detail.update(native_input_replay=True, clock_unchanged=True, inventory_unchanged=True,
                      off_day_board_accessible=True)
    return detail


ORDER_LOGIC_MARKERS = (
    "daily board opens on day two", "accessible requests of two to four", "fixed non-peak base quotes",
    "premium stays modest", "rejecting an unfunded order", "needed capacity leaves no partial changes",
    "fully stocked order never hands it in", "same coordinates on Farm", "one unit outside Market radius",
    "deducts exact stock and stamps the claim", "restored claim stamp prevents duplicate delivery",
    "next day reopens order",
)


def migrate_v3_case(executable: Path, work: Path, timeout: float, *, save_schema: int = 4) -> dict:
    primary = work / "qa-migration-v3.json"
    backup = primary.with_name(primary.name + ".bak")
    fixture = migration_fixture(ROOT, 3)
    previous = json.loads(fixture)
    farm = previous.get("farm", {})
    if previous.get("version") != 3 or "order_claim_day" in farm or farm.get("day") != 3:
        raise QAFailure("Unexpected pre-Courier migration fixture identity")
    primary.write_bytes(fixture)
    written = b""
    details = {}
    for stage, count_min in (("write", 19), ("read", 4)):
        flag = "--test-save-migration-v3" + ("-read" if stage == "read" else "")
        output, elapsed = run_logged([str(executable), flag], work, work / f"{stage}.log", timeout)
        count = len(PASS_LINE.findall(output))
        if count < count_min or not PASS_MARKER.search(output):
            raise QAFailure(f"V3 migration {stage} did not exercise the required independent assertions")
        details[f"{stage}_reported_passes"] = count
        details[f"{stage}_seconds"] = round(elapsed, 3)
        if stage == "write":
            written = primary.read_bytes()
        elif primary.read_bytes() != written:
            raise QAFailure(f"Independent V{save_schema} reader wrote the upgraded save")
    if {p.name for p in work.iterdir()} != {primary.name, backup.name, "write.log", "read.log"} or backup.read_bytes() != fixture:
        raise QAFailure("V3 migration failed exact backup retention or wrote unrelated files")
    upgraded = json.loads(written)
    upgraded_farm = upgraded.get("farm", {})
    claim = upgraded_farm.get("order_claim_day")
    if save_schema >= 5:
        verify_stash(upgraded_farm, {})
        upgraded_farm = {k: v for k, v in upgraded_farm.items() if k != "stash"}
    if save_schema >= 6:
        if upgraded_farm.get("market_supply_day") != 0:
            raise QAFailure("A migrated V3 save must start with an unused supply day")
        upgraded_farm = {k: v for k, v in upgraded_farm.items() if k != "market_supply_day"}
    if upgraded.get("version") != save_schema or type(claim) is not int or claim != 3 or upgraded_farm != dict(farm, order_claim_day=3):
        raise QAFailure(f"V{save_schema} transition did not preserve existing progress and add the expected claim")
    return dict(details, target_schema=save_schema, order_claim_day=3, v3_backup_byte_identical=True,
                v3_fixture_sha256=CANONICAL_V3_SHA, v3_backup_sha256=hashlib.sha256(backup.read_bytes()).hexdigest(),
                **{f"v{save_schema}_sha256": hashlib.sha256(written).hexdigest()}, original_farm_fields_unchanged=True,
                fresh_process_reload=True)


def courier_replay_case(executable: Path, work: Path, timeout: float) -> dict:
    output, elapsed = run_logged([str(executable), "--test-courier-orders"], work, work / "runtime.log", timeout)
    needed = ("G opens", "farm cannot hand over", "near market", "first accept reviews but does not spend",
              "second accept stamps current day", "exact advertised values", "same day cannot claim twice",
              "never automatically saves", "Escape closes")
    count = len(PASS_LINE.findall(output))
    if (count < 9 or not PASS_MARKER.search(output) or any(item not in output for item in needed) or
        {p.name for p in work.iterdir()} != {"runtime.log"}):
        raise QAFailure("Courier replay did not verify read-only preview, local confirmed handoff and duplicate refusal")
    return {"reported_passes": count, "elapsed_seconds": round(elapsed, 3),
            "native_input_replay": True, "explicit_two_step_market_handin": True, "repeat_claim_blocked": True,
            "save_files_created": 0, "preferences_created": 0}


WALK_SOLVER_LOG_MARKERS = (
    "detours actual farmhouse", "detours actual duck pond", "detours actual stall counter",
    "detours actual fountain", "legacy collision but forbids reentry", "safe point within 42px",
    "already reached point without motion", "malformed coordinates, bounds and unreachable corner",
)
WALK_MARKET_LOG_MARKERS = (
    "do not fabricate a Town counter", "all five counter faces match landmarks",
    "each counter face resolves", "break ties in stable stall order", "counter hints never move",
)
WALK_TRANSIENT_LOG_MARKERS = (
    "starting V4 snapshot", "actual farm route is computed", "enabling the line leaves JSON bytes unchanged",
    "repinning immediately recalculates", "different pin leaves JSON bytes unchanged", "discards the cached path",
    "invalidating the line also leaves exact JSON bytes unchanged", "V4 applies cleanly",
    "neither a route preference, pin nor cache", "claim and inventory round-trip exactly",
    "rejects injected route fields",
)


def route_replay_case(executable: Path, work: Path, timeout: float) -> dict:
    output, elapsed = run_logged([str(executable), "--test-walk-route"], work, work / "runtime.log", timeout)
    needed = ("N enables a real path", "never moves player or changes pin", "routes to the current map gate",
              "area crossing automatically refreshes", "clearing pin removes line", "N disables line",
              "route mode does not create a save")
    count = len(PASS_LINE.findall(output))
    if (count < 7 or not PASS_MARKER.search(output) or any(item not in output for item in needed) or
        {p.name for p in work.iterdir()} != {"runtime.log"}):
        raise QAFailure("Walking route did not verify toggling, gate leg, repin and save isolation")
    return {"reported_passes": count, "elapsed_seconds": round(elapsed, 3), "native_input_replay": True,
            "did_not_move_player": True, "gate_then_destination": True, "save_files_created": 0,
            "preferences_created": 0}


def scene_pixel_delta(marked: Path, plain: Path, size: tuple[int, int],
                      y_limit: int | None = None) -> tuple[int, float, list[int]]:
    """Independent same-scene RGB difference, optionally limited to world pixels above a HUD."""
    w, h, bpp, raw = read_png_file(marked, size)
    _, _, comparison_bpp, comparison = read_png_file(plain, size)
    if bpp != comparison_bpp:
        raise QAFailure("Paired scene captures use different pixel formats")
    scan = w * bpp
    previous, plain_previous = bytearray(scan), bytearray(scan)
    changed = 0
    bounds = [w, h, -1, -1]
    for y in range(min(h, y_limit) if y_limit is not None else h):
        start = y * (scan + 1)
        row = bytearray(raw[start + 1: start + 1 + scan])
        other = bytearray(comparison[start + 1: start + 1 + scan])
        unfilter(raw[start], row, previous, bpp)
        unfilter(comparison[start], other, plain_previous, bpp)
        previous, plain_previous = row, other
        if row == other:
            continue
        for p in range(0, scan, bpp):
            if row[p:p + 3] != other[p:p + 3]:
                x = p // bpp
                changed += 1
                bounds = [min(bounds[0], x), min(bounds[1], y), max(bounds[2], x), max(bounds[3], y)]
    return changed, changed / (w * h), bounds


def route_pixel_delta(marked: Path, plain: Path, size: tuple[int, int]) -> dict:
    changed, ratio, bounds = scene_pixel_delta(marked, plain, size)
    span = max(bounds[2] - bounds[0], bounds[3] - bounds[1])
    if changed < 15 or ratio > .08 or span < 24:
        raise QAFailure(f"Farm path toggle must be visible and localized, got {changed} changed pixels and span {span}")
    return {"farm_toggle_changed_pixels": changed, "farm_toggle_changed_percent": round(ratio * 100, 5),
            "farm_toggle_rgb_difference_bounds": bounds, "same_scene_control": True}


def route_visual_case(executable: Path, work: Path, expected: tuple[int, int], timeout: float) -> dict:
    w, h = expected
    output, elapsed = run_logged([str(executable), "--qa-walk-route", f"--width={w}", f"--height={h}"],
                                 work, work / "runtime.log", timeout)
    verify_viewports(output, expected, len(ROUTE_IMAGES))
    if {p.name for p in work.iterdir()} != {"runtime.log", *ROUTE_IMAGES}:
        raise QAFailure("Walking route captured additional unexpected files")
    images = {name: inspect_png(work / name, expected) for name in ROUTE_IMAGES}
    if len({i.pixel_sha256 for i in images.values()}) != len(ROUTE_IMAGES):
        raise QAFailure("Expected different Town, Farm and disabled control images")
    pixels = route_pixel_delta(work / ROUTE_IMAGES[1], work / ROUTE_IMAGES[2], expected)
    return dict(pixels, elapsed_seconds=round(elapsed, 3), images={k: asdict(v) for k, v in images.items()})


CHEST_LOGIC_MARKERS = (
    "stable alphabetical bag-and-stash union", "filter honors seeds", "chosen nonempty source",
    "rejects a partial over-cap", "fill its independent capacity", "bag's separate cap",
    "not cash or game time", "rejects Hands", "same coordinates in Town", "beyond the Farm reach radius",
    "inclusive Farm reach edge", "unavailable to the bag, Market and Workshop", "exact 95px boundary",
    "farm chest cannot be reached in Town", "reachable on foot without blocking door or crop plots",
    "controller shortcuts", "explicit farm saves from temporary demo transfers",
)


def verify_stash(farm: dict, expected: dict[str, int]) -> dict:
    stash = farm.get("stash")
    inv = farm.get("inv")
    if (not isinstance(stash, dict) or not isinstance(inv, dict) or not inv or set(stash) != set(inv) or
        any(type(n) is not int or not 0 <= n <= 999 for n in stash.values()) or
        {k: v for k, v in stash.items() if v} != expected):
        raise QAFailure("V5 chest inventory is missing, malformed, unexpectedly nonempty or cross-profile")
    return stash


def migrate_v4_case(executable: Path, work: Path, timeout: float) -> dict:
    primary = work / "qa-migration-v4.json"
    backup = primary.with_name(primary.name + ".bak")
    fixture = migration_fixture(ROOT, 4)
    previous = json.loads(fixture)
    earlier = previous.get("farm", {})
    if previous.get("version") != 4 or "stash" in earlier or earlier.get("order_claim_day") != 3:
        raise QAFailure("Unexpected pre-chest V4 fixture")
    primary.write_bytes(fixture)
    profiles = work / "qa-migration-v4-profiles"
    full, empty = (profiles / f"cozy-r20-{slug}.json" for slug in ("chest", "empty"))
    expected_stock = {"Egg": 999, "Berry_Tart": 4, "Moon_Preserve": 21}
    generated = {}
    details = {}
    for stage, count_min in (("write", 25), ("read", 5)):
        flag = "--test-save-migration-v4" + ("-read" if stage == "read" else "")
        output, elapsed = run_logged([str(executable), flag], work, work / f"{stage}.log", timeout)
        count = len(PASS_LINE.findall(output))
        if count < count_min or not PASS_MARKER.search(output):
            raise QAFailure(f"V4 migration {stage} skipped independent persistence or named-profile checks")
        details[f"{stage}_reported_passes"] = count
        details[f"{stage}_seconds"] = round(elapsed, 3)
        if (not profiles.is_dir() or profiles.resolve() != profiles or
            {p.name for p in profiles.iterdir()} != {full.name, empty.name} or
            any(not p.is_file() or p.is_symlink() for p in (primary, backup, full, empty))):
            raise QAFailure("Named test chests left the injected directory or created unintended files")
        observed = {p: p.read_bytes() for p in (primary, backup, full, empty)}
        if not generated:
            generated = observed
        elif generated != observed:
            raise QAFailure("Reloading V6 and named test profiles modified previously written bytes")
    if {p.name for p in work.iterdir()} != {primary.name, backup.name, profiles.name, "write.log", "read.log"}:
        raise QAFailure("V4 migration created an unexpected primary or profile directory")
    if generated[backup] != fixture:
        raise QAFailure("First explicit V6 save did not keep exact V4 bytes in its backup")
    result = json.loads(generated[primary])
    farm = result.get("farm", {})
    expected = dict(earlier, inv=dict(earlier["inv"], Egg=999))
    stash = verify_stash(farm, expected_stock)
    if (result.get("version") != 6 or farm.get("market_supply_day") != 0 or
            {k: v for k, v in farm.items() if k not in {"stash", "market_supply_day"}} != expected):
        raise QAFailure("V6 upgrade failed to preserve all earlier fields apart from the selected QA bag fill")
    full_profile, empty_profile = (json.loads(generated[p]) for p in (full, empty))
    if full_profile.get("version") != 6 or empty_profile.get("version") != 6 or full_profile.get("farm") != farm:
        raise QAFailure("Profile-bound chest must reopen with its own V6 farm payload")
    empty_stash = verify_stash(empty_profile.get("farm", {}), {})
    if stash == empty_stash:
        raise QAFailure("Named profile chest contents were not distinct")
    return dict(details, target_schema=6, v4_backup_byte_identical=True, v4_fixture_sha256=CANONICAL_V4_SHA,
                v4_backup_sha256=hashlib.sha256(generated[backup]).hexdigest(),
                v6_sha256=hashlib.sha256(generated[primary]).hexdigest(), order_claim_day=3,
                verified_independent_max_stacks={"bag_eggs": 999, "chest_eggs": 999},
                named_profile_chests_isolated=True,
                named_full_profile_stash=expected_stock, named_empty_profile_stash_count=0,
                earlier_other_fields_preserved=True, fresh_process_reload=True)


def chest_replay_case(executable: Path, work: Path, timeout: float) -> dict:
    output, elapsed = run_logged([str(executable), "--test-farm-chest"], work, work / "runtime.log", timeout)
    needed = ("Town cannot open", "B beside farmhouse opens exact transfer preview", "opening does not transfer stock",
              "Q selects up to five", "Enter deposits five", "max preview full withdrawal",
              "withdrawal restores nine bag units", "Tab changes category", "closing does not autosave")
    count = len(PASS_LINE.findall(output))
    if (count < 9 or not PASS_MARKER.search(output) or any(item not in output for item in needed) or
        {p.name for p in work.iterdir()} != {"runtime.log"}):
        raise QAFailure("Chest replay skipped a close, explicit transfer, preview isolation or category check")
    return {"reported_passes": count, "elapsed_seconds": round(elapsed, 3), "native_input_replay": True,
            "opening_read_only": True, "explicit_five_and_max": True, "save_files_created": 0,
            "preferences_created": 0}


FOCUS_FARM_LOG_MARKERS = (
    "original inclusive gate radius", "bed and workshop only where E", "both overlapping plots",
    "E plot reach instead of tighter pointer", "until capacity unlocks", "matches E's locked-pen",
    "excludes the B-only chest",
)
FOCUS_TOWN_LOG_MARKERS = (
    "never lists Town positions while in Farm", "inclusive 85-pixel gate radius", "all five real stall indices",
    "exact strict normal talk reach", "moving NPC's current point", "preview never walks, opens dialogue",
)
FOCUS_LABEL_LOG_MARKERS = (
    "Farm gate's actual destination", "reverses the gate destination", "distinguish the Farmhouse bed",
    "one-based indices and rejects locked land", "true crop and upper plot index", "two actual roaming neighbors",
    "malformed crop data and absent game state",
)
FOCUS_TRANSIENT_LOG_MARKERS = (
    "represented in Session", "valid save bytes and two overlapping focus targets",
    "opening focus on the first plot changes no V5 bytes", "between the two reachable plots",
    "selecting a different target changes no V5 bytes", "closing focus changes no V5 bytes",
    "opens valid progress without focus selection", "real chest, bag and claim data round-trip",
    "rejects injected focus fields",
)


def focus_replay_case(executable: Path, work: Path, timeout: float) -> dict:
    output, elapsed = run_logged([str(executable), "--test-focus-assist"], work, work / "runtime.log", timeout)
    required = ("nearest in-reach plot, stable tie", "performs no farm action", "cycles to second",
                "cancels without interacting", "confirmed target alone", "even with Shift held",
                "exactly one seed moved", "selection never saves")
    count = len(PASS_LINE.findall(output))
    if (count < 7 or not PASS_MARKER.search(output) or any(item not in output for item in required) or
        {p.name for p in work.iterdir()} != {"runtime.log"}):
        raise QAFailure("Focus replay did not verify side-effect-free selection and one exact confirmed action")
    return {"reported_passes": count, "elapsed_seconds": round(elapsed, 3), "native_input_replay": True,
            "exactly_one_seed_committed_with_shift": True, "preview_and_cancel_no_action": True,
            "save_files_created": 0, "preferences_created": 0}


def focus_visual_case(executable: Path, work: Path, expected: tuple[int, int], timeout: float,
                      *, strict_single_cue: bool = False) -> dict:
    w, h = expected
    output, elapsed = run_logged([str(executable), "--qa-focus-assist", f"--width={w}", f"--height={h}"],
                                 work, work / "runtime.log", timeout)
    verify_viewports(output, expected, len(FOCUS_IMAGES))
    if {p.name for p in work.iterdir()} != {"runtime.log", *FOCUS_IMAGES}:
        raise QAFailure("Focus preview created unexpected local data")
    images = {name: inspect_png(work / name, expected) for name in FOCUS_IMAGES}
    if len({i.pixel_sha256 for i in images.values()}) != len(FOCUS_IMAGES):
        raise QAFailure("Selecting both targets and cancelling must yield three distinct frames")
    detail = {}
    centers = []
    for label, image_name in zip(("first", "next"), FOCUS_IMAGES[:2]):
        changed, ratio, bounds = scene_pixel_delta(work / image_name, work / FOCUS_IMAGES[2], expected, h - 220)
        if changed < 24 or ratio > .035:
            raise QAFailure(f"{label} marker not visible or entire scene changed: {changed} pixels above the Focus card")
        centers.append((bounds[0] + bounds[2]) / 2)
        detail[label] = {"world_marker_changed_px": changed, "world_marker_bounds": bounds}
    gap = centers[1] - centers[0]
    cue_method = "same-world cancelled DOM-free RGB delta"
    if strict_single_cue:
        after, before, _ = focus_palette_delta(work / FOCUS_IMAGES[1], work / FOCUS_IMAGES[0], expected)
        if min(len(after), len(before)) < 16:
            raise QAFailure("Focused gold selection itself did not change at both target positions")
        gap = cluster_center(after)[0] - cluster_center(before)[0]
        cue_method = "new gold on direct first/next world cue comparison"
    if gap < 22:
        raise QAFailure(f"The world marker did not move to the next distinct plot, x shift {gap:g}px")
    return {"elapsed_seconds": round(elapsed, 3), "cancel_control_is_same_world": True,
            "marker_horizontal_shift_px": gap, "marker_delta_vs_cancelled": detail, "marker_measurement": cue_method,
            "images": {k: asdict(v) for k, v in images.items()}}


VIEW_GUARD_LOG_MARKERS = (
    "exact unpadded world corners", "overview maps the whole world", "two-pixel extent",
    "rectangles covering the viewport", "exact tangency at all four camera edges",
    "margin is inclusive on all four edges", "strictly outside the two-pixel margin",
    "diagonal tangency", "tiny and nonpositive render dimensions", "nonfinite render dimensions",
    "declared zoom limits are inclusive", "even slight rotation", "nonfinite rotation", "nonfinite offset",
    "nonfinite target", "outside the supported range", "derived corners beyond the safe world range",
    "precision-collapsed inverse viewport", "invalid or reversed rectangle bounds", "malformed marked-valid viewport",
)
VIEW_FARM_LOG_MARKERS = (
    "retains a fully visible center", "deepest lower shadow overhang", "narrow rare sunflower fringe",
    "skips cells completely outside", "whole-field and invalid-view fallback", "adjacent offscreen cells at photo zoom",
)
VIEW_TOWN_LOG_MARKERS = (
    "preserves wide signs and shadow edges", "bubbles and nameplates beyond the body",
    "offscreen stall never hides a merchant", "invalid Town viewport fails open",
)


VIEW_QUEST_LOG_MARKERS = (
    "without changing the selected NPC", "quest badge can be visible", "active pin or accepted delivery readiness",
    "interaction target remain camera independent", "quest and guide bytes and resources unchanged",
    "offscreen Farm gate still resolves", "same pin resolves to the Town Market",
)


def scenery_pixel_parity(executable: Path, work: Path, expected: tuple[int, int], timeout: float) -> dict:
    w, h = expected
    output, elapsed = run_logged([str(executable), "--test-scenery-view", f"--width={w}", f"--height={h}"],
                                 work, work / "runtime.log", timeout)
    verify_viewports(output, expected, 6)
    required = ("Farm plot and perimeter culling is pixel exact", "Town stalls, actors and festival are pixel exact",
                "High contrast night culling is pixel exact", "render output never opens gameplay progress")
    passes = len(PASS_LINE.findall(output))
    names = {f"qa-view-{scene}-{mode}.png" for scene in VIEW_PARITY_SCENES for mode in ("full", "cull")}
    if (passes < 4 or not PASS_MARKER.search(output) or any(item not in output for item in required) or
        {p.name for p in work.iterdir()} != {"runtime.log", *names}):
        raise QAFailure("Native scenery parity did not verify all three exact comparisons without progress artifacts")
    images = {}
    exact = {}
    for scene in VIEW_PARITY_SCENES:
        a, b = (f"qa-view-{scene}-{mode}.png" for mode in ("full", "cull"))
        x, y = (inspect_png(work / name, expected) for name in (a, b))
        if x.pixel_sha256 != y.pixel_sha256:
            raise QAFailure(f"Independent decoded-pixel parity failed for {scene}: {x.pixel_sha256} vs {y.pixel_sha256}")
        images.update({a: asdict(x), b: asdict(y)})
        exact[scene] = x.pixel_sha256
    if len(set(exact.values())) != len(VIEW_PARITY_SCENES):
        raise QAFailure("At least two supposedly different scenery fixtures produced the same image")
    return {"reported_passes": passes, "elapsed_seconds": round(elapsed, 3), "native_encoded_png_comparisons": 3,
            "same_decoded_pixels_per_pair": True, "independently_redecoded_pixels_per_pair": w * h,
            "save_files_created": 0, "preferences_created": 0, "pair_pixel_sha256": exact, "images": images}


CARE_STATUS_LOG_MARKERS = (
    "never counts empty or invalid species", "current pen capacity and its unlock requirement",
    "earliest real ration", "forecast carries unfinished work to dawn", "never forecasts a night completion",
    "fully paid legacy residue from genuinely hungry", "legacy ration settles on daylight tick",
    "never gives hungry animal a free ration",
)
CARE_TRADE_LOG_MARKERS = (
    "in-bag Duck choices in actual automatic order", "never suggests Duck/Bee alternatives as Cow feed",
    "excludes suitable crops stored only in the chest", "rare-crop compatibility by species",
    "requires fertilizer room even with an empty product stack", "previews do not collect or modify game state",
    "blocks when only the product stack is full", "one legal collection from a blocked paired batch",
    "single paired collection, not a batch", "captions remain short at full bag counts",
)
CARE_GUIDE_LOG_MARKERS = (
    "real north row and west-to-east pen order", "Apiary east of the Workshop",
    "care directions reject missing or unknown species", "footer does not imply feeding or collection",
)
CARE_TRANSIENT_LOG_MARKERS = (
    "choice exists only in Session", "valid V5 snapshot before browsing", "ready, working and hungry groups directly",
    "opening animal care writes no panel", "browse wraps backward", "browse wraps forward",
    "reads that species' distinct ration", "five-species care controls leaves exact V5 bytes unchanged",
    "closing animal care also leaves exact V5 bytes unchanged", "opens without any saved care panel",
    "summary derives from exact restored animals", "instead of reusing a serialized summary",
    "rejects forged care choice, panel, and forecast",
)


def animal_care_replay(executable: Path, work: Path, timeout: float) -> dict:
    output, elapsed = run_logged([str(executable), "--test-animal-care"], work, work / "runtime.log", timeout)
    required = ("Y opens read-only animal care", "two chicken statuses are kept independent",
                "paid work continuing after dawn", "selection makes no feeding or collection",
                "leaves time and coins fixed", "close returns to world with no file")
    count = len(PASS_LINE.findall(output))
    if (count < 6 or not PASS_MARKER.search(output) or any(item not in output for item in required) or
        {p.name for p in work.iterdir()} != {"runtime.log"}):
        raise QAFailure("Animal Care UI did not verify species/job states, simulation freeze and read-only exit")
    return {"reported_passes": count, "elapsed_seconds": round(elapsed, 3), "native_input_replay": True,
            "no_feed_or_collection": True, "clock_and_coins_unchanged": True, "save_files_created": 0,
            "preferences_created": 0}


def locale_settings_replay(executable: Path, work: Path, timeout: float) -> dict:
    output, elapsed = run_logged([str(executable), "--test-locale-settings"], work, work / "runtime.log", timeout)
    minimum = ("English by default", "loads intact with default English", "records raw bytes and never upgrades on read",
               "explicit no-op keeps the exact legacy", "changed language explicitly upgrades options to V3",
               "roundtrip preserves Vietnamese and all legacy UI options and hotbar slots", "exact V5 progress bytes unchanged",
               "does not inject the language", "reload preserves the current independently selected language",
               "fails to defaults and blocks overwrite of original bytes")
    count = len(PASS_LINE.findall(output))
    path = work / "qa-ui-locale.json"
    if (count < 20 or not PASS_MARKER.search(output) or any(item not in output for item in minimum) or
        output.count("V3 language setting must be a JSON boolean") < 4 or
        {p.name for p in work.iterdir()} != {"runtime.log", path.name}):
        raise QAFailure("Locale settings did not verify safe V2 open/no-op, V3 transition, V5 isolation and malformed protection")
    raw = path.read_bytes()
    settings = json.loads(raw)
    pref = settings.get("preferences", {})
    value = pref.get("vietnamese_ui")
    if (settings.get("version") != 3 or type(value) is not int or value != 1 or
        pref.get("bar_layout") != [0, 2, 1, 3, 4, 14, 5, 6, 7] or pref.get("bar_custom") is not True or
        pref.get("reduced_motion") is not True or pref.get("diagnostics") is not True):
        raise QAFailure("Malformed options guard did not leave the exact intended shape and unchanged legacy choices")
    return {"reported_passes": count, "elapsed_seconds": round(elapsed, 3), "options_schema": 3,
            "source_v2_noop_preserved": True, "invalid_v3_locale_retained": True,
            "invalid_fixture_sha256": hashlib.sha256(raw).hexdigest(), "legacy_hotbar_preserved": True,
            "progress_v5_bytes_unchanged": True, "save_files_created": 0}


def localized_ui_replay(executable: Path, work: Path, timeout: float) -> dict:
    start_diagnostic_fixture(work, "localized-ui")
    output, elapsed = run_logged([str(executable), "--test-localized-ui", "--width=960", "--height=600"],
                                 work, work / "runtime.log", timeout)
    required = ("English remains the default", "language is distinct from the save row",
                "applies immediately without saving", "preview creates no settings file",
                "explicit Save Options writes independent preferences", "fresh session loads language",
                "previews English without rewriting", "saved Vietnamese preference stays")
    count = len(PASS_LINE.findall(output))
    settings_path = work / "cozy-options.json"
    if count < 8 or not PASS_MARKER.search(output) or any(item not in output for item in required):
        raise QAFailure("Language switch did not prove default/preview/explicit save and fresh language-only reload")
    check_diagnostic_fixture(work, "localized-ui", {"runtime.log", settings_path.name})
    try:
        settings, raw = load_json_bound(settings_path, limit=128 * 1024)
    except ValueError as exc:
        raise QAFailure(str(exc)) from exc
    if settings != {"version": 3, "preferences": {
        "reduced_motion": False, "overview": False, "high_contrast": False, "diagnostics": False,
        "bar_custom": False, "bar_layout": [0] * 9, "vietnamese_ui": True,
    }} or settings.get("preferences", {}).get("vietnamese_ui") is not True:
        raise QAFailure("Explicit change did not leave exactly V3 Vietnamese=true and all default nonlanguage options")
    return {"reported_passes": count, "elapsed_seconds": round(elapsed, 3), "native_input_replay": True,
            "options_version": 3, "saved_vietnamese": True, "settings_sha256": hashlib.sha256(raw).hexdigest(),
            "settings_files_created": 1, "save_files_created": 0, "unsaved_english_preview_preserved_file": True,
            "synthetic_fixture_marker": True}


PRACTICE_FARM_LOG_MARKERS = (
    "starts isolated with a real empty plot", "can plant or select adjacent harvest", "uses normal planting",
    "earns exactly one wheat", "restarts without carrying prior progress",
)
PRACTICE_MARKET_LOG_MARKERS = (
    "real Market in interaction reach", "never pretends to have loaded a save",
    "normal live Market quote", "real batch rules with exact payment", "always creates a fresh independent encounter",
)
PRACTICE_REST_LOG_MARKERS = (
    "starts beside the farmhouse at a fixed dusk", "one ripe wheat crop triggers",
    "opens review and leaves day and clock unchanged", "cancelled practice review keeps the crop",
    "advances exactly one morning, preserving the crop",
)
PRACTICE_SAFETY_FIXTURES = {
    "cozy-save.json": b"COZY FARM PRACTICE QA PRIMARY SENTINEL\n",
    "cozy-save.json.bak": b"COZY FARM PRACTICE QA BACKUP SENTINEL\n",
    "cozy-options.json": b"COZY FARM PRACTICE QA PREFS SENTINEL\n",
}


def practice_case(executable: Path, work: Path, name: str, timeout: float) -> dict:
    log = work / "runtime.log"
    if name == "practice-reject-profile":
        options = ("--practice", "--profile=garden")
        output, elapsed = run_logged([str(executable), *options], work, log, timeout, 2, check_runtime_logs=False)
        if ("--practice cannot use --profile" not in output or re.search(r"initializ(?:ed|ing) raylib", output, re.I)
            or {p.name for p in work.iterdir()} != {log.name}):
            raise QAFailure("Practice/profile combination didn't fail before drawing or file creation")
        return {"expected_exit_code": 2, "actual_exit_code": 2, "window_not_initialized": True,
                "no_game_files_created": True, "elapsed_seconds": round(elapsed, 3)}
    if name == "practice-safety":
        for target, raw in PRACTICE_SAFETY_FIXTURES.items():
            (work / target).write_bytes(raw)
        output, elapsed = run_logged([str(executable), "--test-practice-safety"], work, log, timeout)
        must_repeat = ("each practice lesson begins in demo", "F5 blocks progress write", "F6 blocks progress export",
                       "F8 blocks backup access", "F9 blocks progress load", "exit does not save",
                       "loading preferences is skipped in practice", "preference Save action remains disabled",
                       "switch is available for this visit without persisting")
        labels = PASS_LINE.findall(output)
        count = len(labels)
        occurrences = [sum(marker in label for label in labels) for marker in must_repeat]
        lessons_checked = occurrences[0]
        if (count < 59 or not PASS_MARKER.search(output) or lessons_checked != 5 or
            any(hits != lessons_checked for hits in occurrences) or
            "switching lessons drops previous profile, progress/settings tokens" not in output or
            {p.name for p in work.iterdir()} != {log.name, *PRACTICE_SAFETY_FIXTURES} or
            any((work / f).read_bytes() != b for f, b in PRACTICE_SAFETY_FIXTURES.items())):
            raise QAFailure("Five practice modes did not guard all actions and preserve exact synthetic progress/backup/options")
        return {"reported_passes": count, "elapsed_seconds": round(elapsed, 3), "lessons_checked": lessons_checked,
                "fixture_bytes_unchanged": True, "save_files_created": 0, "preferences_created": 0,
                "fixture_sha256": {p: hashlib.sha256(z).hexdigest() for p, z in PRACTICE_SAFETY_FIXTURES.items()}}
    output, elapsed = run_logged([str(executable), "--test-practice", "--width=960", "--height=600"], work, log, timeout)
    required = ("P opens the separate practice board", "first Enter previews and does not start",
                "fresh confirmation starts Field and gives the keyboard task",
                "second deliberate confirmation resets only dummy coins", "mouse Start loads the real Market",
                "F5/F9 and visit preferences make no progress/preferences files",
                "Rest starts after dusk", "Care begins with real ready product",
                "focus loss drops the captured pointer and preview", "normal play does not start or reset")
    count = len(PASS_LINE.findall(output))
    if (count < 31 or not PASS_MARKER.search(output) or any(item not in output for item in required) or
        {p.name for p in work.iterdir()} != {log.name}):
        raise QAFailure("Practice native replay did not verify four isolated lessons and safe return to normal play")
    return {"reported_passes": count, "elapsed_seconds": round(elapsed, 3), "native_input_replay": True,
            "all_lesson_transitions": True, "normal_play_untouched": True, "save_files_created": 0,
            "preferences_created": 0}


CONTROLS_FARM_MARKERS = (
    "fixed columns with ASCII", "document live local and batch input", "chest and compost proximity",
    "farm control labels show the live controller shortcuts into Calendar and Pantry",
)
CONTROLS_TOWN_MARKERS = (
    "Town control rows fit", "opening an in-range target from confirming a trade row",
    "real Shift/RT trade cap", "scope quote and filter controls to Market",
    "confirmed Market deliveries and the read-only festival board", "preserves explicit preference saving",
)
CONTROLS_NAV_MARKERS = (
    "hold-to-sprint controls", "selecting a pin in its normal view", "requires an active pin to draw",
    "focus guide names entry, cycling and cancellation", "Practice board retain separate shortcuts",
)
CONTROLS_SAVE_MARKERS = (
    "save reference action names and keyboard labels are unique", "explicit options save from demo-only changes",
    "snapshot is separate and recovery only confirms if offered", "reload warns about unsaved progress and demo refusal",
    "profile summary is read-only and does not switch profiles", "save health is read-only and does not inspect files in demo",
)


def controls_reference_replay(executable: Path, work: Path, timeout: float) -> dict:
    output, elapsed = run_logged([str(executable), "--test-controls-reference", "--width=960", "--height=600"],
                                 work, work / "runtime.log", timeout)
    required = ("F opens read-only controls reference", "Right selects Farm controls", "Tab selects Town controls",
                "Save & options has a distinct category", "blocks Enter and actual save/reload/export shortcuts",
                "does not advance or change farm", "Escape closes reference directly to world")
    count = len(PASS_LINE.findall(output))
    if (count < 7 or not PASS_MARKER.search(output) or any(item not in output for item in required) or
        {p.name for p in work.iterdir()} != {"runtime.log"}):
        raise QAFailure("Controls directory did not verify all categories, read-only save keys and safe close")
    return {"reported_passes": count, "elapsed_seconds": round(elapsed, 3),
            "native_input_replay": True, "scenario_changes": 0, "save_shortcuts_blocked": True,
            "save_files_created": 0, "preferences_created": 0}


def write_lease_case(executable: Path, work: Path, timeout: float) -> dict:
    if sys.platform != "win32":
        raise QAFailure("R27 portable Windows package requires a real Win32 sibling contention test")
    primary = work / "qa-lease-primary.json"
    backup = primary.with_name(primary.name + ".bak")
    prefs = work / "qa-lease-options.json"
    release = work / "qa-write-lease.release"
    holder_log = work / "holder.log"
    raw_release = b"COZY FARM ISOLATED MUTEX RELEASE\n"
    counts = {}
    seconds = {}

    def probe(label: str, need: int, phrases: tuple[str, ...], max_wait: float = timeout) -> None:
        output, elapsed = run_logged([str(executable), f"--test-write-lease-{label}"],
                                     work, work / f"{label}.log", max_wait)
        hits = len(PASS_LINE.findall(output))
        if hits < need or not PASS_MARKER.search(output) or any(item not in output for item in phrases):
            raise QAFailure(f"Save write lease stage {label} did not verify its expected assertions")
        counts[label], seconds[label] = hits, round(elapsed, 3)

    probe("prepare", 3, ("fixtures start empty", "first noncontended progress write works",
                         "first noncontended options write works"))
    expected_files = {primary.name, prefs.name, "prepare.log"}
    if {p.name for p in work.iterdir()} != expected_files or primary.is_symlink() or prefs.is_symlink():
        raise QAFailure("Preparing the mutex test created unrequested files")
    old_primary = primary.read_bytes()
    old_prefs = prefs.read_bytes()
    prior_progress = json.loads(old_primary)
    prior_options = json.loads(old_prefs)
    if (prior_progress.get("version") != 6 or prior_progress.get("farm", {}).get("coins") != 37 or
        prior_options.get("version") != 3 or prior_options.get("preferences", {}).get("vietnamese_ui") is not True):
        raise QAFailure("Unexpected identity for synthetic shared progress/options fixtures")

    start = time.perf_counter()
    with holder_log.open("wb", buffering=0) as redirected:
        with tracked_child([str(executable), "--test-write-lease-hold"], cwd=work,
                           stdout=redirected, stderr=subprocess.STDOUT) as holder:
            try:
                while time.perf_counter() - start < min(6.0, timeout):
                    log_text = holder_log.read_text(encoding="utf-8", errors="replace")
                    if "QA_WRITE_LEASE_HELD" in log_text and holder.poll() is None:
                        break
                    if holder.poll() is not None:
                        raise QAFailure(f"Distinct holder exited early (code {holder.returncode}); inspect holder.log")
                    time.sleep(.025)
                else:
                    raise QAFailure("Native sibling never announced a live held mutex within the bounded startup window")
                seconds["ready"] = round(time.perf_counter() - start, 3)
                if release.exists() or holder.poll() is not None:
                    raise QAFailure("Mutex holder was not still alive at contention time")
                probe("busy", 8, ("existing progress can still be read", "simultaneous guarded writer refuses",
                                  "public direct writer cannot bypass", "recovery cannot bypass lease",
                                  "option writer shares", "preserves exact bytes and creates no backup"),
                      min(4.0, timeout))
                if (holder.poll() is not None or time.perf_counter() - start >= 9 or release.exists() or
                    {p.name for p in work.iterdir()} != expected_files | {holder_log.name, "busy.log"} or
                    primary.read_bytes() != old_primary or prefs.read_bytes() != old_prefs or backup.exists()):
                    raise QAFailure("Busy result did not happen while one live sibling held the lease or mutated fixtures")
                holder_distinct = holder.pid != os.getpid()
                if not holder_distinct:
                    raise QAFailure("Expected real OS sibling for the lock holder")
            finally:
                if holder.poll() is None:
                    release.write_bytes(raw_release)
                    try:
                        holder.wait(timeout=min(4.0, timeout))
                    except subprocess.TimeoutExpired as exc:
                        raise QAFailure("Holder did not release promptly after its dedicated marker") from exc
            status = holder.returncode
        holder_text = holder_log.read_text(encoding="utf-8", errors="replace")
    ensure_clean_log(holder_text)
    counts["hold"] = len(PASS_LINE.findall(holder_text))
    seconds["holder_total"] = round(time.perf_counter() - start, 3)
    if status != 0 or counts["hold"] < 2 or not PASS_MARKER.search(holder_text) or release.read_bytes() != raw_release:
        raise QAFailure("Sibling release and log did not confirm a clean native exit")

    probe("after", 6, ("fresh writer can acquire released lease", "old observer is still rejected",
                       "fresh write keeps exact previous backup", "options can update after release"))
    if {p.name for p in work.iterdir()} != expected_files | {backup.name, release.name, holder_log.name, "busy.log", "after.log"}:
        raise QAFailure("Unexpected write artifacts after releasing mutex")
    got = json.loads(primary.read_bytes())
    changed = json.loads(prefs.read_bytes())
    expect_progress = dict(prior_progress, farm=dict(prior_progress["farm"], coins=81))
    expect_prefs = dict(prior_options, preferences=dict(prior_options["preferences"], overview=True))
    if got != expect_progress or changed != expect_prefs or backup.read_bytes() != old_primary:
        raise QAFailure("Fresh process did not update exactly intended progress/options or preserve the previous .bak bytes")
    return {"reported_passes": sum(counts.values()), "step_checks": counts, "step_seconds": seconds,
            "real_windows_sibling_contention": True, "holder_alive_during_busy": True,
            "busy_preserved_primary_and_preferences": True, "busy_created_backup": False,
            "fresh_write_after_release": True, "stale_observer_protected_after_release": True,
            "prior_backup_byte_identical": True, "old_coins": 37, "fresh_coins": 81,
            "original_primary_sha256": hashlib.sha256(old_primary).hexdigest(),
            "backup_sha256": hashlib.sha256(backup.read_bytes()).hexdigest(),
            "no_gameplay_progress_or_options_path_used": True}


REPLAY_MATRIX_LABELS = {
    "farm/chest and custom seed slot lead to real sowing",
    "farm/calendar gate closes sowing but preserves planted crop",
    "farm/compost and paid animal ration survive dusk",
    "farm/market makes safe batch harvest room and replant replay is exact",
    "town/courier sale quote independent of the active festival",
    "town/market pouch cap remains atomic across stash and bag",
    "town/artisan inputs and paying Prepared outlet agree",
    "town/crossing retargets the moving NPC without an economic action",
    "guide/read-only views preserve the exact expiring order and artisan hold",
    "guide/live gate reroutes the pin but memory save retains only farm progress",
    "guide/focus and roadmap retain their distinct plots without harvesting",
    "guide/demo sleep review and morning preserve crop while save stays disabled",
    "save/order-and-chest-commit-roundtrip",
    "save/malformed-and-unknown-reject-atomically",
    "save/options-language-focus-and-session-excluded",
    "save/demo-surfaces-stay-read-only",
    "view/off-center camera hull retains visible plot and canopy fringes",
    "view/studio edge clamp does not reframe or mutate the real walking route",
    "view/localized Busy copy and winter clock fit without a graphics context",
    "view/compact high-contrast profile and input reference fit without changing game state",
}


def validate_replay_matrix(output: str) -> tuple[dict[str, int], list[str]]:
    observed = re.findall(r"^PASS matrix/([^\r\n]+)$", output, re.M)
    if len(observed) != 20 or set(observed) != REPLAY_MATRIX_LABELS:
        missing = sorted(REPLAY_MATRIX_LABELS - set(observed))
        raise QAFailure(f"Replay matrix expected 20 exact unique cases, saw {len(observed)}; missing: {missing}")
    counts = {k: sum(label.startswith(k + "/") for label in observed)
              for k in ("farm", "town", "guide", "save", "view")}
    return counts, observed


def replay_matrix_case(executable: Path, work: Path, timeout: float) -> dict:
    output, elapsed = run_logged([str(executable), "--test-replay-matrix"], work, work / "runtime.log", timeout)
    counts, labels = validate_replay_matrix(output)
    if (len(PASS_LINE.findall(output)) != 20 or not PASS_MARKER.search(output) or
        re.search(r"initializ(?:ed|ing) raylib", output, re.I) or {p.name for p in work.iterdir()} != {"runtime.log"}):
        raise QAFailure("Dedicated replay matrix must be exactly its own 20 headless checks without files")
    return {"reported_passes": 20, "elapsed_seconds": round(elapsed, 3), "headless": True,
            "checks_per_group": counts, "exact_case_labels": labels, "progress_files_created": 0,
            "preference_files_created": 0}


WINDOW_PAUSE_FARM_MARKERS = (
    "holds near-ripe crop and paid ration through 360s away",
    "farm discards stale focus and deliberate resume frames",
    "farm resumes one real step and normal manual collection",
)
WINDOW_PAUSE_TRADE_MARKERS = (
    "real ready and correctly armed Courier order", "cancel the old order confirmation and preserve goods",
    "unfocused F5 never reaches dispatch", "not passed to Courier or F5",
    "first fresh Courier press only arms", "second fresh press alone exchanges the real order",
    "cannot deliver the same order again",
)
WINDOW_PAUSE_GUIDE_MARKERS = (
    "accepted order and a real pinned roadmap crop", "leave guide untouched and invalidate pending F8",
    "same quest bytes, panel and pin",
)
WINDOW_PAUSE_SAVE_MARKERS = (
    "pause regression begins with independent custom options", "holds a valid nontrivial V5 save in memory",
    "lost focus blocks despite a pending resume input", "cancels old backup, delivery and photo confirmations",
    "does not replay the stale resume or a confirmation", "consumes its own frame and the next frame may advance",
    "does not advance time or rewrite the current runtime selection", "byte-identical V5 and original profile",
    "independent options and options token exactly unchanged", "window focus state is Session-only",
    "cannot replay a pause or focus choice", "strict V5 rejects forged pause/focus fields",
    "options still decode from its own unchanged intent", "strict options schema rejects forged pause/focus fields",
)


WINDOW_PAUSE_LAYOUT_MARKERS = (
    "window-pause/layout box and action button fit compact, odd and standard viewports",
    "window-pause/layout accented title, actual body and both action lines fit their slots",
    "window-pause/layout title, body and inverse action copy have readable contrast",
)


def window_pause_rules(executable: Path, work: Path, timeout: float) -> dict:
    output, elapsed = run_logged([str(executable), "--test-window-pause"], work, work / "runtime.log", timeout)
    required = ("normal focus allows live play", "focus loss immediately blocks even with accept input",
                "loss disarms old confirmations", "regaining focus consumes its stale activation",
                "remains paused until deliberate action", "deliberate resume consumes input frame",
                "next focused frame plays", "guard itself cannot run simulation or mutate resources",
                "explicit bypass disables background pause")
    checks = len(PASS_LINE.findall(output))
    guards = [sum(item in output for item in group) for group in
              (required, WINDOW_PAUSE_FARM_MARKERS, WINDOW_PAUSE_TRADE_MARKERS,
               WINDOW_PAUSE_GUIDE_MARKERS, WINDOW_PAUSE_SAVE_MARKERS, WINDOW_PAUSE_LAYOUT_MARKERS)]
    if (checks != 39 or guards != [9, 3, 7, 3, 14, 3] or not PASS_MARKER.search(output)
        or re.search(r"initializ(?:ed|ing) raylib", output, re.I) or {p.name for p in work.iterdir()} != {"runtime.log"}):
        raise QAFailure("Window-pause guards did not verify stale input, explicit Resume and bypass headlessly")
    text, option_time = run_logged([str(executable), "--keep-running-unfocused", "--version"],
                                    work, work / "opt-out-parser.log", timeout)
    if (re.fullmatch(r"Cozy Hollow Farm\s+[0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9.-]+)?\s*", text) is None
        or {p.name for p in work.iterdir()} != {"runtime.log", "opt-out-parser.log"}):
        raise QAFailure("Documented CLI opt-out was not accepted headlessly and without creating files")
    return {"reported_passes": checks, "elapsed_seconds": round(elapsed, 3),
            "guard_groups": dict(zip(("core", "farm", "trade", "guide", "save_and_options", "layout"), guards)),
            "opt_out_parser_seconds": round(option_time, 3), "accepted_opt_out_flag": True,
            "stale_resume_input_consumed": True, "focus_events_simulated": True,
            "save_files_created": 0, "preferences_created": 0}


def window_pause_visual(executable: Path, work: Path, expected: tuple[int, int], timeout: float) -> dict:
    w, h = expected
    output, elapsed = run_logged([str(executable), "--qa-window-pause", f"--width={w}", f"--height={h}"],
                                 work, work / "runtime.log", timeout)
    verify_viewports(output, expected, len(WINDOW_PAUSE_IMAGES))
    if {p.name for p in work.iterdir()} != {"runtime.log", *WINDOW_PAUSE_IMAGES}:
        raise QAFailure("Pure simulated focus capture produced unexpected files")
    images = {name: inspect_png(work / name, expected) for name in WINDOW_PAUSE_IMAGES}
    away, ready, resumed = (images[k] for k in WINDOW_PAUSE_IMAGES)
    if (len({i.pixel_sha256 for i in images.values()}) != len(WINDOW_PAUSE_IMAGES) or
        min(away.central_cream_percent, ready.central_cream_percent) < 18 or
        min(away.central_median_luminance, ready.central_median_luminance) < 195 or
        resumed.central_cream_percent >= 18):
        raise QAFailure("Pause panel stages were not distinctly present away/ready and absent after resume")
    changed, ratio, bounds = scene_pixel_delta(work / WINDOW_PAUSE_IMAGES[0], work / WINDOW_PAUSE_IMAGES[1], expected)
    if (changed < 12 or ratio > .025 or
        not (w // 2 - 266 <= bounds[0] <= bounds[2] <= w // 2 + 266 and
             h // 2 + 18 <= bounds[1] <= bounds[3] <= h // 2 + 82)):
        raise QAFailure(f"Away and ready should only differ in the resume instruction, got {changed} pixels {bounds}")
    return {"elapsed_seconds": round(elapsed, 3), "focus_events_simulated": True,
            "away_to_ready_instruction_pixels": changed, "away_to_ready_rgb_bounds": bounds,
            "resume_overlay_removed": True, "images": {k: asdict(v) for k, v in images.items()}}


PRECISION_FARM_MARKERS = (
    "follows chosen overlapping plot, not nearest", "checks harvest capacity and locked plot",
    "actual sleep review gate read-only", "stays ASCII-short and leaves Town",
    "distinguishes exact level, season and bag gates", "starter rescue and fertilizer without",
    "actual diet, unlock and selected feed", "paired output capacity without collecting",
)
PRECISION_TOWN_MARKERS = (
    "previews the real Market panel and Farm gate", "all exact stalls and NPCs in compact ASCII",
    "refuses invalid or irrelevant target IDs", "never opens a panel, moves, trades or claims",
)
PRECISION_STATE_MARKERS = (
    "overlapping plots, a route, and valid V5 state", "no focus command leaves runtime navigation",
    "ignored while Focus Assist is closed", "normal opening selects the first reachable plot",
    "Previous wraps to the last reachable plot", "Next wraps to the first reachable plot",
    "Close removes only focus selection",
)
PRECISION_STALE_MARKERS = (
    "stale-use fixture first selects an actually reachable plot",
    "rules out selected target, while any alternative could plant",
    "stale or missing selection closes safely without a fallback action",
)
PRECISION_GUIDE_MARKERS = (
    "focus help names clickable Use", "precision Use acts once on the chosen plot",
    "stale precision Use neither falls back to a nearer plot",
)


def focus_precision_world_rows(height: int) -> int:
    # Match hud_bottom_top -> hud_action_strip -> focus_art_rect.
    # The card itself shares the cue's exact gold, so exclude its earliest row.
    toolbar_inset = 98 if height < 680 else 112
    return max(0, height - toolbar_inset - 43 - 88)


def focus_palette_delta(active: Path, plain: Path, expected: tuple[int, int]) -> tuple[list, list, list]:
    """Track one explicit gold cue and restoration of the former ordinary marker in the same viewport."""
    w, h, a_stride, a = read_png_file(active, expected)
    _, _, b_stride, b = read_png_file(plain, expected)
    if a_stride != b_stride:
        raise QAFailure("Precision cue image pair has differing pixel formats")
    scan = w * a_stride
    ap, bp = bytearray(scan), bytearray(scan)
    introduced, removed, ordinary_lost = [], [], []
    for y in range(focus_precision_world_rows(h)):
        at = y * (scan + 1)
        ax = bytearray(a[at + 1:at + 1 + scan])
        bx = bytearray(b[at + 1:at + 1 + scan])
        unfilter(a[at], ax, ap, a_stride)
        unfilter(b[at], bx, bp, b_stride)
        ap, bp = ax, bx
        if ax == bx:
            continue
        for i in range(0, scan, a_stride):
            pixel, old = ax[i:i + 3], bx[i:i + 3]
            if pixel == old:
                continue
            point = (i // a_stride, y)
            if pixel == FOCUS_GOLD:
                introduced.append(point)
            if old == FOCUS_GOLD:
                removed.append(point)
            new_luma, old_luma = (sum(weight * value for weight, value in zip((54, 183, 19), sample))
                                   for sample in (pixel, old))
            if old_luma - new_luma >= (18 * 256):
                ordinary_lost.append(point)
    return introduced, removed, ordinary_lost


def cluster_center(points: list[tuple[int, int]]) -> tuple[float, float]:
    return sum(p[0] for p in points) / len(points), sum(p[1] for p in points) / len(points)


def focus_precision_visual(executable: Path, work: Path, expected: tuple[int, int], timeout: float) -> dict:
    w, h = expected
    output, elapsed = run_logged([str(executable), "--qa-focus-precision", f"--width={w}", f"--height={h}"],
                                 work, work / "runtime.log", timeout)
    verify_viewports(output, expected, len(FOCUS_PRECISION_IMAGES))
    if {p.name for p in work.iterdir()} != {"runtime.log", *FOCUS_PRECISION_IMAGES}:
        raise QAFailure("Focus precision preview created unexpected files")
    images = {name: inspect_png(work / name, expected) for name in FOCUS_PRECISION_IMAGES}
    new, removed, light_lost = focus_palette_delta(*(work / k for k in FOCUS_PRECISION_IMAGES[:2]), expected)
    if len(new) < 16 or len({i.pixel_sha256 for i in images.values()}) != len(FOCUS_PRECISION_IMAGES):
        raise QAFailure("The selected Focus plot did not gain an actual gold cue")
    cue_x, cue_y = cluster_center(new)
    # The fixed two-plot fixture is separated by 56/67 pixels. Check suppressed old nearest marker to its west,
    # outside the selected cue's bounding region, and require no newly added gold over the old target.
    left_min, left_max = cue_x - 115, cue_x - 28
    def left(points):
        return [p for p in points if left_min <= p[0] <= left_max and abs(p[1] - cue_y) <= 43]
    left_lost, left_new, old_gold = left(light_lost), left(new), left(removed)
    if (len(left_lost) < 12 or len(old_gold) < 30 or len(left_new) > max(2, int(.03 * len(new))) or
        max(p[0] for p in new) - min(p[0] for p in new) > 80):
        raise QAFailure(f"Expected a single selected cue and restoration of previous left marker when off: "
                        f"{len(new)} new gold, {len(old_gold)} removed left gold, "
                        f"{len(left_lost)} removed ordinary bright pixels, {len(left_new)} extra left pixels")
    return {"elapsed_seconds": round(elapsed, 3), "single_focus_marker": True, "ordinary_marker_returns_when_off": True,
            "world_scan_rows": focus_precision_world_rows(h),
            "gold_cue_px": len(new), "gold_cue_center": [round(cue_x, 2), round(cue_y, 2)],
            "ordinary_marker_brightness_restored_px": len(left_lost), "extra_left_gold_px": len(left_new),
            "gold_px_restored_off": len(removed), "left_ordinary_gold_restored_off": len(old_gold), "images": {k: asdict(v) for k, v in images.items()}}


def focus_precision_replay(executable: Path, work: Path, timeout: float) -> dict:
    output, elapsed = run_logged([str(executable), "--test-focus-precision", "--width=960", "--height=600"],
                                 work, work / "runtime.log", timeout)
    needed = ("nearest plot", "clicking the world cannot bypass", "click Next changes only selection",
              "click Use acts on only the selected plot", "click Close cancels", "focus controls never save",
              "real E preserves a ripe crop when the matching stack is full",
              "real mouse harvest also preserves a crop at capacity",
              "freeing precisely one place lets E harvest again")
    checks = len(PASS_LINE.findall(output))
    if (checks != 9 or not PASS_MARKER.search(output) or any(item not in output for item in needed)
        or {p.name for p in work.iterdir()} != {"runtime.log"}):
        raise QAFailure("Focus card clicks did not verify next/use/close, world bypass and no progress writes")
    return {"reported_passes": checks, "elapsed_seconds": round(elapsed, 3), "native_input_replay": True,
            "single_exact_action": True, "click_outside_cannot_act": True, "save_files_created": 0,
            "preferences_created": 0}


CONTROLLER_MATRIX_EXPECTED = {
    "farm/LB+B opens nearby chest instead of Pause without transferring",
    "farm/remote LB+B opens neither chest nor Pause and leaves stock intact",
    "farm/LB+A selects the near plot in Focus without planting either plot",
    "farm/plain A plants once after B closes Focus",
    "town/LB+Y opens Courier before Y can open Bag",
    "town/RB+Y opens Care before Y can open Bag",
    "town/LB+RB opens a read-only Festival without changing the hotbar",
    "town/plain Y still opens Bag without a trade",
    "nav/LB+X exclusively toggles the pinned walking line, plain X opens Map",
    "nav/Start opens the Field Guide from Map and B closes without changing the pin or quest",
    "nav/RB+A reopens Demo Practice, B cancels, first A previews, and a fresh A starts",
    "nav/RB+A cannot reset a real profile or open Practice in unflagged Demo",
    "save/rb-b-controls-beats-pause",
    "save/save-tab-a-is-read-only",
    "save/b-closes-controls-not-pause",
    "save/plain-b-pause-a-resume-keeps-progress",
    "view/RB cycles two Studio subjects without changing the equipped tool",
    "view/LB changes preview illumination only, not farm time or stock",
    "view/B closes Studio into the old camera without entering Pause",
    "view/disabled controller ignores bumper chords and plain B",
}


def controller_chord_replay(executable: Path, work: Path, timeout: float) -> dict:
    output, elapsed = run_logged([str(executable), "--test-controller-matrix", "--width=960", "--height=600"],
                                 work, work / "runtime.log", timeout)
    rows = re.findall(r"^PASS pad-matrix/([^\r\n]+)$", output, re.M)
    counts = {k: sum(item.startswith(k + "/") for item in rows) for k in ("farm", "town", "nav", "save", "view")}
    if (len(rows) != 20 or set(rows) != CONTROLLER_MATRIX_EXPECTED or len(PASS_LINE.findall(output)) != 20
        or not PASS_MARKER.search(output) or not re.search(r"initializ(?:ed|ing) raylib", output, re.I) or
        {p.name for p in work.iterdir()} != {"runtime.log"}):
        raise QAFailure(f"Expected 20 named native simulated-controller checks, no saves, settings or screenshots; got {counts}")
    return {"reported_passes": 20, "elapsed_seconds": round(elapsed, 3), "checks_per_group": counts,
            "exact_case_labels": rows, "graphics_initialized": True, "simulated_controller_frames": True,
            "physical_controller_verified": False, "save_files_created": 0, "preferences_created": 0,
            "screenshots_created": 0}


PICKER_SLUG_MARKERS = (
    "starts empty and cannot backspace below zero", "normalizes uppercase and keeps legal dash/digits",
    "rejects path separators, punctuation, whitespace and Unicode", "enforces the actual 24-byte validation limit",
    "backspace removes exactly one byte", "canonical validator for all ASCII",
)
PICKER_CHOICE_MARKERS = (
    "only the explicit Main row or alias to Main", "keeps existing selections in catalogue order",
    "noncanonical input never fall back to Main", "picked from readable, missing or bounded catalogues",
    "unavailable named catalogues still permit Main", "reads but never mutates the catalogue",
)
PICKER_COPY_MARKERS = (
    "distinguishes preview, Main, independent named saves, and Demo",
    "does not offer unsafe names when named storage is protected", "describes exact slug syntax without assuming",
)
PICKER_CATALOG_NAMES = {
    "cozy-zebra.json", "cozy-aa.json", "cozy-farm-19.json", "cozy-main.json",
    "cozy-Upper.json", "cozy-tab.JSON", "older-aa.json", "cozy-aa.json.bak",
    "cozy-aa.snapshot-20270101.json", "cozy-abcdefghijklmnopqrstuvwxy.json",
    "cozy-aa_sync.json", "cozy-.json", "cozy-abcdefghijklmnopqrstuvwx.json",
    "cozy-aa.json.snapshot", "cozy-rose-snapshot-20270101.png",
}


def profile_catalog_case(executable: Path, work: Path, timeout: float) -> dict:
    link_target, link, auxiliary_logs = scoped_qa_directory_link(
        work, "profile-catalog", timeout, link_name="qa-profile-catalog-junction"
    )
    path = work / "qa-profile-catalog-dir"
    blocked = work / "qa-profile-catalog-blocked"
    output, elapsed = run_logged([str(executable), "--test-profile-catalog"], work, work / "runtime.log", timeout)
    count = len(PASS_LINE.findall(output))
    required = ("missing catalog never creates", "ignores backups, snapshots", "exact ascending order",
                "metadata filter excludes file link", "cloud placeholder is discoverable without hydration",
                "existing fixture junction is rejected", "never exceeds its fixed size", "first 32 lexicographic names")
    if (count < 75 or not PASS_MARKER.search(output) or any(phrase not in output for phrase in required) or
        {p.name for p in work.iterdir()} != {path.name, blocked.name, link.name, link_target.name, "runtime.log"} | auxiliary_logs
        or not path.is_dir() or path.resolve() != path or list(link_target.iterdir()) or
        blocked.is_symlink() or blocked.read_bytes() != b"not a directory"):
        raise QAFailure("Name-only catalog did not respect directory boundaries, filtering or limits")
    batch = {f"cozy-batch-{n:02}.json" for n in range(40)}
    fake_dir = path / "cozy-hidden.json"
    if ({p.name for p in path.iterdir()} != PICKER_CATALOG_NAMES | batch | {fake_dir.name} or
        not fake_dir.is_dir() or fake_dir.resolve() != fake_dir or list(fake_dir.iterdir())):
        raise QAFailure("Catalog created an unexpected file, nested directory or alias")
    for name in sorted(PICKER_CATALOG_NAMES | batch):
        f = path / name
        if not f.is_file() or f.is_symlink() or f.read_bytes() != (b"" if name in batch else b"not parsed"):
            raise QAFailure(f"Profile name scan modified its original synthetic file bytes: {name}")
    return {"reported_passes": count, "elapsed_seconds": round(elapsed, 3), "real_windows_junction_rejected": True,
            "mocked_reparse_metadata_checked": True, "max_returned_names": 32, "all_fixture_bytes_preserved": True,
            "progress_files_created": 0, "preferences_created": 0}


def profile_picker_replay(executable: Path, work: Path, timeout: float) -> dict:
    output, elapsed = run_logged([str(executable), "--test-profile-picker", "--width=960", "--height=600"],
                                 work, work / "runtime.log", timeout)
    count = len(PASS_LINE.findall(output))
    needed = ("Main is default", "moving selection does not open", "blank typed input cannot submit",
              "new validated name remains metadata", "Escape exits without opening any farm",
              "creates no progress or options")
    folder = work / "qa-picker-names"
    dummy = folder / "cozy-garden.json"
    if (count != 8 or not PASS_MARKER.search(output) or any(item not in output for item in needed) or
        {p.name for p in work.iterdir()} != {folder.name, "runtime.log"} or folder.resolve() != folder or
        {p.name for p in folder.iterdir()} != {dummy.name} or dummy.is_symlink() or
        dummy.read_bytes() != b"not a save; picker only reads file names"):
        raise QAFailure("Native profile picker must list, type and cancel without opening valid progress or preferences")
    return {"reported_passes": count, "elapsed_seconds": round(elapsed, 3), "native_window_escape_replay": True,
            "invalid_payload_fixture_listed_by_name": True, "fixture_bytes_preserved": True,
            "progress_files_created": 0, "preferences_created": 0}



def exact_read_only_replay(executable: Path, work: Path, flag: str, count: int, needed: tuple[str, ...],
                           timeout: float, *, native: bool = False) -> dict:
    args = ["--width=960", "--height=600"] if native else []
    output, elapsed = run_logged([str(executable), flag, *args], work, work / "runtime.log", timeout)
    opened = bool(re.search(r"(?i)\b(?:initializing|initialized) raylib\b", output))
    lines = len(PASS_LINE.findall(output))
    if (lines != count or not PASS_MARKER.search(output) or any(item not in output for item in needed)
        or {p.name for p in work.iterdir()} != {"runtime.log"} or opened != native):
        raise QAFailure(f"{flag} failed its exact {count}-check, native-window and no-write gate")
    return {"reported_passes": lines, "elapsed_seconds": round(elapsed, 3),
            "native_window": opened, "unexpected_files_created": 0}


def save_review_projection_case(executable: Path, work: Path, timeout: float) -> dict:
    return exact_read_only_replay(executable, work, "--test-save-review-projection", 17, (
        "validated V6 probe shows all metrics", "legacy probe keeps disk version",
        "malformed-primary recovery policy", "cannot weaken unsupported-version protection",
        "leave V6 bytes and unrelated runtime fields untouched"), timeout)


def save_review_replay(executable: Path, work: Path, timeout: float) -> dict:
    return exact_read_only_replay(executable, work, "--test-save-review", 10, (
        "Tab toggles from health to compare", "blocks save/reload/export/recovery shortcuts",
        "comparison does not alter live farm", "Tab returns to original health summary",
        "Escape closes only the review", "demo compare uses no disk details",
        "Controller can reach Farm Profile, then Save Health, then Compare without inspecting a demo file",
        "B from nested Compare returns to Profile and clears the return and compare state",
        "Mouse X shares the same nested return path as pad B",
        "Direct F12 still closes to the world with byte-identical V5 progress"), timeout, native=True)



def pace_diagnostic_checks(work: Path, timeout: float) -> dict:
    if not __debug__:
        raise QAFailure("Python assertions must be enabled for paced diagnostic tests")
    from pace_sample import test_validate_sample
    from pace_summary import test_pace_summary
    from pace_verdict import test_pace_verdict
    from pace_visual import selftest_sample_image_evidence
    for check in (test_validate_sample, test_pace_summary, test_pace_verdict, selftest_sample_image_evidence):
        try:
            check()
        except (AssertionError, ValueError) as exc:
            raise QAFailure(f"Pure diagnostic test {check.__name__} failed: {exc}") from exc

    # These canonical siblings are inert bytes, NEVER launched as programs.
    # Keep the isolated proof portable; a historic build from another QA run
    # may not exist in a clone, and is not enrollment in a release test.
    fixtures = work / "qa-results"
    seen = {}
    source_sha = hashlib.sha256(b"scope-only synthetic source").hexdigest()
    for name, status in (("control", "pass"), ("candidate", "fail")):
        folder = fixtures / name
        folder.mkdir(parents=True)
        raw = f"not an executable: {name}\n".encode("ascii")
        exe = folder / "cozy_farm.exe"
        exe.write_bytes(raw)
        sha = hashlib.sha256(raw).hexdigest()
        report = folder / "report.json"
        report.write_text(json.dumps({
            "status": status, "cases": {
                "build": {"status": "pass", "built_now": True, "executable_sha256": sha,
                          "compiled_source_sha256": source_sha},
                "geometry-source": {"status": "pass", "source_sha256": source_sha},
                "paced-long-1920x1080": {"status": status, "benchmark_mode": "paced",
                    "paced_target_fps": 60, "paced_measured_frames": 600,
                    "fps_reported": 59.91, "frame_p95_ms": 17.011},
            },
        }) + "\n", encoding="utf-8")
        seen[name] = (exe, raw, sha, report)
    script = ROOT / "tools" / "pace_compare.py"
    command = [sys.executable, "-B", str(script), "--root", str(work),
               "--control-report", str(seen["control"][3]), "--candidate-report", str(seen["candidate"][3]),
               "--verify-only"]

    def call(log: str, args: list[str], code: int) -> str:
        output, _ = run_logged(args, work, work / log, timeout, code, check_runtime_logs=False)
        if "initializing raylib" in output.lower() or "initialized raylib" in output.lower():
            raise QAFailure("Verify-only is not a graphics run")
        return output

    verified_output = call("proof.log", command, 0)
    try:
        verified = json.loads(verified_output)
    except (ValueError, TypeError) as exc:
        raise QAFailure("Verify-only did not return valid JSON") from exc
    expected_status = {"control": "pass", "candidate": "fail"}
    if (not isinstance(verified, dict) or verified.get("status") != "verified" or "samples" in verified or
        any(verified.get(name) != {
            "qa_report": values[3].relative_to(work).as_posix(), "executable_sha256": values[2],
            "source_sha256": source_sha, "original_qa_status": expected_status[name],
        } for name, values in seen.items())):
        raise QAFailure("Verify-only did not attest the two exact synthetic binary/source hashes")
    candidate_exe, candidate_raw, _, _ = seen["candidate"]
    try:
        candidate_exe.write_bytes(candidate_raw + b"tampered")
        if "does not match the report SHA-256" not in call("tampered.log", command, 1):
            raise QAFailure("Pacing diagnostics accepted a modified candidate executable")
    finally:
        candidate_exe.write_bytes(candidate_raw)
    swapped = command.copy()
    swapped[swapped.index("--control-report") + 1] = str(seen["candidate"][3])
    if "baseline QA report is not passing" not in call("nonpassing-control.log", swapped, 1):
        raise QAFailure("Pacing diagnostics used failed evidence as its known-green control")
    if {p.relative_to(work).as_posix() for p in work.rglob("*")} != {
        "proof.log", "tampered.log", "nonpassing-control.log", "qa-results",
        *(p.relative_to(work).as_posix() for exe, _, _, report in seen.values() for p in (exe.parent, exe, report)),
    }:
        raise QAFailure("Verify-only emitted unexpected files")
    return {"pure_suites": 4, "verified_only": True, "tampered_binary_rejected": True,
            "failed_control_rejected": True, "native_samples": 0, "release_gate_substitute": False}





CLICK_MATRIX_EXPECTED = {
    "farm/hotbar hit selects wheat without sowing the plot under it",
    "farm/in-reach click plants exactly one equipped seed",
    "farm/open chest blocks a click through to the reachable bed",
    "farm/out-of-reach clickable plot cannot consume or plant a seed",
    "guide/Pause mouse choice overrides old focus and opens and closes the Guide read-only",
    "guide/help consumes covered map icons and only normal Map accepts the next pin",
    "guide/non-icon click is swallowed by Map; close does not replay it on the plot",
    "guide/one map marker toggles its pin and C clears it without opening Calendar",
    "save/compare-eats-world-click",
    "save/demo-locale-is-session-only",
    "save/demo-save-options-creates-nothing",
    "save/profile-row-and-escape-are-read-only",
    "town/Courier first click only arms and second pays once",
    "town/hover is inert and a Market row click sells exactly one",
    "town/reachable Market counter click opens without trading",
    "town/remote Courier clicks neither arm nor deliver",
    "view/Animal Care row changes species without feeding or collecting",
    "view/Controls Save and options tab is a read-only category",
    "view/Focus Next selects only the adjacent plot without planting or advancing time",
    "view/Studio scene click does not capture, pan, plant or run simulation",
}


CLICK_MATRIX_QUEST_SUPPLEMENTAL = {
    "Courier logs one Quest marker and one pair of actual deltas",
    "NPC Enter and mouse in one real frame accept but cannot immediately deliver",
    "NPC pad Confirm and mouse in one real frame deliver one slot only",
}
# The three aligned plot fixtures (first, adjacent, last) each emit one sow
# and one harvest check. The aggregate check is separate and appears once.
CLICK_MATRIX_GRID_SUPPLEMENTAL = {
    "aligned plot receives its selected seed by click or E": 3,
    "aligned plot clears after harvesting by click or E": 3,
    "first, adjacent and last plots consume and produce exactly one each": 1,
}


def click_matrix_replay(executable: Path, work: Path, timeout: float) -> dict:
    output, elapsed = run_logged([str(executable), "--test-click-matrix", "--width=960", "--height=600"],
                                 work, work / "runtime.log", timeout)
    rows = re.findall(r"^PASS click-matrix/([^\r\n]+)$", output, re.M)
    groups = {k: sum(row.startswith(k + "/") for row in rows) for k in ("farm", "town", "guide", "save", "view")}
    supplemental = [line.removeprefix("PASS ") for line in PASS_LINE.findall(output)
                    if not line.startswith("PASS click-matrix/")]
    expected_extra = Counter(CLICK_MATRIX_QUEST_SUPPLEMENTAL)
    expected_extra.update(CLICK_MATRIX_GRID_SUPPLEMENTAL)
    actual_extra = Counter(supplemental)
    if (len(rows) != 20 or set(rows) != CLICK_MATRIX_EXPECTED or
        any(v != 4 for v in groups.values()) or not PASS_MARKER.search(output) or
        not re.search(r"(?i)\b(?:initializing|initialized) raylib\b", output) or
        {p.name for p in work.iterdir()} != {"runtime.log"}):
        raise QAFailure(f"Expected 20 exact matrix checks and zero game files, got {groups}")
    if actual_extra != expected_extra:
        missing = dict(expected_extra - actual_extra)
        extra = dict(actual_extra - expected_extra)
        raise QAFailure(f"Unexpected Click Matrix supplemental counts: missing={missing!r}, extra={extra!r}")
    return {"reported_passes": 20, "elapsed_seconds": round(elapsed, 3), "checks_per_group": groups,
            "exact_case_labels": rows,
            "npc_single_action_checks": [label for label in supplemental if label in CLICK_MATRIX_QUEST_SUPPLEMENTAL],
            "aligned_plot_transition_checks": dict(CLICK_MATRIX_GRID_SUPPLEMENTAL),
            "graphics_initialized": True, "simulated_mouse_frames": True,
            "physical_mouse_verified": False, "unexpected_files_created": 0}


OUTLOOK_PURE_LABELS = {'model': ['Market Outlook uses seven actual quotes across a season without mutating farm or stock', 'Market Outlook selects the first of tied real highest quotes', 'Market Outlook catalogs all normal sellable items including unowned and nonseasonal goods', 'Market Outlook rejects invalid item and date input without indexing or overflowing', 'Market Outlook follows a real keyed Market row and falls back on missing focus'], 'crop': ['market outlook keeps held spring harvest saleable during summer', 'market outlook follows the exact planting season boundary', 'market outlook reports planting upgrade without inventing a sale unlock', "market outlook does not confuse a winter price peak with wheat's sowing dates", 'market outlook crop note is limited to harvested crop outputs'], 'copy': ['Market Outlook caption reflects the earliest best quote and current bag without changing its view', 'Market Outlook caption gives no forecast for an empty, missing, or invalid view'], 'transient': ['market outlook fixture preserves an actual recent two-unit sale receipt', 'market outlook fixture serializes valid V6 progress before any preview command', 'outlook browsing and closing commands do nothing outside the outlook panel', 'opening outlook takes the market focus without changing receipt, slot, stamps, or save bytes', 'forward browsing changes only the outlook item, not the actual market or progress', 'opening an already visible outlook or cycling zero does not change the preview', 'a reverse step returns to the starting item with identical economy, focus, and V6 bytes', 'returning to Market leaves the preview runtime-only and preserves trade focus and receipt', 'reopening uses the still-focused sale row rather than the old preview', 'V6 replay preserves actual sale results but cannot restore the preview panel or selection', 'strict V6 rejects an injected outlook field without changing the destination']}


def market_outlook_replay(executable: Path, work: Path, timeout: float) -> dict:
    return exact_read_only_replay(executable, work, "--test-market-outlook", 7, (
        "Tab from Market opens the sell quote outlook", "outlook includes today and six dates across seasons",
        "Right changes item without selecting a sale", "Mouse wheel browses quotes without placing a sale", "confirm in outlook cannot sell or advance time",
        "Escape returns to ordinary Market without transacting", "viewing scheduled quotes does not create progress"),
        timeout, native=True)


PANEL_PIN_CHECK_COUNTS = {'pin fixture has valid V5, an active neighbor order, and a separate offer': 1,
 'pin command on unrelated panel leaves the complete session and cached route untouched': 8,
 'Orders pins Market through the correct Farm gate without delivering or restarting a walk': 1,
 'Pantry pins the Workshop without crafting, spending, or turning on the walking line': 1,
 'Calendar pins the most advanced selected crop, with the first plot winning a tie': 1,
 'Calendar with no selected crop planted pins only the general field': 1,
 'Care pins the selected Sheep enclosure without collecting its ready product': 1,
 'Care pins the distinct Bee hive and does not spend or collect anything': 1,
 'fresh V5 retains exact neighbor records and economy but cannot restore the panel pin': 1,
 'strict V5 rejects an injected guide field without changing loaded quest state': 1,
 'panel pin geometry accepts compact button sizes and rejects invalid inputs': 1}

CHEST_REVIEW_CHECK_COUNTS = {'chest quest warning uses jointly deliverable counts rather than individual order stock': 1,
 'chest quest warning never transfers goods or changes quests': 1,
 'chest quest warning reports only readiness actually lost, not an already short joint order': 1,
 'chest quest warning ignores already-short, pouch-blocked, future and past orders': 1,
 'chest quest warning rejects invalid items, amounts and unavailable bag stock': 1,
 'chest Courier impact detects only the deposit that breaks bag readiness, even away from Town': 1,
 'chest Courier preview changes no stock, payment, calendar, claim or save stamp': 1,
 'chest Courier preview ignores unrelated items and rejects invalid or unaffordable units': 1,
 'chest Courier preview never warns about an order that was not ready before the deposit': 1,
 'chest shows no delivery warning for safe or invalid impact': 1,
 'chest impact text distinguishes NPC and Courier shortages and asks for the second confirm': 1,
 'chest impact caption fits the English and Vietnamese review line': 1,
 'chest warning badge accepts small control icons and refuses invalid geometry': 1,
 'chest review fixture has real ready neighbor/Courier orders, a prior receipt, and V6 bytes': 1,
 'individual and joint risk warnings leave true surplus and withdrawal safe': 1,
 'first hazardous press arms exact item and quantity without touching saved progress or an old receipt': 1,
 'changing from Up to 5 to Max cannot approve the old review even when both losses look identical': 1,
 'an unchanged warning cannot reuse an approval from another bag revision or day': 1,
 'closing the chest makes its stale review ineligible and an invalid request discards it': 1,
 'reopening requires a new first review, with prior quest state and purse intact': 1,
 'V6 round-trip while a review is armed cannot replay transient transfer permission': 1,
 'invalid V6 with a forged review field cannot change a freshly loaded game': 1,
 'the second exact request consumes the stage but is permission only, not a transfer or save': 1,
 'only the separate transfer changes saved bag/chest units and readiness, without canceling quests or paying rewards': 1,
 'Courier and two due NPCs co-fit both exact shared bag stock and exact shared reward space': 1,
 'one missing pouch coin blocks joint payout, not ready orders individually': 1,
 'one missing shared crop blocks joint readiness and triggers the existing exact deposit review only': 1,
 'bounded subset preview keeps the true co-fit rather than reserving the first neighbor': 1,
 'Market preview uses the exact single/Shift count and price, purse and selected stack without selling': 1,
 'exact disposition follows the focused transaction instead of a parked pointer': 1,
 'one remaining Workshop output slot caps Shift; both exact ingredients inform lost readiness': 1,
 'a refused row never forecasts a successful disposition': 1,
 'Care quotes exact automatic rations, honors selected feed priority and never consumes a short batch': 1,
 'a deed at exact cash feasibility forecasts its true costs and delivery-stock loss without buying': 1,
 'one coin short and not-yet-selected deeds do not pretend to transact': 1}

STUDIO_WEATHER_CHECK_COUNTS = {'studio live weather keeps the calendar and normal tint across two years': 1,
 'studio tint references name the actual four calendar palettes': 1,
 'studio explicit overrides stay fixed at the existing RGBA colors and labels': 1,
 'studio invalid weather mode falls back safely to live': 1,
 'Studio weather guard changes the active preview through all five modes and returns to live': 1,
 'Studio weather guard preserves the actual Market quote and every day of Outlook': 1,
 'Studio weather guard leaves a real active festival and a ready Courier offer exact': 1,
 'Studio weather guard does not advance the farm day, run time, or change stocks and save state': 1,
 'studio weather fixture has real winter weather, active orders, both stamps and V6 bytes': 1,
 'weather cycling completely ignores inactive Studio, even with the largest signed deltas': 1,
 "all five Studio selections wrap in order and never change the game's actual winter sky or progress": 1,
 'zero and full-range signed inputs leave cycling bounded to a single wrap step': 1,
 'out-of-range transient weather modes cannot change camera, settings, save stamps, or gameplay': 1,
 'V6 replay derives gameplay weather from day and cannot replay a Studio preview': 1,
 'strict V6 rejects a forged Studio weather key without changing the destination': 1,
 'Studio weather labels fit four viewports and stay off without a preview label': 1}

BAG_SEARCH_CHECK_COUNTS = {'bag search folds Vietnamese tone, vowel shape, Đ and repeated separators': 1,
 'bag search normalizes ASCII case, hyphens and decomposed Vietnamese marks': 1,
 'bag search edits one normalized byte per accepted character': 1,
 'bag search never stores path characters, controls or unsupported Unicode': 1,
 'bag search enforces the 32-byte cap and edits at the boundary': 1,
 'bag search handles all-separator and invalid field state safely': 1,
 'Bag search empty and whitespace list all stocked bag goods in stable item order, never Hands': 1,
 'Bag search matches English and accented or unaccented Vietnamese in either UI language': 1,
 'Finder ranks exact names first and matches reordered English or Vietnamese tokens within one good': 1,
 'Bag search supports partial terms, but unowned, unmatched, and chest-only goods remain hidden': 1,
 'Bag search never equips, transfers, spends, or saves goods': 1,
 'Bag search explains bilingual accent-insensitive names and excludes chest stock': 1,
 'Bag search confirm and mouse action show the row without equipping; back returns': 1,
 'Bag search copy fits two bounded lines at the shared 16-pixel size': 1,
 'Bag search fixture has an actual prior receipt, independent chest goods and a distinguishable equipped tool': 1,
 'search open, apply and close do not repurpose an unrelated panel or stale query': 1,
 'opening from Bag clears stale query/index without affecting focus, hotbar, chest or V6': 1,
 'typed mixed-case search finds stocked seed and opening twice does not erase the query': 1,
 'stale out-of-range search entries cannot equip, select a fallback, or close instead of applying': 1,
 'applying a hit highlights it in Bag and clears search without equipping its bound hotbar slot': 1,
 'a chest-only result cannot change Bag focus or access chest stock through search': 1,
 'canceling back to Bag preserves the previous highlight, receipt, options, and both stamps': 1,
 'fresh V6 round-trip can restore stocks and equipped slot, but not a pending or applied search': 1,
 'strict V6 rejects a forged Bag search state without changing the destination': 1,
 'Bag Finder query, seven real hit rows, choose button and help fit the 960x600 frame': 1,
 'Bag page caption clears Find and item rows; Finder close target clears the query': 1}

VI_GUIDE_LARGE_CHECK_COUNTS = {'vi wrap prefers NFC Vietnamese word boundaries': 1,
 'vi wrap losslessly splits an oversized token on UTF-8 rune boundaries': 1,
 'vi wrap rejects widths that cannot fit even the first rune': 1,
 'vi wrap distinguishes exactly eight lines from additional text': 1,
 'vi wrap preserves explicit blank lines and trims only edge whitespace': 1,
 'vi wrap skips blank copy but preserves internal horizontal spacing': 1,
 'Vietnamese guide preserves wrapped words, explicit blank rows and topic order without padding': 1,
 'Vietnamese guide propagates bounded wrapping or an impossible width without losing later topic rows': 1,
 'Vietnamese guide chunks cover all physical rows once with no overlaps or gaps': 1,
 'Vietnamese guide pagination clamps stale and extreme indexes and keeps an empty topic on page one': 1,
 '21px Vietnamese guide keeps six wrapped rows, page controls and footer separate at 960x600': 1,
 'all three real guide topics fit 21px wrapped rows without clipping': 1,
 'Vietnamese Guide distinguishes the size toggle, category, page and close controls': 1,
 'Vietnamese Guide scale labels and footer use supported glyphs and fit 790 px': 1,
 'Vietnamese Guide fixture has settings and active orders without changing the separate UI language': 1,
 'Guide size, tab and page commands are inert outside the Vietnamese Guide': 1,
 'large text starts its first sub-page, preserving the current Save and Profiles tab': 1,
 'paging uses actual bounds and reselecting the current tab does not reset a staged sub-page': 1,
 'large text navigation clamps at both real chunk boundaries, never moving to another tab': 1,
 'changing to a different topic resets only the large reader sub-page': 1,
 'compact mode starts at sub-page zero, ignores paging and keeps the chosen topic': 1,
 'fresh V6 restores progress and quest records, but not reader size, topic, or sub-page': 1,
 'strict V6 rejects a forged large-reader field, atomically preserving progress': 1,
 'actual large-guide capture fixture has two physical pages without truncation': 1}

RENDER_PARITY_CHECK_COUNTS = {'render-animal-places/mixed species and empty gaps exactly match each legacy slot': 1,
 'render-animal-places/empty entries stay empty and nonadjacent ducks retain different ranks': 1,
 'render-animal-places/elapsed positions are fresh and neither Game nor prior samples change': 1,
 'render-animal-places/full herd matches exactly at dawn, dusk and shelter across all feeds and phases': 1,
 'render-animal-places/defensive legacy fallback for an invalid kind and empty result for nil': 1,
 'render parity fixture has an active quest, real sale and ledger, marked pen and fingerprinted V6': 1,
 'distinct render phases actually animate populated animal scratch rather than checking an empty farm': 1,
 'night preview scratch for a different Game does not mutate that copy or pollute the next live frame': 1,
 'successive position passes preserve exact V6, live game and elapsed clocks, weather and progress stamp': 1,
 'the render pass leaves marked pen, path cache, actual receipt, ledger and independent options untouched': 1,
 'V6 reopens only actual livestock and quest progress, never viewport scratch or session markers': 1,
 'strict V6 refuses injected animal render scratch without changing the opened progress': 1}

READ_DISMISS_CHECK_COUNTS = {'read-only modal X has an in-panel 34 by 32 hit at the minimum viewport': 1,
 'common read-only X does not intercept the world or established interactive panels': 1,
 'unpressed or outside reference X leaves the reference and game unchanged': 1,
 'reference X restores the world without changing remembered category, inventory, coins or time': 1,
 'read-panel dismiss X meets 4.5:1 in both palettes, hovered and resting': 1,
 'read-panel dismiss X stays centered and inside its 34 by 32 hitbox': 1,
 'read-panel/farm/Calendar map pin clears mouse close by at least 10 px': 1,
 'read-panel/farm/Animal Care map pin clears mouse close by at least 10 px': 1,
 'read-panel/farm/Orders retains its original pin hit bounds': 1,
 'read-panel/farm/Pantry retains its original pin hit bounds': 1,
 'read-panel/market Outlook has an in-bounds X and a distinct preview while normal Market and world do not': 1,
 'read-panel/market unpressed X and outside click preserve the open preview and trade focus': 1,
 'read-panel/market X restores the exact sale selection with no transaction, clock, journal or stamp change': 1,
 'read-panel/market repeating the X position in ordinary Market or world never dispatches another action': 1,
 'read-panel/vi-guide large-text toggle and label clear both title and X': 1,
 'read-panel/save fixture has current V6 progress, cached comparison metrics, and a real prior sale': 1,
 'read-panel/save summary and comparison X match their distinct integer-centered positions on an odd viewport': 1,
 "read-panel/save hovering X, clicking comparison's X, or clicking inside summary content is inert": 1,
 "read-panel/save summary's X returns to world once without reading, writing or altering progress and receipts": 1,
 "read-panel/save active comparison ignores hover, summary's X and a point just outside its own hitbox": 1,
 "read-panel/save comparison's X clears only the review selection and retains all metrics, stamps, options and receipts": 1,
 'read-panel/save a stale review flag and an unrelated action panel never dispatch an additional click': 1}

JOURNAL_SUMMARY_CHECK_COUNTS = {'daybook/day totals ignore other days/kinds/tab and tie by item order': 1,
 'daybook/day most changed item uses absolute net and retains sign': 1,
 'daybook/day fully offset items still count in and out but have no lead': 1,
 'daybook/day ignores overwritten rows and retains the newest wrapped row': 1,
 'daybook/day skips invalid item/index/delta but accepts a full-stack delta': 1,
 'daybook/day rejects invalid ring header, day or missing log': 1,
 'Daybook summary counts exact-day retained rows, grouped sources and separate coins in and out': 1,
 'Daybook combines item flow without touching the journal or borrowing a neighboring day': 1,
 'Daybook reports only retained rows and flags potentially incomplete history after overwrite': 1,
 'Daybook summary handles out-of-bounds ring and unknown event kinds without fabricating rows': 1,
 'Daybook summary captions describe the requested day rather than full-session totals': 1,
 'empty and wrapped Daybook captions avoid claiming there was no activity': 1,
 'Daybook summary captions fit the 760 px line at 16 in both languages': 1,
 'journal summary geometry never clips 10-digit signed values on its four cards': 1,
 'the two longest Vietnamese cooked-item names fit beside their signed Daybook delta': 1,
 'Daybook fixture uses a wrapped recent journal, real sale receipt, and valid V6 bytes': 1,
 'daily summary commands are inert outside the Daybook and its summary': 1,
 'opening the Daybook summary selects Today without refreshing or changing the old ledger view': 1,
 'Today includes the retained real sale even with a Quest filter and identifies the bounded session history': 1,
 'Yesterday skips the overwritten coin sentinel and shows exact retained flows without changing ledger or save': 1,
 'switching dates is reversible and closing restores the original Daybook filter and scroll position': 1,
 'day one cannot browse yesterday or fabricate earlier journal activity': 1,
 "fresh V6 restores sale proceeds and actual progress but not a visit's journal or selection": 1,
 'strict V6 rejects forged journal UI state without changing the destination': 1,
 'Daybook Chest records neither opening, an unavailable amount nor the risk review': 1,
 'Daybook Chest confirmed deposit logs one exact bag outflow and no coin change': 1,
 'Daybook Chest withdrawal logs one opposite flow without duplicating or losing the deposit': 1,
 'Daybook Chest unsuccessful repeat creates no row or progress change': 1}

START_LOCALE_CHECK_COUNTS = {'localized practice heading and Demo disclaimer fit with full glyph support': 1,
 'localized practice all five lesson rows fit and use Demo fixtures': 1,
 'localized practice directs waiting for the nearly ripe crop instead of promising an instant harvest': 1,
 'localized practice footer fits, names genuine controls, and limits reset to Demo': 1,
 'Vietnamese Courier review/confirmation preserve exact offer data and do not deliver': 1,
 'Vietnamese Courier remote and demo prompts show location and temporary progress': 1,
 'Vietnamese Courier captions and all outcomes use supported glyphs and fit the board': 1,
 'Vietnamese Festival board uses the exact existing 09:30 to 18:15 schedule and keeps English default': 1,
 'Vietnamese Festival statuses respect exact start/end and winter rollover without fabricated dates': 1,
 'Vietnamese Festival labels fit the existing banner and board geometry': 1,
 'just before opening announces one game minute and the current festival': 1,
 'opening inclusive switches from countdown to exact time remaining': 1,
 'last open tick displays one game minute': 1,
 "closing winter previews the spring fair but keeps today's real market quote": 1,
 'Vietnamese status columns show the exact source version': 6,
 'Vietnamese summary distinguishes missing, malformed, unsupported and unavailable saves': 1,
 'detected changes are relative to the session and recovery only starts after closing summary': 1,
 'unknown session stamp cannot make a change claim or remove independently available recovery': 1,
 'Vietnamese summary offers no recovery for an unsupported or unarchivable primary or an invalid backup': 1,
 'Vietnamese demo or unchecked summary never presents cached file status or recovery': 1,
 'Vietnamese glyphs fit the original summary and warn that comparison can include unsaved play': 1,
 'Vietnamese picker text fits both columns and the language chip never touches the input field or list': 1,
 'picker language is temporary and never changes the ASCII name, catalog, or selected farm': 1}

LOCALIZED_PANELS_CHECK_COUNTS = {'localized care title and subtitle use supported glyphs inside existing header': 1,
 'localized care column headings and locked row fit the fixed table': 1,
 'localized care timing preserves paid daylight seconds and next-dawn meaning': 1,
 'localized care differentiates locked, ready, hungry and empty states': 1,
 'localized care footer fits and preserves actual interaction and close keys': 1,
 'all Vietnamese species, locations, feed and collection labels fit at full stock': 1,
 'Vietnamese chest item, filter and help captions retain supported bounded text': 1,
 'Vietnamese chest labels distinguish selected quantity from the exact capped transfer': 1,
 'Vietnamese chest withdrawal and blocked transfer text never change stock': 1,
 'Vietnamese Controls title and help use supported geometry inside the panel': 1,
 'Vietnamese Controls tabs and columns leave room for buttons and input icons': 1,
 'Controls stays English by default and localized chrome preserves exact shared binding names': 1,
 'Vietnamese save compare heading and controls fit original rails': 1,
 'accented save compare column fits its original column': 3,
 'accented save compare metric fits its row label area': 8,
 'Vietnamese values distinguish missing, not yet, zero, and large real counts': 1,
 'accented value or maximum coin count fits every column': 4,
 'English comparison values are unchanged': 1,
 'Vietnamese save review status and recovery lines fit': 1,
 'only a comparable conflict reports an external file change': 1,
 'Vietnamese demo comparison hides cached disk details and restore offer': 1,
 'Vietnamese recovery guidance requires review and a second F8, never offering invalid or unsupported recovery': 1,
 'Vietnamese Outlook copy fits every sellable item and preserves final-day quotes without transacting': 1}

IDLE_PACER_CHECK_COUNTS = {'idle pacing: all paced QA focus and pause combinations stay at 60 Hz': 1,
 'idle pacing: 30 Hz only when paused and unfocused, never when keep-running is requested': 1,
 'idle pacing: focused Resume prompt uses 60 Hz without unpausing gameplay': 1,
 'idle pacing: switching choices cannot mutate an open Market quote or Outlook': 1,
 'idle pacer farm moves to 30 Hz only for an ordinary unfocused pause': 1,
 'idle pacer farm skips crop and ration time without restarting 30 Hz phase each frame': 1,
 'idle pacer farm restores 60 Hz at refocus without spending a stale resume action': 1,
 'idle pacer farm consumes the deliberate resume frame then advances exactly one 60 Hz step': 1,
 'idle pacer leaves inactive and already-active timing state untouched': 1,
 'focus loss disarms confirmation and switches to fresh 30 FPS timing without touching backend': 1,
 'focus return reseeds 60 FPS even while the pause guard rejects stale resume input': 1,
 'deliberate resume cannot carry old timing, alter V5 bytes/options, or replace either stamp': 1,
 'idle pacing help distinguishes render targets, paused controls and the play-through flag': 1,
 'idle pacing overlay copy fits and uses supported English and Vietnamese glyphs': 1,
 'pacing telemetry identifies the 30 and 60 FPS caps without promising measured FPS': 1,
 'all four pacing labels fit a separate 400-pixel diagnostics or pause row': 1}


def exact_headless_label_case(executable: Path, work: Path, flag: str, labels: dict[str, int], timeout: float,
                              *, completion_marker: str = "QA_TEST_PASS") -> dict:
    from collections import Counter
    output, seconds = run_logged([str(executable), flag], work, work / "runtime.log", timeout)
    actual = Counter(re.findall(r"^PASS ([^\r\n]+)$", output, re.M))
    if (actual != labels or output.splitlines().count(completion_marker) != 1 or
        re.search(r"(?i)\b(?:initializing|initialized) raylib\b", output) or
        {p.name for p in work.iterdir()} != {"runtime.log"}):
        raise QAFailure(f"{flag} did not emit its exact expected labels with no window or game files")
    return {"reported_passes": sum(actual.values()), "elapsed_seconds": round(seconds, 3),
            "label_multiset_matches": True, "completion_marker": completion_marker,
            "native_window": False, "unexpected_files_created": 0}


def panel_pin_replay(executable: Path, work: Path, timeout: float) -> dict:
    return exact_read_only_replay(executable, work, "--test-panel-pins", 16,
                                  ('Courier pin routes through Farm gateway', 'mouse pin in Pantry selects actual Workshop', 'Care pin matches selected Duck enclosure', 'Calendar pins most advanced existing crop', 'pinning never automatically walks, sells or saves',
                                   'LT+D-pad Up opens Calendar without walking, activating the gate or changing tools',
                                   'Controller Calendar pin points to the best selected Berry plot without walking',
                                   'RB still opens Field Draft instead of changing a pin',
                                   'LT+D-pad Down opens read-only Pantry while A is consumed',
                                   'Pantry keeps RT fast preview, and LT pins the workshop without crafting',
                                   'Care D-pad and LT pin the chosen species; A never feeds',
                                   'Controller-only Calendar, Pantry and Care can close without changing V5 or creating files',
                                   'Courier regression fixture really arms a ready delivery on the first A',
                                   'Courier consumes pin plus A, clears the stale arm and cannot deliver',
                                   'The next explicit A arms afresh without paying out the order',
                                   'An ambiguous LT+D-pad sample opens nothing and freezes world state'), timeout, native=True)


def chest_review_replay(executable: Path, work: Path, timeout: float) -> dict:
    return exact_read_only_replay(executable, work, "--test-chest-review", 8,
                                  ('risky chest deposit first asks and moves nothing', 'changing amount disarms the exact old intent', 'safe surplus still stores in one action', 'new risky amount requires its own first review', 'deliberate second confirmation stores exact amount', 'withdrawal remains one action and no save is created',
                                  'existing first Chest confirm warns for combined readiness alone',
                                  'second Chest confirm applies the exact deposit; no change to individual readiness'),
                                  timeout, native=True)


def studio_weather_replay(executable: Path, work: Path, timeout: float) -> dict:
    return exact_read_only_replay(executable, work, "--test-studio-weather", 6,
                                  ('Studio starts with true calendar weather', 'Y cycles first to clear preview', 'Y cycles next to cloudy preview', 'rain preview leaves simulation and calendar unchanged', 'clean preview can show flurries without overlay', 'leaving preview creates no screenshot or progress'), timeout, native=True)



def studio_weather_captures(executable: Path, work: Path, expected: tuple[int, int], timeout: float) -> dict:
    width, height = expected
    output, seconds = run_logged([str(executable), "--qa-studio-weather", f"--width={width}", f"--height={height}"],
                                 work, work / "runtime.log", timeout)
    verify_viewports(output, expected, 3)
    if {p.name for p in work.iterdir()} != {"runtime.log", *STUDIO_WEATHER_IMAGES}:
        raise QAFailure("Studio sky preview must create only its three named PNGs and test log")
    pictures = {name: inspect_png(work / name, expected) for name in STUDIO_WEATHER_IMAGES}
    clear, rain, flurries = (pictures[name] for name in STUDIO_WEATHER_IMAGES)
    changed, ratio, bounds = scene_pixel_delta(work / STUDIO_WEATHER_IMAGES[0], work / STUDIO_WEATHER_IMAGES[1], expected)
    changed_pct = round(100 * ratio, 3)
    tone = clear.central_median_luminance - rain.central_median_luminance
    cards = tuple(a - b for a, b in zip(clear.studio_card_medians, flurries.studio_card_medians))
    if (len({p.pixel_sha256 for p in pictures.values()}) != 3 or changed_pct < 25 or tone < 4 or min(cards) < 12):
        raise QAFailure(f"Expected distinct clean skies and visible flurry overlay: {changed_pct}% RGB difference, "
                        f"clear/rain center {tone}, flurry overlay contrast {cards}")
    return {"elapsed_seconds": round(seconds, 3), "clear_vs_rain_decoded_rgb_percent": changed_pct,
            "clear_vs_rain_decoded_rgb_pixels": changed, "clear_vs_rain_decoded_rgb_bounds": bounds,
            "clear_vs_rain_median_luma": tone, "flurry_overlay_contrast": cards,
            "game_files_created": 0, "images": {key: asdict(value) for key, value in pictures.items()}}


def bag_search_replay(executable: Path, work: Path, timeout: float) -> dict:
    return exact_read_only_replay(executable, work, "--test-bag-search", 9,
                                  ('F opens Finder in Bag and excludes chest-only stock', 'Vietnamese unaccented input matches exact wheat seed', 'Enter highlights item in Bag without equipping', 'no result cannot replace Bag focus', 'cancel returns exact Bag and chest stock', 'Bag Finder pointer opens and cancels empty results', 'Bag Finder jumps to first, last and adjacent result pages', 'Ctrl+Backspace and pointer clear', 'search never creates progress'), timeout, native=True)


def vi_guide_large_replay(executable: Path, work: Path, timeout: float) -> dict:
    return exact_read_only_replay(executable, work, "--test-vi-guide-large", 8,
                                  ('guide keeps original text size by default', 'Tab enlarges current guide, starting first page', 'large guide moves to next page only when valid', 'large guide stops at its last page', 'large guide returns to its first page', 'changing chapter resets page and retains text size', 'shrinking preserves the chosen chapter', 'reading never writes a farm or changes inventory'), timeout, native=True)




def render_frame_parity_visual(executable: Path, work: Path, size: tuple[int, int], timeout: float) -> dict:
    from render_parity_compare import SCENES, compare_frame_parity
    width, height = size
    output, elapsed = run_logged([str(executable), "--qa-render-parity", f"--width={width}", f"--height={height}"],
                                 work, work / "runtime.log", timeout)
    verify_viewports(output, size, 2 * len(SCENES))
    if tuple(re.findall(r"^QA_RENDER_PAIR=(\S+)$", output, re.M)) != SCENES:
        raise QAFailure("R50 did not complete each of the six native pairs")
    evidence = compare_frame_parity(work, size)
    if evidence["pair_channels"] != dict.fromkeys(SCENES, 4):
        raise QAFailure("R50 requires exact RGBA including alpha")
    pictures = {}
    for scene in SCENES:
        prefix = f"qa-render-parity-{scene}"
        # The partner is independently proven identical; same pixels imply the same quality metrics.
        metrics = asdict(inspect_png(work / f"{prefix}-reference.png", size))
        if metrics["pixel_sha256"] != evidence["pair_pixel_sha256"][scene]:
            raise QAFailure(f"R50 independent PNG digests disagree for {scene}")
        for variant in ("reference", "optimized"):
            pictures[f"{prefix}-{variant}.png"] = metrics.copy()
    return {**evidence, "elapsed_seconds": round(elapsed, 3), "images": pictures}


def render_frame_parity_logic(executable: Path, work: Path, timeout: float) -> dict:
    from render_parity_compare import self_test
    if not __debug__:
        raise QAFailure("R50 comparator self-tests require assertions enabled")
    try:
        self_test()
    except (AssertionError, ValueError) as exc:
        raise QAFailure(f"R50 independent comparator self-test failed: {exc}") from exc
    proof = exact_headless_label_case(executable, work, "--test-render-parity-pure", RENDER_PARITY_CHECK_COUNTS,
                                      timeout, completion_marker="PASS: frame-local render reuse")
    return {**proof, "independent_comparator_self_test": True}


def read_dismiss_marker(path: Path, size: tuple[int, int], panel: tuple[int, int]) -> dict:
    # Clip to the real centered 34 x 32 hitbox, sampled well within its edges.
    w, h, channels, raw = read_png_file(path, size)
    pw, ph = panel
    cx, cy = (w + pw) // 2 - 41, (h - ph) // 2 + 36
    stride = w * channels
    previous = bytearray(stride)
    levels = {}
    for y in range(cy + 12):
        offset = y * (stride + 1)
        row = bytearray(raw[offset + 1:offset + 1 + stride])
        unfilter(raw[offset], row, previous, channels)
        previous = row
        if y < cy - 11:
            continue
        for x in range(cx - 11, cx + 12):
            r,g,b = row[x*channels:x*channels+3]
            levels[x-cx,y-cy] = (54*r+183*g+19*b)//256
    quadrants = [max(levels[x+u,y+v] for u in (-1,0,1) for v in (-1,0,1))
                 for x,y in ((-4,-4),(4,-4),(-4,4),(4,4))]
    background = [levels[p] for p in ((-9,0),(9,0),(0,-9),(0,9))]
    if min(quadrants) < 158 or max(background) > 140 or min(quadrants)-max(background) < 30:
        raise QAFailure(f"No contrasting four arms at expected close button: {path.name}, {quadrants}/{background}")
    return {"button_center": [cx,cy], "four_x_arms_luma": quadrants,
            "button_fill_luma": background, "independent_x_pixels": True}


def read_dismiss_visual(executable: Path, work: Path, size: tuple[int, int], timeout: float,
                        refs: set[str]) -> dict:
    data = panel_case(executable, work, size, timeout, refs, read_dismiss=True)
    panels = ((878,488),(858,482),(856,446),(799,421),(830,488))
    data["close_markers"] = {
        name: read_dismiss_marker(work / name, size, bounds) for name, bounds in zip(READ_DISMISS_IMAGES, panels)
    }
    return data


def read_dismiss_replay(executable: Path, work: Path, timeout: float) -> dict:
    return exact_read_only_replay(executable, work, "--test-read-panel-dismiss", 10, (
        "click in reference body does not dismiss", "Controls X returns to farm",
        "moved guide size toggle remains independently clickable", "guide X closes Guide but retains",
        "Market Outlook X returns specifically to Market", "Save Health X closes the short",
        "Save Health X closes comparison", "Calendar pointer pins the real field",
        "Animal Care pointer pins the selected enclosure", "all read-only mouse exits created no progress"),
        timeout, native=True)


def journal_summary_replay(executable: Path, work: Path, timeout: float) -> dict:
    return exact_read_only_replay(executable, work, "--test-journal-summary", 17, (
        "T from Daybook opens the actual recorded Today summary", "Right shows exactly the previous recorded day",
        "date selection never advances the clock", "confirming read-only summary cannot trade",
        "Escape returns to exact prior entries/filter", "mouse Summary chip reopens Today",
        "Summary X returns by mouse to the same entries and filter",
        "day one Yesterday is disabled", "reading the summary creates no progress file",
        "Controller LB still cycles the wrapped, filtered Daybook list",
        "LT+down pages by the existing report size", "LT+up reverses exactly one page",
        "LT+right goes to the oldest retained record page",
        "RB and B round-trip through Summary without changing the filter, scroll, history or clock",
        "LT+left returns to the latest retained events", "Unmodified D-pad still scrolls precisely one row",
        "Both lines of the actual controller Daybook footer fit both loaded game fonts"), timeout, native=True)


def quick_guide_doc_case(raw: bytes, work: Path) -> dict:
    try:
        document = raw.decode("utf-8", errors="strict").replace("\r\n", "\n")
    except UnicodeDecodeError as exc:
        raise QAFailure("Portable README must be valid UTF-8") from exc
    heading = "## Ch\u01a1i nhanh b\u1eb1ng ti\u1ebfng Vi\u1ec7t"
    sections = {
        "### Ng\u00e0y \u0111\u1ea7u \u1edf n\u00f4ng tr\u1ea1i": ("24 xu", "6 h\u1ea1t l\u00faa m\u00ec", "**C** \u0111\u1ec3 xem l\u1ecbch"),
        "### \u0110i ch\u1ee3 v\u00e0 giao h\u00e0ng": ("Harvest Market", "nh\u1ea5n \u0060G\u0060", "nh\u1ea5n \u0060U\u0060"),
        "### \u0110i\u1ec1u khi\u1ec3n v\u00e0 t\u00ecm \u0111\u01b0\u1eddng": (
            "**C** trong B\u1ea3n \u0111\u1ed3 \u0111\u1ec3 b\u1ecf ghim", "**N**", "--practice"),
        "### Hi\u1ec3n th\u1ecb v\u00e0 ch\u1ee5p \u1ea3nh": ("Photo Studio", "**F4**", "\u0060screenshots\u0060"),
        "### L\u01b0u ti\u1ebfn tr\u00ecnh v\u00e0 h\u1ed3 s\u01a1": ("--choose-farm", "**F12**", "\u0060.bak\u0060"),
    }
    headings = [line for line in document.splitlines() if line.startswith("#")]
    if "\ufffd" in document or headings.count(heading) != 1:
        raise QAFailure("README is missing the unique Vietnamese quick-start or contains broken glyphs")
    guide = document.split("\n"+heading+"\n", 1)
    if len(guide) != 2:
        raise QAFailure("README quick-start must have a proper heading")
    body = guide[1].split("\n## ", 1)[0]
    headings = [line for line in body.splitlines() if line.startswith("### ")]
    if headings != list(sections):
        raise QAFailure("Packaged Vietnamese guide must contain the five specific ordered sections")
    entries = re.split(r"(?m)^### .+$", body)[1:]
    for title, text in zip(headings, entries):
        if not all(marker.casefold() in text.casefold() for marker in sections[title]):
            raise QAFailure(f"Vietnamese quick-start is missing required instructions in {title[4:]}")
    digest = hashlib.sha256(raw).hexdigest()
    (work / "runtime.log").write_text(f"PASS five ordered quick-start sections, strict UTF-8, README SHA256={digest}\n",
                                      encoding="ascii")
    return {"sections": len(headings), "readme_sha256": digest, "utf8_strict": True,
            "map_clears_pin_and_world_opens_calendar_documented": True}


def quick_guide_shortcuts_case(executable: Path, work: Path, timeout: float) -> dict:
    return exact_read_only_replay(executable, work, "--test-guide-shortcuts", 4, (
        "M opens map with current pin intact",
        "C clears a map pin instead of opening the calendar", "C from the world still opens the calendar",
        "shortcut navigation wrote no progress"), timeout, native=True)


def git_release_pure_checks(work: Path, timeout: float) -> dict:
    # Execute only four Python pure test functions in the isolated QA CWD;
    # these tests never launch Git, use origin, or read actual save files.
    code = r"""
import json, sys
if not __debug__:
    raise AssertionError("Python assertions must be enabled")
sys.path.insert(0, sys.argv[1])
from git_scope import self_test as scope
from git_release_state import test_classify_git_release as state
from git_release_audit import self_test as audit
from git_release_report import test_git_release_report as receipt
checks = scope()
state()
audit()
receipt()
print(json.dumps({"allowlist_assertions": checks, "pure_suites": ["scope", "state", "audit", "receipt"]}))
"""
    output, elapsed = run_logged([sys.executable, "-B", "-c", code, str(ROOT / "tools")],
                                 work, work / "runtime.log", timeout)
    try:
        detail = json.loads(output)
    except ValueError as exc:
        raise QAFailure("Pure release tool check did not emit valid JSON") from exc
    if (not isinstance(detail, dict) or detail.get("pure_suites") != ["scope", "state", "audit", "receipt"] or
        type(detail.get("allowlist_assertions")) is not int or detail["allowlist_assertions"] < 50 or
        {p.name for p in work.iterdir()} != {"runtime.log"}):
        raise QAFailure("Git release tool scopes were not checked purely with no output files")
    return {**detail, "elapsed_seconds": round(elapsed, 3), "actual_git_rehearsal": False,
            "push_verified_by_this_case": False, "unexpected_files_created": 0}


def frame_pacer_case(executable: Path, work: Path, timeout: float) -> dict:
    return exact_read_only_replay(executable, work, "--test-frame-pacer", 14, (
        "frame deadline waits only the remainder", "frame deadline reseeds after a backward clock jump",
        "frame deadline keeps its phase through 3600", "pacer/sim/steady",
        "frame pacer labels distinguish both backends"), timeout)


def reject_picker_conflicts(executable: Path, work: Path, timeout: float) -> dict:
    detail = {}
    flags = {"profile": "--profile=garden", "demo": "--demo", "practice": "--practice"}
    for name, flag in flags.items():
        output, elapsed = run_logged([str(executable), "--choose-farm", flag],
                                     work, work / f"{name}.log", timeout, 2, check_runtime_logs=False)
        if ("--choose-farm cannot combine with --profile, --demo or --practice" not in output or
            re.search(r"initializ(?:ed|ing) raylib", output, re.I)):
            raise QAFailure(f"Profile selector combination with {flag} was not rejected before UI")
        detail[name] = {"expected_exit_code": 2, "actual_exit_code": 2, "elapsed_seconds": round(elapsed, 3)}
    if {p.name for p in work.iterdir()} != {f"{k}.log" for k in flags}:
        raise QAFailure("Rejected profile picker arguments wrote to disk")
    return {"invalid_option_groups": detail, "window_not_initialized": True, "no_game_files_created": True}


def utc_now() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z")


def failure_artifacts(work: Path) -> dict:
    if not work.is_dir():
        return {}
    files = sorted(p for p in work.iterdir() if p.is_file())
    return {
        field: [f"{work.name}/{p.name}" for p in files if p.suffix.lower() == suffix]
        for field, suffix in (("logs", ".log"), ("screenshots", ".png"))
    }


def record_suite_failure(summary: dict, exc: Exception, started_at: str, elapsed: float) -> str:
    # A runtime or render failure does not erase evidence of a successful compile.
    phase = "runner" if summary["cases"].get("build", {}).get("status") == "pass" else "build"
    detail = {"status": "fail", "error": str(exc), "error_type": type(exc).__name__,
              "started_at_utc": started_at, "case_seconds": round(elapsed, 3)}
    if phase == "build":
        detail["build_log"] = "build.log"
    summary["cases"][phase] = detail
    return phase


def output_case(summary: dict, name: str, work: Path, case) -> bool:
    started_at = utc_now()
    started = time.perf_counter()
    try:
        work.mkdir()
        result = case(work)
    except (QAFailure, OSError) as exc:
        summary["cases"][name] = {
            "status": "fail", "error": str(exc), "error_type": type(exc).__name__,
            "started_at_utc": started_at, "case_seconds": round(time.perf_counter() - started, 3),
            "directory": work.name, **failure_artifacts(work),
        }
        print(f"FAIL {name}: {exc}", flush=True)
        return False
    details = {"status": "pass", **result, "started_at_utc": started_at,
               "case_seconds": round(time.perf_counter() - started, 3), "directory": work.name}
    if "image" in details:
        details["image_path"] = f"{work.name}/{details['image']}"
    for image, metrics in details.get("images", {}).items():
        metrics["image_path"] = f"{work.name}/{image}"
    summary["cases"][name] = details
    print(f"PASS {name}" + (f": {result['fps_reported']:g} reported FPS" if result.get("fps_reported") is not None else ""), flush=True)
    return True


def png_fixture(width: int, height: int, color, kind: int = 0) -> bytes:
    """Small RGB fixture with a selectable PNG filter (all five decoder paths)."""
    def chunk(tag: bytes, data: bytes) -> bytes:
        body = tag + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body))

    rows = bytearray()
    previous = bytes(width * 3)
    for y in range(height):
        row = bytes(channel for x in range(width) for channel in color(x, y))
        rows.append(kind)
        for i, actual in enumerate(row):
            left = row[i - 3] if i >= 3 else 0
            up = previous[i]
            diagonal = previous[i - 3] if i >= 3 else 0
            predictors = (0, left, up, (left + up) // 2, paeth(left, up, diagonal))
            rows.append((actual - predictors[kind]) & 255)
        previous = row
    header = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    return PNG_SIGNATURE + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b"")


def source_inputs() -> tuple[list[tuple[str, bytes]], str]:
    try:
        return read_odin_sources(ROOT)
    except SourceLayoutError as exc:
        raise QAFailure(str(exc)) from exc


# Exempt only the two intended readback modules in their old or new
# canonical location. A second file elsewhere with the same basename is
# not a trusted QA/capture source.
FRAME_READBACK_SOURCES = frozenset({
    "test_game.odin", "photo.odin", "src/cozy_farm/test_game.odin", "src/cozy_farm/photo.odin",
})


CHARACTER_TEXTURE_SOURCE = "src/cozy_farm/character_sprite.odin"


def source_forwarder_count(files: list[tuple[str, bytes]]) -> int | None:
    prefix = "/".join(NESTED_ODIN) + "/"
    if not any(name.startswith(prefix) for name, _ in files):
        return None
    try:
        from check_odin_test_forwarders import verify_sources
        return len(verify_sources(dict(files)))
    except (ImportError, ValueError) as exc:
        raise QAFailure(f"Root Odin test forwarding could not be verified: {exc}") from exc


def audited_geometry(files: list[tuple[str, bytes]]) -> tuple[dict, set[str]]:
    draw_calls = set()
    character_texture_refs = set()
    reviewed_runtime_modules = 0
    local_pngs = set()
    for filename, raw in files:
        try:
            checked = qa_asset_gate.check_source(filename, raw)
        except qa_asset_gate.AssetGateError as exc:
            raise QAFailure(str(exc)) from exc
        local_pngs.update(checked.local_pngs)
        if checked.reviewed_refs:
            reviewed_runtime_modules += 1
        for ref in RAYLIB_REF.findall(checked.code):
            if ref in checked.reviewed_refs:
                if filename == CHARACTER_TEXTURE_SOURCE:
                    character_texture_refs.add(ref)
                continue
            if ref.startswith("Draw"):
                if ref not in DRAW_ALLOWED:
                    raise QAFailure(f"{filename}: unsupported Raylib drawing call {ref}")
                draw_calls.add(ref)
            if ref == "LoadImageFromScreen" and filename in FRAME_READBACK_SOURCES:
                continue  # Framebuffer readback for QA or F2 export, not an artwork texture.
            if ref.startswith(("Load", "UpdateTexture", "GenTexture", "GenImage", "SetShader", "SetShapesTexture", "BeginShader", "BeginTexture")):
                raise QAFailure(f"{filename}: {ref} violates geometry-only rendering")
    if not draw_calls:
        raise QAFailure("No geometry-only drawing calls found")
    data = {"draw_calls": sorted(draw_calls), "reviewed_runtime_modules": reviewed_runtime_modules}
    if character_texture_refs:
        data["character_texture_refs"] = sorted(character_texture_refs)
    return data, local_pngs


def audit_source(work: Path) -> dict:
    files, digest = source_inputs()
    forwarders = source_forwarder_count(files)
    data, _ = audited_geometry(files)
    try:
        inventory = qa_asset_gate.tracked_source_inventory(ROOT)
    except (ValueError, OSError) as exc:
        raise QAFailure(str(exc)) from exc
    data.update({"source_files": len(files), "source_sha256": digest, **inventory})
    if forwarders is not None:
        data["root_test_forwarders"] = forwarders
    (work / "geometry.json").write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    return data


def checked_executable_payload(executable: Path, local_pngs: set[str]) -> dict:
    try:
        known = qa_asset_gate.read_known_local_sheets(ROOT, local_pngs)
        return qa_asset_gate.scan_executable_payload(
            executable, known, require_pe=sys.platform == "win32" or executable.suffix.casefold() == ".exe")
    except (ValueError, OSError) as exc:
        raise QAFailure(str(exc)) from exc


def negative_case(work: Path) -> dict:
    fixture = work / "expected-black.png"
    fixture.write_bytes(png_fixture(64, 44, lambda x, y: (0, 0, 0)))
    try:
        inspect_png(fixture, (64, 44))
    except QAFailure as exc:
        if "Blank or low-content" not in str(exc):
            raise
    else:
        raise QAFailure("Detector accepted an intentionally black PNG")

    # Exercise an actual child process with successful exit status, then check
    # that the same log predicate used by the real executable turns it red.
    fixture_command = [sys.executable, "-I", "-c", "print('ERROR: expected QA fixture', flush=True)"]
    try:
        run_logged(fixture_command, work, work / "expected-error.log", 10)
    except QAFailure as exc:
        if "Failure in logs despite process return status" not in str(exc):
            raise
    else:
        raise QAFailure("Detector accepted intentional ERROR with exit code zero")
    return {"expected_black_rejected": True, "expected_error_exit_0_rejected": True,
            "fixture_images": ["validator-negatives/expected-black.png"],
            "fixture_logs": ["validator-negatives/expected-error.log"]}


def self_test(run_dir: Path) -> None:
    def must_fail(action, token: str) -> None:
        try:
            action()
        except QAFailure as exc:
            if token not in str(exc):
                raise QAFailure(f"Self-test expected {token!r}, got {exc!r}") from exc
        else:
            raise QAFailure(f"Self-test failed to catch {token!r}")

    # Temporary files stay in the project and are removed by our owned TemporaryDirectory.
    with tempfile.TemporaryDirectory(prefix="verifier-", dir=run_dir) as directory:
        path = Path(directory) / "fixture.png"
        varied = lambda x, y: ((x * 7) % 256, (y * 5) % 256, ((x + y) * 3) % 256)
        hashes = set()
        for kind in range(5):
            path.write_bytes(png_fixture(64, 44, varied, kind))
            hashes.add(inspect_png(path, (64, 44)).pixel_sha256)
        if len(hashes) != 1:
            raise QAFailure("Filter variants decoded to different pixels")
        must_fail(lambda: inspect_png(path, (63, 44)), "Expected")
        bad_crc = bytearray(path.read_bytes())
        bad_crc[-1] ^= 1
        path.write_bytes(bad_crc)
        must_fail(lambda: inspect_png(path, (64, 44)), "CRC")
        path.write_bytes(png_fixture(64, 44, lambda x, y: (0, 0, 0)))
        must_fail(lambda: inspect_png(path, (64, 44)), "Blank")
        path.write_bytes(png_fixture(64, 44, lambda x, y: (135, 156, 93)))
        must_fail(lambda: inspect_png(path, (64, 44)), "low-content")
        path.write_bytes(png_fixture(64, 44, lambda x, y: (0, 0, 0) if x >= 60 else varied(x, y)))
        must_fail(lambda: inspect_png(path, (64, 44)), "Black edge on right")
        must_fail(lambda: ensure_clean_log("INFO: Started\nERROR: simulated crash\n"), "Failure in logs")
        must_fail(lambda: ensure_clean_log("status\nQA_TEST_FAIL: simulated mismatch\n"), "Failure in logs")
        ensure_clean_log("INFO: Finished with 0 errors\nQA_TEST_PASS\n")
    print("PASS verifier self-test (five PNG filters, wrong size, CRC, black/flat frames, viewport borders, error flags)", flush=True)


def render_suite(summary: dict, run: Path, executable: Path, *, timeout: float,
                 min_fps: float | None, max_p95: float | None, extended: bool, required_round: int) -> bool:
    ok = True
    for size in (*RESOLUTIONS, COMPACT_RESOLUTION):
        dimension = f"{size[0]}x{size[1]}"
        scenes = ["farm", "town"]
        if size in RESOLUTIONS:
            scenes.append("farm-night")
            if extended:
                scenes.extend(("panorama", "weather", "snow"))
            if required_round >= 4:
                scenes.append("rare")
        if size == RESOLUTIONS[-1]:
            scenes.append("stress")
            if required_round >= 7:
                scenes.append("paced")
            if required_round >= 8:
                scenes.append("paced-long")
        hashes = set()
        for scene in scenes:
            name = f"{scene}-{dimension}"
            passed = output_case(
                summary, name, run / name,
                lambda work, scene=scene: visual_case(
                    executable, work, scene, size, timeout,
                    PACED_MIN_FPS if scene in ("paced", "paced-long") else min_fps,
                    PACED_MAX_P95_MS if scene in ("paced", "paced-long") else max_p95,
                    require_pacer=required_round >= 22 and scene in ("paced", "paced-long"),
                ),
            )
            ok = passed and ok
            shot = summary["cases"][name]
            digest = shot.get("pixel_sha256")
            if digest is None:
                continue
            if digest in hashes:
                message = f"{scene} emitted pixels identical to an earlier capture"
                summary["cases"][f"different-scenes-{dimension}"] = {
                    "status": "fail", "error": message, "started_at_utc": utc_now(), "case_seconds": 0.0,
                }
                print(f"FAIL different-scenes-{dimension}: {message}", flush=True)
                ok = False
            hashes.add(digest)
            if scene == "farm-night":
                day = summary["cases"][f"farm-{dimension}"]
                if "median_luminance" in day:
                    delta = day["median_luminance"] - shot["median_luminance"]
                    shot["median_luminance_drop_vs_day"] = delta
                    if delta < 8:
                        message = f"Night frame is not meaningfully darker than Farm day (median drop {delta})"
                        print(f"FAIL lighting-{dimension}: {message}", flush=True)
                        summary["cases"][f"lighting-{dimension}"] = {
                            "status": "fail", "error": message, "started_at_utc": utc_now(), "case_seconds": 0.0,
                        }
                        ok = False
        panel_name = f"panels-{dimension}"
        panel_ok = output_case(
            summary, panel_name, run / panel_name,
            lambda work: panel_case(executable, work, size, timeout, hashes),
        )
        ok = panel_ok and ok
        if extended and size == RESOLUTIONS[0]:
            day_panels = summary["cases"][panel_name].get("images", {})
            day_hashes = hashes | {value["pixel_sha256"] for value in day_panels.values()}
            name = f"night-panels-{dimension}"
            def night_panels_case(work: Path) -> dict:
                result = panel_case(executable, work, size, timeout, day_hashes, night=True)
                night_shop = result["images"]["qa-night-shop.png"]
                if "qa-shop.png" not in day_panels:
                    raise QAFailure("No daytime shop reference available for comparison")
                day_shop = day_panels["qa-shop.png"]
                edge_drop = day_shop["edge_median_luminance"] - night_shop["edge_median_luminance"]
                center_drop = day_shop["central_median_luminance"] - night_shop["central_median_luminance"]
                if edge_drop < 5 or center_drop > 12:
                    raise QAFailure(
                        f"Expected dark surroundings without dimming shop controls "
                        f"(edge luminance drop {edge_drop}; panel drop {center_drop})"
                    )
                result.update(outer_luminance_drop=edge_drop, panel_luminance_drop=center_drop)
                return result
            night_ok = output_case(summary, name, run / name, night_panels_case)
            ok = night_ok and ok
        if required_round >= 4 and size == COMPACT_RESOLUTION:
            name = f"rare-bag-{dimension}"
            day_panels = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in day_panels.values()}
            rare_ok = output_case(summary, name, run / name,
                                  lambda work: panel_case(executable, work, size, timeout, refs, rare=True))
            ok = rare_ok and ok
        if required_round >= 5 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"daybook-{dimension}"
            day_panels = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in day_panels.values()}
            daybook_ok = output_case(summary, name, run / name,
                                     lambda work: panel_case(executable, work, size, timeout, refs, daybook=True))
            ok = daybook_ok and ok
        if required_round >= 7 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"dusk-review-{dimension}"
            day_panels = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in day_panels.values()}
            dusk_ok = output_case(summary, name, run / name,
                                  lambda work: panel_case(executable, work, size, timeout, refs, dusk=True))
            ok = dusk_ok and ok
        if required_round >= 8 and size == COMPACT_RESOLUTION:
            name = f"pause-{dimension}"
            day_panels = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in day_panels.values()}
            pause_ok = output_case(summary, name, run / name,
                                   lambda work: panel_case(executable, work, size, timeout, refs, pause=True))
            ok = pause_ok and ok
        if required_round >= 10 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"overnight-panels-{dimension}"
            day_panels = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in day_panels.values()}
            panels_ok = output_case(summary, name, run / name,
                                    lambda work: panel_case(executable, work, size, timeout, refs, overnight=True))
            ok = panels_ok and ok
        if required_round >= 10 and size == RESOLUTIONS[0]:
            name = f"lighting-{dimension}"
            lighting_ok = output_case(summary, name, run / name,
                                      lambda work: lighting_case(executable, work, size, timeout))
            ok = lighting_ok and ok
        if required_round >= 11 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"comfort-panels-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            comfort_ok = output_case(summary, name, run / name,
                                     lambda work: panel_case(executable, work, size, timeout, refs, comfort=True))
            ok = comfort_ok and ok
        if required_round >= 11 and size in RESOLUTIONS:
            name = f"high-contrast-{dimension}"
            contrast_ok = output_case(summary, name, run / name,
                                      lambda work: high_contrast_case(executable, work, size, timeout, hashes))
            ok = contrast_ok and ok
        if required_round >= 12 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"artisan-panels-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            artisan_ok = output_case(summary, name, run / name,
                                     lambda work: panel_case(executable, work, size, timeout, refs, artisan=True))
            ok = artisan_ok and ok
        if required_round >= 13 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"hotbar-panel-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            hotbar_ok = output_case(summary, name, run / name,
                                    lambda work: panel_case(executable, work, size, timeout, refs, hotbar=True))
            ok = hotbar_ok and ok
        if required_round >= 14 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"profile-panels-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            profile_ok = output_case(summary, name, run / name,
                                     lambda work: panel_case(executable, work, size, timeout, refs, profile=True))
            ok = profile_ok and ok
        if required_round >= 15 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"vietnamese-guide-panels-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            vi_ok = output_case(summary, name, run / name,
                                lambda work: panel_case(executable, work, size, timeout, refs, vi_guide=True))
            ok = vi_ok and ok
        if required_round >= 16 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"photo-studio-preview-{dimension}"
            studio_ok = output_case(summary, name, run / name,
                                    lambda work: photo_studio_captures(executable, work, size, timeout))
            ok = studio_ok and ok
        if required_round >= 17 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"festival-scenes-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            festival_ok = output_case(summary, name, run / name,
                                      lambda work: panel_case(executable, work, size, timeout, refs, festival=True))
            ok = festival_ok and ok
        if required_round >= 18 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"courier-order-panels-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            orders_ok = output_case(summary, name, run / name,
                                    lambda work: panel_case(executable, work, size, timeout, refs, orders=True))
            ok = orders_ok and ok
        if required_round >= 19 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"walking-route-scenes-{dimension}"
            route_ok = output_case(summary, name, run / name,
                                   lambda work: route_visual_case(executable, work, size, timeout))
            ok = route_ok and ok
        if required_round >= 20 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"farm-chest-scenes-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            chest_ok = output_case(summary, name, run / name,
                                   lambda work: panel_case(executable, work, size, timeout, refs, chest=True))
            ok = chest_ok and ok
        if required_round >= 21 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"focus-assist-scenes-{dimension}"
            focus_ok = output_case(summary, name, run / name,
                                   lambda work: focus_visual_case(executable, work, size, timeout, strict_single_cue=required_round >= 30))
            ok = focus_ok and ok
        if required_round >= 22 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"scenery-view-parity-{dimension}"
            view_ok = output_case(summary, name, run / name,
                                  lambda work: scenery_pixel_parity(executable, work, size, timeout))
            ok = view_ok and ok
        if required_round >= 23 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"animal-care-panels-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            care_ok = output_case(summary, name, run / name,
                                  lambda work: panel_case(executable, work, size, timeout, refs, care=True))
            ok = care_ok and ok
        if required_round >= 24 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"localized-ui-panels-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            locale_ok = output_case(summary, name, run / name,
                                    lambda work: panel_case(executable, work, size, timeout, refs, localized=True))
            ok = locale_ok and ok
        if required_round >= 25 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"practice-scenes-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            practice_ok = output_case(summary, name, run / name,
                                       lambda work: panel_case(executable, work, size, timeout, refs, practice=True))
            ok = practice_ok and ok
        if required_round >= 26 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"controls-reference-panels-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            controls_ok = output_case(summary, name, run / name,
                                      lambda work: panel_case(executable, work, size, timeout, refs, controls=True))
            ok = controls_ok and ok
        if required_round >= 29 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"window-pause-scenes-{dimension}"
            window_ok = output_case(summary, name, run / name,
                                    lambda work: window_pause_visual(executable, work, size, timeout))
            ok = window_ok and ok
        if required_round >= 30 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"focus-precision-scenes-{dimension}"
            precision_ok = output_case(summary, name, run / name,
                                       lambda work: focus_precision_visual(executable, work, size, timeout))
            ok = precision_ok and ok
        if required_round >= 32 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"profile-picker-scenes-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            picker_ok = output_case(summary, name, run / name,
                                    lambda work: panel_case(executable, work, size, timeout, refs, picker=True))
            ok = picker_ok and ok
        if required_round >= 33 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"save-review-panels-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            review_ok = output_case(summary, name, run / name,
                                    lambda work: panel_case(executable, work, size, timeout, refs, review=True))
            ok = review_ok and ok
        if required_round >= 39 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"market-outlook-panels-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            outlook_ok = output_case(summary, name, run / name,
                                     lambda work: panel_case(executable, work, size, timeout, refs, outlook=True))
            ok = outlook_ok and ok
        if required_round >= 40 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"secondary-vietnamese-panels-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            second_ok = output_case(summary, name, run / name,
                                    lambda work: panel_case(executable, work, size, timeout, refs, locale_secondary=True))
            ok = second_ok and ok
        if required_round >= 42 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"start-vietnamese-panels-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            start_ok = output_case(summary, name, run / name,
                                   lambda work: panel_case(executable, work, size, timeout, refs, locale_start=True))
            ok = start_ok and ok
        if required_round >= 43 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"panel-pins-panels-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            extras_ok = output_case(summary, name, run / name,
                                    lambda work: panel_case(executable, work, size, timeout, refs, panel_pin=True))
            ok = extras_ok and ok
        if required_round >= 44 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"chest-review-panels-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            extras_ok = output_case(summary, name, run / name,
                                    lambda work: panel_case(executable, work, size, timeout, refs, chest_review=True))
            ok = extras_ok and ok
        if required_round >= 45 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"studio-weather-panels-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            extras_ok = output_case(summary, name, run / name,
                                    lambda work: studio_weather_captures(executable, work, size, timeout))
            ok = extras_ok and ok
        if required_round >= 46 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"bag-search-panels-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            extras_ok = output_case(summary, name, run / name,
                                    lambda work: panel_case(executable, work, size, timeout, refs, bag_search=True))
            ok = extras_ok and ok
        if required_round >= 47 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"vi-guide-large-panels-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            extras_ok = output_case(summary, name, run / name,
                                    lambda work: panel_case(executable, work, size, timeout, refs, vi_guide_large=True))
            ok = extras_ok and ok
        if required_round >= 48 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"journal-summary-panels-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            journal_ok = output_case(summary, name, run / name,
                                     lambda work: panel_case(executable, work, size, timeout, refs, journal_summary=True))
            ok = journal_ok and ok
        if required_round >= 49 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"read-dismiss-panels-{dimension}"
            current = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in current.values()}
            dismiss_ok = output_case(summary, name, run / name,
                                     lambda work: read_dismiss_visual(executable, work, size, timeout, refs))
            ok = dismiss_ok and ok
        if required_round >= 50 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"render-frame-parity-{dimension}"
            parity_ok = output_case(summary, name, run / name,
                                    lambda work: render_frame_parity_visual(executable, work, size, timeout))
            ok = parity_ok and ok
    return ok


QA_ROUND_HELP = {
    4: "Require isolated V1 migration and rare-crop visuals",
    5: "Require real-MAIN exit saves, conflict snapshots, and Daybook",
    6: "Require virtual controller, F2 photo, and strict CLI cases",
    7: "Require dusk review, isolated bed autosave, and paced stress",
    8: "Require Pause, dusk conflict, and long paced benchmark",
    9: "Require native-input starter walkthrough",
    10: "Require calendar/save health and lighting QA",
    11: "Require explicit options persistence, compost, and contrast",
    12: "Require artisan UI and both legacy-to-V3 migrations",
    13: "Require persisted custom hotbar and V2 preference checks",
    14: "Require named profile isolation, path negatives, and profile view",
    15: "Require three Vietnamese guide tabs and accented layout checks",
    16: "Require Photo Studio native replay, clean/overlay and storage fixtures",
    17: "Require seasonal festivals, all timing boundaries and read-only replay",
    18: "Require courier orders, native handoff and V1/V2/V3 to V4",
    19: "Require walking route solver, save isolation and visible route toggle",
    20: "Require farmhouse chest, isolated profile reload, and V1-V4 to V6",
    21: "Require exact Focus Assist selection, V5 non-mutation and marker movement",
    22: "Require exact native and independent scenery pixel parity",
    23: "Require read-only Animal Care status, feed/collection preview and V5 transience",
    24: "Require localized HUD/panels and independent V3 preferences",
    25: "Require separate practice lessons, isolated sentinels and forbidden named profiles",
    26: "Require all four Controls directory pages and read-only save shortcuts",
    27: "Require real Windows sibling save-write contention and fresh post-release write",
    28: "Require 20 exact cross-system headless replays",
    29: "Require simulated focus-pause safety, V5 in-memory invariance and distinct recovery states",
    30: "Require a single visible Focus cue and exact clickable actions",
    31: "Require 20 exact native simulated controller chord scenarios",
    32: "Require bounded name-only profile catalog, plain picker and CLI restrictions",
    33: "Require read-only save comparison, validated projections, and both capture sizes",
    34: "Require headless paired pacing diagnostic and provenance checks",
    35: "Require frame pacer tests and report either valid Windows backend at the original gates",
    36: "Require pure Git release scope, state, audit and receipt checks",
    37: "Require UTF-8 five-part Vietnamese guide and native shortcut context replay",
    38: "Require 20 exact simulated mouse checks without files",
    39: "Require seven-day outlook model, native read-only controls and both panel sizes",
    40: "Require exact Vietnamese panel text tests and both capture sizes",
    41: "Require exact idle pacing contract while unchanged active 60 cap still gates release",
    42: "Require exact Vietnamese start and read-only board coverage",
    43: "Require panel-pins pure, native and both visual sizes",
    44: "Require chest-review pure, native and both visual sizes",
    45: "Require studio-weather pure, native and both visual sizes",
    46: "Require bag-search pure, native and both visual sizes",
    47: "Require vi-guide-large pure, native and both visual sizes",
    48: "Require exact Daybook summary rules, mouse replay and both screenshot sizes",
    49: "Require visible read-only close controls and exact mouse dismissals",
    50: "Require exact RGBA render parity",
}


def round_evidence(required_round: int) -> dict[str, bool]:
    return {f"round{n}": required_round >= n for n in QA_ROUND_HELP}


def apply_rounds(args: argparse.Namespace) -> int:
    highest = max(args.rounds or (), default=0)
    for flag, enabled in round_evidence(highest).items():
        setattr(args, flag, enabled)
    args.extended = args.extended or highest >= min(QA_ROUND_HELP)
    return highest


FOCUSED_SAVE_HEADLESS = ("save-backup", "save-export", "save-settings", "save-lease",
                        "save-recovery", "save-path-guards", "profile-paths")
FOCUSED_HEADLESS = ("gameplay", "practice-safety", "render-parity", "validators", "localized-launch") + FOCUSED_SAVE_HEADLESS
FOCUSED_NATIVE = ("practice-ui", "practice-scenes", "profile-isolation", "save-recovery-ui", "playtest-smoke", "end-to-end", "combined-workflows")


def focused_gameplay(executable: Path, work: Path, timeout: float) -> dict:
    output, elapsed = run_logged([str(executable), "--test"], work, work / "runtime.log", timeout)
    if not PASS_MARKER.search(output) or {path.name for path in work.iterdir()} != {"runtime.log"}:
        raise QAFailure("Focused gameplay did not complete without writing additional game files")
    return {"reported_passes": len(PASS_LINE.findall(output)), "elapsed_seconds": round(elapsed, 3)}


def compiler_for(override: Path | None) -> Path:
    found = override if override is not None else shutil.which("odin")
    if found is None:
        raise QAFailure("Could not find Odin on PATH; pass --odin with the exact compiler location")
    try:
        path = Path(found).resolve(strict=True)
    except (OSError, ValueError, RuntimeError) as exc:
        raise QAFailure(f"Odin compiler path is not accessible: {found}") from exc
    if path.name.lower() not in {"odin", "odin.exe"} or not path.is_file():
        raise QAFailure("--odin must name a regular Odin compiler called odin or odin.exe")
    return path


def executable_digest(executable: Path) -> str:
    digest = hashlib.sha256()
    with executable.open("rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def verify_executable_digest(executable: Path, expected: str) -> dict:
    actual = executable_digest(executable)
    if actual != expected:
        raise QAFailure("Game executable changed during QA; rebuild or retry against an unmodified binary")
    return {"executable_sha256": actual, "unchanged_through_last_case": True}


def compile_candidate(run: Path, override: Path | None, timeout: float) -> tuple[Path, dict]:
    executable = run / ("cozy_farm.exe" if sys.platform == "win32" else "cozy_farm")
    inputs, source_hash = source_inputs()
    _, local_pngs = audited_geometry(inputs)
    stage = run / "source-build"
    try:
        qa_asset_gate.tracked_source_inventory(ROOT)
        qa_asset_gate.stage_odin_source(stage, inputs)
    except (ValueError, OSError) as exc:
        raise QAFailure(str(exc)) from exc
    compiler = compiler_for(override)
    details, _ = run_logged([str(compiler), "version"], run, run / "compiler.log", timeout)
    version = next((line.strip() for line in details.splitlines() if line.strip()), "")
    if not version:
        raise QAFailure("Odin did not report a compiler version (see compiler.log)")
    command = [str(compiler), "build", ".", f"-out:{executable}", "-o:speed"]
    if sys.platform == "win32":
        command.append("-thread-count:2")
    run_logged(command, stage, run / "build.log", timeout)
    if not executable.is_file():
        raise QAFailure("Compiler completed without generating the requested executable")
    try:
        qa_asset_gate.verify_exact_source_stage(stage, inputs)
    except (ValueError, OSError) as exc:
        raise QAFailure(f"The asset-free compiler source stage changed during build: {exc}") from exc
    payload = checked_executable_payload(executable, local_pngs)
    return executable, {"compiler_path": str(compiler), "compiler_version": version, "compiler_log": "compiler.log",
                        "asset_free_stage_source_sha256": source_hash, "asset_payload": payload}


def build_only(run: Path, args: argparse.Namespace) -> int:
    summary = {"scope": "build-only", "release_eligible": False, "timestamp_utc": run.name, "cases": {}}
    try:
        before = source_inputs()[1]
        executable, compiler = compile_candidate(run, args.odin, args.timeout)
        if source_inputs()[1] != before:
            raise QAFailure("Odin sources changed during this build; rerun after the workspace is stable")
        inspected_sha = executable_digest(executable)
        if ("asset_payload" in compiler and
            compiler["asset_payload"]["inspected_executable_sha256"] != inspected_sha):
            raise QAFailure("Executable changed after its asset-payload scan")
        summary["cases"]["build"] = {
            "status": "pass", "built_now": True, "executable": executable.name,
            "executable_sha256": inspected_sha, "compiled_source_sha256": before, **compiler,
        }
        summary["status"] = "pass"
        print(f"QA_EXECUTABLE={executable}", flush=True)
    except (OSError, QAFailure) as exc:
        summary["cases"]["build"] = {"status": "fail", "error": str(exc), "error_type": type(exc).__name__}
        summary["status"] = "fail"
        print(f"FAIL build: {exc}", file=sys.stderr)
    atomic_json(run / "diagnostic.json", summary)
    print(f"QA_DIAGNOSTIC=qa-results/{run.name}/diagnostic.json (not eligible for release)", flush=True)
    return 0 if summary["status"] == "pass" else 1


ROUND5_MARKER = "qa-round5-synthetic.marker"


def round5_save_case(exe: Path, work: Path, name: str, timeout: float) -> dict:
    """Only generate tiny fixtures under the guarded QA case directory."""
    (work / ROUND5_MARKER).write_bytes(b"synthetic-round5-fixtures")
    log = work / "runtime.log"
    guard_targets = []
    if name == "save-path-guards":
        for stem, alias in (("main", "cozy-save.json"), ("backup", "qa-good-primary.json.bak"),
                            ("options", "cozy-options.json")):
            target, _, _ = scoped_qa_directory_link(work, stem, timeout, link_name=alias)
            guard_targets.append(target)
        control = work / "qa-good-primary.json"
        control.write_bytes(b"synthetic primary bytes; not parsed")
        flags, expected = ("--test-save-path-guards",), 5
    elif name == "save-recovery-ui":
        flags, expected = ("--test-save-safety-ui", "--width=960", "--height=600"), 12
    else:
        flags, expected = ("--test-save-safety",), 23
    output, elapsed = run_logged([str(exe), *flags], work, log, timeout)
    count = len(PASS_LINE.findall(output))
    if count < expected or not PASS_MARKER.search(output):
        raise QAFailure(f"Save safety verification incomplete in {name}")
    if guard_targets and (any(list(target.iterdir()) for target in guard_targets) or
                          control.read_bytes() != b"synthetic primary bytes; not parsed"):
        raise QAFailure("A guarded redirect or the synthetic regular primary changed")
    result = {"reported_passes": count, "elapsed_seconds": round(elapsed, 3), "synthetic_only": True}
    if name == "save-recovery-ui":
        image = "qa-recovery-preview.png"
        result.update(image=image, metrics=asdict(inspect_png(work / image, (960, 600))))
    return result


def focused_save_case(exe: Path, work: Path, name: str, timeout: float) -> dict:
    if name in ("save-recovery", "save-recovery-ui", "save-path-guards"):
        return round5_save_case(exe, work, name, timeout)
    if name == "save-lease":
        return write_lease_case(exe, work, timeout)
    if name in ("profile-paths", "profile-isolation"):
        return profile_case(exe, work, "profile-path-validation" if name == "profile-paths" else "named-profile-isolation",
                            timeout, save_schema=6)
    flag = {"save-backup": "--test-save-backup", "save-export": "--test-save-export",
            "save-settings": "--test-settings"}[name]
    output, elapsed = run_logged([str(exe), flag], work, work / "runtime.log", timeout)
    count = len(PASS_LINE.findall(output))
    if not count or not PASS_MARKER.search(output):
        raise QAFailure(f"{name} did not reach its pass marker")
    return {"reported_passes": count, "elapsed_seconds": round(elapsed, 3), "synthetic_only": True}


PLAYTEST_FLAGS = {
    "keyboard": "--test-playtest-keyboard",
    "virtual-pad": "--test-playtest-pad",
    "profiles": "--test-playtest-profile",
}


def playtest_time_left(deadline: float, maximum: float) -> float:
    seconds = min(maximum, deadline - time.monotonic())
    if seconds < 0.5:
        raise QAFailure("Playtest deadline reached before the next process could start")
    return seconds


def playtest_route(executable: Path, work: Path, route: str, timeout: float, deadline: float) -> dict:
    (work / SMOKE_MARKER_NAME).write_bytes(SMOKE_MARKER_BYTES)
    log = work / "runtime.log"
    name = PLAYTEST_FLAGS[route]
    width, height = SMOKE_SIZE
    command = [str(executable), name, f"--width={width}", f"--height={height}"]
    output, elapsed = run_logged(command, work, log, playtest_time_left(deadline, timeout))
    stages = playtest_stages_from_log(output)
    if not PASS_MARKER.search(output):
        raise QAFailure(f"{route} did not complete the expected scripted checkpoint sequence")
    try:
        playtest_validate_stages(route, stages)
    except ValueError as exc:
        raise QAFailure(f"{route}: {exc}") from exc
    playtest_time_left(deadline, timeout)
    expected_images = PLAYTEST_IMAGES[route]
    verify_viewports(output, SMOKE_SIZE, len(expected_images))
    extra_paths = set()
    assertions = len(PASS_LINE.findall(output))
    detail = {}
    if route == "profiles":
        reopen = work / "reopen.log"
        later, seconds = run_logged([str(executable), "--test-playtest-profile-reopen"],
                                    work, reopen, playtest_time_left(deadline, timeout))
        secondary = playtest_stages_from_log(later)
        if not PASS_MARKER.search(later) or [row["id"] for row in secondary] != ["profile-reopen"]:
            raise QAFailure("Fresh process did not reload the generated named profile")
        stages += secondary
        try:
            playtest_validate_stages(route, stages, reopened=True)
        except ValueError as exc:
            raise QAFailure(f"{route}: {exc}") from exc
        playtest_time_left(deadline, timeout)
        elapsed += seconds
        assertions += len(PASS_LINE.findall(later))
        extra_paths.update(("reopen.log", "cozy-save.json", "profiles/",
                            "profiles/cozy-qa-orchard.json", "profiles/cozy-qa-orchard.json.bak"))
        detail.update(profile_reopened_in_separate_process=True, generated_main_bytes_preserved=True)
    if route == "virtual-pad":
        hardware = R6_STAGE_NOTE.search(output)
        if not hardware:
            raise QAFailure("Virtual-pad playtest did not state its optional R6 handoff capability")
        detail["r6_handoff"] = hardware.group(1)
    files = {log.name, SMOKE_MARKER_NAME, *expected_images, *extra_paths}
    try:
        found = playtest_relative_tree(work)
    except ValueError as exc:
        raise QAFailure(str(exc)) from exc
    if found != files:
        raise QAFailure(f"{route} emitted unexpected files or omitted an artifact")
    images = {}
    for name in expected_images:
        playtest_time_left(deadline, timeout)
        image = work / name
        # A 960x600 RGBA image is ~2.2 MiB raw. Limit input allocation as
        # well as artifact decoding when validating caller-provided binaries.
        if image.stat().st_size > 4 * 1024 * 1024:
            raise QAFailure(f"{name} exceeds the compact playtest image budget")
        images[name] = asdict(inspect_png(image, SMOKE_SIZE))
    if time.monotonic() > deadline:
        raise QAFailure("Playtest deadline reached while verifying native evidence")
    timing_notes = re.findall(r"(?m)^PLAYTEST_WALK_TICKS=(\d+) PLAYTEST_WALK_PRESENTS=(\d+)\s*$", output)
    if timing_notes:
        steps = sum(int(engine) for engine, _ in timing_notes)
        draws = sum(int(visible) for _, visible in timing_notes)
        if not 0 < draws <= steps:
            raise QAFailure("Invalid playtest walk presentation evidence")
        detail.update(walk_steps=steps, walk_presented=draws)
    if len({v["pixel_sha256"] for v in images.values()}) != len(images):
        raise QAFailure(f"{route} screenshots duplicate the same frame")
    for artifact in ("qa-playtest-market-en.png", "qa-playtest-market-handover.png", "qa-playtest-picker.png"):
        if artifact in images and images[artifact]["central_cream_percent"] < 18:
            raise QAFailure("Scripted panel checkpoint is missing the intended visible overlay")
    return {"reported_passes": assertions, "elapsed_seconds": round(elapsed, 3),
            "stages": stages, "images": images, **detail}


def playtest_failure_stages(work: Path) -> list[dict]:
    stages = []
    for file in ("runtime.log", "reopen.log"):
        path = work / file
        if path.is_file():
            # Only QA output, not saved progress; limit what is parsed during failure.
            with path.open("rb") as log:
                limit = 64 * 1024
                length = log.seek(0, os.SEEK_END)
                log.seek(max(0, length - limit))
                stages.extend(playtest_stages_from_log(log.read(limit).decode("utf-8", errors="replace")))
    return stages


def playtest_bundle(executable: Path, work: Path, timeout: float, budget: float) -> dict:
    began = time.monotonic()
    deadline = began + budget
    original_digest = executable_digest(executable)
    result = {"recipe": "playtest-smoke", "scope": "scripted-native-diagnostic", "release_eligible": False,
              "time_budget_seconds": budget, "viewport": list(SMOKE_SIZE), "cases": {},
              "evidence": playtest_evidence_scope(original_digest)}
    ok = True
    for route in PLAYTEST_FLAGS:
        folder = work / route
        if deadline - time.monotonic() < 0.5:
            result["cases"][route] = {"status": "not-run", "skip_reason": "overall playtest budget exhausted",
                                      "missing_stages": playtest_missing_stages(route, [])}
            ok = False
            continue
        def run_route(_work, name=route):
            verify_executable_digest(executable, original_digest)
            return playtest_route(executable, _work, name, timeout, deadline)
        passed = output_case(result, route, folder, run_route)
        entry = result["cases"][route]
        if not passed:
            observed = playtest_failure_stages(folder) if folder.is_dir() else []
            entry["stages"] = observed
            entry["last_stage"] = observed[-1] if observed else None
        entry["missing_stages"] = playtest_missing_stages(route, entry.get("stages", []))
        ok = passed and ok
    try:
        verify_executable_digest(executable, original_digest)
        result["nested_artifact_integrity"] = "pass"
    except (OSError, QAFailure) as exc:
        result["nested_artifact_integrity"] = "fail"
        result["artifact_error"] = str(exc)
        ok = False
    finished = time.monotonic()
    result["elapsed_seconds"] = round(finished - began, 3)
    result["budget_exhausted"] = finished > deadline
    result["status"] = "pass" if ok and not result["budget_exhausted"] else "fail"
    report_name = "playtest-report.json"
    atomic_json(work / report_name, result)
    if result["status"] != "pass":
        raise QAFailure("Scripted playtest smoke incomplete; see playtest-report.json for missing stages, budget or artifact evidence")
    return {"playtest_report": f"{work.name}/{report_name}", "scripted_native": True,
            "human_hands_on_verified": False, "physical_controller_verified": False,
            "reported_passes": sum(item["reported_passes"] for item in result["cases"].values())}


def run_focused(run: Path, args: argparse.Namespace) -> int:
    executable = args.exe.resolve() if args.exe else None
    summary = {"focused": True, "scope": "diagnostic", "release_eligible": False, "timestamp_utc": run.name,
               "requested_suites": list(dict.fromkeys(args.focused)), "cases": {}}
    initial_digest = executable_digest(executable) if executable is not None else None
    ok = True
    graphics_blocked = False
    if args.graphics_host_probe and any(name in FOCUSED_NATIVE for name in summary["requested_suites"]):
        probe = "graphics-host-probe"
        ok = output_case(summary, probe, run / probe, lambda work: graphics_probe(executable, work, args.timeout))
        graphics_blocked = summary["cases"][probe].get("error_type") == "GraphicsHostUnavailable"
    for name in summary["requested_suites"]:
        if graphics_blocked and name in FOCUSED_NATIVE:
            summary["cases"][name] = {"status": "not-run", "skip_reason": "graphics host unavailable"}
            continue
        if name == "gameplay":
            case = lambda work: focused_gameplay(executable, work, args.timeout)
        elif name == "practice-safety":
            case = lambda work: practice_case(executable, work, "practice-safety", args.timeout)
        elif name == "render-parity":
            case = lambda work: render_frame_parity_logic(executable, work, args.timeout)
        elif name == "practice-ui":
            case = lambda work: practice_case(executable, work, "practice-native-replay", args.timeout)
        elif name == "practice-scenes":
            case = lambda work: panel_case(executable, work, (960, 600), args.timeout, set(), practice=True)
        elif name == "playtest-smoke":
            case = lambda work: playtest_bundle(executable, work, args.timeout, args.playtest_budget or SMOKE_DEFAULT_SECONDS)
        elif name == "end-to-end":
            from qa_end_to_end import run_bundle
            case = lambda work: run_bundle(sys.modules[__name__], executable, work, args.timeout)
        elif name == "localized-launch":
            from qa_end_to_end import clean_room_case
            case = lambda work: clean_room_case(sys.modules[__name__], executable, work, args.timeout)
        elif name == "combined-workflows":
            from qa_cross_features import run_bundle
            case = lambda work: run_bundle(sys.modules[__name__], executable, work, args.timeout)
        elif name in FOCUSED_SAVE_HEADLESS or name in ("save-recovery-ui", "profile-isolation"):
            case = lambda work: focused_save_case(executable, work, name, args.timeout)
        else:
            case = negative_case
        ok = output_case(summary, name, run / name, case) and ok
    if executable is not None:
        ok = output_case(summary, "artifact-integrity", run / "artifact-integrity",
                         lambda _work: verify_executable_digest(executable, initial_digest)) and ok
    summary["status"] = "pass" if ok else "fail"
    atomic_json(run / "diagnostic.json", summary)
    print(f"QA_DIAGNOSTIC=qa-results/{run.name}/diagnostic.json (not eligible for release)", flush=True)
    return 0 if ok else 1


_GRAPHICS_HOST_LINE = re.compile(
    r"(?im)^(?:WARNING|ERROR): (?:GLFW: )?(?:"
    r"(?:Error: [0-9]+ Description: )?.*DISPLAY environment variable is missing"
    r"|Failed to initialize GLFW"
    r"|GLFW: Failed to initialize the graphics device"
    r"|Could not initialize GLFW"
    r"|Could not open display)[ .!]*$"
)


class GraphicsHostUnavailable(QAFailure):
    pass


def graphics_probe(executable: Path, work: Path, timeout: float) -> dict:
    log = work / "runtime.log"
    try:
        output, elapsed = run_logged(
            [str(executable), "--qa-graphics-probe", "--width=960", "--height=600"],
            work, log, timeout,
        )
    except QAFailure:
        if log.is_file():
            with log.open("rb") as source:
                output = source.read(QA_LOG_LIMIT).decode("utf-8", "replace").replace("\r\n", "\n")
            if (_GRAPHICS_HOST_LINE.search(output) and "QA_GRAPHICS_READY" not in output
                    and not re.search(r"(?im)^(?:QA_TEST_FAIL|FAIL |(?:ERROR: )?assertion failed)", output)):
                raise GraphicsHostUnavailable("Graphics host could not initialize; native/visual QA not run")
        raise
    if (output.split().count("QA_GRAPHICS_READY") != 1 or
            {path.name for path in work.iterdir()} != {"runtime.log"}):
        raise QAFailure("Graphics host probe did not establish one native drawable frame")
    return {"elapsed_seconds": round(elapsed, 3), "drawable_frame": True}


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--exe", type=Path, help="Test this existing game binary instead of building")
    parser.add_argument("--odin", type=Path, help="Use this exact odin or odin.exe compiler instead of searching PATH")
    parser.add_argument("--build-only", action="store_true",
                        help="Build and hash the game without running it (diagnostic, not release evidence)")
    parser.add_argument("--extended", action="store_true",
                        help="Include demo save isolation, 300k-frame simulation, panorama/rain/snow")
    for number, help_text in QA_ROUND_HELP.items():
        parser.add_argument(f"--round{number}", dest="rounds", action="append_const", const=number, help=help_text)
    parser.add_argument("--run-id", help="Set a fresh UTC ID for a resumable companion workflow")
    parser.add_argument("--skip-visual", action="store_true", help="Run only gameplay assertions")
    parser.add_argument("--graphics-host-probe", action="store_true",
                        help="Try one native frame before graphical QA; skip remaining graphics only for recognized host failures")
    parser.add_argument("--self-test", action="store_true", help="Test the validator, not the game")
    parser.add_argument("--focused", action="append", choices=FOCUSED_HEADLESS + FOCUSED_NATIVE,
                        help="Run a named diagnostic suite (repeatable, cannot certify a release)")
    parser.add_argument("--focused-graphics", action="store_true",
                        help="Allow named graphical diagnostic suites to open local windows")
    parser.add_argument("--playtest-budget", type=float,
                        help="Total time budget for playtest-smoke (12–180 seconds; default: 90)")
    parser.add_argument("--min-fps", type=float, help="Fail visual cases whose reported average FPS is lower")
    parser.add_argument("--max-p95-ms", type=float, help="Fail visual cases whose reported p95 frame time is higher")
    parser.add_argument("--timeout", type=float, default=45, help="Timeout per build or game process, seconds")
    return parser


def main() -> int:
    # Redirected Windows stdout may use an ANSI code page although the project
    # path has combining characters (for example the Vietnamese OneDrive name).
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(errors="backslashreplace")
    parser = build_parser()
    args = parser.parse_args()
    snapshot = os.environ.get("COZY_QA_SNAPSHOT_SHA256")
    if snapshot is not None and not re.fullmatch(r"[0-9a-f]{64}", snapshot):
        parser.error("invalid inherited workflow SHA-256")
    required_round = apply_rounds(args)
    if not 0 < args.timeout < float("inf"):
        parser.error("--timeout must be finite and positive")
    if args.min_fps is not None and (not (0 < args.min_fps < float("inf")) or args.skip_visual):
        parser.error("--min-fps must be finite and positive and requires visual cases")
    if args.max_p95_ms is not None and (not (0 < args.max_p95_ms < float("inf")) or args.skip_visual):
        parser.error("--max-p95-ms must be finite and positive and requires visual cases")
    if args.graphics_host_probe and (args.skip_visual or args.build_only or args.self_test or (
            args.focused and not any(name in FOCUSED_NATIVE for name in args.focused))):
        parser.error("--graphics-host-probe applies only to native graphical QA")
    if args.playtest_budget is not None and (not SMOKE_MIN_SECONDS <= args.playtest_budget <= SMOKE_MAX_SECONDS or
                                             "playtest-smoke" not in (args.focused or ())):
        parser.error("--playtest-budget must be 12–180 seconds and requires --focused playtest-smoke")
    if args.focused:
        if required_round or args.extended or args.self_test or args.min_fps is not None or args.max_p95_ms is not None:
            parser.error("--focused cannot combine with matrix flags, thresholds, or --self-test")
        if any(name != "validators" for name in args.focused) and (not args.exe or not args.exe.is_file()):
            parser.error("--focused requires an existing --exe except for validators")
        if any(name in FOCUSED_NATIVE for name in args.focused) and (not args.focused_graphics or args.skip_visual):
            parser.error("Graphical focused suites require --focused-graphics and prohibit --skip-visual")
    elif args.focused_graphics:
        parser.error("--focused-graphics requires --focused")
    if args.build_only and (args.exe or args.focused or args.self_test or required_round or args.extended or
                            args.min_fps is not None or args.max_p95_ms is not None):
        parser.error("--build-only cannot combine with test, matrix, or existing binary options")
    if args.odin is not None and (args.exe or args.focused or args.self_test):
        parser.error("--odin applies only when QA builds a new game binary")
    root = qa_results_directory(ROOT)
    root.mkdir(exist_ok=True)
    timestamp = args.run_id or datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    if not re.fullmatch(r"[0-9]{8}T[0-9]{12}Z", timestamp):
        parser.error("--run-id must be a UTC timestamp such as 20261217T230000000000Z")
    run = root / timestamp
    if run.exists():
        parser.error("This run ID already exists; a QA run always uses a fresh directory")
    run.mkdir()
    if args.build_only:
        return build_only(run, args)
    if args.focused:
        return run_focused(run, args)
    if args.self_test:
        try:
            self_test(run)
        except (OSError, QAFailure) as exc:
            (run / "report.json").write_text(json.dumps({"status": "fail", "error": str(exc)}, indent=2) + "\n", encoding="utf-8")
            print(f"FAIL verifier: {exc}", file=sys.stderr)
            return 1
        (run / "report.json").write_text(json.dumps({"status": "pass", "case": "verifier-self-test"}, indent=2) + "\n", encoding="utf-8")
        return 0

    suite_start = time.perf_counter()
    readme = (ROOT / "README.md").read_bytes()
    (run / "tested-readme.md").write_bytes(readme)
    summary = {"timestamp_utc": timestamp, "started_at_utc": utc_now(), "cases": {},
               "readme_sha256": hashlib.sha256(readme).hexdigest(), "extended": args.extended,
               **round_evidence(required_round), "expected_progress_schema": 6 if args.round20 else (4 if args.round18 else (3 if args.round12 else 2)),
               "expected_options_schema": 3 if args.round24 else (2 if args.round13 else (1 if args.round11 else None)),
               "graphics_requested": not args.skip_visual, "workflow_snapshot_sha256": snapshot,
               "thresholds": {"average_fps_min": args.min_fps, "frame_p95_ms_max": args.max_p95_ms,
                              "paced_average_fps_min": PACED_MIN_FPS if args.round7 else None,
                              "paced_frame_p95_ms_max": PACED_MAX_P95_MS if args.round7 else None}}
    print(f"QA output: {run}", flush=True)
    executable = args.exe.resolve() if args.exe else run / ("cozy_farm.exe" if sys.platform == "win32" else "cozy_farm")
    geometry_ok = output_case(summary, "geometry-source", run / "geometry-source", audit_source)
    if args.round4 and not output_case(summary, "migration-fixtures", run / "migration-fixtures",
                                      lambda _work: check_migration_fixtures(ROOT)):
        summary.update(status="fail", elapsed_seconds=round(time.perf_counter() - suite_start, 3))
        atomic_json(run / "report.json", summary)
        print(f"QA_REPORT=qa-results/{timestamp}/report.json", flush=True)
        return 1
    try:
        summary["provenance"] = candidate_snapshot(ROOT)
    except (OSError, ValueError) as exc:
        summary["cases"]["candidate-provenance"] = {"status": "fail", "error": str(exc), "error_type": type(exc).__name__}
        summary.update(status="fail", elapsed_seconds=round(time.perf_counter() - suite_start, 3))
        atomic_json(run / "report.json", summary)
        print(f"QA_REPORT=qa-results/{timestamp}/report.json", flush=True)
        return 1
    build_started_at = utc_now()
    build_started = time.perf_counter()
    phase_started_at, phase_started = build_started_at, build_started
    try:
        compiler_info = {}
        if not geometry_ok:
            raise QAFailure("Source geometry/asset gate did not pass; refusing to run a candidate")
        if not args.exe:
            executable, compiler_info = compile_candidate(run, args.odin, args.timeout)
            if geometry_ok and source_inputs()[1] != summary["cases"]["geometry-source"]["source_sha256"]:
                raise QAFailure("Odin sources changed during this build; rerun after the workspace is stable")
        if not executable.is_file():
            raise QAFailure(f"Game executable not found: {executable}")
        if args.exe:
            _, local_pngs = audited_geometry(source_inputs()[0])
            compiler_info["asset_payload"] = checked_executable_payload(executable, local_pngs)
        inspected_sha = executable_digest(executable)
        if compiler_info.get("asset_payload", {}).get("inspected_executable_sha256") != inspected_sha:
            raise QAFailure("Executable changed after its asset-payload scan")
        summary["cases"]["build"] = {
            "status": "pass", "built_now": not bool(args.exe),
            "executable_sha256": inspected_sha, **compiler_info,
            "started_at_utc": build_started_at, "case_seconds": round(time.perf_counter() - build_started, 3),
            "build_log": "build.log" if not args.exe else None,
            "compiled_source_sha256": summary["cases"]["geometry-source"].get("source_sha256") if not args.exe else None,
        }
        print("PASS build" if not args.exe else "PASS existing executable located", flush=True)
        graphics_gate_ok = True
        if not args.skip_visual and args.graphics_host_probe:
            name = "graphics-host-probe"
            graphics_gate_ok = output_case(summary, name, run / name,
                                           lambda work: graphics_probe(executable, work, args.timeout))
            if summary["cases"][name].get("error_type") == "GraphicsHostUnavailable":
                args.skip_visual = True
                summary["graphics_skipped_reason"] = "host initialization unavailable"
        phase_started_at, phase_started = utc_now(), time.perf_counter()
        def logic_case(work: Path) -> dict:
            output, duration = run_logged([str(executable), "--test"], work, work / "runtime.log", args.timeout)
            if not PASS_MARKER.search(output):
                raise QAFailure("Missing QA_TEST_PASS marker (see runtime.log)")
            result = {"elapsed_seconds": round(duration, 3), "reported_passes": len(PASS_LINE.findall(output))}
            if args.round18:
                checks = [item for item in ORDER_LOGIC_MARKERS if item in output]
                if len(checks) != len(ORDER_LOGIC_MARKERS) or {p.name for p in work.iterdir()} != {"runtime.log"}:
                    raise QAFailure("Courier pure rules did not cover four-season economy, atomic handoff and replay without files")
                result["courier_rules_checks"] = len(checks)
            if args.round19:
                route_counts = [sum(item in output for item in group) for group in
                                (WALK_SOLVER_LOG_MARKERS, WALK_MARKET_LOG_MARKERS, WALK_TRANSIENT_LOG_MARKERS)]
                route_counts[2] += output.count("walking display and cache fields belong only to Session")
                if route_counts != [8, 5, 18]:
                    raise QAFailure(f"Walking route pure checks incomplete: {route_counts}")
                result["walking_route_checks"] = dict(zip(("solver", "market", "transient_save"), route_counts))
            if args.round20:
                chest_checks = sum(item in output for item in CHEST_LOGIC_MARKERS)
                chest_checks += output.count("chest guide keeps inventory and confirmed transfer rules in two compact lines")
                if chest_checks != 19:
                    raise QAFailure(f"Headless chest transfer/access/guide coverage incomplete: {chest_checks}")
                result["farm_chest_checks"] = chest_checks
            if args.round21:
                counts = [sum(item in output for item in group) for group in
                          (FOCUS_FARM_LOG_MARKERS, FOCUS_TOWN_LOG_MARKERS, FOCUS_LABEL_LOG_MARKERS, FOCUS_TRANSIENT_LOG_MARKERS)]
                counts[2] += sum(output.count(label) for label in ("focus names each actual animal enclosure",
                                  "focus stall labels agree with their world signs", "focus guards invalid and unsupported targets"))
                counts[3] += output.count("focus state is never a Game or persistence field")
                if counts != [7, 6, 26, 12]:
                    raise QAFailure(f"Focus Assist pure reach/labels/V5 coverage incomplete: {counts}")
                result["focus_assist_checks"] = dict(zip(("farm", "town", "labels", "v5_transience"), counts))
            if args.round22:
                view_counts = [sum(item in output for item in group) for group in
                               (VIEW_GUARD_LOG_MARKERS, VIEW_FARM_LOG_MARKERS, VIEW_TOWN_LOG_MARKERS, VIEW_QUEST_LOG_MARKERS)]
                view_counts[0] += output.count("invalid zoom keeps full drawing")
                if view_counts != [26, 6, 4, 7]:
                    raise QAFailure(f"Scenery viewport guard/crop/stall/quest coverage incomplete: {view_counts}")
                result["scenery_view_checks"] = dict(zip(("bounds_and_fallback", "farm", "town", "quest_independence"), view_counts))
            if args.round23:
                checks = [sum(item in output for item in group) for group in
                          (CARE_STATUS_LOG_MARKERS, CARE_TRADE_LOG_MARKERS, CARE_GUIDE_LOG_MARKERS, CARE_TRANSIENT_LOG_MARKERS)]
                checks[2] += output.count("care directions use the familiar signs and a single short line")
                if checks != [8, 10, 9, 13]:
                    raise QAFailure(f"Animal Care Day/ration/stock/guide/V5 coverage incomplete: {checks}")
                result["animal_care_checks"] = dict(zip(("status", "trade_stock", "guide", "v5_transience"), checks))
            if args.round25:
                practice_checks = [sum(item in output for item in group) for group in
                                   (PRACTICE_FARM_LOG_MARKERS, PRACTICE_MARKET_LOG_MARKERS, PRACTICE_REST_LOG_MARKERS)]
                if practice_checks != [5, 5, 5]:
                    raise QAFailure(f"Practice mechanics did not exercise ordinary field/sale/bed actions: {practice_checks}")
                result["practice_logic_checks"] = dict(zip(("field", "market", "rest"), practice_checks))
            if args.round26:
                checks = [sum(item in output for item in group) for group in
                          (CONTROLS_FARM_MARKERS, CONTROLS_TOWN_MARKERS, CONTROLS_NAV_MARKERS, CONTROLS_SAVE_MARKERS)]
                checks[2] += output.count("navigation controls fit their four ASCII columns")
                checks[3] += sum(output.count(label) for label in (
                    "save control reference stays ASCII within all four column budgets",
                    "only read-only Profile and Save Health have added controller routes"))
                if checks != [4, 6, 12, 20]:
                    raise QAFailure(f"Controls directory labels or scope checks incomplete: {checks}")
                result["controls_reference_checks"] = dict(zip(("farm", "town", "navigation", "save"), checks))
            if args.round28:
                result["replay_matrix_groups"], _ = validate_replay_matrix(output)
            if args.round30:
                checked = [sum(marker in output for marker in group) for group in
                           (PRECISION_FARM_MARKERS, PRECISION_TOWN_MARKERS, PRECISION_STATE_MARKERS,
                            PRECISION_GUIDE_MARKERS)]
                checked[2] += sum(output.count(marker) for marker in PRECISION_STALE_MARKERS)
                if checked != [8, 4, 16, 3]:
                    raise QAFailure(f"Focus Precision action/caption/stale/guide coverage incomplete: {checked}")
                result["focus_precision_checks"] = dict(zip(("farm", "town", "state", "guide"), checked))
            if args.round32:
                groups = [sum(t in output for t in group) for group in
                          (PICKER_SLUG_MARKERS, PICKER_CHOICE_MARKERS, PICKER_COPY_MARKERS)]
                groups[2] += output.count("picker navigation status fits the compact ASCII line")
                if groups != [6, 6, 13]:
                    raise QAFailure(f"Profile picker slug/selection/copy coverage incomplete: {groups}")
                result["profile_picker_checks"] = dict(zip(("slug", "choice", "copy"), groups))
            if args.round39:
                labels = re.findall(r"^PASS ([^\r\n]+)$", output, re.M)
                counts = {role: sum(labels.count(x) == 1 for x in expected)
                          for role, expected in OUTLOOK_PURE_LABELS.items()}
                if counts != {"model": 5, "crop": 5, "copy": 2, "transient": 11}:
                    raise QAFailure(f"Market Outlook headless coverage incomplete: {counts}")
                result["market_outlook_checks"] = counts
            return result
        ok = output_case(summary, "gameplay", run / "gameplay", logic_case) and geometry_ok and graphics_gate_ok
        passed = output_case(summary, "persistence", run / "persistence",
                             lambda work: persistence_case(executable, work, args.timeout))
        ok = passed and ok
        def extra_case(work: Path, flag: str) -> dict:
            if flag == "--test-demo":
                (work / "cozy-save.json").write_bytes(DEMO_SAVE_FIXTURE)
            output, duration = run_logged([str(executable), flag], work, work / "runtime.log", args.timeout)
            if not PASS_MARKER.search(output):
                raise QAFailure("Missing QA_TEST_PASS marker (see runtime.log)")
            detail = {"elapsed_seconds": round(duration, 3), "reported_passes": len(PASS_LINE.findall(output))}
            if flag == "--test-demo":
                if {p.name for p in work.iterdir()} != {"runtime.log", "cozy-save.json"}:
                    raise QAFailure("Demo wrote an unexpected save, snapshot, or sibling file")
                if (work / "cozy-save.json").read_bytes() != DEMO_SAVE_FIXTURE:
                    raise QAFailure("Demo modified the isolated primary save bytes")
                detail["fixture_unchanged"] = True
            if flag == "--test-save-conflict":
                primary = "qa-sequential-conflict.json"
                backup = primary + ".bak"
                if {p.name for p in work.iterdir()} != {"runtime.log", primary, backup}:
                    raise QAFailure("Save-conflict case wrote an unexpected file")
                revisions = [json.loads((work / name).read_text(encoding="utf-8")) for name in (primary, backup)]
                if [item.get("farm", {}).get("coins") for item in revisions] != [212, 103]:
                    raise QAFailure("Save-conflict fixtures do not preserve the newer primary and older backup")
                detail.update(primary_coins=212, backup_coins=103, isolated_save=True)
            if flag == "--test-soak":
                if {p.name for p in work.iterdir()} != {"runtime.log"}:
                    raise QAFailure("In-memory simulation left an unexpected file")
                if "simulated 300000 fixed 60 Hz frames (5000 in-game seconds)" not in output:
                    raise QAFailure("Soak completed without reporting the intended 300,000 simulated frames")
                detail.update(simulated_frames=300_000, simulated_seconds=5_000, graphics_benchmark=False)
            return detail
        extra_cases = {
            "save-backup-recovery": "--test-save-backup",
            "save-export": "--test-save-export",
        }
        if not args.skip_visual:
            extra_cases["graphics-input"] = "--test-graphics-input"
        if args.extended:
            extra_cases.update({
                "demo-save-isolation": "--test-demo",
                "simulation-soak": "--test-soak",
                "save-conflict": "--test-save-conflict",
            })
        for name, flag in extra_cases.items():
            passed = output_case(summary, name, run / name, lambda work, flag=flag: extra_case(work, flag))
            ok = passed and ok
        for name in ("save-recovery", "save-path-guards") if args.skip_visual else ("save-recovery", "save-path-guards", "save-recovery-ui"):
            ok = output_case(summary, name, run / name,
                             lambda work, case=name: round5_save_case(executable, work, case, args.timeout)) and ok
        save_schema = 6 if args.round20 else (4 if args.round18 else (3 if args.round12 else 2))
        if args.round4:
            def migration_case(work: Path) -> dict:
                path = work / "qa-migration-v1.json"
                backup = work / "qa-migration-v1.json.bak"
                fixture = migration_fixture(ROOT, 1)
                try:
                    previous = json.loads(fixture)
                except ValueError as exc:
                    raise QAFailure("Portable V1 fixture is not valid JSON") from exc
                if previous.get("version") != 1 or previous.get("farm", {}).get("coins") != 303:
                    raise QAFailure("Unexpected V1 fixture format or identity")
                path.write_bytes(fixture)
                details = {}
                for stage, flag in (("write", "--test-save-migration"), ("read", "--test-save-migration-read")):
                    output, elapsed = run_logged([str(executable), flag], work, work / f"{stage}.log", args.timeout)
                    if not PASS_MARKER.search(output):
                        raise QAFailure(f"V1 migration {stage} missing pass marker")
                    details[f"{stage}_reported_passes"] = len(PASS_LINE.findall(output))
                    details[f"{stage}_seconds"] = round(elapsed, 3)
                expected_names = {path.name, backup.name, "write.log", "read.log"}
                if {file.name for file in work.iterdir()} != expected_names or backup.read_bytes() != fixture:
                    raise QAFailure("Expected only primary, byte-identical V1 backup, and two process logs")
                try:
                    upgraded = json.loads(path.read_bytes())
                except ValueError as exc:
                    raise QAFailure("V2 migration output is not valid JSON") from exc
                expected = {"Snow_Turnip_Seed": 3, "Sunflower": 2, "Moon_Plum": 1}
                actual = upgraded.get("farm", {})
                if upgraded.get("version") != save_schema or actual.get("coins") != 303 or actual.get("level") != 4:
                    raise QAFailure(f"V{save_schema} upgraded version/progress not preserved")
                if save_schema >= 3:
                    expected.update(Berry_Tart=2, Sunflower_Crunch=0, Moon_Preserve=0)
                if save_schema >= 4:
                    claim = actual.get("order_claim_day")
                    if type(claim) is not int or claim != 0:
                        raise QAFailure("A V1 save must upgrade with an unclaimed courier day")
                    details["order_claim_day"] = claim
                if save_schema >= 5:
                    verify_stash(actual, {})
                if save_schema >= 6 and actual.get("market_supply_day") != 0:
                    raise QAFailure("A migrated V1 save must start with an unused supply day")
                if any(actual.get("inv", {}).get(name) != count for name, count in expected.items()):
                    raise QAFailure(f"V{save_schema} inventory differs from the migrated fixture expectations")
                details.update(v1_backup_byte_identical=True, v1_fixture_sha256=hashlib.sha256(fixture).hexdigest(),
                               v1_backup_sha256=hashlib.sha256(backup.read_bytes()).hexdigest(),
                               target_schema=save_schema)
                details[f"v{save_schema}_version"] = save_schema
                details[f"v{save_schema}_sha256"] = hashlib.sha256(path.read_bytes()).hexdigest()
                details[f"v{save_schema}_rare_inventory"] = expected
                return details
            name = f"save-migration-v1-v{save_schema}"
            migrated = output_case(summary, name, run / name, migration_case)
            ok = migrated and ok
        if args.round12:
            name = f"save-migration-v2-v{save_schema}"
            migrated = output_case(summary, name, run / name,
                                   lambda work: migrate_v2_case(executable, work, args.timeout, save_schema=save_schema))
            ok = migrated and ok
        if args.round18:
            name = f"save-migration-v3-v{save_schema}"
            migrated = output_case(summary, name, run / name,
                                   lambda work: migrate_v3_case(executable, work, args.timeout, save_schema=save_schema))
            ok = migrated and ok
        if args.round20:
            name = f"save-migration-v4-v{save_schema}"
            migrated = output_case(summary, name, run / name, lambda work: migrate_v4_case(executable, work, args.timeout))
            ok = migrated and ok
        if args.round5:
            variants = list(EXIT_MARKERS)
            if args.skip_visual:
                variants = [name for name in variants if name.startswith("stale-close-")]
            for name in variants:
                passed = output_case(
                    summary, name, run / name,
                    lambda work, name=name: main_exit_case(executable, work, name, args.timeout, save_schema=save_schema),
                )
                ok = passed and ok
        if args.round6:
            names = ("unknown-cli",) if args.skip_visual else ("unknown-cli", "virtual-controller", "f2-player-photo")
            for name in names:
                passed = output_case(
                    summary, name, run / name,
                    lambda work, name=name: round6_case(executable, work, name, args.timeout, 16 if args.round7 else 13),
                )
                ok = passed and ok
        if args.round7:
            names = ("bed-autosave",) if args.skip_visual else ("bed-autosave", "dusk-replay")
            for name in names:
                passed = output_case(
                    summary, name, run / name,
                    lambda work, name=name: round7_case(executable, work, name, args.timeout, save_schema=save_schema),
                )
                ok = passed and ok
        if args.round8 and not args.skip_visual:
            for name in ("pause-replay", "guarded-dusk-conflict"):
                passed = output_case(
                    summary, name, run / name,
                    lambda work, name=name: round8_case(executable, work, name, args.timeout, save_schema=save_schema),
                )
                ok = passed and ok
        if args.round9 and not args.skip_visual:
            walkthrough = output_case(
                summary, "starter-walkthrough", run / "starter-walkthrough",
                lambda work: starter_walkthrough_case(executable, work, args.timeout),
            )
            ok = walkthrough and ok
        if args.round10 and not args.skip_visual:
            replay = output_case(
                summary, "overnight-panels-replay", run / "overnight-panels-replay",
                lambda work: overnight_panels_replay(executable, work, args.timeout),
            )
            ok = replay and ok
        if args.round11:
            names = ("explicit-settings-json",) if args.skip_visual else ("explicit-settings-json", "comfort-replay")
            for name in names:
                case_ok = output_case(
                    summary, name, run / name,
                    lambda work, name=name: comfort_replay_case(
                        executable, work, name, args.timeout, options_schema=summary["expected_options_schema"]
                    ),
                )
                ok = case_ok and ok
        if args.round12 and not args.skip_visual:
            name = "artisan-readonly-replay"
            artisan_ok = output_case(summary, name, run / name, lambda work: artisan_replay(executable, work, args.timeout))
            ok = artisan_ok and ok
        if args.round13 and not args.skip_visual:
            name = "custom-hotbar-replay"
            hotbar_ok = output_case(summary, name, run / name, lambda work: hotbar_replay_case(executable, work, args.timeout))
            ok = hotbar_ok and ok
        if args.round14:
            names = ["invalid-profile-cli", "profile-path-validation"]
            if not args.skip_visual:
                names.append("named-profile-isolation")
            for name in names:
                profile_ok = output_case(summary, name, run / name,
                                         lambda work, name=name: profile_case(executable, work, name, args.timeout, save_schema=save_schema))
                ok = profile_ok and ok
        if args.round15 and not args.skip_visual:
            name = "vietnamese-guide-replay"
            vi_ok = output_case(summary, name, run / name, lambda work: vi_guide_replay(executable, work, args.timeout))
            ok = vi_ok and ok
        if args.round16:
            name = "photo-storage"
            store_ok = output_case(summary, name, run / name,
                                   lambda work: photo_storage_case(executable, work, args.timeout))
            ok = store_ok and ok
            if not args.skip_visual:
                name = "photo-studio-replay"
                studio_ok = output_case(summary, name, run / name,
                                        lambda work: photo_studio_replay(executable, work, args.timeout))
                ok = studio_ok and ok
        if args.round17:
            names = ("festival-schedule",) if args.skip_visual else ("festival-schedule", "festival-ui-replay")
            for name in names:
                festival_ok = output_case(summary, name, run / name, lambda work, name=name:
                                          festival_replay_case(executable, work, name, args.timeout))
                ok = festival_ok and ok
        if args.round18 and not args.skip_visual:
            name = "courier-order-replay"
            orders_ok = output_case(summary, name, run / name, lambda work: courier_replay_case(executable, work, args.timeout))
            ok = orders_ok and ok
        if args.round19 and not args.skip_visual:
            name = "walking-route-replay"
            route_ok = output_case(summary, name, run / name, lambda work: route_replay_case(executable, work, args.timeout))
            ok = route_ok and ok
        if args.round20 and not args.skip_visual:
            name = "farm-chest-replay"
            chest_ok = output_case(summary, name, run / name,
                                   lambda work: chest_replay_case(executable, work, args.timeout))
            ok = chest_ok and ok
        if args.round21 and not args.skip_visual:
            name = "focus-assist-replay"
            focus_ok = output_case(summary, name, run / name, lambda work: focus_replay_case(executable, work, args.timeout))
            ok = focus_ok and ok
        if args.round23 and not args.skip_visual:
            name = "animal-care-replay"
            care_ok = output_case(summary, name, run / name, lambda work: animal_care_replay(executable, work, args.timeout))
            ok = care_ok and ok
        if args.round24:
            name = "locale-settings-json"
            locale_ok = output_case(summary, name, run / name, lambda work: locale_settings_replay(executable, work, args.timeout))
            ok = locale_ok and ok
            if not args.skip_visual:
                name = "localized-ui-replay"
                locale_ok = output_case(summary, name, run / name, lambda work: localized_ui_replay(executable, work, args.timeout))
                ok = locale_ok and ok
        if args.round25:
            names = ["practice-safety", "practice-reject-profile"]
            if not args.skip_visual:
                names.append("practice-native-replay")
            for name in names:
                practice_ok = output_case(summary, name, run / name, lambda work, name=name:
                                          practice_case(executable, work, name, args.timeout))
                ok = practice_ok and ok
        if args.round27:
            name = "windows-write-lease"
            lease_ok = output_case(summary, name, run / name, lambda work: write_lease_case(executable, work, args.timeout))
            ok = lease_ok and ok
        if args.round28:
            name = "cross-system-replay-matrix"
            matrix_ok = output_case(summary, name, run / name, lambda work: replay_matrix_case(executable, work, args.timeout))
            ok = matrix_ok and ok
        if args.round29:
            name = "window-pause-rules"
            window_ok = output_case(summary, name, run / name, lambda work: window_pause_rules(executable, work, args.timeout))
            ok = window_ok and ok
        if args.round26 and not args.skip_visual:
            name = "controls-reference-replay"
            controls_ok = output_case(summary, name, run / name,
                                      lambda work: controls_reference_replay(executable, work, args.timeout))
            ok = controls_ok and ok
        if args.round30 and not args.skip_visual:
            name = "focus-precision-replay"
            precision_ok = output_case(summary, name, run / name,
                                       lambda work: focus_precision_replay(executable, work, args.timeout))
            ok = precision_ok and ok
        if args.round31 and not args.skip_visual:
            name = "controller-chord-matrix"
            controller_ok = output_case(summary, name, run / name,
                                        lambda work: controller_chord_replay(executable, work, args.timeout))
            ok = controller_ok and ok
        if args.round32:
            for name, check in (("profile-catalog-names", profile_catalog_case), ("profile-picker-cli-conflicts", reject_picker_conflicts)):
                picker_ok = output_case(summary, name, run / name, lambda work, check=check:
                                        check(executable, work, args.timeout))
                ok = picker_ok and ok
            if not args.skip_visual:
                name = "profile-picker-native"
                picker_ok = output_case(summary, name, run / name,
                                        lambda work: profile_picker_replay(executable, work, args.timeout))
                ok = picker_ok and ok
        if args.round33:
            name = "save-review-projection"
            review_ok = output_case(summary, name, run / name,
                                    lambda work: save_review_projection_case(executable, work, args.timeout))
            ok = review_ok and ok
            if not args.skip_visual:
                name = "save-review-native"
                review_ok = output_case(summary, name, run / name,
                                        lambda work: save_review_replay(executable, work, args.timeout))
                ok = review_ok and ok
        if args.round34:
            name = "pace-diagnostic-headless"
            diagnostic_ok = output_case(summary, name, run / name,
                                        lambda work: pace_diagnostic_checks(work, args.timeout))
            ok = diagnostic_ok and ok
        if args.round35:
            name = "frame-pacer-headless"
            pacer_ok = output_case(summary, name, run / name,
                                   lambda work: frame_pacer_case(executable, work, args.timeout))
            ok = pacer_ok and ok
        if args.round36:
            name = "git-release-pure-headless"
            release_ok = output_case(summary, name, run / name,
                                     lambda work: git_release_pure_checks(work, args.timeout))
            ok = release_ok and ok
        if args.round37:
            name = "quick-guide-utf8"
            guide_ok = output_case(summary, name, run / name, lambda work: quick_guide_doc_case(readme, work))
            ok = guide_ok and ok
            if not args.skip_visual:
                name = "guide-shortcuts-native"
                guide_ok = output_case(summary, name, run / name,
                                       lambda work: quick_guide_shortcuts_case(executable, work, args.timeout))
                ok = guide_ok and ok
        if args.round38 and not args.skip_visual:
            name = "mouse-click-matrix"
            click_ok = output_case(summary, name, run / name, lambda work: click_matrix_replay(executable, work, args.timeout))
            ok = click_ok and ok
        if args.round39 and not args.skip_visual:
            name = "market-outlook-native"
            outlook_ok = output_case(summary, name, run / name,
                                     lambda work: market_outlook_replay(executable, work, args.timeout))
            ok = outlook_ok and ok
        if args.round40:
            name = "secondary-vietnamese-headless"
            locale_ok = output_case(summary, name, run / name, lambda work: exact_headless_label_case(
                executable, work, "--test-localized-panels", LOCALIZED_PANELS_CHECK_COUNTS, args.timeout))
            ok = locale_ok and ok
        if args.round41:
            name = "idle-pacer-headless"
            idle_ok = output_case(summary, name, run / name, lambda work: exact_headless_label_case(
                executable, work, "--test-idle-pacer", IDLE_PACER_CHECK_COUNTS, args.timeout))
            ok = idle_ok and ok
        if args.round42:
            name = "start-vietnamese-headless"
            start_ok = output_case(summary, name, run / name, lambda work: exact_headless_label_case(
                executable, work, "--test-localized-start", START_LOCALE_CHECK_COUNTS, args.timeout))
            ok = start_ok and ok
        if args.round43:
            name = "panel-pins-headless"
            extra_ok = output_case(summary, name, run / name, lambda work: exact_headless_label_case(
                executable, work, "--test-panel-pins-pure", PANEL_PIN_CHECK_COUNTS, args.timeout))
            ok = extra_ok and ok
            if not args.skip_visual:
                name = "panel-pins-native"
                extra_ok = output_case(summary, name, run / name,
                                       lambda work: panel_pin_replay(executable, work, args.timeout))
                ok = extra_ok and ok
        if args.round44:
            name = "chest-review-headless"
            extra_ok = output_case(summary, name, run / name, lambda work: exact_headless_label_case(
                executable, work, "--test-chest-review-pure", CHEST_REVIEW_CHECK_COUNTS, args.timeout))
            ok = extra_ok and ok
            if not args.skip_visual:
                name = "chest-review-native"
                extra_ok = output_case(summary, name, run / name,
                                       lambda work: chest_review_replay(executable, work, args.timeout))
                ok = extra_ok and ok
        if args.round45:
            name = "studio-weather-headless"
            extra_ok = output_case(summary, name, run / name, lambda work: exact_headless_label_case(
                executable, work, "--test-studio-weather-pure", STUDIO_WEATHER_CHECK_COUNTS, args.timeout))
            ok = extra_ok and ok
            if not args.skip_visual:
                name = "studio-weather-native"
                extra_ok = output_case(summary, name, run / name,
                                       lambda work: studio_weather_replay(executable, work, args.timeout))
                ok = extra_ok and ok
        if args.round46:
            name = "bag-search-headless"
            extra_ok = output_case(summary, name, run / name, lambda work: exact_headless_label_case(
                executable, work, "--test-bag-search-pure", BAG_SEARCH_CHECK_COUNTS, args.timeout))
            ok = extra_ok and ok
            if not args.skip_visual:
                name = "bag-search-native"
                extra_ok = output_case(summary, name, run / name,
                                       lambda work: bag_search_replay(executable, work, args.timeout))
                ok = extra_ok and ok
        if args.round47:
            name = "vi-guide-large-headless"
            extra_ok = output_case(summary, name, run / name, lambda work: exact_headless_label_case(
                executable, work, "--test-vi-guide-large-pure", VI_GUIDE_LARGE_CHECK_COUNTS, args.timeout))
            ok = extra_ok and ok
            if not args.skip_visual:
                name = "vi-guide-large-native"
                extra_ok = output_case(summary, name, run / name,
                                       lambda work: vi_guide_large_replay(executable, work, args.timeout))
                ok = extra_ok and ok
        if args.round48:
            name = "journal-summary-headless"
            journal_ok = output_case(summary, name, run / name, lambda work: exact_headless_label_case(
                executable, work, "--test-journal-summary-pure", JOURNAL_SUMMARY_CHECK_COUNTS, args.timeout,
                completion_marker="PASS: journal summary pure"))
            ok = journal_ok and ok
            if not args.skip_visual:
                name = "journal-summary-native"
                journal_ok = output_case(summary, name, run / name,
                                         lambda work: journal_summary_replay(executable, work, args.timeout))
                ok = journal_ok and ok
        if args.round49:
            name = "read-dismiss-headless"
            dismiss_ok = output_case(summary, name, run / name, lambda work: exact_headless_label_case(
                executable, work, "--test-read-panel-dismiss-pure", READ_DISMISS_CHECK_COUNTS, args.timeout,
                completion_marker="PASS: read-only modal mouse dismissal"))
            ok = dismiss_ok and ok
            if not args.skip_visual:
                name = "read-dismiss-native"
                dismiss_ok = output_case(summary, name, run / name,
                                         lambda work: read_dismiss_replay(executable, work, args.timeout))
                ok = dismiss_ok and ok
        if args.round50:
            name = "render-frame-parity-headless"
            parity_ok = output_case(summary, name, run / name,
                                    lambda work: render_frame_parity_logic(executable, work, args.timeout))
            ok = parity_ok and ok
        if not args.skip_visual:
            pictures_ok = render_suite(summary, run, executable, timeout=args.timeout,
                                       min_fps=args.min_fps, max_p95=args.max_p95_ms,
                                       extended=args.extended, required_round=required_round)
            ok = pictures_ok and ok
        negative_ok = output_case(
            summary, "validator-negatives", run / "validator-negatives", negative_case,
        )
        ok = negative_ok and ok
        integrity = output_case(summary, "artifact-integrity", run / "artifact-integrity",
                                lambda _work: verify_executable_digest(executable, summary["cases"]["build"]["executable_sha256"]))
        ok = integrity and ok
        def end_provenance(_work: Path) -> dict:
            try:
                final = candidate_snapshot(ROOT)
            except (OSError, ValueError) as exc:
                raise QAFailure(f"Could not verify end-of-run candidate provenance: {exc}") from exc
            summary["provenance_end"] = final
            if final != summary["provenance"]:
                raise QAFailure("Candidate source, README, fixtures, tools or Git metadata changed during QA")
            return {"candidate_sha256": final["candidate_sha256"], "origin": final["origin"],
                    "unchanged_through_last_case": True}
        provenance_ok = output_case(summary, "candidate-provenance", run / "candidate-provenance", end_provenance)
        ok = provenance_ok and ok

    except (QAFailure, OSError) as exc:
        phase = record_suite_failure(summary, exc, phase_started_at, time.perf_counter() - phase_started)
        print(f"FAIL {phase}: {exc}", file=sys.stderr)
        ok = False
    summary["status"] = "pass" if ok else "fail"
    summary["elapsed_seconds"] = round(time.perf_counter() - suite_start, 3)
    pending = run / "report.pending"
    pending.write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    pending.replace(run / "report.json")
    print(f"QA_REPORT=qa-results/{timestamp}/report.json", flush=True)
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(guarded(ROOT, main))

