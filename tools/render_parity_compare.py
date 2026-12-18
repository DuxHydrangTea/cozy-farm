"""Compare the actual decoded pixels from an isolated R50 render-parity case."""
from __future__ import annotations

import argparse
import hashlib
import importlib
import os
import stat
import struct
import sys
import zlib
from pathlib import Path
from types import ModuleType

SCENES = ("animals-day", "animals-dusk", "pointer-plot", "pointer-ui", "town", "contrast")
VARIANTS = ("reference", "optimized")
NAMES = frozenset(f"qa-render-parity-{scene}-{variant}.png" for scene in SCENES for variant in VARIANTS)


def _qa_module() -> ModuleType:
    # In the normal runner use the live decoder and its own exception type.
    # Loading as a sibling module also works for the standalone self-test.
    main = sys.modules.get("__main__")
    origin = getattr(main, "__file__", None)
    qa_path = Path(__file__).resolve().with_name("qa.py")
    if main is not None and origin is not None and Path(origin).resolve() == qa_path:
        return main
    return importlib.import_module("qa")


def _check_names(names: set[str], qa: ModuleType) -> None:
    missing = NAMES - names
    unexpected = names - NAMES - {"runtime.log"}
    if missing or unexpected:
        details = []
        if missing:
            details.append("missing: " + ", ".join(sorted(missing)))
        if unexpected:
            details.append("unexpected: " + ", ".join(sorted(unexpected)))
        raise qa.QAFailure("R50 parity expected exactly twelve named PNGs (optional runtime.log); " + "; ".join(details))


def _case_dir(work: Path, qa: ModuleType) -> Path:
    absolute = Path(os.path.abspath(work))
    try:
        resolved = absolute.resolve(strict=True)
        if resolved != absolute or not resolved.is_dir():
            raise qa.QAFailure("R50 parity case must be a real isolated directory, not a linked path")
        entries = list(resolved.iterdir())
        _check_names({entry.name for entry in entries}, qa)
        for entry in entries:
            # lstat excludes symlinks and directories; canonical resolution
            # also catches Windows redirecting paths. Neither log nor other
            # files are read when the directory inventory is not exact.
            info = entry.lstat()
            if (not stat.S_ISREG(info.st_mode) or info.st_nlink > 1 or
                    entry.resolve(strict=True) != entry):
                raise qa.QAFailure(f"R50 parity artifact must be an unlinked regular file: {entry.name}")
    except OSError as exc:
        raise qa.QAFailure(f"Cannot inspect isolated R50 parity case: {exc}") from exc
    return resolved


def _decoded_digest(payload: bytes, expected: tuple[int, int], qa: ModuleType) -> tuple[str, int]:
    width, height, channels, raw = qa.read_png(payload, expected)
    stride = width * channels
    prior = bytearray(stride)
    digest = hashlib.sha256()
    for y in range(height):
        at = y * (stride + 1)
        row = bytearray(raw[at + 1 : at + 1 + stride])
        qa.unfilter(raw[at], row, prior, channels)
        digest.update(row)
        prior = row
    return digest.hexdigest(), channels


def _image_digest(path: Path, expected: tuple[int, int], qa: ModuleType) -> tuple[str, int]:
    try:
        return _decoded_digest(qa.png_payload(path, expected), expected, qa)
    except (OSError, qa.QAFailure) as exc:
        raise qa.QAFailure(f"R50 parity {path.name}: {exc}") from exc


def compare_frame_parity(work: Path, expected: tuple[int, int]) -> dict:
    """Re-decode all 12 screenshots and require six exact, distinct pairs."""
    qa = _qa_module()
    if len(expected) != 2 or any(type(value) is not int or value <= 0 for value in expected):
        raise qa.QAFailure("R50 parity expected (positive integer width, positive integer height)")
    width, height = expected
    directory = _case_dir(work, qa)
    pair_hashes: dict[str, str] = {}
    pair_channels: dict[str, int] = {}
    unique: dict[str, str] = {}
    for scene in SCENES:
        reference = directory / f"qa-render-parity-{scene}-reference.png"
        optimized = directory / f"qa-render-parity-{scene}-optimized.png"
        ref_hash, ref_channels = _image_digest(reference, expected, qa)
        opt_hash, opt_channels = _image_digest(optimized, expected, qa)
        if ref_channels != opt_channels or ref_hash != opt_hash:
            raise qa.QAFailure(
                f"R50 decoded-pixel mismatch in {scene}: reference {ref_channels}ch {ref_hash}; "
                f"optimized {opt_channels}ch {opt_hash}"
            )
        if ref_hash in unique:
            raise qa.QAFailure(f"R50 fixtures {unique[ref_hash]} and {scene} decoded to identical pixels")
        unique[ref_hash] = scene
        pair_hashes[scene] = ref_hash
        pair_channels[scene] = ref_channels
    return {
        "pair_count": len(pair_hashes),
        "image_count": len(NAMES),
        "width": width,
        "height": height,
        "same_decoded_pixels_per_pair": True,
        "independently_redecoded_pixels_per_pair": width * height,
        "pair_pixel_sha256": pair_hashes,
        "pair_channels": pair_channels,
    }


def _rgba_fixture(qa: ModuleType, alpha: int) -> bytes:
    def chunk(tag: bytes, data: bytes) -> bytes:
        body = tag + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body))

    header = struct.pack(">IIBBBBB", 1, 1, 8, 6, 0, 0, 0)
    scanline = bytes((0, 22, 44, 66, alpha))
    return qa.PNG_SIGNATURE + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(scanline)) + chunk(b"IEND", b"")


def self_test() -> None:
    qa = _qa_module()
    size = (3, 2)

    def colors(x: int, y: int) -> tuple[int, int, int]:
        return (x * 41 + y, 92 - x, 12 + y * 2)

    first = qa.png_fixture(*size, colors, kind=0)
    recoded = qa.png_fixture(*size, colors, kind=4)
    assert first != recoded and _decoded_digest(first, size, qa) == _decoded_digest(recoded, size, qa)
    raster = bytes(channel for y in range(size[1]) for x in range(size[0]) for channel in colors(x, y))
    assert _decoded_digest(first, size, qa) == (hashlib.sha256(raster).hexdigest(), 3)
    changed = qa.png_fixture(*size, lambda x, y: colors(y, x), kind=1)
    assert _decoded_digest(first, size, qa) != _decoded_digest(changed, size, qa)
    a = _decoded_digest(_rgba_fixture(qa, 255), (1, 1), qa)
    b = _decoded_digest(_rgba_fixture(qa, 254), (1, 1), qa)
    assert a[1] == b[1] == 4 and a[0] != b[0]
    _check_names(set(NAMES), qa)
    _check_names(set(NAMES) | {"runtime.log"}, qa)
    for operation in (
        lambda: _check_names(set(NAMES) | {"unexpected.png"}, qa),
        lambda: _check_names(set(), qa),
        lambda: _decoded_digest(first, (2, 3), qa),
    ):
        try:
            operation()
        except qa.QAFailure:
            continue
        raise AssertionError("malformed parity fixture unexpectedly accepted")


if __name__ == "__main__":
    sys.dont_write_bytecode = True
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--self-test", action="store_true", required=True)
    parser.parse_args()
    self_test()
    print("RENDER_PARITY_COMPARE_SELF_TEST_PASS")
