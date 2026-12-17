"""Render an observed Git release handoff; never use Git, the network, or files."""
from __future__ import annotations

import re


_OID = re.compile(r"(?:[0-9a-fA-F]{40}|[0-9a-fA-F]{64})")
_COMMIT_LINK = re.compile(
    r"https://github\.com/"
    r"(?P<owner>[A-Za-z0-9](?:[A-Za-z0-9-]{0,37}[A-Za-z0-9])?)/"
    r"(?P<repo>[A-Za-z0-9_.-]{1,100})/commit/"
    r"(?P<oid>[0-9a-fA-F]{40}|[0-9a-fA-F]{64})"
)
_PREFLIGHT = {"preflight", "preflight_ok", "ready_new", "retry_single", "dry_run"}


def _release_oid(value: object) -> str | None:
    if not isinstance(value, str) or not _OID.fullmatch(value):
        return None
    return value.lower() if value.strip("0") else None


def _release_link(value: object, oid: str) -> str | None:
    if not isinstance(value, str):
        return None
    match = _COMMIT_LINK.fullmatch(value)
    if not match or match["repo"] in {".", ".."} or _release_oid(match["oid"]) != oid:
        return None
    return value


def release_receipt(plan: dict) -> str:
    """Say only what the caller verified; never disclose untrusted report details."""
    plan = plan if isinstance(plan, dict) else {}
    status = plan.get("status")
    if plan.get("preflight_only") is True or isinstance(status, str) and status in _PREFLIGHT:
        return "Mới kiểm tra trước khi đẩy. Chưa xác minh commit trên GitHub."

    oid = _release_oid(plan.get("commit"))
    if plan.get("push_verified") is True and oid is not None:
        link = _release_link(plan.get("commit_url"), oid)
        label = f"`{oid[:12]}`"
        if link is not None:
            label = f"[`{oid[:12]}`]({link})"
        return f"Đã xác minh commit {label} có trên GitHub."

    return "Chưa xác minh được commit trên GitHub, nên chưa thể xác nhận đã đẩy thành công."


def test_git_release_report() -> None:
    """In-memory checks only; no Git process or host path access."""
    oid = "a701beef1234" + "2" * 28
    url = f"https://github.com/cozy-team/cozy-farm/commit/{oid}"
    verified = {"status": "pushed", "commit": oid, "push_verified": True, "commit_url": url}
    report = release_receipt(verified)
    assert report.startswith("Đã xác minh") and url in report and oid[:12] in report

    for bad in ("0" * 40, "", oid[:12], oid + "\n", "/" + oid, "z" * 40):
        assert release_receipt({**verified, "commit": bad}).startswith("Chưa xác minh")
    for wrong in (False, None, "true", 1):
        assert release_receipt({**verified, "push_verified": wrong}).startswith("Chưa xác minh")

    for bad in (
        url + "?token=SECRET",
        url + "#SECRET",
        url + "\n",
        url.replace("https://", "http://"),
        url.replace("github.com/", "secret@github.com/"),
        url.replace("github.com/", "github.com:443/"),
        url.replace("github.com/", "github.com.attacker.invalid/"),
        url.replace("cozy-farm", ".."),
        url.replace("cozy-farm", "%2e%2e"),
        url.replace(oid, "b" * 40),
    ):
        safe = release_receipt({**verified, "commit_url": bad})
        assert safe.startswith("Đã xác minh") and "://" not in safe and "SECRET" not in safe

    preflight = release_receipt({**verified, "status": "preflight"})
    assert preflight.startswith("Mới kiểm tra") and url not in preflight
    assert "Mới kiểm tra" in release_receipt({"preflight_only": True})
    assert release_receipt({"status": "conflict", "error": r"C:\Users\private\save.json"}).startswith("Chưa xác minh")
    assert "private" not in release_receipt({**verified, "remote": "/private/workspace"})
    assert release_receipt({"push_verified": True, "commit": "A" * 64}).startswith("Đã xác minh")


if __name__ == "__main__":
    test_git_release_report()
