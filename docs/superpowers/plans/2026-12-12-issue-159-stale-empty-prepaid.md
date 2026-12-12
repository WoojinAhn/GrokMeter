# Keep stale empty prepaid credit hidden

## Scope and acceptance

Follow-up to #150: retain the previously approved single-ring empty-wallet design when the last known zero becomes stale. Keep Manage Credits available. Preserve actual reading freshness, unknown balances, positive credit, meaningful paid details, owner resets and legacy plans. The original failure that made the account stale is not diagnosed by this display fix.

## Verification plan

- [x] Confirm installed main ecbccc0 and trace the current-only visibility predicate.
- [x] Reproduce failures in shared UI tests before the presentation change.
- [x] Remove only the freshness condition from known-zero visibility.
- [x] Test full/partial failures, recovery, top-ups, reset-to-unknown, both ring sizes, light/dark appearance, Display preview and accessibility.
- [x] Inspect synthetic native stale-zero captures and the before/after mockup.
- [x] Run full local tests and independent source review.
- [ ] Complete Gemini Neon review from the supplied source evidence.
- [ ] Push a focused PR and verify CI.
- [ ] Preserve signing/settings, back up and replace the local app, then verify the installed build and live display.

Do not merge or release as part of this follow-up. Public images use synthetic data only.

Local regression: 1,364 Swift tests and 59 optimized lifecycle tests passed. Python checks passed (121 tests, 3 packaged-installer skips pending the CI archives); naming policy passed all 15 checks. The dedicated UI suite has 34 tests; its new checks failed against the old predicate before the fix. Independent source review found no actionable defects. Public captures use Demo User fixtures.

Delivery updates, CI results and installed-build evidence are recorded on the linked issue/PR; this file records the pre-push checkpoint.
