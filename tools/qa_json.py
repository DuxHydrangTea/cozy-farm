"""Bounded, strict UTF-8 JSON for local QA/release evidence."""
from pathlib import Path
import json
import math

DEFAULT_LIMIT = 8 * 1024 * 1024


def unique_keys(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate key {key!r}")
        result[key] = value
    return result


def reject_constant(literal):
    raise ValueError(f"non-finite number {literal}")


def finite_float(text):
    result = float(text)
    if not math.isfinite(result):
        reject_constant(text)
    return result


def read_json_bytes(path: Path, *, limit: int = DEFAULT_LIMIT) -> bytes:
    if not path.is_file():
        raise ValueError(f"Expected a regular JSON file at {path.name}")
    with path.open("rb") as handle:
        raw = handle.read(limit + 1)
    if len(raw) > limit:
        raise ValueError(f"exceeds {limit} bytes")
    return raw


def load_json_bound(path: Path, *, limit: int = DEFAULT_LIMIT) -> tuple[dict, bytes]:
    """Return the same raw bytes that supplied the validated object."""
    try:
        raw = read_json_bytes(path, limit=limit)
        value = json.loads(raw.decode("utf-8"), object_pairs_hook=unique_keys,
                           parse_constant=reject_constant, parse_float=finite_float)
        if not isinstance(value, dict):
            raise ValueError("top-level value must be an object")
        return value, raw
    except (OSError, ValueError, RecursionError) as exc:
        raise ValueError(f"Invalid JSON evidence {path.name}: {exc}") from exc


def load_json_object(path: Path, *, limit: int = DEFAULT_LIMIT) -> dict:
    return load_json_bound(path, limit=limit)[0]
