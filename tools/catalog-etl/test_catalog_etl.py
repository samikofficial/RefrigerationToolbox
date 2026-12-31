#!/usr/bin/env python3
"""
Unit tests for Refrigeration Toolbox catalog ETL scripts:
  - validate_schemas.py
  - sign_manifest.py (Ed25519 keygen, sign, verify, tamper rejection)
  - import_manufacturer_csv.py (Dorin/Copeland CSV -> JSON, SHA-256 guard, NaN guard, blank -> null)
"""

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ETL_DIR = ROOT / "tools" / "catalog-etl"
sys.path.insert(0, str(ETL_DIR))

import import_manufacturer_csv  # noqa: E402
import validate_schemas  # noqa: E402

VALID_SHA = "a" * 64


class TestCatalogETL(unittest.TestCase):
    def test_validate_schemas_passes(self) -> None:
        self.assertEqual(validate_schemas.main(), 0)

    def test_import_manufacturer_csv_valid_and_blank_null(self) -> None:
        csv_text = (
            "series,model,refrigerant,motor_version,displacement_50hz_m3_h,weight_kg,max_operating_current_a,oil_type,page\n"
            "H_SERIES,H351CS,R404A,standard,11.82,38.5,,POE,4\n"
            "CO2,CD300H,R744,standard,3.90,,12.0,POE,8\n"
        )
        with tempfile.TemporaryDirectory() as td:
            csv_path = Path(td) / "dorin.csv"
            csv_path.write_text(csv_text, encoding="utf-8")
            payload = import_manufacturer_csv.import_csv_to_records(
                csv_path=csv_path,
                manufacturer="Dorin",
                source_id="dorin-cat-2026",
                source_sha256=VALID_SHA,
            )
            self.assertEqual(payload["schemaVersion"], "1.0")
            self.assertEqual(payload["total_records"], 2)
            r0, r1 = payload["records"]
            self.assertTrue(r0["v1_refrigerant_scope"])
            self.assertIsNone(r0["max_operating_current_a"])
            self.assertIsNone(r0["locked_rotor_current_a"])
            self.assertEqual(r0["displacement_50hz_m3_h"], 11.82)
            self.assertFalse(r1["v1_refrigerant_scope"])
            self.assertIsNone(r1["weight_kg"])

    def test_import_manufacturer_csv_rejects_bad_sha_nan_and_blank_model(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            td_path = Path(td)
            valid_csv = td_path / "ok.csv"
            valid_csv.write_text("model,displacement_50hz_m3_h\nCS65,10.0\n", encoding="utf-8")

            with self.assertRaises(ValueError):
                import_manufacturer_csv.import_csv_to_records(
                    valid_csv, "Copeland", "cop-1", "short-sha"
                )

            nan_csv = td_path / "nan.csv"
            nan_csv.write_text("model,displacement_50hz_m3_h\nCS65,NaN\n", encoding="utf-8")
            with self.assertRaises(ValueError):
                import_manufacturer_csv.import_csv_to_records(
                    nan_csv, "Copeland", "cop-1", VALID_SHA
                )

            blank_model_csv = td_path / "blank.csv"
            blank_model_csv.write_text("model,displacement_50hz_m3_h\n,10.0\n", encoding="utf-8")
            with self.assertRaises(ValueError):
                import_manufacturer_csv.import_csv_to_records(
                    blank_model_csv, "Frascold", "fras-1", VALID_SHA
                )

    def test_sign_manifest_ed25519_roundtrip_and_tamper_rejection(self) -> None:
        try:
            import cryptography  # noqa: F401
        except ImportError:
            self.skipTest("cryptography package not installed in this Python interpreter")

        sign_script = str(ETL_DIR / "sign_manifest.py")
        with tempfile.TemporaryDirectory() as td:
            td_path = Path(td)
            priv = td_path / "test_ed25519.pem"
            pub = td_path / "test_ed25519.pub.b64"
            sig = td_path / "manifest.sig"
            manifest = td_path / "manifest.json"
            manifest.write_text(json.dumps({"catalogVersion": "1.0.0", "schemaVersion": 1}), encoding="utf-8")

            keygen = subprocess.run(
                [sys.executable, sign_script, "generate-keypair", "--private-key", str(priv), "--public-key", str(pub)],
                capture_output=True, text=True, check=False,
            )
            self.assertEqual(keygen.returncode, 0, keygen.stderr)

            sign = subprocess.run(
                [sys.executable, sign_script, "sign", "--private-key", str(priv), "--manifest", str(manifest), "--out", str(sig)],
                capture_output=True, text=True, check=False,
            )
            self.assertEqual(sign.returncode, 0, sign.stderr)

            verify_ok = subprocess.run(
                [sys.executable, sign_script, "verify", "--public-key", str(pub), "--manifest", str(manifest), "--signature", str(sig)],
                capture_output=True, text=True, check=False,
            )
            self.assertEqual(verify_ok.returncode, 0, verify_ok.stderr)

            # Tamper 1 field -> verify must fail
            manifest.write_text(json.dumps({"catalogVersion": "1.0.1", "schemaVersion": 1}), encoding="utf-8")
            verify_bad = subprocess.run(
                [sys.executable, sign_script, "verify", "--public-key", str(pub), "--manifest", str(manifest), "--signature", str(sig)],
                capture_output=True, text=True, check=False,
            )
            self.assertNotEqual(verify_bad.returncode, 0)

    def test_sqlite_contains_copeland_and_heat_exchangers_schema(self) -> None:
        import sqlite3
        db_path = ROOT / "data" / "verified" / "equipment_catalog_v1.sqlite"
        conn = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
        try:
            cop_cnt = conn.execute(
                "SELECT COUNT(*) FROM compressors WHERE manufacturer = 'Copeland' AND model = '4MK-35'"
            ).fetchone()[0]
            self.assertEqual(cop_cnt, 1)
            pts_cnt = conn.execute(
                "SELECT COUNT(*) FROM rating_grid_points WHERE model = '4MK-35' AND refrigerant_code = 'R134a'"
            ).fetchone()[0]
            self.assertEqual(pts_cnt, 107)
            hx_tbl = conn.execute(
                "SELECT name FROM sqlite_master WHERE type='table' AND name='heat_exchangers'"
            ).fetchone()
            self.assertIsNotNone(hx_tbl)
        finally:
            conn.close()


if __name__ == "__main__":
    unittest.main()
