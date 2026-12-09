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
| Installed IDE | `/Applications/Grok Build.app`, legacy `/Applications/Cursor.app`, `Application Support/Cursor/User/globalStorage` | The launcher, auth reader, and activity watcher target this external editor. Owned reader/watcher types use Grok; connection UI uses its localized bundle display name. |
| External IDE name | Localized bundle display name; `Grok Build` default; `Cursor` for a legacy bundle without name metadata | The launcher target supplies the name used in connection/authentication/activity UI. Legacy-name fixtures, fallback, and precise UI examples use the `external-ide-name` exception; these identify the external product, not GrokMeter's former branding. |
| IDE authentication | `cursorAuth/accessToken`, `cursor-safe-storage:`, `Cursor Safe Storage`, `Cursor Key`, `Cursor` | These are the existing SQLite key, encrypted envelope prefix, and external Keychain service/account names. UI guidance uses the resolved app name without changing the actual Keychain query. |
| Response data | `nextCursor`, product value `cursor`, provider model prefix `cursor-` | Keep real wire keys/model identifiers. The known legacy product value is displayed as Grok, and the internal pagination field is named `nextPageToken`. |
| Existing installations | `CursorMeter.app`, `CursorMeter` executable, old `CursorMeter-*.zip` archives | The installer must recognize, validate, upgrade, or roll back old installations and support existing release downloads. Negative and migration fixtures retain the actual old names. |
| Web platform syntax | CSS `cursor` | This is the browser's standard pointer-style property, not product branding. Custom DOM identifiers and JavaScript names use Grok. |

## External IDE identity evidence

Verified on 2026-12-09 against the official stable archive and the actual updated installation:

- The [official update API](https://api2.cursor.sh/updates/api/update/darwin-arm64/cursor/3.33.34/stable)
  returned version `3.33.38` and the [macOS arm64 ZIP](https://downloads.cursor.com/production/a8bfc87b85413db79ee7568771c0de26b85f5150/darwin/arm64/Cursor-darwin-arm64.zip).
  Its SHA-256 is `a1043accbf96ed7cad656daac0a7f31364dc1eb4c18bd4b233cb3a56ca24e5aa`;
  all 16,154 ZIP entries passed CRC verification. The top-level app is `Grok Build.app`.
- `/Applications/Grok Build.app/Contents/Info.plist` reports version `3.33.38`,
  `CFBundleName = Cursor`, `CFBundleDisplayName = Cursor`, `CFBundleExecutable = Cursor`,
  and `CFBundleIdentifier = com.todesktop.230313mzl4w4u92`. The old app path is absent.
  All 55 `Contents/Resources/*.lproj/InfoPlist.strings` files in the ZIP set both
  name keys to `Grok Build`. The installed plist, English/Korean strings, product.json,
  package.json, and out/main.js match the archive byte for byte.
- A direct `NSWorkspace.urlForApplication(withBundleIdentifier:)` query returned
  `/Applications/Grok Build.app`. Source inspection confirms that `ideAppURL()`
  uses this lookup and the launcher passes the result to `openApplication`;
  no manual IDE launch was needed for the authenticated session.
  `Bundle.object(forInfoDictionaryKey:)` returns
  `Grok Build`, as specified by [Apple's localized Bundle lookup](https://developer.apple.com/documentation/foundation/bundle/object(forinfodictionarykey:)).
  `IDEIdentity` checks display name, then bundle name. If metadata is unavailable,
  it uses `Grok Build`, except for the known legacy `Cursor.app` path, which uses
  `Cursor` as its external name. App discovery keeps the registered URL first,
  then tries the current app path and the legacy app path. The same URL supplies
  display name, presence detection, and launching; the name is injected into the UI.
- `Contents/Resources/app/product.json` retains `userDataFolderName = Cursor`;
  `out/main.js` joins that value to the Darwin Application Support directory and
  opens `User/globalStorage/state.vscdb`. The actual read-only database query found
  `cursorAuth/accessToken` and `cursorAuth/refreshToken`, both with the
  `cursor-safe-storage:v1:` envelope, at
  `~/Library/Application Support/Cursor/User/globalStorage/state.vscdb`.
  No database exists at the equivalent `Application Support/Grok Build` path.
  The separate `secret://cursorAuth/xaiBrowserSession` key is absent in this account;
  other login modes or custom user-data directories are not certified by this check.
- A noninteractive, attributes-only Keychain query found service `Cursor Safe Storage`,
  account `Cursor Key` (`errSecSuccess`), while account `Cursor` returned
  `errSecItemNotFound`. No password data was requested by that query. Shipped Electron
  is `43.8.9`; [its upstream macOS source](https://github.com/electron/electron/blob/v43.8.9/shell/browser/electron_browser_main_parts.cc#L689-L690)
  composes the service from the app name, but its expected account differs from this
  actual item. The observed item, not that static inference, establishes this Mac's
  storage contract. `GrokSafeStorage` retains both existing account probes.
- The [official installation guide](https://docs.grok.com/build/agents-window/help/getting-started/install)
  uses Grok Build; the [download page](https://cursor.com/download) retains older
  wording. The verified archive and installed localized metadata determine the
  current display name rather than inferring it from web branding alone.

### Actual authentication and UI verification

A separately packaged PR app retained the installed app's development signing
identity and ran from a private temporary location. The installed app was not replaced.
Startup connected automatically through the real IDE credential reader; a manual
refresh then produced the AX states `Refresh → Updating → Updated`. The actual
[General window](screenshots/verification-157-general.png) showed `Auth: Grok Build`
and `Refresh on Grok Build activity`, and the [usage view](screenshots/verification-157-usage.png)
showed weekly usage `23.1%`. This exercises the encrypted token reader and live usage
request, not the release smoke-test fixtures. No permission dialog appeared.

The existing `/Applications/GrokMeter.app` records dev commit `f6b09aa`; its recorded
source tree equals `origin/main` at `0705f55` (tree
`a876c07304e9dce9bb5f7617905b7bc4ba6ca65e`). It showed `Auth: Cursor IDE` and completed
`Updating → Updated` both before the PR app test and after a fresh restart. This
establishes compatibility for the installed main-equivalent source, not reproducible
binary identity. The original installed app was restored as the running process.

The live PR build was `2408794-dirty`, containing the app-path/name follow-up in this
PR; its remaining final changes are tests, naming-policy records, and documentation.
PID-scoped log queries targeted `com.grokmeter` for the PR app and `com.cursormeter`
for main. The collected records contained only OS framework events and no persisted
event for either application subsystem.
The shared-usage route does not emit an HTTP-success status log; authentication
evidence comes from the observed auth source and completed refresh, not those logs.
No exact HTTP status is claimed from the UI observation. No credential values or raw authenticated
responses are included in this evidence. The authenticated menu does not show its
connection/recovery buttons; those states are covered by synthetic AppKit tests,
not a destructive logout of the user's session.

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
