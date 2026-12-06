"""Local SQLite FTS5 search index for Refrigeration Toolbox knowledge base.

Indexes Markdown, JSON, and text files in docs/, references/, architecture/,
checkpoints/, audit/, data/, and sources/extracted/ so agents can retrieve
targeted line ranges instead of loading entire files into context.
"""

from __future__ import annotations

import argparse
import os
import sqlite3
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DB_PATH = ROOT / ".venv-docs" / "kb_index.sqlite"

INDEX_DIRS = [
    "docs",
    "references",
    "architecture",
    "checkpoints",
    "audit",
    "data",
    os.path.join("sources", "extracted"),
]
ROOT_FILES = ["INDEX.md", "AGENTS.md"]
ALLOWED_EXTS = {".md", ".txt", ".json", ".csv", ".yaml", ".yml"}


def init_db(conn: sqlite3.Connection) -> None:
    conn.execute(
        """
        CREATE TABLE IF NOT EXISTS files (
            rel_path TEXT PRIMARY KEY,
            mtime REAL NOT NULL
        )
        """
    )
    conn.execute(
        """
        CREATE VIRTUAL TABLE IF NOT EXISTS chunks USING fts5(
            rel_path UNINDEXED,
            start_line UNINDEXED,
            end_line UNINDEXED,
            content,
            tokenize='unicode61'
        )
        """
    )
    conn.commit()


def iter_target_files() -> list[Path]:
    targets: list[Path] = []
    for name in ROOT_FILES:
        p = ROOT / name
        if p.is_file():
            targets.append(p)
    for rel_dir in INDEX_DIRS:
        base = ROOT / rel_dir
        if not base.exists():
            continue
        for p in base.rglob("*"):
            if p.is_file() and p.suffix.lower() in ALLOWED_EXTS:
                targets.append(p)
    return sorted(set(targets))


def chunk_lines(lines: list[str], chunk_size: int = 35, overlap: int = 5):
    if not lines:
        return
    step = max(1, chunk_size - overlap)
    for idx in range(0, len(lines), step):
        start = idx + 1
        end = min(len(lines), idx + chunk_size)
        text = "".join(lines[idx:end]).strip()
        if text:
            yield start, end, text
        if end >= len(lines):
            break


def sync_index(conn: sqlite3.Connection, rebuild: bool = False) -> tuple[int, int]:
    if rebuild:
        conn.execute("DELETE FROM files")
        conn.execute("DELETE FROM chunks")
        conn.commit()

    existing = dict(conn.execute("SELECT rel_path, mtime FROM files").fetchall())
    targets = iter_target_files()
    current_paths = {p.relative_to(ROOT).as_posix(): p for p in targets}

    removed = 0
    for old_path in list(existing.keys()):
        if old_path not in current_paths:
            conn.execute("DELETE FROM files WHERE rel_path = ?", (old_path,))
            conn.execute("DELETE FROM chunks WHERE rel_path = ?", (old_path,))
            removed += 1

    updated = 0
    for rel, full_path in current_paths.items():
        mtime = full_path.stat().st_mtime
        if rel in existing and abs(existing[rel] - mtime) < 1e-6:
            continue
        conn.execute("DELETE FROM chunks WHERE rel_path = ?", (rel,))
        try:
            with full_path.open("r", encoding="utf-8", errors="replace") as f:
                lines = f.readlines()
        except OSError:
            continue

        for start, end, text in chunk_lines(lines):
            conn.execute(
                "INSERT INTO chunks (rel_path, start_line, end_line, content) VALUES (?, ?, ?, ?)",
                (rel, start, end, text),
            )
        conn.execute(
            "INSERT OR REPLACE INTO files (rel_path, mtime) VALUES (?, ?)",
            (rel, mtime),
        )
        updated += 1

    conn.commit()
    return updated, removed


def search(conn: sqlite3.Connection, query: str, limit: int = 5) -> list[tuple[str, int, int, str]]:
    sql = """
        SELECT rel_path, start_line, end_line,
               snippet(chunks, 3, '[', ']', ' ... ', 24)
        FROM chunks
        WHERE chunks MATCH ?
        ORDER BY bm25(chunks)
        LIMIT ?
    """
    try:
        return conn.execute(sql, (query, limit)).fetchall()
    except sqlite3.OperationalError:
        safe_q = '"' + query.replace('"', '""') + '"'
        return conn.execute(sql, (safe_q, limit)).fetchall()


def main() -> int:
    parser = argparse.ArgumentParser(description="Search Refrigeration Toolbox knowledge base (SQLite FTS5).")
    parser.add_argument("query", nargs="?", help="FTS5 search query")
    parser.add_argument("--limit", type=int, default=5, help="Max results (default: 5)")
    parser.add_argument("--rebuild", action="store_true", help="Rebuild index from scratch")
    parser.add_argument("--stats", action="store_true", help="Show index stats")
    args = parser.parse_args()

    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(str(DB_PATH))
    init_db(conn)
    updated, removed = sync_index(conn, rebuild=args.rebuild)

    if args.stats or not args.query:
        file_cnt = conn.execute("SELECT COUNT(*) FROM files").fetchone()[0]
        chunk_cnt = conn.execute("SELECT COUNT(*) FROM chunks").fetchone()[0]
        print(f"KB Index: {file_cnt} files, {chunk_cnt} chunks (updated={updated}, removed={removed}) -> {DB_PATH}")
        if not args.query:
            return 0

    rows = search(conn, args.query, limit=args.limit)
    if not rows:
        print(f"No matches for: {args.query}")
        return 0

    for rel, s, e, snip in rows:
        clean_snip = " ".join(snip.splitlines())
        print(f"[{rel}#L{s}-L{e}] {clean_snip}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
