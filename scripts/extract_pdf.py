"""Extract PDF text and tables into sources/extracted/<source_id>/ using PyMuPDF and pdfplumber."""

from __future__ import annotations

import argparse
import csv
import json
import sys
from pathlib import Path

import pdfplumber
import pymupdf

ROOT = Path(__file__).resolve().parent.parent


def extract_source(source_id: str, pdf_path: Path, max_table_pages: int | None = None) -> dict:
    out_dir = ROOT / "sources" / "extracted" / source_id
    tables_dir = out_dir / "tables"
    out_dir.mkdir(parents=True, exist_ok=True)
    tables_dir.mkdir(parents=True, exist_ok=True)

    doc = pymupdf.open(str(pdf_path))
    page_count = len(doc)

    md_lines = [
        f"# Extracted Source: {source_id}",
        f"- **File:** `{pdf_path.name}`",
        f"- **Pages:** {page_count}",
        "",
    ]

    for idx, page in enumerate(doc, start=1):
        text = page.get_text("text").strip()
        md_lines.append(f"## Page {idx}")
        md_lines.append("")
        md_lines.append(text if text else "_(no extractable text)_")
        md_lines.append("")

    (out_dir / "pages.md").write_text("\n".join(md_lines), encoding="utf-8")

    extracted_tables = 0
    with pdfplumber.open(str(pdf_path)) as pdf:
        limit = len(pdf.pages) if max_table_pages is None else min(len(pdf.pages), max_table_pages)
        for p_idx in range(limit):
            page = pdf.pages[p_idx]
            tables = page.extract_tables() or []
            for t_idx, table in enumerate(tables, start=1):
                if not table or len(table) < 2:
                    continue
                csv_path = tables_dir / f"p{p_idx + 1:03d}_t{t_idx:02d}.csv"
                with csv_path.open("w", encoding="utf-8", newline="") as f:
                    writer = csv.writer(f)
                    for row in table:
                        writer.writerow([(cell or "").replace("\n", " ").strip() for cell in row])
                extracted_tables += 1

    meta = {
        "source_id": source_id,
        "file": pdf_path.name,
        "pages": page_count,
        "tables_extracted": extracted_tables,
        "status": "EXTRACTED_UNVERIFIED",
    }
    (out_dir / "meta.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")
    return meta


def main() -> int:
    parser = argparse.ArgumentParser(description="Extract registered PDF sources into sources/extracted/.")
    parser.add_argument("--source-id", help="Extract only this source ID from sources/manifest.json")
    args = parser.parse_args()

    manifest_path = ROOT / "sources" / "manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8-sig"))
    sources = manifest.get("sources", [])
    if args.source_id:
        sources = [s for s in sources if s.get("id") == args.source_id]

    for item in sources:
        rel = item["relativePath"].replace("\\", "/")
        pdf_path = ROOT / rel
        if not pdf_path.is_file():
            print(f"MISSING: {item['id']} -> {pdf_path}", file=sys.stderr)
            continue
        meta = extract_source(item["id"], pdf_path)
        print(f"Extracted {meta['source_id']}: {meta['pages']} pages, {meta['tables_extracted']} tables")
    return 0


if __name__ == "__main__":
    sys.exit(main())
