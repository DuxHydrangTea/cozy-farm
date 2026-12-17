"""Classify an observed Git release state without touching Git or the network."""
from __future__ import annotations


def _commit_oid(value: object) -> str | None:
    if not isinstance(value, str) or len(value) not in (40, 64):
        return None
    if any(char not in "0123456789abcdefABCDEF" for char in value):
        return None
    if not value.strip("0"):
        return None
    return value.lower()


def classify_git_release(
    *,
    branch: str,
    head: str | None,
    remote_head: str | None,
    parent: str | None,
    head_matches_release: bool,
    remote_includes_head: bool | None,
    staged_clean: bool,
) -> str:
    """Authorize neither writes nor pushes; report only the observed state.

    Supply the freshly queried remote tip (not a cached tracking ref) and the
    sole parent of HEAD, or None when unavailable or HEAD is a merge/root.
    A distinct, newer remote may prove an existing release is already pushed,
    but this classifier never asks the caller to overwrite or integrate it.
    """
    if branch != "main" or staged_clean is not True:
        return "conflict"
    if type(head_matches_release) is not bool or type(remote_includes_head) is not bool:
        return "conflict"
    local, remote, previous = map(_commit_oid, (head, remote_head, parent))
    if not local or not remote or not previous:
        return "conflict"
    if len(local) != len(remote) or len(local) != len(previous) or local == previous:
        return "conflict"

    if local == remote:
        return "known_pushed" if head_matches_release else "ready_new"
    if not head_matches_release:
        return "conflict"
    if previous == remote:
        # A commit cannot be an ancestor of its own parent.
        return "conflict" if remote_includes_head else "retry_single"
    if remote_includes_head:
        return "known_pushed"
    return "conflict"


def test_classify_git_release() -> None:
    older, prior, release, newer = (letter * 40 for letter in "abcd")
    baseline = {
        "branch": "main",
        "head": release,
        "remote_head": release,
        "parent": prior,
        "head_matches_release": False,
        "remote_includes_head": True,
        "staged_clean": True,
    }

    def state(**overrides: object) -> str:
        return classify_git_release(**(baseline | overrides))

    assert state() == "ready_new"
    assert state(head_matches_release=True) == "known_pushed"
    assert state(head_matches_release=True, remote_head=newer) == "known_pushed"
    assert state(head_matches_release=True, remote_head=prior, remote_includes_head=False) == "retry_single"
    assert state(head_matches_release=True, remote_head=prior) == "conflict"
    assert state(head_matches_release=True, remote_head=older, remote_includes_head=False) == "conflict"
    assert state(head_matches_release=True, remote_head=newer, remote_includes_head=False) == "conflict"
    assert state(remote_head=newer) == "conflict"
    assert state(remote_head=prior, remote_includes_head=False) == "conflict"
    assert state(remote_head=None) == "conflict"
    assert state(remote_includes_head=None) == "conflict"
    assert state(parent=None) == "conflict"
    assert state(parent=release) == "conflict"
    assert state(branch="feature") == "conflict"
    assert state(staged_clean=False) == "conflict"
    assert state(staged_clean=1) == "conflict"
    assert state(head_matches_release="false") == "conflict"
    assert state(remote_head="f" * 39) == "conflict"
    assert state(remote_head="g" * 40) == "conflict"
    assert state(remote_head="0" * 40) == "conflict"
    assert state(remote_head="c" * 64) == "conflict"
    assert state(remote_head=release.upper()) == "ready_new"
    assert state(head="c" * 64, remote_head="C" * 64, parent="b" * 64) == "ready_new"


if __name__ == "__main__":
    test_classify_git_release()
