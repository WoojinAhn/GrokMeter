[English](README.md) · [한국어](README.ko.md) · [简体中文](README.zh-CN.md) · **日本語**

<h1 align="center"><img src="Resources/AppIcon.png" width="42" alt=""> GrokMeter</h1>

<p align="center"><strong>MacのメニューバーでGrokの使用量を確認</strong><br>週間使用率、リセット時刻、クレジット残高がひと目でわかります。</p>

<p align="center"><a href="https://github.com/WoojinAhn/GrokMeter/releases/latest"><strong>最新版をダウンロード</strong></a> · <a href="#インストール">インストール方法</a> · <a href="#使用量と通知">使用量と通知</a><br><sub>macOS 14以降 · Apple SiliconおよびIntel対応</sub></p>

<table align="center">
  <tr><th width="50%">プリペイド残高が0の場合</th><th width="50%">プリペイド残高がある場合</th></tr>
  <tr>
    <td align="center"><a href="docs/screenshots/menubar-shared-single.png"><img src="docs/screenshots/menubar-shared-single.png" width="244" alt="Macのメニューバーに表示された週間使用率25%"></a></td>
    <td align="center"><a href="docs/screenshots/menubar-shared-dual.png"><img src="docs/screenshots/menubar-shared-dual.png" width="255" alt="Macのメニューバーの上段に週間使用率25%、下段にクレジット消費率38%を表示"></a></td>
  </tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/popover-shared-no-purchases.png"><img src="docs/screenshots/popover-shared-no-purchases.png" width="260" alt="週間使用率25%を示す単一のリングとManage Creditsメニュー"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/popover-shared.png"><img src="docs/screenshots/popover-shared.png" width="260" alt="週間使用率25%、クレジット消費率38%、残高12.40ドル"></a></td>
  </tr>
  <tr><td valign="top">週間使用率 <strong>25%</strong> のみを表示します。<br><strong>Manage Credits</strong> からチャージできます。</td><td valign="top">外側のリングは週間使用率 <strong>25%</strong>、<br>中央の円はクレジット消費率 <strong>38%</strong> を示します。</td></tr>
</table>

<p align="center"><sub>週間利用枠を共有する個人向けプランのデモです。上段はメニューバー、下段はアイコンをクリックしたときの画面です。<br>初期設定ではアイコンのみが表示されます。数値を表示するには <strong>Settings → Display → Show percentages</strong> をオンにします。</sub></p>

## インストール

ターミナルで次のコマンドを実行してください。[インストールスクリプト](Scripts/install.sh)がお使いのMacに合った最新版をダウンロードし、チェックサムがあれば検証します。その後、隔離属性を解除して `/Applications` にインストールします。

```bash
curl -fsSL https://raw.githubusercontent.com/WoojinAhn/GrokMeter/main/Scripts/install.sh | bash
```

Grok Buildにログインしてから **GrokMeter** を起動してください。同じMacのログイン情報で自動的に接続します。接続できない場合は、インストール済みのエディタ名に合わせて、メニューから **Connect Grok Build** または **Connect Cursor** を選んでください。

<details>
<summary>ZIPファイルから手動でインストールする</summary>

1. [最新リリース](https://github.com/WoojinAhn/GrokMeter/releases/latest)から、Apple Silicon搭載のMacでは `GrokMeter-<version>.zip`、Intel搭載のMacでは `GrokMeter-<version>-x86_64.zip` をダウンロードします。
2. ZIPファイルに対応する `.sha256` ファイルがあれば、同じフォルダにダウンロードします。ターミナルでそのフォルダに移動し、`shasum -a 256 -c` の後にチェックサムファイル名を付けて実行します。
3. 既存のアプリを終了し、ZIPファイルを展開して `GrokMeter.app` を「アプリケーション」フォルダに移動します。

配布版はアドホック署名を使用しており、Appleの公証を受けていません。macOSが起動をブロックした場合は、ダウンロードしたファイルの入手元とチェックサムを確認したうえで、システム設定の「**プライバシーとセキュリティ**」から起動を許可できます。アップデート後にキーチェーンへのアクセス許可を再度求められることがあります。

</details>

## 使用量と通知

### 今週はどれくらい使いましたか？

<table align="center">
  <tr><th width="50%">最近の使用履歴 · Usage</th><th width="50%">週間上限のアラート · Alerts</th></tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/settings-shared-usage.png"><img src="docs/screenshots/settings-shared-usage.png" width="350" alt="最近の使用履歴 · Usage"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/settings-shared-alerts.png"><img src="docs/screenshots/settings-shared-alerts.png" width="350" alt="週間上限のアラート · Alerts"></a></td>
  </tr>
  <tr>
    <td valign="top">モデル名、トークン数、サブスクリプションに含まれるかどうかを確認できます。<br>すべての履歴は <strong>Open Dashboard</strong> から開けます。</td>
    <td valign="top">黄色は警告のしきい値 <strong>80%</strong>、赤は危険のしきい値 <strong>90%</strong> を示します。<br>どちらもスライダで調整できます。</td>
  </tr>
</table>

**Recent usage** には直近の最大30件が表示されます。**Included** はプランに含まれる利用分です。上の例の `≈0.677 pp` は、9.1K トークンを使った1件が週間上限の約0.677%を占めるという推定値です。サービスが報告した週間使用率と、同じ期間にプラン内で使ったトークンの総数から計算します。

### 一度に多く使ったときはどうすればわかりますか？

<table align="center">
  <tr><th width="50%">リングのみを表示する</th><th width="50%">使用量の多い記録が届いたとき</th></tr>
  <tr>
    <td align="center"><a href="docs/screenshots/menubar-shared-compact.png"><img src="docs/screenshots/menubar-shared-compact.png" width="214" alt="数値を非表示にして外側のリングと中央の円だけを表示したMacのメニューバー"></a></td>
    <td align="center"><a href="docs/screenshots/menubar-shared-jump.png"><img src="docs/screenshots/menubar-shared-jump.png" width="255" alt="ジャンプ効果でリングがロケットに変わり、25%と38%の表示はそのまま残ります"></a></td>
  </tr>
  <tr>
    <td valign="top" align="center">
      <p><strong>Settings → Display</strong> で <strong>Show percentages</strong> をオフにすると、数値が非表示になります。</p>
      <a href="docs/screenshots/settings-shared-display.png"><img src="docs/screenshots/settings-shared-display.png" width="300" alt="パーセント表示、ジャンプ効果、7日間のグラフの設定"></a>
    </td>
    <td valign="top">
      <p><strong>Visual jump effect</strong> をオンにすると、週間利用枠を共有するプランで、サブスクリプションに含まれる新しい記録を一件ずつチェックします。</p>
      <p>⚡ <strong>0.08%以上0.10%未満</strong><br>NormalとBoldで6秒間表示します。</p>
      <p>🚀 <strong>0.10%以上</strong><br>どの強度でも15秒間表示します。Boldでは、macOSの通知を許可すると、この基準に達した記録ごとに通知が届きます。</p>
      <p><strong>通知の例</strong></p>
      <blockquote><strong>High usage detected</strong><br>grok-build · 210K tokens<br>≈0.12% of your weekly allowance</blockquote>
      <p>同時に届いた記録も1件ずつ判定します。メニューバーの効果は、最も使用量の多い1件で決まります。</p>
    </td>
  </tr>
</table>

<details>
<summary>一件ごとの推定値と実際の使用率が異なる理由</summary>

サービスが報告する週間使用率とトークン数から、各記録が占める割合を推定します。実際の請求額は請求明細で確認してください。一つのプロンプトが複数の記録に分かれることがあります。また、次の更新までに直近30件から外れた記録は取得できない場合があります。初回に取得した一覧は基準として使用し、通知は送りません。

週間利用枠を共有するプランの7日間のグラフはUTCを基準にしています。最近の使用履歴の表示には、このMacのタイムゾーンまたはUTCを選べます。アプリを開き直すと、最近の使用履歴を再取得します。

</details>

<details>
<summary>チャージしたらクレジット消費率が下がりました。</summary>

冒頭の例では、チャージした20ドルのうち7.60ドルを使い、残高は12.40ドルです。消費率は38%です。さらに20ドルをチャージすると、使用額はそのままでチャージ総額が40ドルになるため、消費率は19%に下がります。

残高が0と確認できた場合は、その後一時的に取得エラーが起きても中央の円を非表示にします。残高がまだ不明な場合は0として扱いません。チャージ総額が不明な場合は残高のみを表示し、消費率は計算しません。月間の有料使用量、支出上限、自動チャージはそれぞれ別の項目です。

</details>

<details>
<summary>自動接続や更新ができません。</summary>

まずエディタにログインしているか確認してください。GrokMeterで手動でログアウトした場合は、再接続が必要です。ブラウザでのログインは非推奨で、今後のバージョンでは使えなくなる場合があります。**Settings → General → Enable browser login** で有効にできます。

**Settings → General → Refresh** で更新間隔を選びます。**Refresh on Grok Build activity** または **Refresh on Cursor activity** をオンにすると、エディタの操作を検知してから約1分以内に更新をリクエストします。サービス側の集計にはさらに時間がかかることがあります。**Stale** は最後に確認できた値を示します。

</details>

## 従来のプランではどう表示されますか？

二つのモデルグループに対応したプランでは、グループごとに使用率を確認し、警告のしきい値を設定できます。利用枠が一つのプランでは、サービスが提供する使用率またはリクエスト数を表示します。

<table align="center">
  <tr><th width="50%">二つのモデルグループの使用率</th><th width="50%">リングの配置と単位 · Display</th></tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/popover-weekly.png"><img src="docs/screenshots/popover-weekly.png" width="300" alt="二つのモデルグループの使用率"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/settings-display.png"><img src="docs/screenshots/settings-display.png" width="300" alt="リングの配置と単位 · Display"></a></td>
  </tr>
  <tr>
    <td valign="top">中央の円と外側のリングで <strong>Grok Models</strong> と <strong>Other Models</strong> を区別します。</td>
    <td valign="top">外側に表示するグループを切り替えたり、パーセントとドルを併記したりできます。</td>
  </tr>
</table>

<table align="center">
  <tr><th width="50%">モデルグループごとのアラート · Alerts</th><th width="50%">サブスクリプションに含まれる金額 · Usage</th></tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/settings-alerts.png"><img src="docs/screenshots/settings-alerts.png" width="340" alt="モデルグループごとのアラート · Alerts"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/settings-usage.png"><img src="docs/screenshots/settings-usage.png" width="340" alt="サブスクリプションに含まれる金額 · Usage"></a></td>
  </tr>
  <tr>
    <td valign="top">グループごとの通知と有料利用分の予算に関する通知を個別に設定できます。</td>
    <td valign="top"><strong>Included</strong> の横の金額は、サブスクリプションでカバーされた分です。追加料金は請求明細で確認してください。</td>
  </tr>
</table>

<details>
<summary>ほかの4つの表示方法を見る</summary>

<table align="center">
  <tr><th width="50%">使用率のみ</th><th width="50%">金額のみ</th></tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/popover-percent.png"><img src="docs/screenshots/popover-percent.png" width="245" alt="使用率のみ"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/popover-dollars.png"><img src="docs/screenshots/popover-dollars.png" width="245" alt="金額のみ"></a></td>
  </tr>
  <tr>
    <td valign="top">グループごとの割合を比較できます。</td>
    <td valign="top">記録された金額を確認できます。</td>
  </tr>
</table>

<table align="center">
  <tr><th width="50%">使用率と金額、推定上限</th><th width="50%">グラフをオフにした画面</th></tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/popover-estimated.png"><img src="docs/screenshots/popover-estimated.png" width="245" alt="使用率と金額、推定上限"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/popover.png"><img src="docs/screenshots/popover.png" width="245" alt="グラフをオフにした画面"></a></td>
  </tr>
  <tr>
    <td valign="top">推定上限は表示オプションです。実際の上限を保証するものではありません。</td>
    <td valign="top">7日間のグラフを非表示にして、今回の請求期間の累計使用量を確認できます。</td>
  </tr>
</table>

[推定上限のヘルプ](docs/screenshots/estimated-limits-help.png) · 推定上限はデフォルトでオフになっており、リングの塗りつぶしや警告のしきい値には影響しません。

従来の分割プランでは更新前後の増加量で判定します。2段階のしきい値は、プラン内または追加の有料利用額で0.05ドルと0.30ドル、モデルグループごとの使用率で5ポイントと15ポイントです。有料利用の上限がある場合は、その5%と15%に相当する増加も検出します。

</details>

## プライバシーとセキュリティ

ログイン情報はmacOSのキーチェーンに保存します。従来のプランでは、最近の使用履歴をこのMacに最大30件保存します。GrokMeterが使用する非公式APIは、予告なく変更されたり提供が終了したりすることがあります。

[セキュリティポリシーと脆弱性の報告](SECURITY.md) · [使用しているAPI](docs/API_REFERENCE.md)

## from Cursor to Grok

Grokの使用量を把握するアプリであることが伝わるように、CursorMeterからGrokMeterに名称を変更しました。保存済みのログイン情報、設定、使用履歴は引き継がれます。インストールスクリプトは既存の `CursorMeter.app` を移行します。手動でアップグレードした場合は、新しいアプリが動作することを確認してから以前のアプリを削除し、**Launch at login** の設定を確認してください。

## 開発とフィードバック

<details>
<summary>ソースからビルドしてテストする</summary>

Swift 6とXcodeが必要です。AppKitを使用しており、外部パッケージには依存しません。

```bash
swift test
bash Scripts/package_app.sh
```

[ローカルビルドの署名](docs/LOCAL_SIGNING.md) · [手動確認のチェックリスト](docs/test-checklist.md)

</details>

[バグの報告やアイデアの提案はIssuesへ](https://github.com/WoojinAhn/GrokMeter/issues) · 現在、プルリクエストは受け付けていません。 · [MIT](LICENSE)
