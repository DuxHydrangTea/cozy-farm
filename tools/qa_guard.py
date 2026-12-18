#!/usr/bin/env python3
"""Repository-local engine/driver leases and safe process tracking for Cozy Farm QA."""

from __future__ import annotations

import ctypes
import errno
import json
import os
import subprocess
import stat
import sys
import tempfile
import time
from contextlib import contextmanager
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterator

from qa_json import load_json_object

BUSY_EXIT = 75
_ENGINE: tuple[Path, Path] | None = None


class Busy(RuntimeError):
    pass


class ScopeError(ValueError):
    pass


def utc_now() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z")


def read_object(path: Path) -> dict | None:
    try:
        value = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    return value if isinstance(value, dict) else None


METADATA_RETRY_SECONDS = (0.025, 0.05, 0.1, 0.2, 0.4)


def retry_windows_metadata(operation, *, replace_target: Path | None = None):
    """Let a transient Windows reader release share-deny-delete without hiding errors."""
    for delay in METADATA_RETRY_SECONDS:
        try:
            return operation()
        except OSError as exc:
            code = getattr(exc, "winerror", None)
            # MoveFileEx can report ERROR_ACCESS_DENIED for a reader that omitted
            # SHARE_DELETE. Allow the bounded retry only for our ordinary metadata target.
            replacing_regular_file = (code == 5 and replace_target is not None and
                                      replace_target.is_file() and not replace_target.is_symlink())
            if code not in (32, 33) and not replacing_regular_file:
                raise
            time.sleep(delay)
    return operation()


def atomic_json(path: Path, value: dict) -> None:
    fd, tempname = tempfile.mkstemp(prefix=".qa-state-", suffix=".tmp", dir=path.parent)
    temp = Path(tempname)
    try:
        with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as handle:
            json.dump(value, handle, ensure_ascii=True, indent=2, sort_keys=True)
            handle.write("\n")
            handle.flush()
            os.fsync(handle.fileno())
        retry_windows_metadata(lambda: temp.replace(path), replace_target=path)
    finally:
        retry_windows_metadata(lambda: temp.unlink(missing_ok=True))


def repository(root: Path) -> Path:
    root = root.resolve()
    # Nightly clones live under the common repository's qa-results directory.
    candidate = root
    while candidate.parent.name == "qa-results" and (candidate.parent.parent / "main.odin").is_file():
        candidate = candidate.parent.parent
    return candidate


def qa_results_directory(root: Path) -> Path:
    """Only a real repository's qa-results directory may hold QA child data."""
    expected = root.resolve() / "qa-results"
    try:
        actual = expected.resolve()
    except (OSError, RuntimeError) as exc:
        raise ScopeError("QA result root cannot be resolved safely") from exc
    if actual != expected or (expected.exists() and not expected.is_dir()):
        raise ScopeError("QA result root must be the real qa-results directory, not a link or junction")
    return expected


def coordination_path(root: Path) -> Path:
    repo = repository(root)
    results = qa_results_directory(repo)
    nightly = results / "overnight-r10"
    base = nightly / "qa-results" if nightly.is_dir() else results
    path = (base / ".cozy-qa-coordination").resolve()
    if not path.is_relative_to(results):
        raise ScopeError("QA lock path escapes this repository's result tree")
    return path


def process_identity(pid: int) -> tuple[bool | None, str | None]:
    """Return (alive or unknown, process creation identity if available)."""
    if not isinstance(pid, int) or pid <= 0:
        return False, None
    if os.name == "nt":
        from ctypes import wintypes

        kernel = ctypes.WinDLL("kernel32", use_last_error=True)
        open_process = kernel.OpenProcess
        open_process.argtypes = [wintypes.DWORD, wintypes.BOOL, wintypes.DWORD]
        open_process.restype = wintypes.HANDLE
        close = kernel.CloseHandle
        close.argtypes = [wintypes.HANDLE]
        exit_code = kernel.GetExitCodeProcess
        exit_code.argtypes = [wintypes.HANDLE, ctypes.POINTER(wintypes.DWORD)]
        times = kernel.GetProcessTimes
        times.argtypes = [wintypes.HANDLE] + [ctypes.POINTER(wintypes.FILETIME)] * 4
        handle = open_process(0x1000, False, pid)  # PROCESS_QUERY_LIMITED_INFORMATION
        if not handle:
            return (False if ctypes.get_last_error() == 87 else None), None
        try:
            status = wintypes.DWORD()
            if not exit_code(handle, ctypes.byref(status)):
                return None, None
            if status.value != 259:  # STILL_ACTIVE
                return False, None
            stamps = [wintypes.FILETIME() for _ in range(4)]
            if not times(handle, *(ctypes.byref(item) for item in stamps)):
                return True, None
            first = stamps[0]
            return True, f"{(first.dwHighDateTime << 32) | first.dwLowDateTime:x}"
        finally:
            close(handle)
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False, None
    except PermissionError:
        return None, None
    try:
        created = Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[19]
    except (OSError, IndexError):
        return True, None
    return True, created


def still_running(record: dict) -> bool:
    alive, creation = process_identity(record.get("pid"))
    if alive is False:
        return False
    old = record.get("creation")
    return creation is None or old is None or creation == old


def child_records(object_value: dict | None) -> list[dict]:
    if not object_value:
        return []
    rows = object_value.get("children", [object_value])
    if not isinstance(rows, list) or any(not isinstance(row, dict) or
       type(row.get("pid")) is not int or row["pid"] <= 0 for row in rows):
        raise ScopeError("Malformed active-child evidence; inspect before launching another QA")
    return rows


def read_active_children(path: Path) -> list[dict]:
    """Unlike optional owner hints, existing unreadable active evidence blocks launching."""
    try:
        info = retry_windows_metadata(path.lstat)
    except FileNotFoundError:
        return []
    except OSError as exc:
        raise ScopeError(f"Cannot read active-child evidence {path.name}; inspect before retrying") from exc
    if not stat.S_ISREG(info.st_mode) or path.is_symlink():
        raise ScopeError(f"Active-child evidence {path.name} must be a regular file")
    try:
        # Load only real, bounded UTF-8 JSON; preserve any ambiguous existing bytes.
        def load_regular() -> dict:
            try:
                return load_json_object(path)
            except ValueError as exc:
                # The JSON parser wraps OSError. Retry only actual sharing
                # failures, not intentionally rejected malformed metadata.
                if isinstance(exc.__cause__, OSError):
                    raise exc.__cause__
                raise
        value = retry_windows_metadata(load_regular)
        current = retry_windows_metadata(path.lstat)
        if (current.st_dev, current.st_ino, current.st_size, current.st_mtime_ns) != (
                info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns):
            raise ValueError("active-child evidence changed while being read")
        if not value:
            raise ValueError("empty active-child evidence")
        rows = child_records(value)
        if not rows:
            raise ValueError("active-child evidence records no observed process")
        return rows
    except (OSError, ValueError) as exc:
        raise ScopeError(f"Malformed or unreadable active-child evidence {path.name}; inspect before retrying") from exc


def save_child_records(active: Path, rows: list[dict]) -> None:
    if not rows:
        retry_windows_metadata(lambda: active.unlink(missing_ok=True))
    else:
        atomic_json(active, rows[0] if len(rows) == 1 else {"children": rows})


def lock_byte(handle, *, release: bool = False) -> None:
    handle.seek(0)
    if os.name == "nt":
        import msvcrt

        msvcrt.locking(handle.fileno(), msvcrt.LK_UNLCK if release else msvcrt.LK_NBLCK, 1)
    else:
        import fcntl

        fcntl.flock(handle, fcntl.LOCK_UN if release else fcntl.LOCK_EX | fcntl.LOCK_NB)


@contextmanager
def lease(root: Path, role: str, *, test_directory: Path | None = None) -> Iterator[Path]:
    global _ENGINE
    if role not in ("engine", "driver"):
        raise ScopeError("Unsupported QA coordination role")
    root = root.resolve()
    folder = test_directory or coordination_path(root)
    folder.mkdir(parents=True, exist_ok=True)
    lock_path, owner_path = (folder / f"{role}.{suffix}" for suffix in ("lock", "owner.json"))
    active = folder / "active-child.json"
    with lock_path.open("a+b", buffering=0) as handle:
        if handle.seek(0, os.SEEK_END) == 0:
            handle.write(b"Q")
        try:
            lock_byte(handle)
        except OSError as exc:
            if exc.errno not in (errno.EACCES, errno.EAGAIN, errno.EDEADLK):
                raise
            owner = read_object(owner_path) or {}
            raise Busy(f"{role} already active (PID {owner.get('pid', 'unknown')}); try after it finishes") from exc
        try:
            if role == "engine":
                for previous in read_active_children(active):
                    if still_running(previous):
                        raise Busy(f"previous QA child {previous.get('pid')} ({previous.get('label')}) is alive; "
                                   "will not start another process or terminate it")
                retry_windows_metadata(lambda: active.unlink(missing_ok=True))
                if _ENGINE is not None:
                    raise ScopeError("Nested engine lease is not allowed")
                _ENGINE = (root, active)
            atomic_json(owner_path, {"pid": os.getpid(), "role": role, "started_utc": utc_now(),
                                     "candidate": root.name})
            yield folder
        finally:
            if role == "engine" and _ENGINE == (root, active):
                _ENGINE = None
            try:
                current = read_object(owner_path)
                if current and current.get("pid") == os.getpid():
                    retry_windows_metadata(lambda: owner_path.unlink(missing_ok=True))
            finally:
                lock_byte(handle, release=True)


WORKER_CUTOFF_ENV = "COZY_QA_WORKER_CUTOFF_UTC"
WORKER_CUTOFF_EXIT = 78


class Worker_Cutoff(RuntimeError):
    """A coordinated worker has reached its deadline between owned children."""


def check_worker_cutoff() -> None:
    raw = os.environ.get(WORKER_CUTOFF_ENV)
    if raw is None:
        return
    try:
        cutoff = float(raw)
    except ValueError as exc:
        raise Worker_Cutoff("Invalid QA worker deadline; no process started") from exc
    if not 0 < cutoff < float("inf") or time.time() >= cutoff:
        raise Worker_Cutoff("QA worker reached its cutoff; no further child was launched")


def check_child_scope(root: Path, command: list[str], cwd: Path) -> None:
    canonical = Path(os.path.abspath(cwd))
    working = canonical.resolve()
    results = qa_results_directory(root)
    if working != canonical:
        raise ScopeError("QA child working directory must not traverse a link or junction")
    if working.is_relative_to(results) and working != results:
        return
    executable = Path(command[0]).name.lower()
    if working == root and executable in ("odin", "odin.exe") and command[1:2] in (["build"], ["check"]):
        return
    raise ScopeError(f"Refusing to launch {executable} from a non-isolated QA test directory")


@contextmanager
def tracked_child(command: list[str], *, cwd: Path, **kwargs: Any) -> Iterator[subprocess.Popen]:
    """Retain every child in shared liveness evidence, including an intentional QA sibling."""
    engine = _ENGINE
    active = None
    prior = []
    if engine is not None:
        root, active = engine
        check_worker_cutoff()
        check_child_scope(root, command, Path(cwd))
        prior = read_active_children(active)
    with subprocess.Popen(command, cwd=cwd, **kwargs) as child:
        registered = False
        try:
            if active is not None:
                live, creation = process_identity(child.pid)
                record = {"pid": child.pid, "creation": creation, "observed_alive": live,
                          "label": Path(command[0]).name, "started_utc": utc_now()}
                save_child_records(active, [*prior, record])
                registered = True
            yield child
        finally:
            if child.poll() is None:
                child.kill()  # Own synthetic child only, never an external or prior process.
                child.wait()
            if active is not None and registered:
                remaining = [r for r in read_active_children(active) if r["pid"] != child.pid]
                save_child_records(active, remaining)


def run_tracked(command: list[str], *, cwd: Path, timeout: float, check: bool = False, **kwargs: Any):
    if kwargs.get("stdout") == subprocess.PIPE and kwargs.get("stderr") == subprocess.STDOUT:
        # The clean-room caller needs merged output, but no inherited pipe
        # should extend its lifetime beyond that of the child it launched.
        args = dict(kwargs)
        args.pop("stdout")
        args.pop("stderr")
        encoding = args.pop("encoding", None)
        errors = args.pop("errors", None)
        text_mode = args.pop("text", False) or encoding is not None or errors is not None
        with tempfile.TemporaryFile(mode="w+b", buffering=0) as sink:
            with tracked_child(command, cwd=cwd, stdout=sink, stderr=subprocess.STDOUT, **args) as child:
                code = wait_owned_log(child, command, sink, timeout, QA_LOG_LIMIT)
            sink.seek(0)
            out = sink.read(QA_LOG_LIMIT + 1)
        if len(out) > QA_LOG_LIMIT:
            raise LogBudgetExceeded("QA tool output exceeded its bounded capture limit")
        output = (out.decode(encoding or "utf-8", errors or "replace").replace("\r\n", "\n").replace("\r", "\n")
                  if text_mode else out)
        result = subprocess.CompletedProcess(command, code, output, None)
        if check:
            result.check_returncode()
        return result
    if _ENGINE is None:
        return subprocess.run(command, cwd=cwd, timeout=timeout, check=check, **kwargs)
    with tracked_child(command, cwd=cwd, **kwargs) as child:
        try:
            stdout, stderr = child.communicate(timeout=timeout)
        except subprocess.TimeoutExpired as exc:
            child.kill()
            stdout, stderr = child.communicate()
            exc.output, exc.stderr = stdout, stderr
            raise
        result = subprocess.CompletedProcess(command, child.returncode, stdout, stderr)
        if check:
            result.check_returncode()
        return result


# Direct file output is intentional: a synthetic tool can hand its stdout
# handle to its own helper. Waiting for EOF would defeat the owner's deadline.
QA_LOG_LIMIT = 8 * 1024 * 1024  # Full native/optimizer logs fit; never decode more.
LOG_CHECK_SECONDS = 0.025


class LogBudgetExceeded(RuntimeError):
    pass


def run_tracked_to_log(command: list[str], *, cwd: Path, log: Path, timeout: float,
                       byte_limit: int = QA_LOG_LIMIT) -> int:
    if not 0 < byte_limit <= QA_LOG_LIMIT or not 0 < timeout < float("inf"):
        raise ValueError("QA log size and timeout must be positive and bounded")
    with log.open("wb", buffering=0) as out:
        with tracked_child(command, cwd=cwd, stdout=out, stderr=subprocess.STDOUT) as child:
            return wait_owned_log(child, command, out, timeout, byte_limit)


def wait_owned_log(child: subprocess.Popen, command: list[str], out, timeout: float, byte_limit: int) -> int:
    end = time.monotonic() + timeout
    while child.poll() is None:
        if os.fstat(out.fileno()).st_size > byte_limit:
            raise LogBudgetExceeded(f"QA log exceeded {byte_limit} bytes")
        remaining = end - time.monotonic()
        if remaining <= 0:
            raise subprocess.TimeoutExpired(command, timeout)
        try:
            child.wait(timeout=min(remaining, LOG_CHECK_SECONDS))
        except subprocess.TimeoutExpired:
            pass
    if os.fstat(out.fileno()).st_size > byte_limit:
        raise LogBudgetExceeded(f"QA log exceeded {byte_limit} bytes")
    return child.returncode


def cap_log_evidence(log: Path, note: str, byte_limit: int = QA_LOG_LIMIT) -> None:
    # Retain the bounded prefix delivered live, plus the exact failure category.
    suffix = ("\nQA: " + note + "\n").encode("utf-8", errors="replace")[:byte_limit]
    with log.open("r+b", buffering=0) as handle:
        keep = min(os.fstat(handle.fileno()).st_size, max(0, byte_limit - len(suffix)))
        handle.truncate(keep)
        handle.seek(keep)
        handle.write(suffix)


def guarded(root: Path, operation) -> int:
    if any(arg in ("--help", "-h") for arg in sys.argv[1:]):
        return operation()
    try:
        with lease(root, "engine"):
            return operation()
    except Worker_Cutoff as exc:
        print(f"QA_CUTOFF: {exc}", file=sys.stderr, flush=True)
        return WORKER_CUTOFF_EXIT
    except Busy as exc:
        print(f"QA_BUSY: {exc}", file=sys.stderr, flush=True)
        return BUSY_EXIT
    except ScopeError as exc:
        print(f"QA_SCOPE: {exc}", file=sys.stderr, flush=True)
        return 65

