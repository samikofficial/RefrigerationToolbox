#!/usr/bin/env python3
"""Read-only, zero-dependency release preflight checks for Refrigeration Toolbox."""

from __future__ import annotations

import hashlib
import json
import pathlib
import re
import sqlite3
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
FORBIDDEN_SUFFIXES = (".pem", ".key", ".p8", ".p12")
DEMO_HTML_FILES = (
    "docs/demo/index.html",
    "docs/demo/demo_r448a_report.html",
    "docs/demo/demo_scenario_comparison.html",
)


def check_tracked_secrets() -> None:
    out = subprocess.check_output(["git", "ls-files"], cwd=ROOT, text=True)
    bad = []
    for line in out.splitlines():
        p = line.strip()
        if not p:
            continue
        lower = p.lower()
        if lower.startswith("sources/originals/") or lower.endswith(FORBIDDEN_SUFFIXES):
            bad.append(p)
    if bad:
        raise AssertionError(f"Forbidden tracked files detected: {bad}")
    print("OK: git ls-files clean (0 secrets/originals tracked)")


def run_step(label: str, cmd: list[str]) -> None:
    print(f"RUN: {label}")
    res = subprocess.run(cmd, cwd=ROOT)
    if res.returncode != 0:
        raise AssertionError(f"{label} failed with exit code {res.returncode}")
    print(f"OK: {label}")


def check_sqlite_and_manifest() -> None:
    verified = ROOT / "data" / "verified"
    sqlite_path = verified / "equipment_catalog_v1.sqlite"
    manifest_path = verified / "catalog_manifest_v1.json"

    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    expected_sha = manifest["file"]["sha256"].lower()
    expected_size = int(manifest["file"]["sizeBytes"])

    raw = sqlite_path.read_bytes()
    actual_sha = hashlib.sha256(raw).hexdigest()
    assert len(raw) == expected_size, f"Size mismatch: {len(raw)} != {expected_size}"
    assert actual_sha == expected_sha, f"SHA-256 mismatch: {actual_sha} != {expected_sha}"
    assert manifest["contentDigest"].lower() == actual_sha, "contentDigest mismatch"

    conn = sqlite3.connect(f"file:{sqlite_path}?mode=ro", uri=True)
    try:
        ic = conn.execute("PRAGMA integrity_check").fetchone()
        assert ic and ic[0] == "ok", f"integrity_check failed: {ic}"
        fks = conn.execute("PRAGMA foreign_key_check").fetchall()
        assert not fks, f"foreign_key_check failed: {fks}"
    finally:
        conn.close()

    print(f"OK: {sqlite_path.name} integrity + FK + SHA-256 ({actual_sha[:12]}...)")


def check_demo_html() -> None:
    for rel in DEMO_HTML_FILES:
        path = ROOT / rel
        assert path.is_file(), f"Missing demo HTML: {rel}"
        text = path.read_text(encoding="utf-8")
        assert "<script" not in text.lower(), f"Forbidden <script> tag in {rel}"
        assert not re.search(r"\bNaN\b", text), f"Forbidden NaN token in {rel}"
        print(f"OK: {rel} ({len(text.encode('utf-8'))} B, 0 <script>, 0 NaN)")


def main() -> int:
    try:
        check_tracked_secrets()
        run_step("validate_schemas.py", [sys.executable, "tools/catalog-etl/validate_schemas.py"])
        run_step("test_catalog_etl.py", [sys.executable, "-m", "unittest", "tools/catalog-etl/test_catalog_etl.py"])
        check_sqlite_and_manifest()
        check_demo_html()
        print("PASS: All release preflight checks succeeded.")
        return 0
    except Exception as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
