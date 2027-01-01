# Security Policy

## Supported Versions

| Version | Supported |
| --- | --- |
| `master` (development) | Yes |
| `0.1.x` (`v0.1.0-alpha`) | Yes |

## Reporting a Vulnerability

Please **do not** disclose security vulnerabilities in public GitHub issues.

Instead, report vulnerabilities privately using **GitHub Security Advisories**:

- https://github.com/samikofficial/RefrigerationToolbox/security/advisories/new

Please include:

1. A clear description of the vulnerability and potential impact.
2. Steps to reproduce (minimal input payload, module ID, or configuration).
3. Affected commit/tag and environment (iOS/Xcode version, Swift 6 Linux/Docker, or Python ETL version).
4. Any suggested remediation or mitigation, if available.

### Response Targets

- **Acknowledgement:** within 72 hours.
- **Initial triage and severity assessment:** within 7 days.
- **Fix and disclosure coordination:** based on severity, with credit to the reporter unless anonymity is requested.

## Security & Integrity Architecture

Refrigeration Toolbox is designed around a fail-closed, offline-first engineering architecture:

- **Offline Calculation Core:** Core thermodynamic, equipment selection, and hydraulic calculations execute locally on device without network dependency or telemetry.
- **Signed Catalog Updates (`CatalogUpdate`):** Catalog manifests use fail-closed SHA-256 integrity checks, Ed25519 signature verification (`CryptoKitCatalogVerifier` on iOS), anti-rollback version gating, and strict JSON schema validation before loading.
- **Safe Report Generation (`ReportEngine`):** Exported HTML and SVG reports apply escaping to prevent XSS injection; CSV exports support RFC 4180 and Excel RU formats; PDF outputs carry explicit `.draft` watermarks when engineering verification checks (`RV-01`–`RV-07`) are incomplete.
- **Strict Type Boundaries (`CoreUnits`):** Physical quantities are strongly typed (`AbsolutePressure` vs `GaugePressure`, `°C`/`K`/`ΔK`, etc.) to prevent unit-confusion defects at compile time.
- **Zero Embedded Secrets:** Private signing keys (`*.pem`, `*.key`, `*.p8`, `*.p12`), API tokens, and proprietary PDF originals (`sources/originals/`) are excluded from version control and verified by `scripts/preflight_release_check.py`.

## Automated Security Review Scope

This repository welcomes authorized static analysis and automated security review workflows (such as GitHub Dependabot and Codex Security) against code and schemas owned by this repository. Security findings affecting engineering accuracy (for example, silent extrapolation outside operating envelopes, hidden refrigerant substitution, or unit-scale mismatches) should be treated with the same rigor as classic software vulnerabilities.
