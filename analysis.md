# 설계 분석 — GitHub Copilot CLI로 Azure 인프라 운영 (5시간 핸즈온 랩)

> **이 문서는 "랩을 만들기 전" 설계/분석 문서입니다.** 실제 랩 가이드(`lab-guide.md`)·스크립트·자산은
> 이 분석을 사용자가 검토·승인한 뒤 다음 단계에서 제작합니다. (작성일 2026-06-23 · Part A 데모 카탈로그 기반)
>
> 출처: `demos/copilot-azure-demo-catalog/README.md`(Part A) · GitHub Copilot CLI 공식 문서 · Microsoft Learn
> (검증 링크는 §13, 신뢰도는 §14 팩트체크 표 참조)

---

## 1. 목적과 한 줄 컨셉

**컨셉** — 고객 인프라팀이 **자기 터미널에서 `copilot`(GitHub Copilot CLI)을 띄워**, 자연어로 Azure를
조회·진단·IaC·운영 자동화·거버넌스·비용까지 직접 다뤄보고 *"이거 우리 운영에 진짜 도움 되겠다"* 를
체감하게 하는 5시간 실습.

**핵심 메시지** — *"포털을 헤매지 않고, 말로 시키면 인프라 운영이 된다. 그리고 위험한 건 항상 먼저 미리보고 승인한다."*

이 랩은 **운영(프로덕션) 테넌트에서 진행될 수 있다**는 전제로 설계합니다. 따라서 **안전·저비용·빠른 배포**가
기능보다 우선하는 1순위 제약입니다(§4).

---

## 2. 성공 기준 (끝났을 때)

참가자가 다음을 **스스로** 할 수 있고/느끼면 성공입니다.

- ✅ Copilot CLI로 **Azure Resource Graph·`az`·KQL·Bicep**을 자연어로 생성·실행해 봤다.
- ✅ **안전 습관**(격리 RG, `what-if` 미리보기, 건건 승인, plan 모드)을 몸에 익혔다.
- ✅ 본인 운영 페인 **2~3개**를 즉석에서 Copilot에 시켜 결과를 얻었다(BYOC, §7 M6).
- ✅ 설문에서 *"다음 주 업무에 바로 쓰겠다"* 가 다수.
- ✅ 랩 종료 후 **비용이 0원에 수렴**(RG 삭제 확인)하고, 프로덕션에 **아무 변경도 남기지 않았다**.

> 측정: 사전/사후 간단 설문(자신감 1~5), 모듈별 ✅확인 체크, 종료 시 잔여 리소스/비용 0 확인.

---

## 3. 대상과 사전 준비 (고객이 가져올 것)

- **대상**: 인프라/클라우드 운영 엔지니어. `az` CLI·포털 기본 경험. **예상 30명 미만, 1인 1조**(각자 자기 터미널·자기 랩 RG). 강사+조교 순회 권장.
- **고객이 준비해 올 것**:
  1. **GitHub Copilot 구독**(CLI 사용 가능 플랜) + GitHub 계정 로그인.
  2. **Azure 구독 + 권한** — **권한 모델은 옵션 B(엄격)로 확정**(§8). 즉 참가자에게는
     **구독 스코프 Reader(읽기 전용) + 랩 RG 스코프 Contributor + 랩 RG 스코프 Resource Policy Contributor**만 부여합니다.
     - 따라서 **랩 RG·역할 할당·Budget은 관리자(또는 SE)가 랩 시작 전에 사전 프로비저닝**합니다.
     - 참가자는 쓰기/삭제를 **랩 RG 안에서만** 할 수 있고(프로덕션 기술적 차단), 조회는 구독 전체로 가능합니다.
  3. **로컬 도구**: Node.js LTS, `copilot`(GitHub Copilot CLI), **Azure CLI(`az`)**, `git`, (선택)`gh`.
  4. **네트워크**: 회사 방화벽이 GitHub/Copilot 모델 엔드포인트와 Azure 관리 엔드포인트(`management.azure.com`, `login.microsoftonline.com`)를 허용.
- **강사(SE)가 준비**: 데모용 구독, **사전 점검 스크립트**, **프롬프트 치트시트**, 백업 산출물(라이브 실패 대비), 타임키핑 표.

---

## 4. 핵심 제약 분석 (가장 중요) — 제약 → 설계 원칙

사용자가 강조한 4가지 제약을 **설계 원칙**으로 번역합니다. 이 표가 랩의 모든 결정을 지배합니다.

### 4.1 보안 — "운영 테넌트에서 해도 안전"

| 위험 | 설계 원칙(이 랩의 규칙) |
|---|---|
| 실수로 프로덕션 리소스 변경/삭제 | **격리 RG 1개**(`rg-copilotlab-<이니셜>`)에 모든 작업을 한정. 프로덕션 RG에는 **읽기조차 변경 의도로 접근 금지** |
| 광범위 권한 | **최소권한**: 가능하면 랩 RG 스코프 역할만. 구독/관리그룹 스코프 변경 금지 |
| 위험한 변경 | **읽기 우선 + `what-if` 먼저**: 조회(ARG·cost·KQL)는 read-only라 위험 0. 변경은 `az deployment ... --what-if` / `az ... --dry-run`으로 미리보기 후 적용 |
| AI가 위험 명령 실행 | **Copilot CLI 승인 게이트**: 수정·실행 명령은 기본적으로 **건건 승인**(Yes / 세션허용 / No+피드백). 랩에서는 **`/allow-all` 금지**, "세션 전체 허용" 남발 금지, **plan 모드(Shift+Tab)** 권장 |
| 파괴적 명령 | `az group delete` 등은 **랩 RG 이름 명시 + 명시적 확인**으로만. 정책/리소스 락은 **랩 RG에만** |
| 비밀 노출 | 키를 코드/리포에 저장 금지. **`az login` 토큰·Managed Identity** 사용. 산출물에 구독ID·연결문자열 **커밋 금지** (`.gitignore`) |
| 실데이터 유출 | 프로덕션 데이터 **사용 안 함** — 합성/샘플 데이터만 |
| 거버넌스 영향 | 정책 실습은 **`audit` effect + 랩 RG 스코프**만(절대 구독 스코프 `deny` 아님) |

> **핵심**: Copilot CLI는 기본적으로 *"수정/실행 전 승인을 묻는다"* — 이 인간 승인 게이트가 운영 테넌트
> 안전의 1차 방어선입니다. 랩은 이 습관을 **명시적으로 가르칩니다**(공식 동작, §13).

### 4.2 저비용 — "거의 무료로 끝낸다"

- **사용(무료~초저가)**: Resource Graph(무료) · `az` 조회(무료) · Azure Policy(정의·할당·평가 무료) · Cost Management(분석 무료) · 태그(무료) · Bicep `what-if`(무료) · 작은 **Storage**·**VNet/NSG**(센트 단위) · 소량 수집 **Log Analytics**(수집량 적어 비용 미미, 31일 보존 무료).
- **회피(비쌈/느림)**: AKS · Application Gateway · API Management · VPN/ExpressRoute Gateway · SQL Managed Instance · GPU/대형 VM · 프리미엄 SKU → **전부 제외**.
- **컴퓨트가 꼭 필요하면**: B-시리즈 최소 VM 1대(시간당 수 센트)만, 그것도 **선택 모듈**로. 기본 랩은 무과금에 가까운 리소스만 배포.
- **예상 총비용**: **약 $0~3** (대부분 무료, 몇 시간만 존재). 종료 시 RG 삭제로 **0원 수렴**. (수치는 현재 기준 — §14)

### 4.3 빠른 배포 — "대기 시간 최소화"

| 분류 | 서비스/작업 | 대략 시간 | 랩 채택 |
|---|---|---|---|
| 즉시~초 | RG·태그·NSG·VNet·Storage·정책 할당·ARG/Cost 쿼리 | 초 | ✅ 다수 |
| ~1분 | Log Analytics 워크스페이스 | ~1분 | ✅ |
| 1~3분 | B-시리즈 소형 VM, Container Apps | 분 | △ 선택 |
| 수~수십 분(회피) | AKS·App Gateway·VPN GW·APIM | 5~45분 | ❌ 제외 |

랩은 **조회·생성·미리보기**가 대부분이라 사실상 대기 없음. 유일한 "배포" 모듈도 Storage+VNet 수준이라 1분 내 완료.

### 4.4 인프라팀이 좋아할 요소 — "aha 모먼트"

1. 자연어 → **Resource Graph**로 흩어진 자산을 **한 줄에** 조회(태그/위치/SKU/미준수).
2. 자연어 → **KQL**로 "왜 안 되지" **트러블슈팅**.
3. **미태깅/미사용 리소스 청소** 스크립트를 Copilot이 자동 작성(운영자 최애).
4. **Bicep 자동 생성 + `what-if`** 로 안전하게 변경 미리보기.
5. **정책 `audit`** 로 컴플라이언스 즉석 점검.
6. **비용 낭비 후보**(미사용 디스크·공용 IP·라이트사이징) 탐지.
7. **BYOC**(Bring Your Own Challenge): 마지막에 **본인 실제 운영 고민**을 시켜보는 시간 → 체감 최강.

---

## 5. GitHub Copilot CLI를 어떻게 쓰나 (도구 관점)

- 흐름: `copilot` 실행 → **폴더 신뢰** 확인 → 자연어 프롬프트 → 셸(`az`)·파일쓰기 등 **도구 사용 시 승인** → 결과 해석·반복.
- 활용 기능(공식): **Plan 모드(Shift+Tab)** 로 먼저 계획, **`@파일`** 로 컨텍스트 주입, **`!`** 로 즉석 셸, **`/diff`** 로 변경 검토, **`/mcp`** 로 Azure MCP 서버 연결(선택 심화), **ctrl+x b** 로 장기작업 백그라운드.
- 인증 전제: 터미널에서 **`az login`** 이 되어 있으면 Copilot이 그 컨텍스트로 `az`를 **도구로 호출**. (Copilot이 별도 자격증명을 갖는 게 아니라, 사용자의 az 세션을 빌려 명령을 실행 → 권한은 사용자 RBAC에 종속 = 안전 통제 지점)
- 안전 모드: **기본 승인 프롬프트 유지**. 자동화 기능은 소개하되, 랩에서는 **수동 승인**을 원칙으로.
- (선택 심화) **Azure MCP Server** 연결 시 구조화된 Azure 도구 제공 — 시간이 남는 조만 진행.

---

## 6. 범위 축소 결정 (Part A 10개 → 랩 매핑)

| Part A 항목 | 결정 | 이유(제약 기준) |
|---|---|---|
| A1 자연어 운영·진단 | ✅ **핵심** | CLI의 본질. 조회·진단은 read-only라 안전·무료·즉시 |
| A2 IaC(Bicep) | ✅ **축소 포함** | 작고 안전한 리소스 + `what-if` 우선. 빠른 배포 |
| A3 키리스 CI/CD(OIDC) | 🔧 **옵션 부록 A** | 가치 크나 GitHub repo·페더레이션 설정으로 시간↑ → **부록(시간 여유 조)** 으로 수록 |
| A4 앱 현대화 | ❌ 제외 | IDE(VS Code/VS) 도구 + 레거시 앱 필요 → CLI 중심 랩과 불일치 |
| A5 운영 자동화/청소 | ✅ **핵심** | 인프라팀 최애. 스크립트라 무료·빠름. 드라이런으로 안전 |
| A6 KQL 관측성·트러블슈팅 | ✅ **포함** | 작은 LA + 합성 로그. 진단 aha. 저비용 |
| A7 거버넌스(Policy) | ✅ **포함(안전모드)** | **빌트인 `audit` 정책을 랩 RG에 할당**(커스텀 정의는 구독 권한 필요라 제외) → 프로덕션 무영향. 무료. RG 범위 Resource Policy Contributor 필요 |
| A8 FinOps 비용 | ✅ **포함** | 읽기전용·무료. 운영자 관심 큼 |
| A9 DR/Chaos | ❌ 제외 | Chaos는 운영 테넌트 위험 + 셋업 큼. (백업 *설정 미리보기*만 선택 가능) |
| A10 AKS GitOps | ❌ 제외 | 느림·비쌈·복잡 → 저비용/빠른배포 제약 위배 |

**결과**: 핵심 5 모듈(A1·A2·A5·A6 + A7/A8) + 셋업/BYOC/정리. **소형 VM(B1s)은 M2에 포함 확정**(이후 M3 자동종료·M4 진단의 대상). **A3 키리스 CI/CD·Azure MCP 연결은 옵션 부록 A·B**로 수록(시간 여유 조). 백업 미리보기는 선택.

---

## 7. 제안 랩 구성 (5시간 = 300분)

> 모듈 사이 **휴식 2회(총 20분)** 포함. 각 모듈은 **목표 → 대표 프롬프트 예시 → Copilot이 하는 일 → ✅확인 → 안전노트** 구조로 본 빌드 예정.

| 시간 | 모듈 | 목표 | 대표 프롬프트(예시) | Azure | 비용/시간 |
|---|---|---|---|---|---|
| 0:00–0:30 (30) | **M0 셋업 & 안전 가드레일** | copilot·az·**접근 범위 확인**(랩 RG는 관리자가 사전 프로비저닝), 신뢰/승인/plan 모드 익히기, "안전 운전" 규칙 | "내 az 로그인 구독과, 내가 쓸 수 있는 리소스 그룹(랩 RG)의 권한 범위를 확인해줘. plan 모드로 오늘 할 일을 정리해줘" | (사전 생성된 RG 확인) | ~0 / 즉시 |
| 0:30–1:20 (50) | **M1 자산 가시성 (A1)** | 자연어→**Resource Graph**로 자산·태그·위치·SKU·미준수 조회 | "이 구독에서 퍼블릭 IP 가진 리소스, 태그 없는 리소스, 지역별 개수를 표로 보여줘" | Resource Graph(읽기) | 무료 / 즉시 |
| 1:20–2:05 (45) | **M2 IaC 생성+미리보기 (A2)** | Copilot이 **Bicep**(작은 VNet+Storage+**B1s VM**, 퍼블릭 비활성) 생성→`what-if`→랩 RG 배포→증분 변경. *VM은 M3 자동종료·M4 진단의 대상* | "프라이빗 설정의 스토리지·VNet과 B1s 리눅스 VM을 Bicep으로 만들고 `what-if` 본 뒤 내 랩 RG에만 배포해줘" | VNet·Storage·**B1s VM**·Bicep | 수 센트 / ~2분 |
| 2:05–2:15 (10) | 휴식 | | | | |
| 2:15–3:05 (50) | **M3 운영 자동화 (A5)** | 미태깅/미사용 탐지·태깅·정리, 야간 종료 룬북 — Copilot 작성, **드라이런** | "랩 RG에서 태그 없는 리소스를 찾아 owner 태그를 붙이는 스크립트를 만들되, 먼저 드라이런으로 대상만 보여줘" | Resource Graph·az·(Automation) | 무료 / 즉시 |
| 3:05–3:50 (45) | **M4 관측성·트러블슈팅 (A6)** | 작은 LA, 자연어→**KQL**, "왜 안 되지" 진단 시나리오 | "이 Log Analytics에서 최근 1시간 오류 로그 top10을 KQL로 뽑아줘. 이 앱이 느린 원인 후보도 찾아줘" | Log Analytics·Monitor | 미미 / ~1분 |
| 3:50–4:00 (10) | 휴식 | | | | |
| 4:00–4:35 (35) | **M5 거버넌스+비용 (A7·A8)** | 자연어→**Policy(audit, 랩 RG)** 컴플라이언스 점검 + **Cost**/ARG 낭비 탐지 | "랩 RG에 '태그 필수'를 audit로 거는 정책을 만들고 위반 리소스를 보여줘. 그리고 미사용 디스크·공용 IP 등 비용 낭비 후보를 찾아줘" | Policy·Cost Mgmt·Advisor | 무료 / 즉시 |
| 4:35–5:00 (25) | **M6 BYOC + 정리 + 회고** | **본인 실제 운영 과제 1개**를 Copilot에 시켜보기 → **teardown**(RG 삭제) → 비용 0 확인 → 치트시트 배포 | "(각자) 평소 반복하던 운영 작업을 말로 시켜보기" / "랩 RG를 안전하게 삭제하고 잔여 리소스가 없는지 확인해줘" | (자유)·RG 삭제 | ~0 |

**선택(시간 여유 조)**: A3 키리스 CI/CD 핸즈온 · Azure MCP 연결 · 백업 정책 `what-if` 미리보기.

---

## 8. 안전 가드레일 상세 설계 (사전 셋업)

**(a) 사전 점검 스크립트(강사 제공, 시작 전 각자 실행)**
- `copilot --version`, `az version`, `node -v` 확인 · `az account show`(올바른 구독) · 네트워크 reachability.

**(b) 격리 리소스 그룹 부트스트랩**
- `rg-copilotlab-<이니셜>` 생성 + 태그(`lab=copilot-cli`, `owner=<이름>`, `expiry=<날짜>`) + **Budget + 경보**(예: $5 임계).
- 모든 모듈 산출물은 이 RG에만. 강사는 칠판에 **"이 RG 밖은 만지지 않는다"** 규칙 게시.

**(c) 권한 모델 — ✅ 옵션 B(엄격) 확정**

| | 옵션 A — 간단(규율 기반) | ✅ **옵션 B — 엄격(스코프 기반) · 채택** |
|---|---|---|
| 부여 권한 | 기존 Contributor 유지 | **구독 Reader(읽기) + 랩 RG Contributor**만 |
| 안전 | 사람이 RG 한정 규율 + 승인 게이트 | 쓰기/삭제가 **기술적으로 랩 RG 밖 불가** → 가장 안전 |
| 준비 부담 | 낮음 | 관리자가 RG·역할·Budget **사전 프로비저닝** 필요 |
| 추천 | 신뢰된 소규모·시간 제약 | **운영 테넌트·감사 민감 고객(이번 선택)** |

> **✅ 확정 사유**: 운영 테넌트 안전이 1순위이므로 **옵션 B**를 채택합니다. 다만 자산 가시성(M1)·비용(M5)
> 모듈의 "aha"를 살리기 위해 **읽기는 구독 전체로 허용**합니다 — 그래서 정확한 역할 조합은:
> - **구독 스코프 `Reader`** (모든 조회 가능, 변경 불가 → 무해)
> - **랩 RG 스코프 `Contributor`** (쓰기/삭제는 이 RG에서만)
> - **랩 RG 스코프 `Resource Policy Contributor`** (M5에서 빌트인 audit 정책을 RG에 **할당**용 — `Contributor`는 `Microsoft.Authorization/*/Write` 제외라 정책을 못 검; 검증 2026-06-23)
> - (비용 화면 권한이 부족하면 **`Cost Management Reader`** 추가, KQL은 워크스페이스가 랩 RG에 있어 Contributor로 읽기 가능)
>
> **결과**: 참가자가 프로덕션을 **조회는 해도 변경·삭제는 절대 불가**. 랩 RG·역할 할당·Budget은
> 관리자/SE가 **사전 부트스트랩 스크립트**(§11 `setup/admin-bootstrap.sh`)로 미리 준비합니다.

**(d) Copilot 승인 규칙(랩 공통)**
- `/allow-all` **금지**. 변경/삭제 명령은 **건건 승인**. "세션 전체 허용"은 무해한 반복(예: 읽기)만.
- **Plan 모드** 로 큰 작업은 계획부터. **`what-if`/드라이런** 없이 변경 적용 금지.
- 파괴적 명령은 **랩 RG 이름이 명시된 경우만** 승인.

**(e) "하지 말 것" 목록(게시)**
- 프로덕션/공유 RG 대상 변경 명령 금지 · 구독·관리그룹 스코프 정책(특히 `deny`) 금지 · 비밀/구독ID 출력·커밋 금지 · 실데이터 사용 금지.

---

## 9. 비용 & 시간 추정 (현재 기준 · §14 참조)

| 모듈 | 생성 리소스 | 예상 비용 | 프로비저닝 | 정리 |
|---|---|---|---|---|
| M0 | RG·태그·Budget | 0 | 즉시 | RG 삭제 |
| M1 | (없음, 읽기) | 0 | — | — |
| M2 | Storage·VNet·**B1s VM** | 수 센트 | ~2분 | 중지/RG 삭제 |
| M3 | (스크립트, 선택 Automation) | ~0 | 즉시 | RG 삭제 |
| M4 | Log Analytics(소량) | 미미 | ~1분 | RG 삭제 |
| M5 | Policy 할당(audit) | 0 | 즉시 | 할당 해제/RG 삭제 |
| M6 | (없음) + 삭제 | 0 | — | **RG 삭제로 0원** |
| **합계** | | **약 $0~3** | 대기 거의 없음 | 종료 시 0 |

> 컴퓨트(**B1s VM**) 포함 확정 — 시간당 수 센트, 랩 종료 시 RG 삭제로 0원. 모든 수치는 리전·SKU·시점에 따라 변동 → 본 빌드 시 공식 가격 페이지 재확인.

---

## 10. 위험 & 완화

| 위험 | 완화 |
|---|---|
| 라이브 생성 결과 변동(매번 다름) | 핵심 프롬프트 **리허설** + **백업 산출물**(완성 Bicep/스크립트) 준비 |
| 역할 할당/사전 부트스트랩 실패 | 임시로 **옵션 A(규율 기반)** 폴백, 사전 점검에서 조기 발견 |
| 회사 방화벽이 GitHub/모델/Azure 차단 | 사전 **허용목록**(§3) 공유 + 점검 스크립트로 사전 확인 |
| Copilot이 위험 명령 제안 | **승인 게이트 + plan 모드 + 강사 감독** 3중 |
| 비용 초과 | **Budget 경보** + 종료 시 **RG 삭제 확인**(M6) |
| 모델/CLI 업데이트로 화면 차이 | 가이드에 **"현재 기준"** 표기 + 공식 문서 링크 |
| 인원 막힘(속도 편차, ~30명 1인1조) | **강사+조교 순회** + 모듈별 ✅확인 + 치트시트(복붙) + 강사 노트의 "자주 막힘" |

---

## 11. 본 빌드 시 만들 산출물 (다음 단계 — 승인 후)

- `lab-guide.md` / `lab-guide.en.md` — 모듈별 상세(**영/한 병행** 확정, 친절체, 💡왜/✅확인 포함).
- `setup/precheck.sh` — 참가자 사전 점검(버전·az login·접근 범위·네트워크).
- `setup/admin-bootstrap.sh` — **(관리자/SE 사전 실행)** 참가자(≤30, 1인1조)별 격리 RG 생성 + 태그 + Budget + 역할 할당(**구독 Reader + 랩 RG Contributor**, 옵션 B).
- `prompts-cheatsheet.md` — 모듈별 **복붙 프롬프트 모음**(영/한, 라이브 실패 시 대체).
- `appendix-a-cicd-oidc.md` · `appendix-b-azure-mcp.md` — 옵션 심화(시간 여유 조).
- `assets/` — 아키텍처/흐름 그림, 샘플 Bicep(VNet·Storage·B1s VM), 합성 로그/데이터.
- `instructor-notes.md` — 강사 노트(타임키핑·자주 막힘·예상 질답).
- `cleanup.sh` — 안전 teardown.

---

## 12. 확인 필요 (본 빌드 전 결정)

1. ~~**권한 모델**~~ → ✅ **확정: 옵션 B(엄격)** = 구독 Reader + 랩 RG Contributor, 관리자 사전 프로비저닝(§8).
2. ~~**컴퓨트**~~ → ✅ **확정: 소형 B1s VM 포함**(M2 배포, M3 자동종료·M4 진단 대상). 종료 시 삭제로 0원.
3. ~~**선택 심화**~~ → ✅ **확정: A3 키리스 CI/CD·Azure MCP를 옵션 부록 A·B**로 수록(시간 여유 조).
4. ~~**언어**~~ → ✅ **확정: 영/한 병행**(`lab-guide.md` + `lab-guide.en.md`, 치트시트 영/한).
5. ~~**BYOC(M6)**~~ → ✅ **확정: 본인 운영 리소스는 Reader로 조회만**(쓰기·삭제는 랩 RG에서만) — 안전.
6. ~~**인원/조**~~ → ✅ **확정: 1인 1조, 예상 30명 미만**. 강사+조교 순회.

> ✅ 모든 결정 확정 — **본 빌드 진행 가능**.

---

## 13. 참고 자료 (검증 링크)

**GitHub Copilot CLI**
- 사용법: <https://docs.github.com/en/copilot/how-tos/use-copilot-agents/use-copilot-cli>
- 개요(About): <https://docs.github.com/en/copilot/concepts/agents/about-copilot-cli>
- 설치: <https://docs.github.com/en/copilot/how-tos/set-up/install-copilot-cli>

**Azure (저비용·안전 실습의 근거)**
- Azure Resource Graph 개요: <https://learn.microsoft.com/azure/governance/resource-graph/overview>
- Bicep `what-if`(배포 전 변경 미리보기): <https://learn.microsoft.com/azure/azure-resource-manager/bicep/deploy-what-if>
- Azure Policy 개요(정의·할당·`audit`): <https://learn.microsoft.com/azure/governance/policy/overview>
- Cost Management(비용 분석): <https://learn.microsoft.com/azure/cost-management-billing/costs/overview-cost-management>
- 예산(Budgets)·경보: <https://learn.microsoft.com/azure/cost-management-billing/costs/tutorial-acm-create-budgets>
- RBAC 사용자 지정 역할: <https://learn.microsoft.com/azure/role-based-access-control/custom-roles>
- Log Analytics(KQL) 시작: <https://learn.microsoft.com/azure/azure-monitor/logs/log-analytics-overview>

> Part A 데모 카탈로그(원천): `demos/copilot-azure-demo-catalog/README.md`

---

## 14. 🔍 팩트체크 (변동성 큰 주장의 신뢰도)

| 주장 | 신뢰도 | 근거/비고 |
|---|---|---|
| Copilot CLI는 수정·실행 명령 전 **승인을 요청**(인간 게이트) | ✅ 확실 | GitHub Copilot CLI 공식 문서(approve tool use) |
| Copilot CLI **plan 모드·`@파일`·`/diff`·`/mcp`** 지원 | ✅ 확실 | CLI 내장 도움말·공식 문서 |
| **Resource Graph 조회는 무료·읽기 전용** | ✅ 확실 | Learn(ARG 개요·GA) — 쿼리는 과금 대상 아님 |
| **Azure Policy 정의/할당/평가 무료**, `audit`는 비파괴적 | ✅ 확실 | Learn(Policy 개요) |
| **Bicep `what-if`** 로 변경 사전 미리보기 가능 | ✅ 확실 | Learn(deploy what-if) |
| 서비스별 **프로비저닝 시간**(AKS/APIM 등) 대략치 | 🟡 대체로 확실 | 일반적 경험치 — SKU·리전별 상이 |
| **총비용 $0~3, VM 시간당 수 센트** | ⚠️ 확인 필요 | 리전·SKU·시점 변동 → 본 빌드 시 공식 가격 재확인 |
| GitHub Copilot **CLI 사용 가능 플랜** 범위 | ⚠️ 확인 필요 | 플랜 정책 변동 가능 → 고객 라이선스로 사전 확인 |
| **Contributor는 정책 쓰기 불가** → M5는 RG-스코프 `Resource Policy Contributor` + 빌트인 audit 할당 | ✅ 확실 | 리허설 검증 2026-06-23: Contributor notActions에 `Microsoft.Authorization/*/Write`; 빌트인 audit 정책 RG 할당 성공 |

> 가격·플랜·SLA는 **단정하지 말고 "현재 기준"** 으로 안내하고, 본 빌드 시 공식 페이지로 재확인합니다.
