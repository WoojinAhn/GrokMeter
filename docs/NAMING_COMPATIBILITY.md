# Naming and compatibility

GrokMeter uses Grok names for its own modules, targets, types, files, UI, and
documentation. The following legacy contracts retain their original spelling so
an upgrade does not lose access to existing accounts, settings, or stored data.

| Contract | Preserved value | Evidence and reason |
| --- | --- | --- |
| App identity | `com.woojin.CursorMeter` | The packaged bundle, standard preferences, installed-app checks, and selected development signing requirement share this identifier. Renaming it would create a different preference/app identity. |
| Saved authentication | `com.cursormeter.session`, `cursor-cookie-header` | These are the existing Keychain service/account queried by `KeychainStore`. |
| Stored data | `Application Support/CursorMeter`, `CursorMeter/SplitAlerts` | Existing recent-usage/cycle caches and notification dedup state live here. |
| Preferences and alert identity | raw value `cursor` | `UsagePoolID.grok` and `SplitAlertScope.grok` preserve stored pool selection, alert targets/thresholds, and notification digest inputs. |
| Cycle cache | `cursorCents`, `estimatedCursorLimitCents`, `cursorObservedPlaces`, `sourceCursorPercent`, `nonCursorRemainder` | Explicit CodingKeys/raw-value mappings keep version-1 cycle and nested day records readable and writable. Internal property/case names use Grok. |
| Service requests | `cursor.com`, `cursor.sh`, `x-cursor-dashboard-surface`, `WorkosCursorSessionToken` | These are actual request/reference URLs (including unchanged forum path slugs), header/cookie contracts, login allowlists, and credential fingerprints. Tests retain valid and invalid variants to protect these boundaries. |
| Installed IDE | `/Applications/Cursor.app`, `Application Support/Cursor/User/globalStorage` | The installed IDE still exposes these application/database/activity paths. Owned reader/watcher names and UI labels use Grok. |
| IDE authentication | `cursorAuth/accessToken`, `cursor-safe-storage:`, `Cursor Safe Storage`, `Cursor Key`, `Cursor` | These are the existing SQLite key, encrypted envelope prefix, and external Keychain service/account names. UI guidance refers to the IDE's secure storage without changing the actual query. |
| Response data | `nextCursor`, product value `cursor`, provider model prefix `cursor-` | Keep real wire keys/model identifiers. The known legacy product value is displayed as Grok, and the internal pagination field is named `nextPageToken`. |
| Existing installations | `CursorMeter.app`, `CursorMeter` executable, old `CursorMeter-*.zip` archives | The installer must recognize, validate, upgrade, or roll back old installations and support existing release downloads. Negative and migration fixtures retain the actual old names. |
| Web platform syntax | CSS `cursor` | This is the browser's standard pointer-style property, not product branding. Custom DOM identifiers and JavaScript names use Grok. |

README references to the former brand are limited to the **from Cursor to Grok**
history/reason section. Other retained references explain one of the contracts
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
