## Installation

This archived release note is historical. Use the [current installation guide](../README.md#installation) for supported downloads and upgrade steps.

## 설치

이 문서는 과거 릴리스 기록입니다. 지원되는 다운로드와 업그레이드 방법은 [현재 설치 안내](../README.ko.md#설치)를 확인하세요.

## ✨ What's New

### from Cursor to Grok

The app and downloads have a new name. The familiar meter and settings stay in place, and existing saved login, preferences, and usage data retain their storage identities.

### Weekly usage and prepaid credits in the same meter

Supported shared weekly plans now show the provider's reported included usage alongside purchased credits. A verified zero credit balance hides the empty credit ring and readout while **Manage Credits** stays available for topping up. Stale or unavailable balances remain distinguishable from a confirmed zero.

### See activity in proportion to the full week

Recent usage shows included activity without presenting a zero-dollar charge as its value. When complete weekly aggregates are available, estimated percentage-point contributions help put activity in context; the latest 30 entries are not treated as the week's total.

## 🐛 Fixes

- **Connect using encrypted IDE sessions.** The existing IDE connection can read encrypted tokens. If macOS authorization is needed, use **Connect Cursor IDE**; background checks remain noninteractive.
- **Keep shared-plan controls working together.** Recent activity, settings, weekly alerts, and usage-jump effects follow the supported shared usage state, including account and plan changes.
- **Keep each refresh status accurate.** An activity-history failure retains its last successful snapshot and warning independently of the weekly meter.

## ⚠️ Known Limitations

- **Shared weekly usage is source-reported; per-activity shares are estimates.** Activity tokens and reported weekly percentages are separate measurements. Estimates require complete, matching weekly aggregates and do not represent actual dollar charges. Missing or inconsistent data stays unavailable.
- **Stored identity stays compatible across the rename.** Saved data continues to use the existing storage identifiers. macOS may still request Keychain authorization after replacing an ad-hoc-signed app, and login-item registration should be checked after migration.
- **The legacy today highlight is an estimate.** It requires matching, validated usage records and may temporarily disappear while updated records are collected. It is withheld when either pool reaches 100%. Total percentages continue to refresh independently.
- **Legacy split display depends on supported personal paid-plan data.** Free, request-quota, and enterprise/team accounts retain their existing meter. Missing cost data may prevent dollar values or estimated limits from appearing.
- **Estimated limits are conditional and unofficial.** They require enough matching observations, may change or remain unavailable, and need revalidation after relevant plan or pool changes. They do not determine circle fill or alert thresholds.
- **Percent-only single-pool plans** still do not automatically switch to the on-demand usage display when their included usage is exhausted.
- **Legacy single-pool percentages can differ from the provider’s dashboard.** Where the existing meter derives usage from a monetary amount and limit, it still uses that ratio. Eligible split meters instead use the provider’s reported pool percentages.
- **Passkey / WebAuthn** remains unsupported in the deprecated browser login. Sign in to Cursor normally, then connect GrokMeter to that session.

**Full Changelog**: [v0.13.2 → v0.14.0](https://github.com/WoojinAhn/GrokMeter/compare/v0.13.2...v0.14.0)

---

## ✨ 새 기능

### from Cursor to Grok

앱과 다운로드 파일의 이름이 바뀝니다. 기존 미터와 설정 화면은 유지하며, 저장된 로그인·환경설정·사용량 데이터의 저장 식별자도 그대로 이어갑니다.

### 주간 사용량과 충전 크레딧을 한 미터에서 확인

지원되는 공유 주간 플랜에서는 제공자가 보고한 포함 사용률과 충전 크레딧을 함께 표시합니다. 잔액이 0으로 확인되면 빈 크레딧 링과 수치를 숨기지만, 충전을 위한 **Manage Credits**는 계속 표시합니다. 오래되었거나 조회하지 못한 잔액은 확인된 0과 구분합니다.

### 전체 주간 사용량 대비 활동 비중 확인

최근 사용량에서 포함 사용을 단순한 0달러 청구처럼 표시하지 않습니다. 완전한 주간 집계를 확보하면 활동별 추정 퍼센트포인트를 표시해 사용 비중을 가늠하도록 돕습니다. 최근 30건을 한 주의 전체 합계로 계산하지 않습니다.

## 🐛 수정

- **암호화된 IDE 세션으로 연결합니다.** 기존 IDE 연결 방식에서 암호화된 토큰도 읽습니다. macOS 권한이 필요하면 **Connect Cursor IDE**를 선택하면 되며, 백그라운드 확인은 승인 창을 띄우지 않습니다.
- **공유 플랜의 기존 기능을 함께 유지합니다.** 최근 활동·설정·주간 알림·사용량 점프 효과가 지원되는 공유 사용량 상태와 계정·플랜 변경에 맞춰 동작합니다.
- **갱신 상태를 구분해서 표시합니다.** 활동 이력 조회 실패는 마지막 정상 스냅샷과 경고를 유지하며, 주간 미터 갱신과 별도로 표시됩니다.

## ⚠️ 알려진 한계

- **공유 주간 사용률은 원본 보고값이며, 활동별 비중은 추정치입니다.** 활동 토큰과 보고된 주간 사용률은 서로 다른 측정값입니다. 추정에는 완전하고 서로 일치하는 주간 집계가 필요하며, 실제 달러 청구액을 뜻하지 않습니다. 데이터가 없거나 일치하지 않으면 값을 표시하지 않습니다.
- **이름 변경 후에도 기존 저장 식별자를 유지합니다.** 저장 데이터는 계속 기존 저장 식별자를 사용합니다. ad-hoc 서명 앱을 교체하면 macOS가 Keychain 승인을 다시 요청할 수 있으며, 이전 후 로그인 항목도 확인해야 합니다.
- **기존 플랜의 오늘 강조 구간은 추정치입니다.** 서로 대응하고 검증된 요청 기록이 필요하며, 새 기록을 수집하는 동안 잠시 표시되지 않을 수 있습니다. 어느 한 계열이라도 100%에 도달하면 강조를 표시하지 않습니다. 전체 사용률은 별도로 계속 갱신됩니다.
- **기존 플랜의 두 풀 표시는 지원되는 개인 유료 플랜 데이터가 필요합니다.** 무료·요청 할당량·기업/팀 계정은 기존 미터를 유지합니다. 비용 데이터가 없으면 달러 금액이나 추정 한도가 표시되지 않을 수 있습니다.
- **추정 한도는 조건부 비공식 수치입니다.** 서로 대응하는 관측값이 충분히 필요하며, 값이 바뀌거나 제공되지 않을 수 있습니다. 관련 플랜이나 풀 조건이 바뀌면 재검증이 필요합니다. 원의 채움 비율이나 알림 기준에는 사용하지 않습니다.
- **퍼센트 전용 단일 풀 플랜**에서는 기본 제공량을 소진해도 온디맨드 사용량 표시로 자동 전환되지 않습니다.
- **기존 단일 풀 사용률은 제공자의 대시보드와 다를 수 있습니다.** 금액과 한도로 사용률을 계산하는 기존 미터는 해당 비율을 유지합니다. 지원되는 분리 미터는 제공자가 보고한 계열별 사용률을 사용합니다.
- **Passkey / WebAuthn**은 사용 중단 예정인 브라우저 로그인에서 여전히 지원되지 않습니다. Cursor에 정상적으로 로그인한 뒤 GrokMeter를 해당 세션에 연결해 주세요.

**전체 변경 내역**: [v0.13.2 → v0.14.0](https://github.com/WoojinAhn/GrokMeter/compare/v0.13.2...v0.14.0)
