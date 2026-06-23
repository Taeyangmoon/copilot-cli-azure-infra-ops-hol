# 핸즈온 랩 — GitHub Copilot CLI로 Azure 인프라 운영 (5시간)

> 고객 **인프라 팀**이 자기 터미널에서 `copilot`(GitHub Copilot CLI)을 띄워, **자연어로** Azure를
> 조회·배포·자동화·거버넌스·비용까지 다뤄보고 *"인프라 운영에 진짜 쓸 만하다"* 를 체감하는 실습.
>
> **운영(프로덕션) 테넌트에서도 안전**하도록 설계: 참가자는 **구독 Reader + 내 랩 RG Contributor**만 보유
> → 프로덕션을 **보긴 해도 바꿀 수는 없음**. 비용 **$0~3**, 종료 시 RG 삭제로 **0원**.

## 📁 구성 파일

| 파일 | 용도 |
|---|---|
| [`analysis.md`](./analysis.md) | **설계 분석**(제약→원칙, 범위 축소, 타임박스, 결정) — 먼저 읽기 |
| [`lab-guide.md`](./lab-guide.md) · [`lab-guide.en.md`](./lab-guide.en.md) | **랩 가이드**(M0–M6) 한국어/영어 |
| [`prompts-cheatsheet.md`](./prompts-cheatsheet.md) | 모듈별 **복붙 프롬프트**(영/한, 라이브 실패 대비) |
| [`instructor-notes.md`](./instructor-notes.md) | **강사 노트**(사전준비·타임키핑·Q&A·폴백) |
| [`rehearsal-walkthrough.md`](./rehearsal-walkthrough.md) | **리허설 실행 기록**(실구독 M0~M5 검증·캡처, M5 권한 발견) |
| [`appendix-a-cicd-oidc.md`](./appendix-a-cicd-oidc.md) · [`appendix-b-azure-mcp.md`](./appendix-b-azure-mcp.md) | 선택 심화(키리스 CI/CD · Azure MCP) |
| [`setup/admin-bootstrap.sh`](./setup/admin-bootstrap.sh) | **(관리자)** 참가자별 격리 RG·역할·Budget 사전 생성 |
| [`setup/precheck.sh`](./setup/precheck.sh) | **(참가자)** 사전 점검(읽기만) |
| [`cleanup.sh`](./cleanup.sh) | 안전 정리(랩 RG만 삭제, 이름 가드) |
| [`assets/bicep/main.bicep`](./assets/bicep/main.bicep) | M2 **백업 IaC**(VNet+보안스토리지+B1s VM, `az bicep build` 검증됨) |

## ▶️ 진행 순서

```
관리자(사전):  ./setup/admin-bootstrap.sh --subscription <SUB_ID> --participants setup/participants.csv
참가자(사전):  ./setup/precheck.sh --rg rg-copilotlab-<id>
실습(5h):     lab-guide.md  (M0 셋업 → M1 가시성 → M2 IaC → M3 자동화 → M4 KQL → M5 거버넌스/비용 → M6 BYOC/정리)
종료:         ./cleanup.sh --rg rg-copilotlab-<id>
```

## 🎯 다루는 것 (Part A 데모 카탈로그 기반)

자연어 운영·진단(A1) · IaC+what-if(A2) · 운영 자동화/정리(A5) · KQL 관측성(A6) · 거버넌스 audit(A7) · FinOps 비용(A8).
*(제외: 앱 현대화 A4·Chaos A9·AKS A10 — 운영테넌트 안전/저비용/빠른배포 제약. 부록으로 CI/CD A3·MCP.)*
원천: Part A 데모 카탈로그 (작성자 내부 문서)

## ✅ 확정된 설계 결정 (analysis.md §12)

- 권한: **옵션 B**(구독 Reader + 랩 RG Contributor + 랩 RG Resource Policy Contributor, 관리자 사전 프로비저닝)
- 컴퓨트: **B1s VM 포함**(M3 자동종료·M4 진단 대상)
- 언어: **영/한 병행** · 인원: **1인 1조, ≤30명** · 심화: **A3·MCP 부록**
- BYOC: 본인 운영 리소스는 **조회만**(쓰기는 랩 RG)

## 🔒 안전 원칙 (요약)

격리 RG에서만 쓰기 · 변경 전 **what-if/드라이런** · **건건 승인**(`/allow-all` 금지) · 정책은 **audit + RG 스코프** ·
비밀 미저장 · `cleanup.sh` 이름 가드.

> ⚠️ 가격·기능·화면은 **현재 기준**이며 변경될 수 있습니다. 한도·가격은 공식 페이지로 재확인하세요.
