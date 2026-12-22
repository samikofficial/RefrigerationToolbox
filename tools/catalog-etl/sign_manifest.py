#!/usr/bin/env python3
"""
Ed25519 signing and verification CLI for Refrigeration Toolbox catalog manifests.
Operates strictly on canonical UTF-8 JSON bytes (sorted keys, compact separators).
Requires `cryptography` (already installed in `.venv-docs`).
"""

import argparse
import base64
import json
import sys
from pathlib import Path

from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric.ed25519 import (
    Ed25519PrivateKey,
    Ed25519PublicKey,
)


def canonical_json_bytes(manifest_path: Path) -> bytes:
    obj = json.loads(manifest_path.read_text(encoding="utf-8"))
    return json.dumps(obj, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode("utf-8")


def cmd_generate_keypair(args: argparse.Namespace) -> int:
    priv_path = Path(args.private_key)
    pub_path = Path(args.public_key)
    priv = Ed25519PrivateKey.generate()
    pub = priv.public_key()

    priv_pem = priv.private_bytes(
        encoding=serialization.Encoding.PEM,
        format=serialization.PrivateFormat.PKCS8,
        encryption_algorithm=serialization.NoEncryption(),
    )
    pub_raw = pub.public_bytes(
        encoding=serialization.Encoding.Raw,
        format=serialization.PublicFormat.Raw,
    )
    pub_b64 = base64.b64encode(pub_raw).decode("ascii")

    priv_path.write_bytes(priv_pem)
    pub_path.write_text(pub_b64 + "\n", encoding="utf-8")
    print(f"Generated private key: {priv_path} (DO NOT COMMIT)")
    print(f"Generated raw Base64 public key: {pub_path}")
    return 0


def cmd_sign(args: argparse.Namespace) -> int:
    priv_bytes = Path(args.private_key).read_bytes()
    priv = serialization.load_pem_private_key(priv_bytes, password=None)
    if not isinstance(priv, Ed25519PrivateKey):
        print("Error: key is not an Ed25519 private key.", file=sys.stderr)
        return 1

    payload = canonical_json_bytes(Path(args.manifest))
    sig = priv.sign(payload)
    sig_b64 = base64.b64encode(sig).decode("ascii")

    out_path = Path(args.out)
    out_path.write_text(sig_b64 + "\n", encoding="utf-8")
    print(f"Wrote Ed25519 signature (Base64): {out_path}")
    return 0


def cmd_verify(args: argparse.Namespace) -> int:
    pub_b64 = Path(args.public_key).read_text(encoding="utf-8").strip()
    pub_raw = base64.b64decode(pub_b64)
    pub = Ed25519PublicKey.from_public_bytes(pub_raw)

    sig_b64 = Path(args.signature).read_text(encoding="utf-8").strip()
    sig = base64.b64decode(sig_b64)
    payload = canonical_json_bytes(Path(args.manifest))

    try:
        pub.verify(sig, payload)
    except InvalidSignature:
        print("INVALID Ed25519 signature!", file=sys.stderr)
        return 1

    print("VALID Ed25519 signature.")
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Ed25519 catalog manifest signing utility")
    sub = parser.add_subparsers(dest="command", required=True)

    p_gen = sub.add_parser("generate-keypair", help="Generate Ed25519 private PEM and raw Base64 public key")
    p_gen.add_argument("--private-key", required=True, help="Output path for private key (.pem, gitignored)")
    p_gen.add_argument("--public-key", required=True, help="Output path for Base64 raw 32-byte public key")
    p_gen.set_defaults(func=cmd_generate_keypair)

    p_sign = sub.add_parser("sign", help="Sign canonical JSON manifest bytes with Ed25519 private key")
    p_sign.add_argument("--private-key", required=True)
    p_sign.add_argument("--manifest", required=True)
    p_sign.add_argument("--out", required=True, help="Output Base64 signature file (.sig)")
    p_sign.set_defaults(func=cmd_sign)

    p_ver = sub.add_parser("verify", help="Verify Base64 Ed25519 signature over canonical JSON manifest")
    p_ver.add_argument("--public-key", required=True)
    p_ver.add_argument("--manifest", required=True)
    p_ver.add_argument("--signature", required=True)
    p_ver.set_defaults(func=cmd_verify)

    return parser


def main() -> int:
    parser = build_parser()
    args = parser.parse_args()
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
