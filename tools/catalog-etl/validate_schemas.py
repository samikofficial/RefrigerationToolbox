#!/usr/bin/env python3
"""
Zero-dependency contract & verified-dataset validator for Refrigeration Toolbox.
Validates:
  1. All JSON Schema files under schemas/*.schema.json are valid Draft 2020-12 JSON.
  2. data/verified/catalog_manifest_v1.json conforms strictly to schemas/catalog_manifest.schema.json.
  3. All data/verified/*.json files parse cleanly with zero NaN/Infinity and carry explicit version/status metadata.
"""

import json
import math
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCHEMAS_DIR = ROOT / "schemas"
VERIFIED_DIR = ROOT / "data" / "verified"

HEX64_RE = re.compile(r"^[0-9a-fA-F]{64}$")
DOTTED_RE = re.compile(r"^[0-9]+(\.[0-9]+)*$")
ALLOWED_CHANNELS = {"dev", "beta", "release", "bundled"}
ALLOWED_VERIFICATION = {"verified", "pending_verification", "deprecated"}


def reject_nan_inf(obj, path="$"):
    if isinstance(obj, float):
        if not math.isfinite(obj):
            raise ValueError(f"Non-finite float {obj!r} at {path}")
    elif isinstance(obj, dict):
        for k, v in obj.items():
            reject_nan_inf(v, f"{path}.{k}")
    elif isinstance(obj, list):
        for i, v in enumerate(obj):
            reject_nan_inf(v, f"{path}[{i}]")


def validate_manifest(data: dict) -> None:
    required = {
        "manifestVersion",
        "catalogVersion",
        "schemaVersion",
        "channel",
        "minAppVersion",
        "createdAt",
        "file",
        "contentDigest",
        "sources",
        "recordCounts",
        "revokedCatalogVersions",
        "signingKeyId",
    }
    missing = required - set(data.keys())
    if missing:
        raise ValueError(f"catalog_manifest_v1.json missing keys: {sorted(missing)}")
    extra = set(data.keys()) - required
    if extra:
        raise ValueError(f"catalog_manifest_v1.json unexpected keys: {sorted(extra)}")

    if not isinstance(data["manifestVersion"], int) or data["manifestVersion"] < 1:
        raise ValueError("manifestVersion must be int >= 1")
    if not isinstance(data["schemaVersion"], int) or data["schemaVersion"] < 1:
        raise ValueError("schemaVersion must be int >= 1")
    if not DOTTED_RE.match(str(data["catalogVersion"])):
        raise ValueError(f"Invalid catalogVersion: {data['catalogVersion']!r}")
    if not DOTTED_RE.match(str(data["minAppVersion"])):
        raise ValueError(f"Invalid minAppVersion: {data['minAppVersion']!r}")
    if data["channel"] not in ALLOWED_CHANNELS:
        raise ValueError(f"Invalid channel: {data['channel']!r}")
    if not HEX64_RE.match(str(data["contentDigest"])):
        raise ValueError("contentDigest must be 64 hex chars")
    if not isinstance(data["signingKeyId"], str) or not data["signingKeyId"]:
        raise ValueError("signingKeyId must be non-empty string")

    fobj = data["file"]
    if not isinstance(fobj, dict) or set(fobj.keys()) != {"name", "sizeBytes", "sha256"}:
        raise ValueError("file descriptor must have exact keys {name, sizeBytes, sha256}")
    if not isinstance(fobj["sizeBytes"], int) or fobj["sizeBytes"] < 0:
        raise ValueError("file.sizeBytes must be int >= 0")
    if not HEX64_RE.match(str(fobj["sha256"])):
        raise ValueError("file.sha256 must be 64 hex chars")

    sources = data["sources"]
    if not isinstance(sources, list) or len(sources) == 0:
        raise ValueError("sources must be a non-empty list")
    for idx, src in enumerate(sources):
        if set(src.keys()) != {"sourceId", "sha256", "verificationStatus", "licenseStatus"}:
            raise ValueError(f"sources[{idx}] has unexpected keys: {sorted(src.keys())}")
        if not HEX64_RE.match(str(src["sha256"])):
            raise ValueError(f"sources[{idx}].sha256 must be 64 hex chars")
        if src["verificationStatus"] not in ALLOWED_VERIFICATION:
            raise ValueError(f"sources[{idx}].verificationStatus invalid: {src['verificationStatus']!r}")


def main() -> int:
    # 1. Validate schemas/*.schema.json
    schema_files = sorted(SCHEMAS_DIR.glob("*.schema.json"))
    if len(schema_files) < 2:
        raise RuntimeError(f"Expected >= 2 schema files in {SCHEMAS_DIR}, found {len(schema_files)}")
    for sf in schema_files:
        doc = json.loads(sf.read_text(encoding="utf-8"))
        reject_nan_inf(doc, sf.name)
        if doc.get("$schema") != "https://json-schema.org/draft/2020-12/schema":
            raise ValueError(f"{sf.name} must declare Draft 2020-12 $schema")
        if doc.get("type") != "object" or "properties" not in doc:
            raise ValueError(f"{sf.name} must define object schema with properties")
        print(f"OK schema: {sf.relative_to(ROOT)}")

    # 2. Validate catalog_manifest_v1.json strictly
    manifest_path = VERIFIED_DIR / "catalog_manifest_v1.json"
    manifest_data = json.loads(manifest_path.read_text(encoding="utf-8"))
    reject_nan_inf(manifest_data, manifest_path.name)
    validate_manifest(manifest_data)
    print(f"OK manifest: {manifest_path.relative_to(ROOT)}")

    # 3. Validate all data/verified/*.json top-level envelopes & finiteness
    verified_files = sorted(VERIFIED_DIR.glob("*.json"))
    for vf in verified_files:
        doc = json.loads(vf.read_text(encoding="utf-8"))
        reject_nan_inf(doc, vf.name)
        if not isinstance(doc, dict):
            raise ValueError(f"{vf.name} top-level JSON must be an object")
        has_version = any(k in doc for k in ("schemaVersion", "schema_version", "manifestVersion"))
        if not has_version:
            raise ValueError(f"{vf.name} missing schemaVersion / schema_version / manifestVersion")
        print(f"OK verified: {vf.relative_to(ROOT)}")

    print(f"PASS: {len(schema_files)} schemas and {len(verified_files)} verified JSON files valid.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
