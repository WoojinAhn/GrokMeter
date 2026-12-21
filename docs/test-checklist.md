# Manual Test Checklist

Run through these scenarios after each feature change or before release.

## Authentication Flow

- [ ] First launch → menu shows "Log In..." button
- [ ] Click "Log In..." → login window opens at cursor.com/dashboard
- [ ] WebView only loads whitelisted domains (try clicking external links)
- [ ] Complete login → usage data appears in menu
- [ ] Quit and relaunch → session restored from Keychain (no re-login needed)

## Usage Display

- [ ] Usage count matches Usage dashboard (cursor.com/dashboard?tab=usage)
- [ ] Percentage calculation correct (requests / limit * 100)
- [ ] Reset date text accurate ("Resets in N days" / "Resets tomorrow" / "Resets today")

## Refresh

- [ ] Auto-refresh fires at configured interval
- [ ] Manual refresh updates data
- [ ] Rapid refresh clicks don't cause duplicate requests

## Error Handling

- [ ] Disable network → error message shown
- [ ] Session expired (401) → prompts re-login, clears Keychain
- [ ] Access denied (403) → shows "subscription may be inactive" message

## Logout

- [ ] Click "Log Out" → returns to logged-out state
- [ ] After logout, relaunch → does NOT auto-login (Keychain cleared)

## Menu Bar Icon (#1)

- [ ] Circular progress ring displayed in menu bar (not the old chart.bar.fill)
- [ ] Empty gray ring when not logged in or loading
- [ ] Green ring when usage < 70%
- [ ] Yellow ring when usage 70–89%
- [ ] Red ring when usage ≥ 90%
- [ ] "Show usage text" setting OFF → icon only
- [ ] "Show usage text" setting ON → "189/500" text next to icon

## Split Menu Bar Percentages (#132)

- [ ] Existing installs keep the compact circle until Display → Show percentages is enabled
- [ ] Enabled → outer-pool percentage above center-pool percentage, with unchanged named hover text
- [ ] Changing Outer ring swaps the circle assignment and the two rows together
- [ ] Toggling the option updates both the menu bar and open Settings preview without a refresh
- [ ] Missing values show `—`; `0.0%`, `<0.1%`, `<100.0%`, and `>100.0%` remain distinct
- [ ] During a jump, the emoji replaces only the circle; percentages stay current and the restore deadline does not restart
- [ ] Logout/ownership retirement removes the new numbers; a legacy plan hides the switch while preserving its value
- [ ] Light/dark and high-contrast appearances remain readable without clipping; theme changes update digits without a usage refresh
- [ ] The enlarged status item remains one click target opening the popover; VoiceOver names both pools and their values
- [ ] During an active jump, switching percentages off/on preserves the deadline; login-required with retained data hides numbers but keeps existing tooltip/base-image behavior

## Notifications (#2)

- [ ] First notification request prompts macOS permission dialog
- [ ] On a shared weekly plan, toggle Daily activity and Allowance left without moving the popover actions. A 25% used ring pairs with 75% left. Remember the choice even after hiding and restoring the chart. Check that legacy plans have no selector.
- [ ] In Usage, verify a first local reading, an unobserved gap, actual zero and a stale timestamp. Hover across a reset, inspect with arrow keys, return with Escape, then switch Local/UTC. Verify the time labels and unchanged percentages. Check VoiceOver and the smallest supported screen.
- [ ] Verify same-account restoration and sign-out purging. Failed weekly fetches never create readings. A successful credit refresh cannot replace an expired week.
- [ ] Shared weekly jumps start silently. For an estimated 175M-token weekly allowance, new included items of 140K and 175K trigger a 6-second moderate and a 15-second large jump respectively. Quiet shows only large jumps.
- [ ] Bold shows a separate estimated-share notification for each large item, even with threshold alerts off. Refreshing the same rows, a top-up, and waking a Mac do not replay history.
- [ ] Warning notification at 80% (default) threshold
- [ ] Critical notification at 90% (default) threshold
- [ ] Same threshold does NOT trigger duplicate notification
- [ ] Notification not sent when disabled in settings
- [ ] Custom threshold values work (e.g., 60% / 75%)

## Settings (#3)

- [ ] Gear icon in popover opens Settings window
- [ ] Refresh interval picker persists after app restart
- [ ] Notification toggle enables/disables alerts
- [ ] Warning/Critical sliders adjust thresholds
- [ ] "Show usage text" toggle updates menu bar immediately

## Popover UI (#5)

- [ ] 4-section layout: user info / usage / settings / actions
- [ ] Inline refresh icon (↻) next to usage instead of "Refresh Now" button
- [ ] Progress bar and percentage on same row
- [ ] Progress bar color matches icon colors (green/yellow/red)
- [ ] "Open Dashboard" links to `?tab=usage`
- [ ] Timer icon (⏱) next to refresh interval picker
- [ ] Gear icon opens Settings window

## Security

- [ ] No Keychain permission prompts during normal use
- [ ] Console logs contain no emails, cookies, or tokens (check with `log stream --predicate 'subsystem == "com.grokmeter"'`)
