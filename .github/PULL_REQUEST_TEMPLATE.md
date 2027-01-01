## Summary

<!-- Briefly describe what changed and why. -->

## Related Issue

<!-- e.g., Fixes #123 -->

## Type of Change

- [ ] Bug fix (`fix`)
- [ ] New feature (`feat`)
- [ ] Engineering verification / Golden or Boundary test (`test`)
- [ ] Documentation / governance (`docs` / `chore`)
- [ ] Refactor (`refactor`)

## Engineering Invariant Checklist (`AGENTS.md`)

- [ ] **No fabricated data:** No placeholder constants, invented kW/MRA ratings, or unverified limits.
- [ ] **No silent substitution:** No hidden refrigerant swaps or silent assumption changes.
- [ ] **Typed units:** No bare `Double` passed across core module boundaries (`CoreUnits` used).
- [ ] **Saturation & pressure basis:** Explicit `bubble`/`dew`/`midpoint` and `bar(a)`/`bar(g)` preserved where applicable.
- [ ] **Operating envelopes:** Out-of-envelope extrapolation rejected.
- [ ] **Source provenance:** Any new table/coefficient/formula includes its source reference.
- [ ] **Tests & honesty:** Golden/Boundary tests added or updated where logic changed; `CANDIDATE` vs `APPROVED` status honestly represented.

## Verification Performed

- [ ] `python3 scripts/preflight_release_check.py` (pass)
- [ ] `docker run --rm -v "${PWD}:/app" -w /app swift:6.0 swift test` (pass — note count)
- [ ] macOS / Xcode 16 `xcodebuild test` (if `AppUI` changed — or state `not run (no macOS)`)
