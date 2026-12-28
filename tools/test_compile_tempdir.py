"""compile.sh runs that overlap must each produce their own build.

Runs the real script against a fake KTPAMXX whose `amxxpc` sleeps before copying
`include/build_info.inc` into the artifact, so a shared temp dir lets
one run hand its files to the other.
"""
from __future__ import annotations

import os
import shutil
import subprocess
import time
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parents[1]

FAKE_AMXXPC = """#!/bin/bash
# args: <src.sma> -i./include -o<out> [DEFINE=1]
out="${3#-o}"
sleep 1.5
cp include/build_info.inc "$out"
"""

pytestmark = pytest.mark.skipif(
    os.name == "nt" or shutil.which("bash") is None, reason="needs a POSIX bash"
)


@pytest.fixture
def ktpamxx(tmp_path):
    root = tmp_path / "KTPAMXX"
    scripting = root / "obj-linux/packages/base/addons/ktpamx/scripting"
    scripting.mkdir(parents=True)
    amxxpc = scripting / "amxxpc"
    amxxpc.write_text(FAKE_AMXXPC, newline="\n")
    amxxpc.chmod(0o755)
    (scripting / "amxxpc32.so").write_bytes(b"")
    inc = root / "plugins/include"
    inc.mkdir(parents=True)
    (inc / "amxmodx.inc").write_text("", newline="\n")
    return root


def _repo(dst: Path) -> Path:
    dst.mkdir(parents=True)
    for name in ("compile.sh", "ktp_cvar.sma", "include/ktp_matchhandler.inc"):
        (dst / name).parent.mkdir(exist_ok=True)
        shutil.copy2(REPO_ROOT / name, dst / name)
    return dst


def _start(repo: Path, ktpamxx: Path, tmpdir: Path, sha: str, **extra: str) -> subprocess.Popen:
    env = dict(os.environ, KTPAMXX_ROOT=str(ktpamxx), KTP_NO_STAGE="1", TMPDIR=str(tmpdir),
               KTP_BUILD_SHA_OVERRIDE=sha, KTP_BUILD_TIME_OVERRIDE="2026-01-01T00:00Z", **extra)
    return subprocess.Popen(["bash", str(repo / "compile.sh")], env=env, cwd=repo,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)


def test_overlapping_builds_keep_their_own_stamp(tmp_path, ktpamxx):
    tmpdir = tmp_path / "tmp"
    tmpdir.mkdir()
    procs = []
    for sha in ("aaaaaaa", "bbbbbbb"):
        repo = _repo(tmp_path / sha)
        procs.append((sha, repo, _start(repo, ktpamxx, tmpdir, sha)))
        time.sleep(0.5)

    for sha, repo, proc in procs:
        out, _ = proc.communicate(timeout=60)
        assert "[KTP-BUILD] OK" in out, out
        built = (repo / "compiled/ktp_cvar.amxx").read_text()
        assert f'KTP_BUILD_SHA "{sha}' in built, built

    assert list(tmpdir.iterdir()) == []     # each run removes its own dir
