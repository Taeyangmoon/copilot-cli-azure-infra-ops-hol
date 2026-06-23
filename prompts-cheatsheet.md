# 🧾 프롬프트 치트시트 / Prompt Cheat Sheet

> `copilot` 에 **그대로 복붙**하세요. `<id>` 는 본인 아이디로 바꾸기.
> Copy-paste straight into `copilot`. Replace `<id>` with your handle.
> (라이브에서 결과가 조금 달라도 정상입니다 / output may vary — that's normal.)

---

## M0 · 셋업 / Setup
- 🇰🇷 `내 az 로그인 구독과, 내가 쓸 수 있는 리소스 그룹(rg-copilotlab-<id>)의 권한 범위를 확인해줘. plan 모드로 오늘 할 일을 정리해줘.`
- 🇬🇧 `Check my az login subscription and my permissions on rg-copilotlab-<id>. In plan mode, outline today's plan.`
- 키 생성 / make key: `ssh-keygen -t rsa -b 4096 -f ~/.ssh/copilotlab -N ''`

## M1 · 자산 가시성 / Estate visibility (read-only)
- 🇰🇷 `이 구독에서 퍼블릭 IP를 가진 리소스를 표로 보여줘.`
- 🇰🇷 `태그가 하나도 없는 리소스를 타입·리소스그룹과 함께 찾아줘.`
- 🇰🇷 `리전별·타입별 리소스 개수를 집계해줘.`
- 🇰🇷 `퍼블릭 네트워크 접근이 켜진 스토리지 계정이 있는지 확인해줘.`
- 🇬🇧 `Show resources with a public IP as a table.` / `Find untagged resources with type and RG.`
- 🇬🇧 `Count resources by region and type.` / `Any storage account with public network access on?`

## M2 · IaC + what-if + 배포 / deploy
- 🇰🇷 `보안 기본값으로 Bicep을 만들어줘: 작은 VNet+NSG(인터넷 인바운드 차단), 스토리지(퍼블릭 비활성·공개 blob 금지·TLS1.2), Standard_B1s 리눅스 VM(퍼블릭 IP 없음·SSH 키). SSH 공개키는 @~/.ssh/copilotlab.pub. main.bicep 으로 저장.`
- 🇰🇷 `배포 전에 rg-copilotlab-<id> 기준 what-if 를 실행해 무엇이 생기는지 보여줘.`
- 🇰🇷 `좋아. 내 랩 RG에만 배포해줘.` → `스토리지에 environment=lab 태그 추가하고 what-if 차이만 보여준 뒤 적용해줘.`
- 🇬🇧 `Create secure-by-default Bicep (small VNet+NSG no inbound; storage public-disabled, no public blobs, TLS1.2; B1s Linux VM no public IP, SSH key @~/.ssh/copilotlab.pub). Save as main.bicep.`
- 🇬🇧 `Run what-if against rg-copilotlab-<id> first.` → `Deploy to my lab RG only.`

## M3 · 운영 자동화 / Automation (dry-run first)
- 🇰🇷 `내 랩 RG에서 태그 없는 리소스에 owner=<id> 태그를 붙이는 스크립트. 먼저 드라이런으로 대상만 보여주고 확인 후 적용.`
- 🇰🇷 `이 VM을 매일 19시(KST) 자동 종료로 설정해줘.`
- 🇰🇷 `어디에도 연결 안 된 공용 IP와 분리된 디스크를 찾아줘(목록만).`
- 🇬🇧 `Script to tag untagged resources owner=<id> in my lab RG — dry-run first, apply after I confirm.`
- 🇬🇧 `Set this VM to auto-shutdown at 19:00 KST.` / `Find unattached public IPs and disks (list only).`

## M4 · 관측성·KQL / Observability
- 🇰🇷 `내 랩 RG에 작은 Log Analytics 작업영역(보존 30일, 저비용)을 what-if 먼저 보고 만들어줘.`
- 🇰🇷 `방금 만든 VM의 최근 1시간 CPU 메트릭을 보여줘.`
- 🇰🇷 `"이 VM이 응답 없음" 가정으로 점검할 KQL·az 명령을 단계별로 알려주고 실행해줘.`
- 🇬🇧 `Create a small Log Analytics workspace in my lab RG (30-day, low cost). what-if first.`
- 🇬🇧 `Show last hour CPU for my VM.` / `Assume the VM is unresponsive — KQL + az steps, then run them.`

## M5 · 거버넌스(audit)+비용 / Governance + cost
- 🇰🇷 `내 랩 RG 범위에만 audit effect 빌트인 정책을 할당해줘(예: 리소스 위치가 RG 위치와 일치하는지 감사). 그다음 이 RG 컴플라이언스 상태를 조회해줘.`
- 🇰🇷 `미사용 디스크·미연결 공용 IP 등 비용 낭비 후보를 찾아줘.` / `Advisor 비용 절감 추천 요약.` / `최근 30일 비용 추세 요약.`
- 🇬🇧 `Assign a built-in audit-effect policy scoped to my lab RG (e.g. resource location matches RG location); then show the RG compliance state.`
- 🇬🇧 `Find cost-waste candidates.` / `Summarize Advisor cost tips.` / `Summarize last 30 days cost.`

## M6 · BYOC + 정리 / cleanup
- 🇰🇷 `(자유) 평소 반복하던 운영 작업 1개를 시켜보기.` / `내 랩 RG를 안전하게 삭제하고 잔여 리소스가 없는지 확인해줘.`
- 🇬🇧 `(your own) one recurring ops task.` / `Safely delete my lab RG and confirm nothing is left.`
- teardown: `./cleanup.sh --rg rg-copilotlab-<id>`

---

### ⚠️ 안전 규칙 / safety (always)
- 변경은 **`-g rg-copilotlab-<id>`** 로만 / writes only in your lab RG · `/allow-all` 금지 / no `/allow-all`
- **what-if·드라이런 먼저** / preview first · 정책은 **audit + RG 스코프** / policy = audit + RG scope only
