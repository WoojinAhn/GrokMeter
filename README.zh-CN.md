[English](README.md) · [한국어](README.ko.md) · **简体中文** · [日本語](README.ja.md)

<h1 align="center"><img src="Resources/AppIcon.png" width="42" alt=""> GrokMeter</h1>

<p align="center"><strong>在 Mac 菜单栏查看 Grok 用量</strong><br>随时掌握每周额度使用率、重置时间和预付余额。</p>

<p align="center"><a href="https://github.com/WoojinAhn/GrokMeter/releases/latest"><strong>下载最新版</strong></a> · <a href="#安装">安装方法</a> · <a href="#用量与提醒">用量与提醒</a><br><sub>macOS 14 及以上版本 · 支持 Apple Silicon 和 Intel</sub></p>

<table align="center">
  <tr><th width="50%">预付余额为 0时</th><th width="50%">还有预付余额时</th></tr>
  <tr>
    <td align="center"><a href="docs/screenshots/menubar-shared-single.png"><img src="docs/screenshots/menubar-shared-single.png" width="244" alt="Mac 菜单栏显示本周额度已用 25%"></a></td>
    <td align="center"><a href="docs/screenshots/menubar-shared-dual.png"><img src="docs/screenshots/menubar-shared-dual.png" width="255" alt="Mac 菜单栏上行显示本周额度已用 25%，下行显示预付额度已用 38%"></a></td>
  </tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/popover-shared-no-purchases.png"><img src="docs/screenshots/popover-shared-no-purchases.png" width="260" alt="单环显示本周额度已用 25%，可见 Manage Credits 菜单项"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/popover-shared.png"><img src="docs/screenshots/popover-shared.png" width="260" alt="本周额度已用 25%，预付额度已用 38%，余额为 12.40 美元"></a></td>
  </tr>
  <tr><td valign="top">仅显示本周额度使用率 <strong>25%</strong>。<br>点击 <strong>Manage Credits</strong> 即可充值。</td><td valign="top">外环显示本周额度使用率 <strong>25%</strong>，<br>中心圆显示预付额度使用率 <strong>38%</strong>。</td></tr>
</table>

<p align="center"><sub>演示使用支持每周共享额度的个人套餐。上方是菜单栏，下方是点击图标后弹出的面板。<br>菜单栏默认只显示图标。开启 <strong>Settings → Display → Show percentages</strong> 即可显示数字。</sub></p>

## 安装

在终端中运行以下命令。[安装脚本](Scripts/install.sh)会下载适合这台 Mac 的最新版本，如有校验和则验证文件完整性，然后移除隔离属性并将应用安装到 `/Applications`。

```bash
curl -fsSL https://raw.githubusercontent.com/WoojinAhn/GrokMeter/main/Scripts/install.sh | bash
```

登录 Grok Build 后，启动 **GrokMeter**。应用会使用这台 Mac 上的登录信息自动连接。如果未能连接，请根据已安装的编辑器名称，在菜单中点击 **Connect Grok Build** 或 **Connect Cursor**。

<details>
<summary>使用 ZIP 文件手动安装</summary>

1. 前往[最新版本](https://github.com/WoojinAhn/GrokMeter/releases/latest)页面。Apple Silicon 用户请下载 `GrokMeter-<version>.zip`，Intel 用户请下载 `GrokMeter-<version>-x86_64.zip`。
2. 如果有对应的 `.sha256` 文件，请将其下载到同一文件夹。在终端中进入该文件夹，输入 `shasum -a 256 -c`，加上空格和校验和文件名后运行。
3. 退出旧版应用，解压 ZIP 文件，将 `GrokMeter.app` 移到“应用程序”文件夹。

发布版采用 ad-hoc 签名，未经 Apple 公证。如果 macOS 阻止应用运行，请先确认下载来源和校验和，再前往系统设置的 **Privacy & Security** 允许应用运行。更新后，应用可能会再次请求访问钥匙串。

</details>

## 用量与提醒

### 这周用了多少额度？

<table align="center">
  <tr><th width="50%">最近的使用记录 · Usage</th><th width="50%">每周额度提醒 · Alerts</th></tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/settings-shared-usage.png"><img src="docs/screenshots/settings-shared-usage.png" width="350" alt="最近的使用记录 · Usage"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/settings-shared-alerts.png"><img src="docs/screenshots/settings-shared-alerts.png" width="350" alt="每周额度提醒 · Alerts"></a></td>
  </tr>
  <tr>
    <td valign="top">查看模型名称、Token 数量以及用量是否包含在订阅内。<br>点击 <strong>Open Dashboard</strong> 查看完整记录。</td>
    <td valign="top">黄色表示警告阈值 <strong>80%</strong>，红色表示危险阈值 <strong>90%</strong>。<br>拖动滑块即可调整这两个阈值。</td>
  </tr>
</table>

**Recent usage** 最多显示最近 30 条记录。**Included** 表示该笔用量包含在订阅内。上图中的 `≈0.677 pp` 表示这条消耗了 9.1K 个 token 的记录估计占每周总额度的 0.677%。GrokMeter 根据服务端报告的每周使用率和同一时段内订阅包含的 token 使用总数进行估算。

### 如何知道某一笔用量特别大？

<table align="center">
  <tr><th width="50%">只显示圆环</th><th width="50%">收到大额用量记录时</th></tr>
  <tr>
    <td align="center"><a href="docs/screenshots/menubar-shared-compact.png"><img src="docs/screenshots/menubar-shared-compact.png" width="214" alt="隐藏数字后，Mac 菜单栏只显示外环和中心圆"></a></td>
    <td align="center"><a href="docs/screenshots/menubar-shared-jump.png"><img src="docs/screenshots/menubar-shared-jump.png" width="255" alt="触发用量突增特效时，圆环变为火箭，25% 和 38% 仍然可见"></a></td>
  </tr>
  <tr>
    <td valign="top" align="center">
      <p>在 <strong>Settings → Display</strong> 中关闭 <strong>Show percentages</strong> 即可隐藏数字。</p>
      <a href="docs/screenshots/settings-shared-display.png"><img src="docs/screenshots/settings-shared-display.png" width="300" alt="百分比显示、用量突增特效和 7 天图表设置"></a>
    </td>
    <td valign="top">
      <p>使用每周共享额度套餐时，开启 <strong>Visual jump effect</strong> 后，应用会逐条检查新增的订阅内用量记录。</p>
      <p>⚡ <strong>达到 0.08% 且低于 0.10%</strong><br>在 Normal 和 Bold 模式下显示 6 秒。</p>
      <p>🚀 <strong>达到或超过 0.10%</strong><br>所有强度下均显示 15 秒。在 Bold 模式下，如果已允许 macOS 通知，每笔达到该阈值的用量都会触发通知。</p>
      <p><strong>通知示例</strong></p>
      <blockquote><strong>High usage detected</strong><br>grok-build · 210K tokens<br>≈0.12% of your weekly allowance</blockquote>
      <p>同时收到的多条记录也会逐条计算。菜单栏效果取决于其中用量最大的一笔。</p>
    </td>
  </tr>
</table>

<details>
<summary>为什么单笔估算值与实际使用率有差异？</summary>

应用根据服务端报告的每周额度使用率和 Token 数量估算每笔用量的占比。实际扣费请查看账单。一条提示词可能对应多条记录。两次刷新之间，如果某条记录已排在最近 30 条之外，应用可能会漏掉它。首次获取的列表用作基准，不触发提醒。

每周共享额度套餐的 7 天图表以 UTC 为准。最近记录可选择按这台 Mac 的时区或 UTC 显示。重新打开应用时，应用会再次获取最近记录。

</details>

<details>
<summary>为什么充值后预付额度使用率下降了？</summary>

以开头的截图为例，充值总额为 20 美元，已用 7.60 美元，剩余 12.40 美元，使用率为 38%。再充值 20 美元后，已用金额不变，充值总额增至 40 美元，使用率就降到了 19%。

一旦确认余额为 0，即使随后查询暂时出错，中心圆也会保持隐藏。余额未知时，应用不会将其视为 0。如果充值总额未知，应用只显示余额，不计算使用率。每月付费用量、支出上限和自动充值是独立项目。

</details>

<details>
<summary>无法自动连接或刷新怎么办？</summary>

请先确认编辑器已登录。如果你曾在 GrokMeter 中主动退出登录，需要重新连接。浏览器登录已弃用，后续版本可能不再支持，目前仍可通过 **Settings → General → Enable browser login** 开启。

在 **Settings → General → Refresh** 中选择刷新间隔。开启 **Refresh on Grok Build activity** 或 **Refresh on Cursor activity** 后，应用会在检测到编辑器活动后约 1 分钟内请求刷新。服务端汇总记录可能需要更长时间。**Stale** 表示当前显示的是上次确认的数值。

</details>

## 旧版套餐如何显示用量？

如果套餐包含两个模型组，可以分别查看各组的使用率并设置提醒阈值。如果套餐只有一个额度池，应用会根据服务端提供的数据展示使用率或请求次数。

<table align="center">
  <tr><th width="50%">两个模型组的使用率</th><th width="50%">圆环布局与单位 · Display</th></tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/popover-weekly.png"><img src="docs/screenshots/popover-weekly.png" width="300" alt="两个模型组的使用率"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/settings-display.png"><img src="docs/screenshots/settings-display.png" width="300" alt="圆环布局与单位 · Display"></a></td>
  </tr>
  <tr>
    <td valign="top">通过中心圆和外环区分 <strong>Grok Models</strong> 和 <strong>Other Models</strong>。</td>
    <td valign="top">可以切换外环显示的模型组，也可以同时显示百分比和美元金额。</td>
  </tr>
</table>

<table align="center">
  <tr><th width="50%">各模型组的提醒 · Alerts</th><th width="50%">订阅涵盖的金额 · Usage</th></tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/settings-alerts.png"><img src="docs/screenshots/settings-alerts.png" width="340" alt="各模型组的提醒 · Alerts"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/settings-usage.png"><img src="docs/screenshots/settings-usage.png" width="340" alt="订阅涵盖的金额 · Usage"></a></td>
  </tr>
  <tr>
    <td valign="top">可分别设置各模型组的用量提醒和付费预算提醒。</td>
    <td valign="top"><strong>Included</strong> 旁的金额为订阅已涵盖的费用。额外费用请查看账单。</td>
  </tr>
</table>

<details>
<summary>查看另外 4 种显示方式</summary>

<table align="center">
  <tr><th width="50%">仅显示使用率</th><th width="50%">仅显示金额</th></tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/popover-percent.png"><img src="docs/screenshots/popover-percent.png" width="245" alt="仅显示使用率"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/popover-dollars.png"><img src="docs/screenshots/popover-dollars.png" width="245" alt="仅显示金额"></a></td>
  </tr>
  <tr>
    <td valign="top">比较各组的用量占比。</td>
    <td valign="top">查看记录中的金额。</td>
  </tr>
</table>

<table align="center">
  <tr><th width="50%">同时显示两种单位和估算上限</th><th width="50%">关闭图表后</th></tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/popover-estimated.png"><img src="docs/screenshots/popover-estimated.png" width="245" alt="同时显示两种单位和估算上限"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/popover.png"><img src="docs/screenshots/popover.png" width="245" alt="关闭图表后"></a></td>
  </tr>
  <tr>
    <td valign="top">可选择显示估算上限，实际额度可能有所不同。</td>
    <td valign="top">隐藏 7 天图表，查看当前账单周期的累计用量。</td>
  </tr>
</table>

[估算上限说明](docs/screenshots/estimated-limits-help.png) · 估算上限默认关闭，不影响圆环的填充比例或提醒阈值。

按模型组分配额度的旧版套餐会比较刷新前后的用量。两档阈值分别为订阅内用量金额或额外付费金额增加 0.05 和 0.30 美元，或各模型组使用率增加 5 和 15 个百分点。设置了付费上限时，付费金额的增量达到上限的 5% 和 15% 也会触发相应效果。

</details>

## 隐私与安全

登录信息保存在 macOS 钥匙串中。对于旧版套餐，应用会在这台 Mac 上保存最近的用量记录，最多 30 条。GrokMeter 使用的非官方 API 可能在没有预先通知的情况下变更或停用。

[安全政策与漏洞报告](SECURITY.md) · [应用使用的 API](docs/API_REFERENCE.md)

## from Cursor to Grok

为突出监控 Grok 用量这一用途，CursorMeter 已更名为 GrokMeter。原有的登录信息、设置和使用记录都会保留。安装脚本会自动迁移旧版 `CursorMeter.app`。如果手动升级，请先确认新版应用运行正常，再移除旧版应用并检查 **Launch at login** 设置。

## 开发与反馈

<details>
<summary>从源码构建并运行测试</summary>

需要 Swift 6 和 Xcode。应用基于 AppKit 构建，无需外部依赖包。

```bash
swift test
bash Scripts/package_app.sh
```

[为本地构建签名](docs/LOCAL_SIGNING.md) · [手动验证清单](docs/test-checklist.md)

</details>

[通过 Issue 报告问题或提出建议](https://github.com/WoojinAhn/GrokMeter/issues) · 目前不接受 Pull Request。 · [MIT](LICENSE)
