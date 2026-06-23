# 강사 노트 (Instructor Notes) — Copilot CLI Infra Ops HOL

> 진행자(SE)용. 사전 준비 → 타임키핑 → 모듈별 운영 팁 → 예상 Q&A → 폴백.
> 설계 근거: [`analysis.md`](./analysis.md).

## 0. 사전 준비 (T-1주 ~ 당일 아침)

**T-1주**
- [ ] 참가자 명단 확보(≤30, 1인 1조), 각자 **Entra 계정(email/objectId)** 수집 → `setup/participants.csv` 작성.
- [ ] 고객에 **준비물 안내**: GitHub Copilot 라이선스·`copilot` 설치, `az`·Node.js·git, `az login` 가능 계정.
- [ ] **네트워크 허용목록** 공유: `api.github.com`, `*.githubcopilot.com`(모델), `management.azure.com`, `login.microsoftonline.com`.

**T-1일 (관리자/SE)**
- [ ] `az login` 후 **부트스트랩 실행**(옵션 B 권한 모델):
  ```bash
  cd setup
  ./admin-bootstrap.sh --subscription <SUB_ID> --location koreacentral \
      --participants participants.csv --budget 5 --alert-email <you>
  ```
  - 각 참가자: `rg-copilotlab-<id>` 생성 + 태그 + (가능시)Budget + **구독 Reader / Cost Mgmt Reader / 랩 RG Contributor / 랩 RG Resource Policy Contributor**.
- [ ] **역할 전파 시간**: 역할 할당은 보통 즉시~몇 분. 드물게 10분+ 지연 → 당일 아침 한 번 더 확인.
- [ ] **백업 산출물** 준비: `assets/bicep/main.bicep` 가 실제로 배포되는지 본인 테스트 RG에서 1회 검증.
- [ ] **리허설**: 각 모듈 대표 프롬프트를 직접 한 번씩 돌려 결과·소요시간 확인.

**당일 아침**
- [ ] 참가자에게 `./setup/precheck.sh --rg rg-copilotlab-<id>` 실행 안내 → `[FAIL]` 선제 해결.

## 1. 타임키핑 (300분)

| 시간 | 모듈 | 진행자 포인트 |
|---|---|---|
| 0:00 | M0 셋업 | 승인 3옵션·plan 모드·what-if "안전 운전" 강조. SSH 키 생성 빠짐 없이 |
| 0:30 | M1 ARG | "읽기는 안전" 체감. 빠른 조는 추가 쿼리 던져주기 |
| 1:20 | M2 IaC | **what-if → 배포** 흐름이 핵심. `-g 랩RG` 확인 습관 |
| 2:05 | ☕ | |
| 2:15 | M3 자동화 | 드라이런 먼저. auto-shutdown은 비용 절감 어필 |
| 3:05 | M4 KQL | NL→KQL aha. LA 워크스페이스 생성 대기(~1분) 동안 설명 |
| 3:50 | ☕ | |
| 4:00 | M5 거버넌스/비용 | **audit만!** deny 금지. **빌트인 정책을 RG에 할당**(커스텀 정의는 구독권한 필요라 제외), 컴플라이언스 **비동기** |
| 4:35 | M6 BYOC/정리 | BYOC가 체감 최강. **반드시 cleanup 확인** |

> 속도 편차: 1인 1조라 빠른/느린 격차가 큼 → **조교 순회** + 빠른 조엔 부록 A/B 안내.

## 2. 모듈별 자주 막힘 & 해결

| 모듈 | 자주 막힘 | 해결 |
|---|---|---|
| M0 | `copilot` 미설치/미로그인 | precheck로 사전 차단. `/login` |
| M1 | `resource-graph` 확장 설치 프롬프트 | 승인(Yes) 안내 |
| M2 | SSH 키 경로 오류 / 배포 실패 | `cat ~/.ssh/copilotlab.pub` 확인. 백업 `main.bicep` 사용 |
| M2 | 스토리지 이름 충돌(전역 유일) | Bicep은 `uniqueString` 사용 — 재생성 시 무관 |
| M4 | LA 생성 지연·권한 | 랩 RG Contributor면 OK. 메트릭은 즉시 |
| M5 | 정책 할당이 권한 오류 | `Contributor`만으론 불가(정책 쓰기 제외) → 부트스트랩의 **RG 범위 Resource Policy Contributor** 확인. **빌트인** 정책만 할당(커스텀 정의는 구독권한) |
| M5 | 컴플라이언스가 비어 보임 | 평가가 **비동기**(수 분~수십 분). `az policy state trigger-scan` 후 대기하거나 "할당 성공"까지만 확인 |
| M6 | cleanup 거부 | 정상(가드). RG명이 `rg-copilotlab-` 인지 확인 |

## 3. 예상 Q&A

- **Q. Copilot이 프로덕션을 망가뜨릴 수 있나?** → 권한이 **랩 RG 쓰기 + 구독 읽기**뿐이라 **기술적으로 불가**. 게다가 실행 전 **승인 게이트**.
- **Q. 우리 키가 Copilot/GitHub로 새나?** → 인증은 로컬 **`az login` 토큰** 사용. 키를 코드/리포에 저장하지 않음(랩 규칙).
- **Q. 비용은?** → 거의 무료(조회 위주) + B1s 몇 시간. **종료 시 RG 삭제로 0원**, Budget 경보로 모니터.
- **Q. 결과가 매번 다른데?** → AI 특성. **what-if/승인**으로 통제. 핵심은 "사람이 검토 후 적용".
- **Q. 우리 환경에 바로 도입하려면?** → 같은 패턴(격리 RG·최소권한·승인·what-if)을 사내 표준으로. 부록 A(CI/CD)·B(MCP) 참고.

## 4. 폴백 & 리스크

- **역할 할당 불가(관리자 부재)** → 임시 **옵션 A**(기존 Contributor + 규율). 단, "랩 RG에서만" 규칙을 더 강하게 게시.
- **회사 방화벽 차단** → 사전 허용목록 필수. 차단 시 모델/Resource Graph 호출 실패.
- **라이브 생성 실패** → `prompts-cheatsheet.md` + `assets/bicep/main.bicep` 백업으로 즉시 진행.
- **정책으로 배포 차단** → 운영 테넌트 기존 정책 가능. 랩 RG 예외/대체 리소스로 우회, 절대 정책 변경 금지.

## 5. 종료 체크
- [ ] 전원 `cleanup.sh` 실행 → `az group list --query "[?tags.lab=='copilot-cli-infra-ops'].name" -o tsv` **빈 결과**.
- [ ] (옵션) 부여한 역할 회수 — 운영 테넌트면 권장: 참가자별 Reader/Contributor 할당 제거.
- [ ] 설문(자신감 전/후, "다음 주 적용 1가지") 수집.
