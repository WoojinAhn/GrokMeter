**English** · [한국어](README.ko.md) · [简体中文](README.zh-CN.md) · [日本語](README.ja.md)

<h1 align="center"><img src="Resources/AppIcon.png" width="42" alt=""> GrokMeter</h1>

<p align="center"><strong>Track Grok usage in your Mac menu bar</strong><br>See how much of your weekly allowance you’ve used, when it resets, and how much credit you have left.</p>

<p align="center"><a href="https://github.com/WoojinAhn/GrokMeter/releases/latest"><strong>Download the latest release</strong></a> · <a href="#installation">Installation</a> · <a href="#usage-and-alerts">Usage and alerts</a><br><sub>macOS 14 or later · Apple silicon and Intel</sub></p>

<table align="center">
  <tr><th width="50%">With a zero prepaid balance</th><th width="50%">With prepaid credits left</th></tr>
  <tr>
    <td align="center"><a href="docs/screenshots/menubar-shared-single.png"><img src="docs/screenshots/menubar-shared-single.png" width="244" alt="Mac menu bar showing 25% weekly usage"></a></td>
    <td align="center"><a href="docs/screenshots/menubar-shared-dual.png"><img src="docs/screenshots/menubar-shared-dual.png" width="255" alt="Mac menu bar showing 25% weekly usage above 38% of credits used"></a></td>
  </tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/popover-shared-no-purchases.png"><img src="docs/screenshots/popover-shared-no-purchases.png" width="260" alt="Single ring showing 25% weekly usage and the Manage Credits menu item"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/popover-shared.png"><img src="docs/screenshots/popover-shared.png" width="260" alt="25% weekly usage, 38% of credits used, and a $12.40 balance"></a></td>
  </tr>
  <tr><td valign="top">A single ring shows weekly usage (<strong>25%</strong>).<br>Choose <strong>Manage Credits</strong> to top up.</td><td valign="top">The outer ring shows weekly usage (<strong>25%</strong>).<br>The center circle shows credits used (<strong>38%</strong>).</td></tr>
</table>

<p align="center"><sub>Menu bar above, popover below. This demo shows a supported personal plan with a shared weekly allowance.<br>By default the menu bar shows only the icon. Enable <strong>Settings → Display → Show percentages</strong> to see the numbers.</sub></p>

## Installation

Run this command in Terminal. The [install script](Scripts/install.sh) downloads the latest release for your Mac, verifies the checksum if available, removes the quarantine flag, and installs GrokMeter in `/Applications`.

```bash
curl -fsSL https://raw.githubusercontent.com/WoojinAhn/GrokMeter/main/Scripts/install.sh | bash
```

Sign in to Grok Build, then open **GrokMeter**. It connects automatically using the sign-in details on this Mac. If it doesn’t connect, choose **Connect Grok Build** or **Connect Cursor** from the menu, depending on which editor you have installed.

<details>
<summary>Install manually from a ZIP file</summary>

1. From the [latest release](https://github.com/WoojinAhn/GrokMeter/releases/latest), download `GrokMeter-<version>.zip` for Apple silicon or `GrokMeter-<version>-x86_64.zip` for Intel.
2. If the ZIP has a matching `.sha256` file, download it to the same folder. In Terminal, switch to that folder and run `shasum -a 256 -c` followed by the checksum filename.
3. Quit any running copy of the app, unzip the download, and move `GrokMeter.app` to Applications.

Release builds are signed ad hoc. Apple hasn’t notarized them. If macOS blocks the app, verify the download source and checksum, then allow the app to open in System Settings → **Privacy & Security**. After an update, macOS may ask for Keychain access again.

</details>

## Usage and alerts

### How much have I used this week?

<table align="center">
  <tr><th width="50%">Recent activity · Usage</th><th width="50%">Weekly limits · Alerts</th></tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/settings-shared-usage.png"><img src="docs/screenshots/settings-shared-usage.png" width="350" alt="Recent activity · Usage"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/settings-shared-alerts.png"><img src="docs/screenshots/settings-shared-alerts.png" width="350" alt="Weekly limits · Alerts"></a></td>
  </tr>
  <tr>
    <td valign="top">Check the model, token count, and whether your subscription covered each entry.<br>Choose <strong>Open Dashboard</strong> for the full history.</td>
    <td valign="top">Yellow marks the warning threshold (<strong>80%</strong>) and red marks the critical threshold (<strong>90%</strong>).<br>Use the slider to adjust both.</td>
  </tr>
</table>

**Recent usage** shows up to 30 entries. **Included** means the subscription covered the entry. In the example, `≈0.677 pp` means the 9.1K-token entry accounts for an estimated 0.677 percentage points of the weekly allowance. GrokMeter uses the reported weekly percentage and total included tokens for the same period.

### How can I tell when I’ve used a lot at once?

<table align="center">
  <tr><th width="50%">Rings only</th><th width="50%">When a large entry arrives</th></tr>
  <tr>
    <td align="center"><a href="docs/screenshots/menubar-shared-compact.png"><img src="docs/screenshots/menubar-shared-compact.png" width="214" alt="Mac menu bar showing the ring and center circle with percentages hidden"></a></td>
    <td align="center"><a href="docs/screenshots/menubar-shared-jump.png"><img src="docs/screenshots/menubar-shared-jump.png" width="255" alt="A rocket replaces the rings while 25% and 38% remain visible"></a></td>
  </tr>
  <tr>
    <td valign="top" align="center">
      <p>In <strong>Settings → Display</strong>, turn off <strong>Show percentages</strong> to hide the numbers.</p>
      <a href="docs/screenshots/settings-shared-display.png"><img src="docs/screenshots/settings-shared-display.png" width="300" alt="Settings for percentages, the jump effect, and the 7-day chart"></a>
    </td>
    <td valign="top">
      <p>On shared weekly plans, GrokMeter checks each new entry covered by your subscription when <strong>Visual jump effect</strong> is on.</p>
      <p>⚡ <strong>At least 0.08% and under 0.10%</strong><br>The bolt appears for 6 seconds on Normal and Bold.</p>
      <p>🚀 <strong>0.10% or more</strong><br>The rocket appears for 15 seconds at all intensity levels. On Bold, allow macOS notifications to get an alert for each entry at or above this threshold.</p>
      <p><strong>Sample notification</strong></p>
      <blockquote><strong>High usage detected</strong><br>grok-build · 210K tokens<br>≈0.12% of your weekly allowance</blockquote>
      <p>When several entries arrive together, the largest one determines the menu bar effect. GrokMeter checks each entry separately.</p>
    </td>
  </tr>
</table>

<details>
<summary>Why estimates for individual entries can differ from actual usage</summary>

GrokMeter estimates each entry’s share using the weekly usage percentage and token counts reported by the service. Check your billing history for actual charges. One prompt can generate several entries, and GrokMeter can miss entries that drop out of the latest 30 between refreshes. The first batch sets a baseline without triggering alerts.

On shared weekly plans, the 7-day chart uses UTC. For recent entries, you can choose UTC or your Mac’s time zone. GrokMeter fetches recent entries again when you reopen the app.

</details>

<details>
<summary>Why did the percentage of credits used drop after I topped up?</summary>

In the example at the top, you’ve used $7.60 of $20, leaving $12.40. That’s 38% used. Add another $20 and your total purchases rise to $40. You’ve still used $7.60, which is now 19% of the total.

GrokMeter hides the center circle only after confirming a zero balance. It stays hidden even if a refresh temporarily fails. An unavailable balance counts as unknown. If the total amount purchased is unavailable, GrokMeter shows only your balance and skips the percentage calculation. Monthly paid usage, spending limits, and automatic top-ups are separate items.

</details>

<details>
<summary>What if GrokMeter won’t connect or refresh automatically?</summary>

First, check that you’re signed in to your editor. If you signed out of GrokMeter manually, reconnect it. Browser login is deprecated and may stop working in a future release. You can still turn it on in **Settings → General → Enable browser login**.

Choose a refresh interval in **Settings → General → Refresh**. Turn on **Refresh on Grok Build activity** or **Refresh on Cursor activity** to request a refresh within about a minute of detecting activity in your editor. The service may take longer to process new entries. **Stale** marks the last known value.

</details>

## What do legacy plans look like?

If your plan has two model groups, you can track usage and adjust alert thresholds for each group. On single-pool plans, GrokMeter shows the usage percentage or request count your plan provides.

<table align="center">
  <tr><th width="50%">Usage by model group</th><th width="50%">Ring order and units · Display</th></tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/popover-weekly.png"><img src="docs/screenshots/popover-weekly.png" width="300" alt="Usage by model group"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/settings-display.png"><img src="docs/screenshots/settings-display.png" width="300" alt="Ring order and units · Display"></a></td>
  </tr>
  <tr>
    <td valign="top">The center circle and outer ring distinguish <strong>Grok Models</strong> from <strong>Other Models</strong>.</td>
    <td valign="top">Choose which group appears on the outside or show percentages and dollars together.</td>
  </tr>
</table>

<table align="center">
  <tr><th width="50%">Per-group alerts · Alerts</th><th width="50%">Subscription coverage · Usage</th></tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/settings-alerts.png"><img src="docs/screenshots/settings-alerts.png" width="340" alt="Per-group alerts · Alerts"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/settings-usage.png"><img src="docs/screenshots/settings-usage.png" width="340" alt="Subscription coverage · Usage"></a></td>
  </tr>
  <tr>
    <td valign="top">Set alerts for each group separately from alerts for your paid usage budget.</td>
    <td valign="top">The amount next to <strong>Included</strong> is what your subscription covered. Check your billing history for additional charges.</td>
  </tr>
</table>

<details>
<summary>See four more display options</summary>

<table align="center">
  <tr><th width="50%">Percentages only</th><th width="50%">Dollars only</th></tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/popover-percent.png"><img src="docs/screenshots/popover-percent.png" width="245" alt="Percentages only"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/popover-dollars.png"><img src="docs/screenshots/popover-dollars.png" width="245" alt="Dollars only"></a></td>
  </tr>
  <tr>
    <td valign="top">Compare usage percentages across groups.</td>
    <td valign="top">See the recorded dollar amounts.</td>
  </tr>
</table>

<table align="center">
  <tr><th width="50%">Both units and estimated limits</th><th width="50%">Chart hidden</th></tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/popover-estimated.png"><img src="docs/screenshots/popover-estimated.png" width="245" alt="Both units and estimated limits"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/popover.png"><img src="docs/screenshots/popover.png" width="245" alt="Chart hidden"></a></td>
  </tr>
  <tr>
    <td valign="top">Estimated limits are optional. Actual limits may differ.</td>
    <td valign="top">Hide the 7-day chart to focus on the billing cycle totals.</td>
  </tr>
</table>

[About estimated limits](docs/screenshots/estimated-limits-help.png) · Estimated limits are off by default and have no effect on ring fill or alert thresholds.

On legacy split plans, jumps track changes between readings. The two thresholds are $0.05 and $0.30 for included or paid usage, or 5 and 15 percentage points for each model group. When a spending cap is available, increases of 5% and 15% of that cap also count.

</details>

## Privacy and security

GrokMeter stores sign-in details in the macOS Keychain. For legacy plans, it saves up to 30 recent usage entries on this Mac. The unofficial APIs GrokMeter uses may change or stop working without notice.

[Security policy and reporting](SECURITY.md) · [API reference](docs/API_REFERENCE.md)

## from Cursor to Grok

We renamed CursorMeter to GrokMeter to make it clear that the app tracks Grok usage. Your saved login, settings, and usage history carry over. The install script migrates your existing `CursorMeter.app`. If you upgraded manually, confirm that the new app works, then remove the old app and check **Launch at login**.

## Development and feedback

<details>
<summary>Build and test from source</summary>

You’ll need Swift 6 and Xcode. GrokMeter uses AppKit and has no external dependencies.

```bash
swift test
bash Scripts/package_app.sh
```

[Sign a local build](docs/LOCAL_SIGNING.md) · [Manual test checklist](docs/test-checklist.md)

</details>

[Report bugs or suggest ideas](https://github.com/WoojinAhn/GrokMeter/issues) · We’re not accepting pull requests at this time. · [MIT](LICENSE)
