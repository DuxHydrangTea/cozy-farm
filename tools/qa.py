#!/usr/bin/env python3
"""Build, launch, and validate Cozy Hollow Farm using only Python's stdlib."""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import struct
import subprocess
import sys
import tempfile
import time
import zlib
from dataclasses import asdict, dataclass
from datetime import datetime, timezone
from pathlib import Path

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
PANEL_IMAGES = ("qa-shop.png", "qa-inventory.png", "qa-map.png")
NIGHT_PANEL_IMAGES = ("qa-night-shop.png", "qa-night-help.png")
RARE_BAG_IMAGES = ("qa-rare-bag.png",)
DAYBOOK_IMAGES = ("qa-daybook.png",)
DUSK_IMAGES = ("qa-dusk-review.png",)
PAUSE_IMAGES = ("qa-pause.png",)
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


def read_png(blob: bytes, expected: tuple[int, int]) -> tuple[int, int, int, bytes]:
    if not blob.startswith(PNG_SIGNATURE):
        raise QAFailure("Missing PNG signature")
    at = len(PNG_SIGNATURE)
    width = height = bpp = 0
    parts = []
    ended = False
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
            parts.append(data)
        elif kind == b"IEND":
            ended = end == len(blob) and count == 0
            break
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
    width, height, stride, raw = read_png(path.read_bytes(), expected)
    scan = width * stride
    previous = bytearray(scan)
    pixels = hashlib.sha256()
    colors: set[int] = set()
    luminances: list[int] = []
    center_light: list[int] = []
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
                        100 * cream / max(1, center), min(light_edges), pixels.hexdigest())


def ensure_clean_log(output: str) -> None:
    for line in output.splitlines():
        if FAILURE_LINE.search(line):
            raise QAFailure(f"Failure in logs despite process return status: {line.strip()}")


def run_logged(command: list[str], cwd: Path, log: Path, timeout: float,
               expected_returncode: int = 0, *, check_runtime_logs: bool = True) -> tuple[str, float]:
    started = time.perf_counter()
    try:
        result = subprocess.run(
            command, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            text=True, encoding="utf-8", errors="replace", timeout=timeout, check=False,
        )
    except subprocess.TimeoutExpired as exc:
        captured = exc.stdout or ""
        if isinstance(captured, bytes):
            captured = captured.decode("utf-8", errors="replace")
        log.write_text(captured + f"\nQA: timed out after {timeout:g}s\n", encoding="utf-8")
        raise QAFailure(f"Timed out after {timeout:g}s (see {log.name})") from exc
    except OSError as exc:
        log.write_text(f"{exc}\n", encoding="utf-8")
        raise QAFailure(f"Could not launch {Path(command[0]).name}: {exc}") from exc
    elapsed = time.perf_counter() - started
    log.write_text(result.stdout, encoding="utf-8")
    if result.returncode != expected_returncode:
        raise QAFailure(f"Process exit code {result.returncode}, expected {expected_returncode} (see {log.name})")
    if check_runtime_logs:
        ensure_clean_log(result.stdout)
    return result.stdout, elapsed


def verify_viewports(stdout: str, expected: tuple[int, int], count: int) -> None:
    reported = [(int(w), int(h)) for w, h in VIEWPORT_LINE.findall(stdout)]
    if reported != [expected] * count:
        raise QAFailure(f"Expected {count} viewport log(s) at {expected[0]}x{expected[1]}, got {reported}")


def visual_case(executable: Path, workspace: Path, scene: str, expected: tuple[int, int],
                timeout: float, min_fps: float | None = None, max_p95: float | None = None) -> dict:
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
        result.update(paced_target_fps=60, paced_measured_frames=frames, paced_fps_gate=PACED_MIN_FPS,
                      paced_p95_ms_gate=PACED_MAX_P95_MS,
                      paced_measured_seconds=round(frames/fps, 3) if fps else None)
    return result


def panel_case(executable: Path, workspace: Path, expected: tuple[int, int], timeout: float,
               background_hashes: set[str], night: bool = False, rare: bool = False,
               daybook: bool = False, dusk: bool = False, pause: bool = False) -> dict:
    width, height = expected
    if pause:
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
        if metrics.central_cream_percent < 18:
            raise QAFailure(f"{name}: expected the cream panel, found only {metrics.central_cream_percent:.1f}% of center")
        if (night or dusk or pause) and metrics.central_median_luminance < 195:
            raise QAFailure(f"{name}: center UI looks dimmed (median luminance {metrics.central_median_luminance})")
        seen.add(metrics.pixel_sha256)
        results[name] = asdict(metrics)
    return {"elapsed_seconds": round(elapsed, 3), "images": results}


def main_exit_case(executable: Path, work: Path, name: str, timeout: float) -> dict:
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
        if primary_doc.get("version") != 2 or snapshot_doc.get("version") != 2:
            raise QAFailure("Expected normal V2 payloads in primary and independent copy")
        if primary_doc.get("farm", {}).get("coins") != 808 or snapshot_doc.get("farm", {}).get("coins") != 405:
            raise QAFailure("Conflict case did not preserve primary 808 and snapshot 405")
        names.add(snapshot.name)
        detail.update(primary_coins=808, snapshot_coins=405, snapshot_count=1, snapshot=snapshot.name,
                      explicit_f6=name == "stale-close-f6-copy")
    else:
        payload = primary.read_bytes()
        data = document(primary)
        if data.get("version") != 2 or data.get("farm", {}).get("slot") != 1:
            raise QAFailure("Expected a normal V2 autosave with the input-selected hotbar slot")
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


def round6_case(executable: Path, work: Path, name: str, timeout: float, virtual_min: int = 13) -> dict:
    log = work / "runtime.log"
    if name == "unknown-cli":
        bad = "--not-an-option"
        output, elapsed = run_logged([str(executable), bad], work, log, timeout, 2, check_runtime_logs=False)
        if f"Unknown or invalid option: {bad}" not in output or "initialized raylib" in output.lower() or "initializing raylib" in output.lower():
            raise QAFailure("Expected argument diagnostic before any Raylib window initialization")
        if {p.name for p in work.iterdir()} != {"runtime.log"}:
            raise QAFailure("Unknown option produced files before terminating")
        return {"expected_exit_code": 2, "actual_exit_code": 2, "window_not_initialized": True,
                "no_game_files_created": True, "elapsed_seconds": round(elapsed, 3)}
    expected = (1280, 720)
    flag = "--test-controller" if name == "virtual-controller" else "--test-photo"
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
    if "Cozy photo saved:" not in output or {p.name for p in work.iterdir()} != {"runtime.log", "screenshots"}:
        raise QAFailure("F2 did not create only the isolated screenshots folder")
    folder = work / "screenshots"
    photos = list(folder.iterdir())
    if len(photos) != 1 or not photos[0].is_file() or not re.fullmatch(r"cozy-photo-[A-Za-z0-9_-]+[.]png", photos[0].name):
        raise QAFailure("F2 must write exactly one cozy-photo-*.png and no other files")
    if virtual_min == 16 and not re.fullmatch(r"cozy-photo-day[0-9]{6}-(farm|town)-[A-Za-z0-9_-]+[.]png", photos[0].name):
        raise QAFailure("R7 photo filename should include the day and Farm/Town area")
    detail.update(asdict(inspect_png(photos[0], expected)),
                  image=f"screenshots/{photos[0].name}", save_files_created=0, actual_f2_input=True)
    return detail


def round7_case(executable: Path, work: Path, name: str, timeout: float) -> dict:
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
    if (envelope.get("version"), farm.get("day"), farm.get("clock"), farm.get("coins")) != (2, 8, 0, 209):
        raise QAFailure("Bed autosave didn't preserve day 8 / dawn / 209 coins")
    if farm.get("inv", {}).get("Wheat_Seed") != 6 or plot.get("crop") != 1 or not plot.get("fertilized") or abs(plot.get("growth", 0)-0.6) > 0.00001:
        raise QAFailure("Bed autosave lost seeds, crop growth, or fertilizer")
    read = process("--test-bed-read", "read.log")
    if primary.read_bytes() != save or marker.read_bytes() != BED_MARKER:
        raise QAFailure("Fresh bed reader modified fixture bytes or marker")
    if {p.name for p in work.iterdir()} != {"write.log", "read.log", "cozy-save.json", "qa-bed.marker"}:
        raise QAFailure("Unexpected side file while verifying isolated bed autosave")
    return {"write_reported_passes": write["reported_passes"], "read_reported_passes": read["reported_passes"],
            "write_seconds": write["elapsed_seconds"], "read_seconds": read["elapsed_seconds"],
            "day": 8, "clock": 0, "coins": 209, "wheat_seed_stock": 6, "wheat_crop_preserved": True,
            "fresh_process_reload": True, "primary_sha256": hashlib.sha256(save).hexdigest()}


def round8_case(executable: Path, work: Path, name: str, timeout: float) -> dict:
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
    if (data.get("version"), farm.get("day"), farm.get("coins")) != (2, 4, 907):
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


def utc_now() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z")


def output_case(summary: dict, name: str, work: Path, case) -> bool:
    started_at = utc_now()
    started = time.perf_counter()
    try:
        work.mkdir()
        result = case(work)
    except (QAFailure, OSError) as exc:
        summary["cases"][name] = {
            "status": "fail", "error": str(exc), "started_at_utc": started_at,
            "case_seconds": round(time.perf_counter() - started, 3), "directory": work.name,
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
    files = [(src.name, src.read_bytes()) for src in sorted(ROOT.glob("*.odin"))]
    if not files:
        raise QAFailure("No Odin sources available for geometry-only check")
    digest = hashlib.sha256()
    for name, raw in files:
        digest.update(name.encode("utf-8") + b"\0" + raw + b"\0")
    return files, digest.hexdigest()


def audit_source(work: Path) -> dict:
    files, digest = source_inputs()
    draw_calls = set()
    for filename, raw in files:
        # Only references to the project's Raylib aliases count; discard comments,
        # ordinary strings, and rune literals before applying the symbol allowlist.
        code = re.sub(
            r'//[^\n]*|/\*.*?\*/|"(?:\\.|[^"\\])*"|'
            r"'(?:\\.|[^'\\])*'",
            "",
            raw.decode("utf-8-sig"),
            flags=re.DOTALL,
        )
        for ref in RAYLIB_REF.findall(code):
            if ref.startswith("Draw"):
                if ref not in DRAW_ALLOWED:
                    raise QAFailure(f"{filename}: unsupported Raylib drawing call {ref}")
                draw_calls.add(ref)
            if ref == "LoadImageFromScreen" and filename in {"test_game.odin", "photo.odin"}:
                continue  # Framebuffer readback for QA or F2 export, not a loaded artwork texture.
            if ref.startswith(("Load", "UpdateTexture", "GenTexture", "GenImage", "SetShader", "SetShapesTexture", "BeginShader", "BeginTexture")):
                raise QAFailure(f"{filename}: {ref} violates geometry-only rendering")
    if not draw_calls:
        raise QAFailure("No geometry-only drawing calls found")
    data = {"source_files": len(files), "source_sha256": digest, "draw_calls": sorted(draw_calls)}
    (work / "geometry.json").write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    return data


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


def render_suite(summary: dict, run: Path, executable: Path, timeout: float,
                 min_fps: float | None, max_p95: float | None, extended: bool,
                 round4: bool, round5: bool, round7: bool, round8: bool) -> bool:
    ok = True
    for size in (*RESOLUTIONS, COMPACT_RESOLUTION):
        dimension = f"{size[0]}x{size[1]}"
        scenes = ["farm", "town"]
        if size in RESOLUTIONS:
            scenes.append("farm-night")
            if extended:
                scenes.extend(("panorama", "weather", "snow"))
            if round4:
                scenes.append("rare")
        if size == RESOLUTIONS[-1]:
            scenes.append("stress")
            if round7:
                scenes.append("paced")
            if round8:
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
        if round4 and size == COMPACT_RESOLUTION:
            name = f"rare-bag-{dimension}"
            day_panels = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in day_panels.values()}
            rare_ok = output_case(summary, name, run / name,
                                  lambda work: panel_case(executable, work, size, timeout, refs, rare=True))
            ok = rare_ok and ok
        if round5 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"daybook-{dimension}"
            day_panels = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in day_panels.values()}
            daybook_ok = output_case(summary, name, run / name,
                                     lambda work: panel_case(executable, work, size, timeout, refs, daybook=True))
            ok = daybook_ok and ok
        if round7 and size in (RESOLUTIONS[0], COMPACT_RESOLUTION):
            name = f"dusk-review-{dimension}"
            day_panels = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in day_panels.values()}
            dusk_ok = output_case(summary, name, run / name,
                                  lambda work: panel_case(executable, work, size, timeout, refs, dusk=True))
            ok = dusk_ok and ok
        if round8 and size == COMPACT_RESOLUTION:
            name = f"pause-{dimension}"
            day_panels = summary["cases"][panel_name].get("images", {})
            refs = hashes | {v["pixel_sha256"] for v in day_panels.values()}
            pause_ok = output_case(summary, name, run / name,
                                   lambda work: panel_case(executable, work, size, timeout, refs, pause=True))
            ok = pause_ok and ok
    return ok


def main() -> int:
    # Redirected Windows stdout may use an ANSI code page although the project
    # path has combining characters (for example the Vietnamese OneDrive name).
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(errors="backslashreplace")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--exe", type=Path, help="Test this existing game binary instead of building")
    parser.add_argument("--extended", action="store_true",
                        help="Include demo save isolation, 300k-frame simulation, panorama/rain/snow")
    parser.add_argument("--round9", action="store_true", help="Require native-input starter walkthrough")
    parser.add_argument("--round8", action="store_true", help="Require Pause, dusk conflict, and long paced benchmark")
    parser.add_argument("--round7", action="store_true", help="Require dusk review, isolated bed autosave, and paced stress")
    parser.add_argument("--round6", action="store_true", help="Require virtual controller, F2 photo, and strict CLI cases")
    parser.add_argument("--round5", action="store_true", help="Require real-MAIN exit saves, conflict snapshots, and Daybook")
    parser.add_argument("--round4", action="store_true", help="Require isolated V1 migration and rare-crop visuals")
    parser.add_argument("--skip-visual", action="store_true", help="Run only gameplay assertions")
    parser.add_argument("--self-test", action="store_true", help="Test the validator, not the game")
    parser.add_argument("--min-fps", type=float, help="Fail visual cases whose reported average FPS is lower")
    parser.add_argument("--max-p95-ms", type=float, help="Fail visual cases whose reported p95 frame time is higher")
    parser.add_argument("--timeout", type=float, default=45, help="Timeout per build or game process, seconds")
    args = parser.parse_args()
    if args.round9:
        args.round8 = True
    if args.round8:
        args.round7 = True
    if args.round7:
        args.round6 = True
    if args.round6:
        args.round5 = True
    if args.round5:
        args.round4 = True
    if args.round4:
        args.extended = True
    if not 0 < args.timeout < float("inf"):
        parser.error("--timeout must be finite and positive")
    if args.min_fps is not None and (not (0 < args.min_fps < float("inf")) or args.skip_visual):
        parser.error("--min-fps must be finite and positive and requires visual cases")
    if args.max_p95_ms is not None and (not (0 < args.max_p95_ms < float("inf")) or args.skip_visual):
        parser.error("--max-p95-ms must be finite and positive and requires visual cases")
    root = ROOT / "qa-results"
    root.mkdir(exist_ok=True)
    timestamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    run = root / timestamp
    run.mkdir()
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
               "readme_sha256": hashlib.sha256(readme).hexdigest(), "extended": args.extended, "round4": args.round4, "round5": args.round5, "round6": args.round6, "round7": args.round7, "round8": args.round8, "round9": args.round9,
               "thresholds": {"average_fps_min": args.min_fps, "frame_p95_ms_max": args.max_p95_ms,
                              "paced_average_fps_min": PACED_MIN_FPS if args.round7 else None,
                              "paced_frame_p95_ms_max": PACED_MAX_P95_MS if args.round7 else None}}
    print(f"QA output: {run}", flush=True)
    executable = args.exe.resolve() if args.exe else run / ("cozy_farm.exe" if sys.platform == "win32" else "cozy_farm")
    geometry_ok = output_case(summary, "geometry-source", run / "geometry-source", audit_source)
    build_started_at = utc_now()
    build_started = time.perf_counter()
    try:
        if not args.exe:
            run_logged(["odin", "build", ".", f"-out:{executable}", "-o:speed"], ROOT, run / "build.log", args.timeout)
            if geometry_ok and source_inputs()[1] != summary["cases"]["geometry-source"]["source_sha256"]:
                raise QAFailure("Odin sources changed during this build; rerun after the workspace is stable")
        if not executable.is_file():
            raise QAFailure(f"Game executable not found: {executable}")
        summary["cases"]["build"] = {
            "status": "pass", "built_now": not bool(args.exe),
            "executable_sha256": hashlib.sha256(executable.read_bytes()).hexdigest(),
            "started_at_utc": build_started_at, "case_seconds": round(time.perf_counter() - build_started, 3),
            "build_log": "build.log" if not args.exe else None,
            "compiled_source_sha256": summary["cases"]["geometry-source"].get("source_sha256") if not args.exe else None,
        }
        print("PASS build" if not args.exe else "PASS existing executable located", flush=True)
        def logic_case(work: Path) -> dict:
            output, duration = run_logged([str(executable), "--test"], work, work / "runtime.log", args.timeout)
            if not PASS_MARKER.search(output):
                raise QAFailure("Missing QA_TEST_PASS marker (see runtime.log)")
            return {"elapsed_seconds": round(duration, 3), "reported_passes": len(PASS_LINE.findall(output))}
        ok = output_case(summary, "gameplay", run / "gameplay", logic_case) and geometry_ok
        def persistence_case(work: Path) -> dict:
            durations = {}
            for step in ("write", "read"):
                output, duration = run_logged(
                    [str(executable), f"--test-save-{step}"],
                    work, work / f"{step}.log", args.timeout,
                )
                if not PASS_MARKER.search(output):
                    raise QAFailure(f"Missing QA_TEST_PASS marker (see {step}.log)")
                durations[f"{step}_seconds"] = round(duration, 3)
                durations[f"{step}_reported_passes"] = len(PASS_LINE.findall(output))
            return durations
        passed = output_case(summary, "persistence", run / "persistence", persistence_case)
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
        if args.round4:
            def migration_case(work: Path) -> dict:
                path = work / "qa-migration-v1.json"
                backup = work / "qa-migration-v1.json.bak"
                fixture = (ROOT / "tools" / "fixtures" / path.name).read_bytes()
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
                if upgraded.get("version") != 2 or actual.get("coins") != 303 or actual.get("level") != 4:
                    raise QAFailure("V2 upgraded version/progress not preserved")
                if any(actual.get("inv", {}).get(name) != count for name, count in expected.items()):
                    raise QAFailure("V2 rare inventory differs from the migrated fixture expectations")
                details.update(v1_backup_byte_identical=True, v1_fixture_sha256=hashlib.sha256(fixture).hexdigest(),
                               v1_backup_sha256=hashlib.sha256(backup.read_bytes()).hexdigest(),
                               v2_version=2, v2_sha256=hashlib.sha256(path.read_bytes()).hexdigest(),
                               v2_rare_inventory=expected)
                return details
            migrated = output_case(summary, "save-migration-v1-v2", run / "save-migration-v1-v2", migration_case)
            ok = migrated and ok
        if args.round5:
            variants = list(EXIT_MARKERS)
            if args.skip_visual:
                variants = [name for name in variants if name.startswith("stale-close-")]
            for name in variants:
                passed = output_case(
                    summary, name, run / name,
                    lambda work, name=name: main_exit_case(executable, work, name, args.timeout),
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
                    lambda work, name=name: round7_case(executable, work, name, args.timeout),
                )
                ok = passed and ok
        if args.round8 and not args.skip_visual:
            for name in ("pause-replay", "guarded-dusk-conflict"):
                passed = output_case(
                    summary, name, run / name,
                    lambda work, name=name: round8_case(executable, work, name, args.timeout),
                )
                ok = passed and ok
        if args.round9 and not args.skip_visual:
            walkthrough = output_case(
                summary, "starter-walkthrough", run / "starter-walkthrough",
                lambda work: starter_walkthrough_case(executable, work, args.timeout),
            )
            ok = walkthrough and ok
        if not args.skip_visual:
            pictures_ok = render_suite(summary, run, executable, args.timeout, args.min_fps, args.max_p95_ms,
                                       args.extended, args.round4, args.round5, args.round7, args.round8)
            ok = pictures_ok and ok
        negative_ok = output_case(
            summary, "validator-negatives", run / "validator-negatives", negative_case,
        )
        ok = negative_ok and ok
    except (QAFailure, OSError) as exc:
        summary["cases"]["build"] = {"status": "fail", "error": str(exc), "started_at_utc": build_started_at,
                                      "case_seconds": round(time.perf_counter() - build_started, 3), "build_log": "build.log"}
        print(f"FAIL build: {exc}", file=sys.stderr)
        ok = False
    summary["status"] = "pass" if ok else "fail"
    summary["elapsed_seconds"] = round(time.perf_counter() - suite_start, 3)
    (run / "report.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())

