[English](README.md) · **한국어** · [简体中文](README.zh-CN.md) · [日本語](README.ja.md)

<h1 align="center"><img src="Resources/AppIcon.png" width="42" alt=""> GrokMeter</h1>

<p align="center"><strong>Mac 메뉴 막대에서 보는 Grok 사용량</strong><br>주간 사용률, 초기화 시각, 남은 크레딧을 확인하세요.</p>

<p align="center"><a href="https://github.com/WoojinAhn/GrokMeter/releases/latest"><strong>최신 버전 다운로드</strong></a> · <a href="#설치">설치 방법</a> · <a href="#사용량과-알림">사용량과 알림</a><br><sub>macOS 14 이상 · Apple Silicon 및 Intel</sub></p>

<table align="center">
  <tr><th width="50%">선불 잔액이 0일 때</th><th width="50%">선불 크레딧이 있을 때</th></tr>
  <tr>
    <td align="center"><a href="docs/screenshots/menubar-shared-single.png"><img src="docs/screenshots/menubar-shared-single.png" width="244" alt="Mac 메뉴 막대에 표시된 주간 사용률 25%"></a></td>
    <td align="center"><a href="docs/screenshots/menubar-shared-dual.png"><img src="docs/screenshots/menubar-shared-dual.png" width="255" alt="Mac 메뉴 막대 위쪽은 주간 25%, 아래쪽은 크레딧 38%"></a></td>
  </tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/popover-shared-no-purchases.png"><img src="docs/screenshots/popover-shared-no-purchases.png" width="260" alt="주간 사용률 25%와 Manage Credits 메뉴가 있는 단일 링"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/popover-shared.png"><img src="docs/screenshots/popover-shared.png" width="260" alt="주간 사용률 25%, 크레딧 소진율 38%, 잔액 12.40달러"></a></td>
  </tr>
  <tr><td valign="top">주간 사용률 <strong>25%</strong>만 표시됩니다.<br><strong>Manage Credits</strong>로 충전할 수 있습니다.</td><td valign="top">바깥 링은 주간 사용률 <strong>25%</strong>,<br>중앙 원은 크레딧 소진율 <strong>38%</strong>입니다.</td></tr>
</table>

<p align="center"><sub>개인용 주간 공유 플랜의 데모입니다. 위는 메뉴 막대, 아래는 아이콘을 눌렀을 때의 화면입니다.<br>기본은 아이콘만 표시됩니다. 숫자를 보려면 <strong>Settings → Display → Show percentages</strong>를 켜세요.</sub></p>

## 설치

터미널에서 아래 명령을 실행하세요. [설치 스크립트](Scripts/install.sh)가 Mac에 맞는 최신 버전을 받고, 체크섬이 있으면 검증한 뒤 격리를 해제해 `/Applications`에 설치합니다.

```bash
curl -fsSL https://raw.githubusercontent.com/WoojinAhn/GrokMeter/main/Scripts/install.sh | bash
```

Grok Build에 로그인한 뒤 **GrokMeter**를 실행하세요. 같은 Mac의 로그인 정보로 자동 연결됩니다. 연결되지 않으면 설치된 에디터 이름에 따라 메뉴에서 **Connect Grok Build** 또는 **Connect Cursor**를 누르세요.

<details>
<summary>ZIP으로 직접 설치하기</summary>

1. [최신 릴리스](https://github.com/WoojinAhn/GrokMeter/releases/latest)에서 Apple Silicon은 `GrokMeter-<version>.zip`, Intel은 `GrokMeter-<version>-x86_64.zip`을 받으세요.
2. 해당 ZIP의 `.sha256` 파일이 있으면 같은 폴더에 받으세요. 터미널에서 그 폴더로 이동해 `shasum -a 256 -c` 뒤에 체크섬 파일 이름을 붙여 실행합니다.
3. 기존 앱을 종료하고 압축을 푼 뒤 `GrokMeter.app`을 응용 프로그램 폴더로 옮기세요.

배포본은 ad-hoc 서명을 사용하며 Apple 공증을 받지 않았습니다. macOS가 실행을 차단하면 다운로드한 파일의 출처와 체크섬을 확인한 뒤 시스템 설정의 **개인정보 보호 및 보안**에서 실행을 허용할 수 있습니다. 업데이트 후 키체인 접근을 다시 요청할 수 있습니다.

</details>

## 사용량과 알림

### 이번 주에 얼마나 썼나요?

<table align="center">
  <tr><th width="50%">최근 사용 기록 · Usage</th><th width="50%">주간 한도 경고 · Alerts</th></tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/settings-shared-usage.png"><img src="docs/screenshots/settings-shared-usage.png" width="350" alt="최근 사용 기록 · Usage"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/settings-shared-alerts.png"><img src="docs/screenshots/settings-shared-alerts.png" width="350" alt="주간 한도 경고 · Alerts"></a></td>
  </tr>
  <tr>
    <td valign="top">모델명, 토큰 수, 구독 포함 여부를 확인하세요.<br>전체 이력은 <strong>Open Dashboard</strong>에서 엽니다.</td>
    <td valign="top">노란색은 경고 기준 <strong>80%</strong>, 빨간색은 위험 기준 <strong>90%</strong>입니다.<br>슬라이더로 두 기준을 조절할 수 있습니다.</td>
  </tr>
</table>

**Recent usage**에는 최근 30건까지 표시됩니다. **Included**는 구독에 포함된 기록입니다. 위 예시의 `≈0.677 pp`는 9.1K 토큰을 쓴 한 건이 주간 한도의 약 0.677%를 차지했다는 뜻입니다. 서비스가 보고한 주간 사용률과 같은 기간의 구독 포함 토큰 총량으로 추정합니다.

### 한 번에 많이 썼을 때 어떻게 알 수 있나요?

<table align="center">
  <tr><th width="50%">링만 표시하기</th><th width="50%">큰 사용 기록이 들어올 때</th></tr>
  <tr>
    <td align="center"><a href="docs/screenshots/menubar-shared-compact.png"><img src="docs/screenshots/menubar-shared-compact.png" width="214" alt="숫자를 끄면 바깥 링과 중앙 원만 남는 Mac 메뉴 막대"></a></td>
    <td align="center"><a href="docs/screenshots/menubar-shared-jump.png"><img src="docs/screenshots/menubar-shared-jump.png" width="255" alt="점프 효과가 켜지면 링이 로켓으로 바뀌고 25%와 38%는 유지됩니다"></a></td>
  </tr>
  <tr>
    <td valign="top" align="center">
      <p><strong>Settings → Display</strong>에서 <strong>Show percentages</strong>를 끄면 숫자가 사라집니다.</p>
      <a href="docs/screenshots/settings-shared-display.png"><img src="docs/screenshots/settings-shared-display.png" width="300" alt="표시 비율, 점프 효과와 7일 차트 설정"></a>
    </td>
    <td valign="top">
      <p><strong>Visual jump effect</strong>를 켜면 주간 공유 플랜에서 새로 들어온 구독 포함 기록을 한 건씩 확인합니다.</p>
      <p>⚡ <strong>0.08% 이상 0.10% 미만</strong><br>Normal과 Bold에서 6초간 표시합니다.</p>
      <p>🚀 <strong>0.10% 이상</strong><br>모든 강도에서 15초간 표시합니다. Bold에서는 macOS 알림을 허용하면 큰 기록마다 알림을 받습니다.</p>
      <p><strong>알림 문구 예시</strong></p>
      <blockquote><strong>High usage detected</strong><br>grok-build · 210K tokens<br>≈0.12% of your weekly allowance</blockquote>
      <p>한 번에 들어온 기록도 한 건씩 계산합니다. 가장 큰 한 건이 메뉴 막대 효과를 결정합니다.</p>
    </td>
  </tr>
</table>

<details>
<summary>건별 추정치와 실제 사용률이 다른 이유</summary>

서비스가 보고한 주간 사용률과 토큰 수로 각 기록의 비중을 추정합니다. 실제 결제액은 청구 내역에서 확인하세요. 프롬프트 하나가 여러 건으로 기록될 수 있으며, 갱신 사이에 최근 30건 밖으로 밀린 기록은 놓칠 수 있습니다. 처음 조회한 목록은 알림 없이 기준으로 삼습니다.

주간 공유 플랜의 7일 차트는 UTC 기준입니다. 최근 목록은 이 Mac의 시간대와 UTC 중에서 고를 수 있습니다. 앱을 다시 열면 최근 기록을 새로 조회합니다.

</details>

<details>
<summary>충전했더니 크레딧 소진율이 줄었어요.</summary>

첫 화면의 예시에서는 총 20달러 중 7.60달러를 사용해 12.40달러가 남았습니다. 소진율은 38%입니다. 20달러를 더 충전하면 사용액은 그대로이고 총 충전액이 40달러가 되므로 소진율은 19%가 됩니다.

잔액이 0으로 확인되면 일시적인 조회 오류가 있어도 중앙 원을 숨깁니다. 아직 잔액을 모르면 0으로 간주하지 않습니다. 총 충전액을 모르면 잔액만 표시하고 소진율은 계산하지 않습니다. 월 유료 사용량, 지출 한도, 자동 충전은 별도 항목입니다.

</details>

<details>
<summary>자동 연결이나 새로고침이 되지 않아요.</summary>

에디터 로그인 상태를 먼저 확인하세요. GrokMeter에서 직접 로그아웃했다면 다시 연결해야 합니다. 브라우저 로그인은 권장하지 않으며 향후 버전에서 작동하지 않을 수 있습니다. 현재는 **Settings → General → Enable browser login**에서 켤 수 있습니다.

**Settings → General → Refresh**에서 갱신 간격을 선택합니다. **Refresh on Grok Build activity** 또는 **Refresh on Cursor activity**를 켜면 에디터 활동을 감지한 뒤 약 1분 내에 갱신을 요청합니다. 서비스에서 기록을 집계하는 데 시간이 더 걸릴 수 있습니다. **Stale**은 마지막으로 확인한 값입니다.

</details>

## 기존 요금제에서는 어떻게 보이나요?

두 모델 그룹을 지원하는 플랜은 각각의 사용률과 경고 기준을 관리할 수 있습니다. 단일 풀 플랜에서는 제공되는 사용률이나 요청 횟수를 표시합니다.

<table align="center">
  <tr><th width="50%">두 모델 그룹의 사용률</th><th width="50%">링 배치와 단위 · Display</th></tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/popover-weekly.png"><img src="docs/screenshots/popover-weekly.png" width="300" alt="두 모델 그룹의 사용률"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/settings-display.png"><img src="docs/screenshots/settings-display.png" width="300" alt="링 배치와 단위 · Display"></a></td>
  </tr>
  <tr>
    <td valign="top">중앙 원과 바깥 링으로 <strong>Grok Models</strong>와 <strong>Other Models</strong>를 구분합니다.</td>
    <td valign="top">바깥에 둘 그룹을 바꾸거나 퍼센트와 달러를 함께 표시할 수 있습니다.</td>
  </tr>
</table>

<table align="center">
  <tr><th width="50%">모델 그룹별 경고 · Alerts</th><th width="50%">구독에 포함된 금액 · Usage</th></tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/settings-alerts.png"><img src="docs/screenshots/settings-alerts.png" width="340" alt="모델 그룹별 경고 · Alerts"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/settings-usage.png"><img src="docs/screenshots/settings-usage.png" width="340" alt="구독에 포함된 금액 · Usage"></a></td>
  </tr>
  <tr>
    <td valign="top">그룹별 알림과 유료 예산 알림을 따로 설정합니다.</td>
    <td valign="top"><strong>Included</strong> 옆 금액은 구독으로 충당한 금액입니다. 추가 요금은 청구 내역에서 확인하세요.</td>
  </tr>
</table>

<details>
<summary>표시 방식 4가지 더 보기</summary>

<table align="center">
  <tr><th width="50%">사용률만</th><th width="50%">금액만</th></tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/popover-percent.png"><img src="docs/screenshots/popover-percent.png" width="245" alt="사용률만"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/popover-dollars.png"><img src="docs/screenshots/popover-dollars.png" width="245" alt="금액만"></a></td>
  </tr>
  <tr>
    <td valign="top">그룹별 비중을 비교합니다.</td>
    <td valign="top">기록된 금액을 확인합니다.</td>
  </tr>
</table>

<table align="center">
  <tr><th width="50%">두 단위와 추정 한도</th><th width="50%">차트를 끈 화면</th></tr>
  <tr>
    <td align="center" valign="top"><a href="docs/screenshots/popover-estimated.png"><img src="docs/screenshots/popover-estimated.png" width="245" alt="두 단위와 추정 한도"></a></td>
    <td align="center" valign="top"><a href="docs/screenshots/popover.png"><img src="docs/screenshots/popover.png" width="245" alt="차트를 끈 화면"></a></td>
  </tr>
  <tr>
    <td valign="top">추정 한도는 표시 옵션이며 실제 한도를 보장하지 않습니다.</td>
    <td valign="top">7일 차트를 숨기고 이번 결제 주기의 누적 사용량을 확인합니다.</td>
  </tr>
</table>

[추정 한도 도움말](docs/screenshots/estimated-limits-help.png) · 추정 한도는 기본적으로 꺼져 있으며 링의 채움과 경고 기준에 영향을 주지 않습니다.

기존 분리 플랜에서는 갱신 전후의 증가량을 비교합니다. 두 단계의 기준은 구독 포함 사용액이나 유료 사용액이 0.05달러와 0.30달러, 모델 그룹별 사용률이 5%p와 15%p입니다. 유료 한도가 있으면 한도의 5%와 15%에 해당하는 증가량도 감지합니다.

</details>

## 개인정보와 보안

로그인 정보는 macOS 키체인에 저장합니다. 기존 플랜의 최근 사용량은 이 Mac에 최대 30건까지 저장합니다. GrokMeter가 사용하는 비공식 API는 예고 없이 바뀌거나 중단될 수 있습니다.

[보안 정책 및 제보](SECURITY.ko.md) · [사용하는 API](docs/API_REFERENCE.md)

## from Cursor to Grok

Grok 사용량을 모니터링하는 앱의 역할을 더 잘 드러내기 위해 CursorMeter에서 GrokMeter로 이름을 바꿨습니다. 저장된 로그인·설정·사용 기록은 유지됩니다. 설치 스크립트는 기존 `CursorMeter.app`을 이전합니다. 수동으로 업그레이드했다면 새 앱이 동작하는지 확인한 뒤 이전 앱을 제거하고 **Launch at login**을 확인하세요.

## 개발 및 피드백

<details>
<summary>소스에서 빌드하고 테스트하기</summary>

Swift 6과 Xcode가 필요합니다. 외부 패키지 없이 AppKit으로 동작합니다.

```bash
swift test
bash Scripts/package_app.sh
```

[로컬 빌드 서명](docs/LOCAL_SIGNING.ko.md) · [수동 검증 항목](docs/test-checklist.md)

</details>

[이슈로 버그와 아이디어 제보하기](https://github.com/WoojinAhn/GrokMeter/issues) · 현재 Pull Request는 받지 않습니다. · [MIT](LICENSE)
