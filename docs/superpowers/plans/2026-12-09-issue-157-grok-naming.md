# Complete Grok naming

Issue: #157. Baseline: `origin/main` at `0705f555`.

## Accepted scope

Use Grok and GrokMeter throughout owned implementation names, targets, source and
test paths, UI copy, descriptions, resource names, comments, and documentation.
Retain the former brand in README rename history only. Preserve necessary external
contracts and existing-user storage identities explicitly, with regression tests
and an exception inventory. Do not merge, publish, or modify existing release
attachments. The release-attachment change in PR #156 remains a separate PR.

The requested naming change is the visual direction: retain layouts, colors,
meters, and the neutral ring/pointer app icon; replace owned brand text. Refresh
affected screenshots using synthetic AppKit views, without replacing the user's
installed app or changing their settings.

## Tasks and verification

1. **Inventory and contracts**
   - Inspect every tracked text file, path, resource, and generated package target.
   - Classify real wire keys, authentication/IDE paths, persistent storage, old-app
     migration, and platform syntax before changing implementation identifiers.
   - Review the compatibility plan with gemini neon.
2. **Freeze compatibility and rename implementation**
   - Add literal old-data fixtures and preference/dedup roundtrip coverage.
   - Rename to `Sources/GrokMeter`, `Tests/GrokMeterTests`, Grok-prefixed owned
     types/properties and selectors, and GrokMeter executable/test targets.
   - Keep stored enum values and cache JSON keys through explicit raw-value and
     CodingKeys mappings; preserve external requests/authentication contracts.
   - Map the known legacy product value to the current display name while keeping
     actual model identifiers and wire data faithful.
3. **Documentation and resources**
   - Update all four READMEs and paired security/signing guidance together.
   - Update historical code references without inventing past model/tool names or
     release assets; obsolete installation snippets link to current guidance.
   - Refresh affected synthetic screenshots and inspect them for branding and PII.
   - Add a checked, explicit naming-exception inventory; no blanket docs/tests
     exemptions and no hidden or concatenated spelling to evade the audit.
4. **Delivery evidence**
   - Run full Swift/Python tests, package metadata and release archive validation,
     native startup/refresh checks, and actual AppKit render tests.
   - Independently review the complete source; resolve findings and cover the
     delivered revision. Verify the entire case-insensitive text/path inventory.
   - Push an open PR, inspect all CI jobs and retained artifacts, record exceptions
     and actual verification scope in the issue/PR, and leave the PR unmerged.

## Compatibility boundaries

Preserved identities must correspond to a real existing dependency: the bundle
and signing requirement, standard preference domain, Keychain service/account,
Application Support locations, serialized preference/cache/dedup values, the
installed IDE's database and Keychain contracts, request domains/cookies/headers,
provider model identifiers, pagination wire keys, and old installer input names.
Diagnostic subsystem names, temporary directories, internal modules, selectors,
and presentation strings do not acquire exceptions merely from previous usage.

The build channel, selected local signing identity, smoke verification gates,
privacy boundaries, and existing supported plan behavior must remain unchanged.

## Design review decisions

- Follow-up: name the external application from the launcher target's localized
  bundle metadata in connection/authentication UI. The 3.33.38 follow-up defaults
  to Grok Build when metadata is unavailable; only the known legacy app path
  keeps its original name. Check raw and localized plist values, launcher/auth paths,
  and official sources together. This supersedes the initial neutral-IDE wording decision. See
  `docs/NAMING_COMPATIBILITY.md` for evidence and the scoped external-name exception.
  Owned app and model-pool labels use Grok. Security docs distinguish the primary
  API2 service from shared billing by their actual hostnames.
- Rename the owned smoke-report percentage property to `todayGrokPercent` in Swift
  and both Python validators/fixtures together. It is not a persisted user-cache
  field; archived releases remain verifiable using their matching tag's scripts.
- Keep existing `CMDevBuild*` and `CM_*` build/signing/test environment interfaces.
  They do not contain the retired name, and changing caller-supplied signing or
  release-channel detection is unnecessary for this rename.
- Assert nested day detail is present in old-cache regression fixtures. Audit
  nonpersisted Codable types before choosing aliases; conformance alone is not
  evidence of an existing storage contract.
- Preserve exact provider model identifiers while mapping the known old product
  value before composing its display label. Verify selector and hardcoded pool
  labels, logging docs, and optimized-test filters along with implementation names.
- The reviewer described potential pre-implementation risks as P0/P1 findings;
  these are plan corrections, not observed production failures. All are covered
  by the decisions above and the task's exhaustive inventory/verification gates.
