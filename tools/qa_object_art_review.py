"""Validate a review receipt against an already approved object adapter, without changing QA permissions."""

from __future__ import annotations

import argparse
import json
from pathlib import Path
import re

import qa_asset_gate as gate

CATEGORIES = frozenset({"buildings", "icons", "props", "furnishings", "crops", "livestock", "trees"})
FIXTURE_CASES = frozenset({"missing", "corrupt", "wrong_size", "valid_anchor"})
FIELDS = frozenset({"category", "module", "procedures", "sheets", "purpose", "fixtures"})
_MODULE = re.compile(r"src/cozy_farm/[a-z][a-z0-9_]+[.]odin")
_SYMBOL = re.compile(r"[a-z][a-z0-9_]*")
_PNG = re.compile(r"assets/(?:[A-Za-z0-9_(). -]+/)+[A-Za-z0-9_(). -]+[.]png")
_FROZEN = re.compile(r"(^|[ _/.-])(terrain|tile|tiles|road|roads|path|paths|fence|fences)([ _/.-]|$)", re.I)


def _exact_terms(raw: object, label: str, check: re.Pattern | None = None) -> set[str]:
    if not isinstance(raw, list) or not raw or any(not isinstance(value, str) for value in raw):
        raise ValueError(f"{label} must be a nonempty list of exact names")
    if len(set(raw)) != len(raw) or (check is not None and not all(check.fullmatch(value) for value in raw)):
        raise ValueError(f"{label} contains a duplicate or non-exact name")
    return set(raw)


def validate_receipt(receipt: object, sources: dict[str, bytes]) -> dict:
    """An acknowledgement of scope only. The raw gate runs first and stays authoritative."""
    if not isinstance(receipt, dict) or receipt.keys() != FIELDS:
        raise ValueError("unexpected object art review fields")
    module = receipt["module"]
    if not isinstance(module, str) or not _MODULE.fullmatch(module) or ".." in module:
        raise ValueError("one exact repository Odin module is required")
    if module not in sources:
        raise ValueError("reviewed source module unavailable")
    checked = gate.check_source(module, sources[module])
    category = receipt["category"]
    if not isinstance(category, str) or category not in CATEGORIES or _FROZEN.search(module):
        raise ValueError("terrain, road, and fence changes cannot register as object art")
    purpose = receipt["purpose"]
    if not isinstance(purpose, str) or not 8 <= len(purpose.strip()) <= 160 or not purpose.isprintable():
        raise ValueError("brief one-line object use and fallback intent required")
    names = _exact_terms(receipt["procedures"], "procedures", _SYMBOL)
    sheets = _exact_terms(receipt["sheets"], "local PNGs", _PNG)
    if any(".." in sheet or _FROZEN.search(sheet) for sheet in sheets):
        raise ValueError("terrain, road, and fence changes cannot register as object art")
    if sheets != set(checked.local_pngs):
        raise ValueError("receipt must match exactly the PNG paths that passed source review")
    approved_procedures = [
        {name for name, _digest in sites if not name.startswith("@")}
        for sites, pngs, refs in gate.REVIEWED_RUNTIME.get(module, ())
        if set(pngs) == sheets and set(refs) == checked.reviewed_refs
    ]
    if not approved_procedures or any(names != approved for approved in approved_procedures):
        raise ValueError("receipt must match exactly the approved object procedures")
    if _exact_terms(receipt["fixtures"], "synthetic fixture cases") != FIXTURE_CASES:
        raise ValueError("receipt must list missing, corrupt, wrong_size and valid_anchor checks")
    return {"category": category, "procedures": len(names), "local_sheets": len(sheets),
            "fixture_execution_verified": False, "source_gate_changed": False}


def check_checkout(receipt: object, root: Path) -> dict:
    if not isinstance(receipt, dict):
        raise ValueError("review receipt must be a JSON object")
    module = receipt.get("module")
    if not isinstance(module, str) or not _MODULE.fullmatch(module):
        raise ValueError("one exact repository Odin module is required")
    root = root.resolve()
    path = root / module
    if not path.is_file() or path.is_symlink() or path.resolve() != path:
        raise ValueError("reviewed source must be a canonical file")
    gate.tracked_source_inventory(root)
    return validate_receipt(receipt, {module: path.read_bytes()})


def _unique_json(pairs: list[tuple[str, object]]) -> dict:
    if len(dict(pairs)) != len(pairs):
        raise ValueError("duplicate receipt fields")
    return dict(pairs)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("receipt", type=Path, help="One local review receipt in JSON")
    args = parser.parse_args()
    try:
        receipt = json.loads(args.receipt.read_text(encoding="utf-8"), object_pairs_hook=_unique_json)
        result = check_checkout(receipt, Path(__file__).resolve().parents[1])
    except (OSError, ValueError) as exc:
        parser.exit(1, f"Invalid review receipt: {exc}\n")
    print(json.dumps(result, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
