# Catalog Manifest Ed25519 Signing

`tools/catalog-etl/sign_manifest.py` provides reproducible Ed25519 signing and verification over canonical UTF-8 JSON bytes (`sort_keys=True`, compact `(",", ":")` separators, `ensure_ascii=False`) compatible with `CryptoKitCatalogVerifier` (`AppUI/Sources/CatalogUpdateApple/CryptoKitCatalogVerifier.swift`).

## Security Rules
- Never commit private keys (`*.pem`, `*.key`, `*.p8`, `*.p12` are blocked by `.gitignore`).
- Store production signing keys in an offline HSM / CI encrypted secret (`CATALOG_ED25519_PRIVATE_KEY`).
- Pin only raw 32-byte public keys (Base64) in `CryptoKitCatalogVerifier(pinnedPublicKeysByID:)`.
- `release` and `bundled` channels strictly require `verificationStatus == .verified` and `licenseStatus == "permitted"` (`CatalogUpdateManager` fails closed with zero dev-bypass).

## Usage (`.venv-docs`)

```powershell
# 1. Generate keypair (keep private key outside repo / in secrets vault)
.\.venv-docs\Scripts\python.exe tools\catalog-etl\sign_manifest.py generate-keypair `
  --private-key C:\secrets\catalog-2026-a.pem `
  --public-key C:\secrets\catalog-2026-a.pub.b64

# 2. Sign canonical manifest
.\.venv-docs\Scripts\python.exe tools\catalog-etl\sign_manifest.py sign `
  --private-key C:\secrets\catalog-2026-a.pem `
  --manifest data\verified\catalog_manifest_v1.json `
  --out data\verified\catalog_manifest_v1.sig

# 3. Verify signature
.\.venv-docs\Scripts\python.exe tools\catalog-etl\sign_manifest.py verify `
  --public-key C:\secrets\catalog-2026-a.pub.b64 `
  --manifest data\verified\catalog_manifest_v1.json `
  --signature data\verified\catalog_manifest_v1.sig
```
