"""Compare an already captured release scope and save metadata witness.

No repository, executable or save is opened here. The caller owns capture and
provenance for all inputs; the save witness must be metadata, not save bytes.
"""


def _unique_paths(paths: list[str]) -> set[str] | None:
    if not isinstance(paths, list) or not paths:
        return None
    items: set[str] = set()
    for path in paths:
        # Compare original path strings exactly; do not case-fold or resolve them.
        if not isinstance(path, str) or not path.strip() or "\0" in path or path in items:
            return None
        items.add(path)
    return items


def verify_commit_scope(
    changed: list[str],
    expected: list[str],
    before_save: bytes,
    after_save: bytes,
    expected_exe_sha: str | None,
    committed_exe_sha: str | None,
) -> bool:
    """Check exact scope, unchanged opaque metadata, and an optional hash pair."""
    actual_paths = _unique_paths(changed)
    expected_paths = _unique_paths(expected)
    if actual_paths is None or expected_paths is None or actual_paths != expected_paths:
        return False
    if not isinstance(before_save, bytes) or not isinstance(after_save, bytes):
        return False
    if before_save != after_save:
        return False
    if expected_exe_sha is None or committed_exe_sha is None:
        return expected_exe_sha is None and committed_exe_sha is None
    return (
        isinstance(expected_exe_sha, str)
        and isinstance(committed_exe_sha, str)
        and bool(expected_exe_sha)
        and expected_exe_sha == expected_exe_sha.strip()
        and expected_exe_sha == committed_exe_sha
    )


def self_test() -> None:
    changed = ["farm.odin", "tools/qa.py"]
    expected = ["tools/qa.py", "farm.odin"]
    before = b"mode=100644;size=4132;mtime=123"
    digest = "a" * 64
    other_digest = "b" * 64

    checks = (
        (verify_commit_scope(changed, expected, before, before, None, None),
         "path order does not matter"),
        (verify_commit_scope(changed, expected, before, before, digest, digest),
         "exact executable hash matches"),
        (verify_commit_scope(changed, expected, b"\x00\xff", b"\x00\xff", None, None),
         "metadata is opaque and not parsed"),
        (not verify_commit_scope(changed, expected, before, before + b"!", None, None),
         "metadata difference fails"),
        (not verify_commit_scope(changed, expected, before, before, digest, other_digest),
         "different executable hash fails"),
        (not verify_commit_scope(changed, expected, before, before, digest, digest.upper()),
         "executable hashes compare exactly without normalization"),
        (not verify_commit_scope(changed, expected, before, before, digest, None) and
         not verify_commit_scope(changed, expected, before, before, None, digest),
         "missing one side is not an omitted check"),
        (not verify_commit_scope(changed, expected, before, before, "", "") and
         not verify_commit_scope(changed, expected, before, before, " ", " "),
         "empty executable hash is not evidence"),
        (not verify_commit_scope([], [], before, before, None, None),
         "empty release scope fails"),
        (not verify_commit_scope(changed + ["extra.odin"], expected, before, before, None, None)
         and not verify_commit_scope(changed[:1], expected, before, before, None, None),
         "extra and missing paths fail"),
        (not verify_commit_scope(changed + [changed[0]], expected, before, before, None, None)
         and not verify_commit_scope(changed, expected + [expected[0]], before, before, None, None),
         "duplicates fail in either list"),
        (not verify_commit_scope([""], [""], before, before, None, None) and
         not verify_commit_scope([" "], [" "], before, before, None, None) and
         not verify_commit_scope(["bad\0name"], ["bad\0name"], before, before, None, None),
         "empty or malformed names fail even if both lists contain them"),
        (changed == ["farm.odin", "tools/qa.py"] and expected == ["tools/qa.py", "farm.odin"],
         "verifier does not mutate the path lists"),
    )
    for ok, message in checks:
        if not ok:
            raise AssertionError(message)

