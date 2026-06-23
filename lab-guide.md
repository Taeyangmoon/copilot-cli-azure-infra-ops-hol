# 핸즈온 랩 — GitHub Copilot CLI로 Azure 인프라 운영하기 (5시간)

> **한 줄 요약:** 내 터미널에서 `copilot`(GitHub Copilot CLI)을 띄워, **자연어로** Azure를 조회·배포·자동화·
> 거버넌스·비용까지 다뤄보고 *"인프라 운영에 진짜 쓸 만하다"* 를 직접 체감하는 실습입니다.
>
> 🌐 English version: [`lab-guide.en.md`](./lab-guide.en.md) · 🧾 복붙 프롬프트: [`prompts-cheatsheet.md`](./prompts-cheatsheet.md)

---

## 랩 정보

- **학습 목표:** 이 랩을 마치면 수강생은
  ① Copilot CLI로 **Azure Resource Graph·`az`·Bicep·KQL·Policy·비용**을 자연어로 생성·실행하고,
  ② **안전 습관**(격리 RG·`what-if` 미리보기·건건 승인·plan 모드)을 지키며,
  ③ 본인 운영 업무를 즉석에서 Copilot에 시켜 **반복 작업을 줄이는 법**을 체득한다.
- **대상 수준:** 중급 (Azure 포털·`az` CLI 기본 경험)
- **예상 소요 시간:** **5시간**(휴식 2회 포함) · **1인 1조**
- **사용 Azure 서비스:** Resource Graph · Bicep/ARM · Virtual Network/NSG · Storage · 소형 VM(B1s) · Log Analytics(KQL) · Azure Policy · Cost Management
- **비용:** **약 $0~3** (대부분 무료 조회, 컴퓨트는 B1s 몇 시간). **종료 시 리소스 그룹 삭제로 0원**.

> 🔐 **이 랩은 고객의 운영(프로덕션) 테넌트에서도 안전하게 진행되도록 설계되었습니다.**
> 참가자 권한은 **구독 Reader(조회만) + 내 랩 RG Contributor(쓰기는 내 RG에서만)** 로 제한됩니다(관리자 사전 설정).
> 즉 **프로덕션을 보긴 해도 바꾸거나 지울 수는 없습니다.**

---

## 🧭 큰 그림

```
  [ 내 터미널 ]                         [ Azure 구독 (운영 테넌트) ]
   $ copilot  ──자연어──▶  GitHub Copilot CLI
        │                     │  (내 az 로그인으로 az 명령을 "도구"로 실행)
        │                     ├─▶ 조회(읽기전용)  : Resource Graph · 비용 · 로그   ← 구독 전체 OK
        │                     └─▶ 변경(쓰기/삭제) : Bicep 배포 · 태그 · 정책       ← 내 랩 RG에서만
        ▼
   변경 전 항상:  ① plan 모드로 계획   ② what-if/드라이런으로 미리보기   ③ 건건 승인
```

---

## 🚦 안전 운전 규칙 (랩 내내 지킬 5가지)

1. **내 랩 RG(`rg-copilotlab-<내아이디>`)에서만** 만들고 바꾼다. 그 밖은 **조회만**.
2. 바꾸기 전에 **`what-if` 또는 드라이런**으로 먼저 본다. (배포·삭제·정책 모두)
3. Copilot이 명령 실행을 물으면 **읽기 좋은지 보고 건건 승인**한다. **`/allow-all` 사용 금지.**
4. 큰 작업은 **plan 모드(Shift+Tab)** 로 계획부터 세운다.
5. **비밀(키·구독ID·연결문자열)을 출력·저장하지 않는다.** 실데이터 대신 샘플만.

> 💡 **왜 이렇게까지 하나요?** Copilot CLI는 똑똑하지만, 운영 환경에서는 *"실행 전에 사람이 본다"* 가
> 가장 중요한 안전장치입니다. Copilot은 기본적으로 **수정·실행 명령을 하기 전에 승인을 요청**하므로,
> 이 승인 순간이 여러분의 통제권입니다.

---

## 사전 준비 (시작 전 확인)

- [ ] **GitHub Copilot 구독** + GitHub 로그인, 터미널에 `copilot` 설치
- [ ] **Azure CLI(`az`)** 설치 + `az login` 완료 (올바른 구독 선택)
- [ ] **Node.js LTS**, `git`, `ssh-keygen` 사용 가능
- [ ] 내 **랩 RG `rg-copilotlab-<아이디>`** 가 보임(관리자가 미리 생성)
- [ ] 사전 점검 통과:
  ```bash
  ./setup/precheck.sh --rg rg-copilotlab-<아이디>
  ```
  모든 항목이 `[ OK ]` 또는 `[WARN]` 이면 시작 가능. `[FAIL]` 은 강사에게.

---

# 실습 단계 (총 300분)

| 모듈 | 시간 | 내용 |
|---|---|---|
| **M0** | 0:00–0:30 | 셋업 & 안전 운전 익히기 |
| **M1** | 0:30–1:20 | 자산 가시성 — Resource Graph(읽기) |
| **M2** | 1:20–2:05 | IaC 생성 + `what-if` + 배포 |
| ☕ | 2:05–2:15 | 휴식 |
| **M3** | 2:15–3:05 | 운영 자동화 — 태깅·정리·자동종료 |
| **M4** | 3:05–3:50 | 관측성 & 트러블슈팅 — KQL |
| ☕ | 3:50–4:00 | 휴식 |
| **M5** | 4:00–4:35 | 거버넌스(audit) + 비용 |
| **M6** | 4:35–5:00 | BYOC + 정리 + 회고 |

> 각 모듈은 **🎯목표 → ⌨️해보기(프롬프트) → 💡왜 → ✅확인 → 🔒안전** 순서입니다.
> ⌨️ 프롬프트는 **그대로 `copilot`에 입력**하세요(똑같이 안 나와도 정상 — AI라 매번 조금 다릅니다).

---

## 모듈 0 — 셋업 & 안전 운전 (30분)

**🎯 목표:** Copilot CLI를 띄우고, 내 권한 범위를 확인하고, 승인·plan 모드·what-if 습관을 익힌다.

1. **VM용 SSH 키 만들기**(M2에서 사용):
   ```bash
   ssh-keygen -t rsa -b 4096 -f ~/.ssh/copilotlab -N ''
   cat ~/.ssh/copilotlab.pub   # 이 공개키를 M2에서 사용
   ```
2. **작업 폴더에서 Copilot 시작**:
   ```bash
   mkdir -p ~/copilotlab && cd ~/copilotlab
   copilot
   ```
   - 폴더를 신뢰하겠냐고 물으면 **`1. Yes, proceed`** 선택(이 폴더만 신뢰).
   - 로그인 안 됐으면 `/login` 입력 후 안내 따라가기.
3. **첫 프롬프트 — 내 권한 범위 확인**(읽기만, 안전):
   > `내 az 로그인 구독과, 내가 쓸 수 있는 리소스 그룹(rg-copilotlab-<내아이디>)의 권한 범위를 확인해줘. plan 모드로 오늘 우리가 할 일을 정리해줘.`
   - Copilot이 `az account show`, `az group show ...` 같은 명령을 실행하려 하면 **내용을 보고 승인(Yes)**.
4. **plan 모드 체험**: `Shift+Tab` 을 눌러 plan 모드로 전환 → 큰 작업을 시키면 **먼저 계획**을 보여줍니다.

> 💡 **승인 옵션 3가지**
> - `1. Yes` — 이번 한 번만 허용 (가장 안전, 기본 권장)
> - `2. Yes, and approve … for the session` — 같은 도구를 세션 내내 허용 (읽기처럼 무해한 것만)
> - `3. No, …` — 거절하고 **다르게 하라고 피드백** (예: "삭제 말고 목록만 보여줘")

> 💡 **`@파일`·`/diff` 도 알아두기**: `@~/.ssh/copilotlab.pub` 처럼 파일을 프롬프트에 넣을 수 있고,
> `/diff` 로 Copilot이 만든 파일 변경을 검토할 수 있습니다.

✅ **확인:** Copilot이 **내 구독 이름**과 **내 랩 RG**를 정확히 보여주고, 오늘 할 일 계획을 제시하면 성공.

🔒 **안전:** 여기서 실행된 건 전부 **읽기 명령**입니다. 아무것도 바뀌지 않았습니다.

---

## 모듈 1 — 자산 가시성: Resource Graph (50분)

**🎯 목표:** 자연어로 **Azure Resource Graph(ARG)** 를 돌려, 흩어진 자산을 한눈에 본다. (읽기전용·무료·즉시)

⌨️ **해보기** — 하나씩 입력해 보세요:
> - `이 구독에서 퍼블릭 IP를 가진 리소스를 표로 보여줘.`
> - `태그가 하나도 없는 리소스를 찾아줘. 타입과 리소스 그룹도 같이.`
> - `리전별 / 리소스 타입별 개수를 집계해서 표로 보여줘.`
> - `공개 접근(public network access)이 켜진 스토리지 계정이 있는지 확인해줘.`

- Copilot은 `az graph query -q "..."`(Resource Graph 쿼리)를 만들어 실행합니다.
- 처음엔 `resource-graph` 확장 설치를 물을 수 있어요 — **승인(Yes)**.

> 💡 **왜 ARG인가요?** Resource Graph는 **구독·여러 RG에 걸친 모든 리소스를 한 번에, 매우 빠르게** 조회하는
> 읽기 전용 엔진입니다. **과금되지 않고**, 운영 현황(보안 노출·태그 누락·자산 분포) 파악에 최적입니다.

> 💡 **응용:** "위 쿼리를 KQL 파일로 저장해줘"라고 하면 재사용 가능한 `.kusto`로 떨궈 줍니다.

✅ **확인:** 적어도 3개의 서로 다른 질문에 대해 **표 형태 결과**를 얻었다.

🔒 **안전:** 전부 조회입니다. 구독 전체를 **보긴** 했지만 **아무것도 바꾸지 않았습니다**.

---

## 모듈 2 — IaC 생성 + `what-if` + 배포 (45분)

**🎯 목표:** Copilot이 **Bicep**(VNet + 보안 스토리지 + 소형 VM)을 만들고, **배포 전 미리보기(`what-if`)** 후 **내 랩 RG에만** 배포한다.

⌨️ **해보기:**
> `보안 기본값으로 인프라를 Bicep으로 만들어줘:
> ① 작은 VNet과 NSG(인터넷 인바운드 차단),
> ② 스토리지 계정(퍼블릭 네트워크 비활성, 공개 blob 금지, TLS1.2),
> ③ Standard_B1s 리눅스 VM(퍼블릭 IP 없음, SSH 키 인증).
> 내 SSH 공개키는 @~/.ssh/copilotlab.pub 를 써줘. 파일은 main.bicep 으로 저장해줘.`

1. Copilot이 `main.bicep`을 생성합니다. `/diff` 로 내용을 검토하세요.
2. **배포 전 미리보기**:
   > `배포하기 전에 rg-copilotlab-<내아이디> 기준으로 what-if 를 실행해서 무엇이 새로 생기는지 보여줘.`
   - Copilot이 `az deployment group what-if -g rg-copilotlab-<id> -f main.bicep ...` 실행 → **변경 미리보기**.
3. **배포**(미리보기가 맞으면):
   > `좋아. 이제 내 랩 RG에만 배포해줘.`
   - `az deployment group create -g rg-copilotlab-<id> ...` → **승인(Yes)**.
4. **증분 변경** 체험:
   > `스토리지에 environment=lab 태그를 추가하고, 다시 what-if 로 차이만 보여준 뒤 적용해줘.`

> 💡 **`what-if` 가 핵심입니다.** 실제로 바꾸기 전에 **무엇이 생성/수정/삭제되는지** 미리 보여줍니다.
> 운영 환경에서 "일단 배포하고 기도"하는 대신, **항상 미리보고** 적용하는 습관을 만드세요.

> 💡 **왜 Bicep?** 선언형(원하는 상태를 기술)이라 **반복 배포해도 같은 결과**가 나오고, 코드로 리뷰·버전관리가 됩니다.
> Copilot이 초안을 만들어 주니 문법을 외울 필요가 없습니다.

✅ **확인:** `az resource list -g rg-copilotlab-<id> -o table` 에 **VNet·스토리지·VM**이 보이면 성공.
백업 참고용 완성본: [`assets/bicep/main.bicep`](./assets/bicep/main.bicep).

🔒 **안전:** 모든 배포에 **`-g rg-copilotlab-<id>`** 가 들어갔는지 확인하세요. 스토리지는 **퍼블릭 비활성**,
VM은 **퍼블릭 IP 없음**으로 만들어집니다(보안 기본값).

---

## ☕ 휴식 (10분)

---

## 모듈 3 — 운영 자동화: 태깅·정리·자동 종료 (50분)

**🎯 목표:** 반복 운영 작업을 Copilot이 **스크립트로** 만들게 한다. 위험한 건 **드라이런 먼저**.

⌨️ **해보기:**
> - `내 랩 RG에서 태그가 없는 리소스를 찾아 owner=<내아이디> 태그를 붙이는 스크립트를 만들어줘. 단, 먼저 드라이런으로 '대상 목록만' 보여주고, 내가 확인하면 적용해줘.`
> - `이 VM이 매일 밤 19시(KST)에 자동으로 꺼지도록 설정해줘. (비용 절감용)`
> - `이 구독에서 어디에도 연결되지 않은 공용 IP와 분리된(unattached) 디스크를 찾아줘. (지우진 말고 목록만)`

- 1번: Copilot이 `az resource list/tag` 스크립트를 만들고 **먼저 드라이런** → 승인 후 적용.
- 2번: `az vm auto-shutdown -g rg-copilotlab-<id> -n <vm> --time 1900` 류 → **승인**.
- 3번: ARG/`az` **조회만**(구독 전체, 읽기) — 운영에서 흔한 "낭비 찾기".

> 💡 **드라이런(dry-run)이 왜 중요한가요?** 태깅·정리 같은 대량 작업은 **대상이 맞는지 먼저 확인**하는 게 안전합니다.
> "목록만 보여줘 → 확인 → 적용" 패턴을 Copilot에게 시키는 습관을 들이세요.

> 💡 **운영자 체감 포인트:** 평소 손으로 하던 "태그 정리 / 야간 종료 / 미사용 자원 찾기"가 **말 한마디**로 끝납니다.

✅ **확인:** 태그가 실제로 붙었고(`az resource list ... --query "[].tags"`), VM 자동 종료 일정이 잡혔다.

🔒 **안전:** 쓰기 작업(태깅·자동종료)은 **내 랩 RG/내 VM**에만. 3번 "낭비 찾기"는 구독 전체지만 **조회만**입니다.

---

## 모듈 4 — 관측성 & 트러블슈팅: KQL (45분)

**🎯 목표:** 작은 **Log Analytics** 작업영역을 만들고, 자연어를 **KQL**로 바꿔 진단하는 흐름을 익힌다.

⌨️ **해보기:**
> - `내 랩 RG에 작은 Log Analytics 작업영역을 만들어줘(보존 30일, 저비용). what-if 먼저.`
> - `방금 만든 VM의 최근 1시간 CPU 사용률을 메트릭으로 보여줘.`
> - `"이 VM이 응답이 없다"는 상황을 가정하고, 무엇을 확인해야 하는지 KQL과 az 명령으로 단계별로 알려주고 실행해줘.`
> - `이 구독의 최근 배포·리소스 변경 활동을 시간순으로 보여주는 KQL을 작성해줘.`

- Copilot이 `az monitor log-analytics workspace create ...`(승인), `az monitor metrics list ...`,
  그리고 **KQL 쿼리**를 만들어 설명·실행합니다.

> 💡 **왜 KQL을 Copilot에게?** KQL은 강력하지만 익히는 데 시간이 걸립니다. 자연어로 시키면 **쿼리 초안 + 설명**을
> 즉시 얻어, 장애 상황에서 **원인 후보를 빠르게** 좁힐 수 있습니다(MTTR 단축).

> 💡 **응용:** "이 쿼리를 경보(alert)로 만들려면?" 이라고 물으면 경보 규칙 만드는 법까지 안내합니다.

✅ **확인:** Log Analytics 작업영역이 생겼고, VM 메트릭 값과 **동작하는 KQL 결과**를 1개 이상 얻었다.

🔒 **안전:** 작업영역은 **내 랩 RG**에. 메트릭/활동 로그 조회는 **읽기**입니다.

---

## ☕ 휴식 (10분)

---

## 모듈 5 — 거버넌스(audit) + 비용 (35분)

**🎯 목표:** **비파괴적**인 거버넌스(정책 `audit`)와 **비용 가시성**을 Copilot으로 실습한다.

⌨️ **해보기 — 거버넌스 (빌트인 audit 정책을 내 RG에 할당):**
> `내 랩 RG 범위에만 audit(감사) effect의 빌트인 정책을 할당해줘 — 예: '리소스 위치가 리소스 그룹 위치와 일치하는지 감사'. 그다음 이 RG의 컴플라이언스 상태를 조회해줘.`

- Copilot이 `az policy assignment create --scope <랩 RG> --policy <빌트인 audit 정책>` 실행 → **막지 않고 위반/준수만 표시**.
- 컴플라이언스 평가는 **비동기**라 결과가 바로 안 보일 수 있어요(`az policy state list -g <랩 RG>`로 조회).

> 💡 **왜 '빌트인 할당'인가요?** 커스텀 정책 **정의 생성**은 구독 범위 권한이 필요한데, 운영 테넌트 보호를 위해
> 참가자에겐 그 권한이 없습니다(`Contributor`는 `Microsoft.Authorization/*/Write` 제외). 그래서 관리자가 미리
> **랩 RG 범위 `Resource Policy Contributor`** 만 부여하고, 이 랩에서는 **빌트인 정책을 RG에 할당**하는 안전한 방식으로 실습합니다.
> Copilot에게 *"owner 태그 필수 audit 정책의 JSON을 만들어줘"* 라고 하면 정의 **초안 작성**까지는 체험해 볼 수 있어요(적용은 안 함).

⌨️ **해보기 — 비용:**
> - `이 구독에서 미사용 디스크·미연결 공용 IP 등 '비용 낭비 후보'를 찾아줘.`
> - `Azure Advisor의 비용 절감 추천을 요약해줘.`
> - `최근 30일 비용 추세를 간단히 요약해줘.`

> 💡 **왜 `audit` 인가요?** 운영 테넌트에서 정책은 위험할 수 있습니다(`deny`는 실제로 생성을 막음).
> `audit`는 **아무것도 막지 않고** "이건 규칙에 안 맞아요"만 알려주므로, **안전하게 컴플라이언스를 점검**할 수 있습니다.
> 그래서 이 랩의 정책은 **항상 `audit` + 내 랩 RG 스코프**입니다(구독/관리그룹 X).

✅ **확인:** 정책 **할당**이 생성됐고(`az policy assignment list -g rg-copilotlab-<id>`), 컴플라이언스 조회가 동작하며(결과는 비동기), **비용 낭비 후보 목록**을 얻었다.

🔒 **안전:** 정책은 **`audit`(막지 않음) + 랩 RG 스코프**만. 정책 권한도 **랩 RG 범위 `Resource Policy Contributor`** 로 한정 — 구독/관리그룹엔 영향 없음.

---

## 모듈 6 — BYOC + 정리 + 회고 (25분)

**🎯 목표:** **본인 실제 운영 고민**을 Copilot에 시켜보고, 깔끔히 정리한 뒤 배운 것을 나눈다.

1. **BYOC (Bring Your Own Challenge)** — 각자 평소 반복하던 운영 작업 **1개**를 골라 Copilot에 시켜보세요. 예:
   > - `우리 구독에서 30일 넘게 안 쓴 것 같은 리소스를 추정해서 리포트로 만들어줘.`
   > - `모든 스토리지 계정의 보안 설정(퍼블릭 접근·TLS)을 점검하는 표를 만들어줘.`
   > - `자주 쓰는 운영 점검들을 모아 재사용 가능한 셸 스크립트로 정리해줘.`
   - 권한상 **조회·스크립트 생성**까지는 구독 전체로 가능하고, **쓰기는 내 랩 RG**에서만 됩니다(그래서 안전).
2. **정리(teardown)** — 비용을 0으로:
   ```bash
   ./cleanup.sh --rg rg-copilotlab-<내아이디>
   ```
   또는 Copilot에게: `내 랩 RG를 안전하게 삭제하고, 잔여 리소스가 없는지 확인해줘.`
3. **회고** — 가장 인상적이었던 1가지, 다음 주 업무에 바로 쓸 1가지를 나눕니다. 치트시트([`prompts-cheatsheet.md`](./prompts-cheatsheet.md))를 챙기세요.

✅ **확인:** `az group show -n rg-copilotlab-<내아이디>` 가 **"없음" 오류**를 내면(삭제 완료) 성공 → **비용 0**.

🔒 **안전:** `cleanup.sh`는 이름이 `rg-copilotlab-` 로 시작하지 않으면 **삭제를 거부**합니다(프로덕션 보호).

---

## 🧩 선택 부록 (시간이 남는 조)

- **부록 A — 키리스 CI/CD (GitHub Actions + OIDC):** [`appendix-a-cicd-oidc.md`](./appendix-a-cicd-oidc.md)
  Copilot이 비밀키 없이(OIDC) Bicep을 배포하는 GitHub Actions 워크플로를 만들어 줍니다.
- **부록 B — Azure MCP 연결:** [`appendix-b-azure-mcp.md`](./appendix-b-azure-mcp.md)
  Copilot CLI에 **Azure MCP 서버**를 붙여 구조화된 Azure 도구로 더 똑똑하게.

---

## 🆘 자주 막히는 곳 (빠른 해결)

| 증상 | 해결 |
|---|---|
| `copilot` 명령이 없음 | GitHub Copilot CLI 설치 + `/login` |
| `az` 명령이 권한 오류 | `az login` / `az account set --subscription <id>` 확인 |
| 내 랩 RG가 안 보임 | 관리자에게 부트스트랩 요청(역할 전파에 몇 분 걸릴 수 있음) |
| 배포가 정책에 막힘(`deny`) | 운영 테넌트 정책일 수 있음 — 강사에게. 랩 RG 외 변경 금지 |
| Copilot이 엉뚱한 명령 제안 | **거절(No)** 후 "다르게: …"로 피드백. plan 모드로 다시 |
| VM 배포 실패(SSH 키) | `~/.ssh/copilotlab.pub` 경로/내용 확인(M0 1단계) |

---

## 📚 참고 자료

- GitHub Copilot CLI 사용법 — <https://docs.github.com/en/copilot/how-tos/use-copilot-agents/use-copilot-cli>
- Azure Resource Graph — <https://learn.microsoft.com/azure/governance/resource-graph/overview>
- Bicep `what-if` — <https://learn.microsoft.com/azure/azure-resource-manager/bicep/deploy-what-if>
- Azure Policy(개요·effect) — <https://learn.microsoft.com/azure/governance/policy/overview>
- Cost Management — <https://learn.microsoft.com/azure/cost-management-billing/costs/overview-cost-management>
- Log Analytics(KQL) — <https://learn.microsoft.com/azure/azure-monitor/logs/log-analytics-overview>

> ⚠️ 가격·기능·화면은 **현재 기준**이며 바뀔 수 있습니다. 한도·가격은 공식 페이지로 재확인하세요.

---

## 🧹 정리 체크 (랩 종료 전 필수)

- [ ] `./cleanup.sh --rg rg-copilotlab-<내아이디>` 실행
- [ ] `az group show -n rg-copilotlab-<내아이디>` 가 오류(=삭제됨) 확인
- [ ] (강사) 모든 참가자 RG 삭제 확인: `az group list --query "[?tags.lab=='copilot-cli-infra-ops'].name" -o tsv`
