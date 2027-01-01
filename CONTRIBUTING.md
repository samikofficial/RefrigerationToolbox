# Contributing to Refrigeration Toolbox

Thank you for your interest in contributing to **Refrigeration Toolbox**. Please review our [Code of Conduct](CODE_OF_CONDUCT.md) and [Engineering Rules (`AGENTS.md`)](AGENTS.md) before opening a pull request.

## Local Setup & Verification

### 1. Cross-Platform Swift 6 Core Tests (Docker)

The Swift Package Manager core targets (`CoreUnits`, `ThermoEngine`, `EquipmentDatabase`, `CalculationCore`, `CanonicalCoding`, `ProjectStore`, `ReportEngine`, `CatalogUpdate`) run cleanly on Linux via the official `swift:6.0` image:

```bash
docker run --rm -v "${PWD}:/app" -w /app swift:6.0 swift test
```

### 2. Preflight, Schema & ETL Checks (Python 3)

```bash
python3 scripts/preflight_release_check.py
python3 tools/catalog-etl/validate_schemas.py
python3 -m unittest tools/catalog-etl/test_catalog_etl.py
```

### 3. Native iOS AppUI Build & Tests (macOS + Xcode 16)

```bash
cd AppUI && xcodegen generate
xcodebuild test -project RefrigerationToolbox.xcodeproj -scheme RefrigerationToolbox \
  -destination 'platform=iOS Simulator,name=iPhone 16' CODE_SIGNING_ALLOWED=NO
```

## Mandatory Engineering Invariants (`AGENTS.md`)

Every contribution to calculation modules, equipment catalogs, or reporting must uphold these rules:

1. **No fabricated data or placeholder constants:** Never invent compressor capacities, MRA, operating limits, or normative coefficients. If verified data is missing, explicitly block or return an error explaining what is missing.
2. **No silent refrigerant substitution:** Never silently replace one refrigerant with another (e.g., `R404A` for `R507` or `R448A` for `R449A`).
3. **Strict typed physical quantities:** Do not pass bare `Double` values across core module boundaries; use `CoreUnits` types (`AbsolutePressure` vs `GaugePressure`, `Temperature`, `TemperatureDelta`, `ThermalPower`, etc.).
4. **Explicit `bubble` / `dew` / `midpoint` handling:** For zeotropic blends, always preserve saturation basis and temperature glide explicitly.
5. **Operating envelope enforcement:** Reject and never extrapolate compressor polynomials or rating points outside verified envelopes.
6. **Source provenance:** Every catalog table, polynomial, and normative reference must cite its source, version, and verification status.
7. **Golden & Boundary Tests:** New calculation logic requires both **Golden Tests** (verified reference cases) and **Boundary Tests** (limits, invalid units, missing inputs, out-of-envelope rejection).
8. **Honest verification status:** AI-assisted review is helpful but is **not** proof of engineering correctness. Modules remain `CANDIDATE` until backed by independent numerical references and primary manufacturer/normative verification.

## Pull Request Workflow

1. Fork the repository and create a branch from `master`.
2. Make focused, minimal changes following existing conventions.
3. Run the relevant verification steps above and note which checks ran on your platform (e.g., Docker Linux `swift:6.0` vs macOS Xcode 16).
4. Use Conventional Commits style: `feat(Scope): ...`, `fix(Scope): ...`, `docs(Scope): ...`, `chore(Scope): ...`, `test(Scope): ...`.
5. Complete the checklist in the pull request template.

## Security Issues

For private security vulnerability reports, follow [SECURITY.md](SECURITY.md) rather than opening a public issue.
