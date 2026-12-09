# Naming and compatibility

GrokMeter uses Grok names for its own modules, targets, types, files, UI, and
documentation. Connection UI uses the display name of the actual external app resolved by the launcher.
The following legacy contracts retain their original spelling so
an upgrade does not lose access to existing accounts, settings, or stored data.

| Contract | Preserved value | Evidence and reason |
| --- | --- | --- |
| App identity | `com.woojin.CursorMeter` | The packaged bundle, standard preferences, installed-app checks, and selected development signing requirement share this identifier. Renaming it would create a different preference/app identity. |
| Saved authentication | `com.cursormeter.session`, `cursor-cookie-header` | These are the existing Keychain service/account queried by `KeychainStore`. |
| Stored data | `Application Support/CursorMeter`, `CursorMeter/SplitAlerts` | Existing recent-usage/cycle caches and notification dedup state live here. |
| Preferences and alert identity | raw value `cursor` | `UsagePoolID.grok` and `SplitAlertScope.grok` preserve stored pool selection, alert targets/thresholds, and notification digest inputs. |
| Cycle cache | `cursorCents`, `estimatedCursorLimitCents`, `cursorObservedPlaces`, `sourceCursorPercent`, `nonCursorRemainder` | Explicit CodingKeys/raw-value mappings keep version-1 cycle and nested day records readable and writable. Internal property/case names use Grok. |
| Service requests | `cursor.com`, `cursor.sh`, `x-cursor-dashboard-surface`, `WorkosCursorSessionToken` | These are actual request/reference URLs (including unchanged forum path slugs), header/cookie contracts, login allowlists, and credential fingerprints. Tests retain valid and invalid variants to protect these boundaries. |
| Installed IDE | `/Applications/Cursor.app`, `Application Support/Cursor/User/globalStorage` | The launcher, auth reader, and activity watcher target this external editor. Owned reader/watcher types use Grok; connection UI uses its localized bundle display name. |
| External IDE name | `Cursor` fallback; localized bundle display name when available | The launcher target supplies the name used in connection/authentication/activity UI. Legacy-name fixtures, fallback, and precise UI examples use the `external-ide-name` exception; these identify the external product, not GrokMeter's former branding. |
| IDE authentication | `cursorAuth/accessToken`, `cursor-safe-storage:`, `Cursor Safe Storage`, `Cursor Key`, `Cursor` | These are the existing SQLite key, encrypted envelope prefix, and external Keychain service/account names. UI guidance uses the resolved app name without changing the actual Keychain query. |
| Response data | `nextCursor`, product value `cursor`, provider model prefix `cursor-` | Keep real wire keys/model identifiers. The known legacy product value is displayed as Grok, and the internal pagination field is named `nextPageToken`. |
| Existing installations | `CursorMeter.app`, `CursorMeter` executable, old `CursorMeter-*.zip` archives | The installer must recognize, validate, upgrade, or roll back old installations and support existing release downloads. Negative and migration fixtures retain the actual old names. |
| Web platform syntax | CSS `cursor` | This is the browser's standard pointer-style property, not product branding. Custom DOM identifiers and JavaScript names use Grok. |

## External IDE identity evidence

Verified on 2026-12-09, without reading credentials or changing the installed app:

- `/Applications/Cursor.app/Contents/Info.plist`: `CFBundleName = Cursor`,
  `CFBundleDisplayName = Cursor`, `CFBundleExecutable = Cursor`,
  `CFBundleIdentifier = com.todesktop.230313mzl4w4u92`, version `3.33.34`.
- `Contents/Resources/en.lproj/InfoPlist.strings` and
  `Contents/Resources/ko.lproj/InfoPlist.strings` inside that same app set both
  name keys to `Grok Build`. A direct `Bundle.object(forInfoDictionaryKey:)`
  lookup returns `Grok Build`, and `FileManager.displayName(atPath:)` agrees.
  The raw plist and product metadata still say `Cursor`; those are different
  evidence layers, not proof that the localized app name is unchanged.
- `Sources/GrokMeter/GrokMeterApp.swift`: `ideAppURL()` resolves that same bundle
  identifier through `NSWorkspace` and falls back to `/Applications/Cursor.app`.
  `ideAppLauncher` passes that URL to `openApplication`; the credential provider
  uses `GrokAppAuthReader`. The same resolver supplies `IDEIdentity.displayName(at:)`
  at startup; the immutable name is injected into `UsageViewModel` and the login banner.
- `Sources/GrokMeter/GrokAppAuthReader.swift`: the default database is
  `~/Library/Application Support/Cursor/User/globalStorage/state.vscdb`, opened
  read-only for `cursorAuth/accessToken`. `GrokSafeStorage.swift` uses the
  external `Cursor Safe Storage` Keychain service. `GrokActivityWatcher.swift`
  watches `conversation-search.db-wal` in the same globalStorage directory.
- The [official download page](https://cursor.com/download) identifies its
  desktop app as Cursor and lists macOS downloads. The
  [official installation guide](https://docs.grok.com/build/agents-window/help/getting-started/install)
  uses Grok Build and links to that download page; the former installation URL
  `https://cursor.com/help/getting-started/install` redirects there. That web
  wording alone is insufficient to choose a local app name. Together with the
  installed localized metadata, it supports `Grok Build` on this Mac, while
  the raw `Cursor` metadata/download wording explains the retained paths.
- [Apple's Bundle documentation](https://developer.apple.com/documentation/foundation/bundle/object(forinfodictionarykey:))
  specifies that this accessor returns the localized value when available.
  `IDEIdentity` tries the display name, then bundle name, then the verified
  `Cursor` fallback if no nonempty name can be read. It does not infer a name
  from a domain, model, package path, or GrokMeter's own branding.

Keep the verified external name in sign-in, secure-storage, activity-refresh,
and authentication-source copy. Generic technical `IDE` types and seams remain
unchanged. The name is resolved once at startup; restarting picks up an app update.
Tests use synthetic bundles with raw and localized names and inject both identities
into UI fixtures, without depending on an installed IDE or reading real credentials.

README references to GrokMeter's former brand are limited to the **from Cursor to Grok**
history/reason section. Exact references to the external editor in current UI
instructions are separately allowed; this does not permit former app or model-pool
branding elsewhere. Other retained references explain one of the contracts
above, test it, or document the naming transition. Old release installation
examples link to current guidance instead of inventing renamed historical assets.

`Scripts/branding_exceptions.json` records exact allowed tokens, locations, counts,
and reasons. The naming regression test checks every tracked/current file and
path, rejects unclassified old names, and rejects stale or expanded exceptions.
File-level counts do not prove that a contract remains in the correct semantic
context; compatibility tests and source review remain required. A bounded phrase
check also rejects known fabricated IDE/domain names introduced by mechanical
renaming. It does not infer the meaning of every sentence.

Its own legacy-name sentinel is necessary to detect regressions; it is not an
application label. Binary resources additionally receive visual inspection because
embedded text in pixels cannot be established by a text search.

The user's checkout/worktree locations and private build/evidence folders are
operational workspace state, not shipped repository paths. They are not moved or
rewritten by this change. No existing published release asset is modified.
