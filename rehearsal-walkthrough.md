# 리허설 워크스루 (Instructor Rehearsal) — 실제 실행 기록

> **목적:** 본 랩(M0~M6)을 SE가 **실제 Azure 구독에 격리 RG 1개로 직접 실행**해 동작을 검증하고,
> "현장에서 무엇이 보이는지"를 강사가 미리 알도록 캡처한 기록입니다.
>
> - **실행일:** 2026-06-23 · **구독:** 본인 MCAP 구독(샌드박스, ID 비공개) · **리전:** koreacentral
> - **격리 RG:** `rg-copilotlab-rehearsal` (실행 후 삭제 완료) · **총 비용:** 수 센트(B1s 수 분) → **삭제로 $0**
> - **검증 범위:** M0·M1·M2·M3·M5 (+ `cleanup.sh`). 모두 **성공**.
> - ⚠️ 출력의 구독/리소스 ID는 `********` 로 마스킹했습니다.

---

## ✅ 결과 요약

| 단계 | 한 일 | 결과 |
|---|---|---|
| M0 | 격리 RG 생성(+태그), SSH 키 생성 | ✅ RG 생성, 키 생성 |
| M1 | Resource Graph 읽기 쿼리(퍼블릭IP·미태깅·집계) | ✅ 즉시 결과(무료, 읽기) |
| M2 | `main.bicep` `what-if` → 배포(VNet+보안스토리지+B1s VM) | ✅ **5 to create**, 배포 **31초**, VM **퍼블릭 IP 없음** |
| M3 | VM 자동 종료 19:00 설정 | ✅ `status: Enabled, time: 1900` |
| M5 | 빌트인 audit 정책을 **RG 스코프**에 할당 | ✅ 할당 생성(컴플라이언스는 비동기) |
| 정리 | `cleanup.sh --yes` | ✅ 삭제 시작(이름 가드 동작) |

---

## 🔎 가장 중요한 발견 — M5 권한 (랩 설계 수정함)

리허설 중 확인: **`Contributor` 역할은 `Microsoft.Authorization/*/Write` 가 제외**되어 있어,
랩 RG Contributor만 가진 참가자는 **정책을 만들거나 할당할 수 없습니다.**

```text
$ az role definition list -n "Contributor" --query "[0].permissions[0].notActions"
[ "Microsoft.Authorization/*/Delete", "Microsoft.Authorization/*/Write", ... ]
```

**조치(파일에 반영 완료):**
1. `setup/admin-bootstrap.sh` — 참가자에게 **랩 RG 범위 `Resource Policy Contributor`** 추가 부여(안전·RG 한정).
2. M5(가이드/치트시트) — 커스텀 정책 *정의* 생성(구독 권한 필요)은 빼고, **빌트인 audit 정책을 RG에 할당**하는 방식으로 변경. 컴플라이언스 평가가 **비동기**임을 명시.
3. `analysis.md` §8·§14에 근거/결정 반영.

> 이 발견이 리허설의 핵심 가치입니다 — 운영 테넌트에서 **그대로 했으면 M5가 막혔을** 부분을 사전에 고쳤습니다.

---

## 📋 단계별 실제 실행 (강사 참고용 "이렇게 보입니다")

> 아래 `az` 명령은 **랩에서 Copilot CLI가 자연어로부터 생성·실행하는** 명령과 동일합니다.
> (참가자는 명령을 외우지 않고 말로 시키며, Copilot이 실행 전 승인을 요청합니다.)

### M0 — 격리 RG + SSH 키
```bash
az group create -n rg-copilotlab-rehearsal -l koreacentral \
  --tags lab=copilot-cli-infra-ops owner=rehearsal expiry=2026-06-23
ssh-keygen -t rsa -b 4096 -f ~/.ssh/copilotlab -N ''
```
→ RG 생성됨, `~/.ssh/copilotlab.pub` 생성.

### M1 — 자산 가시성 (Resource Graph, 읽기·무료)
```bash
az graph query -q "Resources | where type =~ 'microsoft.network/publicipaddresses'
                  | summarize count() by location"
```
```text
Location    Count_
----------  --------
eastus2     5
```
```bash
az graph query -q "Resources | where isnull(tags) or array_length(todynamic(tostring(tags)))==0
                  | summarize untagged=count() by type | order by untagged desc"
```
→ 타입별 미태깅 개수 표 즉시 반환(구독 전체 읽기, 변경 0).

### M2 — IaC `what-if` → 배포
```bash
az deployment group what-if -g rg-copilotlab-rehearsal -f assets/bicep/main.bicep \
  -p adminPublicKey="$(cat ~/.ssh/copilotlab.pub)"
```
```text
  + Microsoft.Storage/storageAccounts/cplab********
      properties.allowBlobPublicAccess:   false
      properties.minimumTlsVersion:       "TLS1_2"
      properties.publicNetworkAccess:     "Disabled"
  ...
Resource changes: 5 to create.
```
```bash
az deployment group create -g rg-copilotlab-rehearsal -f assets/bicep/main.bicep \
  -p adminPublicKey="$(cat ~/.ssh/copilotlab.pub)"
# {"duration":"PT31.093426S","state":"Succeeded"}
az resource list -g rg-copilotlab-rehearsal -o table   # nsg, vnet, nic, vm, storage, disk
az vm list-ip-addresses -g rg-copilotlab-rehearsal      # cplab-vm publicIPs= []   ← 보안 OK
```
→ **5개 리소스 생성, 31초**. 스토리지 퍼블릭 **Disabled**, VM **퍼블릭 IP 없음**.

### M3 — 운영 자동화 (자동 종료)
```bash
az vm auto-shutdown -g rg-copilotlab-rehearsal -n cplab-vm --time 1900
# { "status": "Enabled", "time": "1900", "vm": "cplab-vm" }
```

### M5 — 거버넌스 (빌트인 audit 정책을 RG에 할당) — *수정된 흐름*
```bash
RG_ID=$(az group show -n rg-copilotlab-rehearsal --query id -o tsv)
az policy assignment create --name audit-loc-rehearsal \
  --display-name "Audit: resource location matches RG (lab)" \
  --policy 0a914e76-4921-4c19-b460-a2d36003525a --scope "$RG_ID"
# { "name":"audit-loc-rehearsal", "enforcementMode":"Default", "scope":".../rg-copilotlab-rehearsal" }
az policy state list -g rg-copilotlab-rehearsal     # (비어 있음 — 평가는 비동기)
```
→ 빌트인 audit 정책 **RG 스코프 할당 성공**. (참가자에겐 RG 범위 `Resource Policy Contributor` 필요 — 부트스트랩에 추가됨)

### 정리 — `cleanup.sh`
```bash
./cleanup.sh --rg rg-copilotlab-rehearsal --yes
# About to DELETE resource group: rg-copilotlab-rehearsal
# (lists: storage, nsg, vnet, nic, vm, disk, shutdown-computevm-cplab-vm)
# Deletion started ...
./cleanup.sh --rg rg-production-critical --yes
# REFUSED: 'rg-production-critical' does not start with 'rg-copilotlab-'.   ← 가드 동작(exit 2)
```

---

## ⏱️ 타이밍·비용 실측(참고)
- RG 생성/ARG 쿼리/정책 할당: 즉시. **VM 포함 배포: 31초.** 자동 종료 설정: 즉시.
- 리소스 존재 시간: 수 분 → **비용 수 센트**, 삭제로 **$0**.
- 현장에서는 모듈당 자연어 입력·승인·설명이 더해져 가이드의 타임박스(예: M2 45분)가 적절.

## 🧭 강사 팁
- **M2 `what-if`** 가 가장 강한 "안전" 데모 포인트 — 반드시 먼저 보여주기.
- **M5는 빌트인 할당**으로 안내(커스텀 정의 생성은 권한상 막힘). 컴플라이언스는 비동기라 "할당 성공"까지만 즉석 확인.
- 사전 `setup/admin-bootstrap.sh` 에 **Resource Policy Contributor(RG)** 가 포함됐는지 확인.
