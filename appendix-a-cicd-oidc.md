# 부록 A — 키리스 CI/CD (GitHub Actions + OIDC) · Appendix A

> ⏱️ 선택(시간 여유 조, ~30분) · 난이도 🔴
> **목표:** Copilot CLI가 **비밀키 없이(OIDC)** Bicep을 **내 랩 RG**에 배포하는 GitHub Actions 워크플로를 만들게 한다.

## 왜 OIDC(키리스)인가
GitHub Actions에 Azure 비밀키(클라이언트 시크릿)를 저장하면 **유출 위험**이 생깁니다.
**OIDC 페더레이션**은 워크플로가 실행될 때만 단기 토큰을 발급받아 로그인하므로 **저장된 비밀이 없습니다**.

## 사전 (관리자 도움이 필요할 수 있음)
> ⚠️ 앱 등록·페더레이션 자격증명 생성은 **Entra 권한**이 필요합니다. 운영 테넌트에서는 **강사/관리자**가
> 미리 만들어 두는 것을 권장합니다(참가자는 Reader+RG Contributor만 보유).

만들 것: ① Entra 앱 등록(서비스 주체) ② 그 앱에 **내 랩 RG 범위 Contributor** ③ GitHub 저장소에 federated credential.

## ⌨️ Copilot에게 시키기
> `이 저장소의 main.bicep 을 rg-copilotlab-<id> 에 배포하는 GitHub Actions 워크플로를 만들어줘.
> 비밀키 없이 OIDC(azure/login@v2, id-token 권한)로 인증하고, push 시 what-if, 수동 승인 후 배포하도록 해줘.
> 필요한 federated credential·역할 설정 단계도 README로 정리해줘.`

## 참고 워크플로 (`.github/workflows/deploy.yml`)
```yaml
name: deploy-bicep
on:
  workflow_dispatch:
  push: { branches: [ main ], paths: [ 'main.bicep' ] }
permissions:
  id-token: write      # OIDC 토큰 발급(키리스)
  contents: read
env:
  RG: rg-copilotlab-REPLACE_ID
jobs:
  whatif:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: azure/login@v2
        with:
          client-id: ${{ vars.AZURE_CLIENT_ID }}
          tenant-id: ${{ vars.AZURE_TENANT_ID }}
          subscription-id: ${{ vars.AZURE_SUBSCRIPTION_ID }}
      - name: What-if (preview only)
        run: az deployment group what-if -g "$RG" -f main.bicep -p adminPublicKey="${{ secrets.ADMIN_PUBLIC_KEY }}"
  deploy:
    needs: whatif
    runs-on: ubuntu-latest
    environment: lab-approval     # 환경 보호 규칙으로 수동 승인 게이트
    steps:
      - uses: actions/checkout@v4
      - uses: azure/login@v2
        with:
          client-id: ${{ vars.AZURE_CLIENT_ID }}
          tenant-id: ${{ vars.AZURE_TENANT_ID }}
          subscription-id: ${{ vars.AZURE_SUBSCRIPTION_ID }}
      - run: az deployment group create -g "$RG" -f main.bicep -p adminPublicKey="${{ secrets.ADMIN_PUBLIC_KEY }}"
```

> 💡 `AZURE_CLIENT_ID/TENANT_ID/SUBSCRIPTION_ID` 는 **비밀이 아니라 ID** 이므로 `vars` 로 둬도 됩니다.
> SSH 공개키만 `secrets.ADMIN_PUBLIC_KEY` 로 보관(민감 아님이지만 일관성 위해).

## ✅ 확인
- `workflow_dispatch` 로 수동 실행 → **what-if 잡**이 변경 미리보기를 보여주고, **승인 후 deploy** 가 랩 RG에 배포.

## 🔒 안전
- 배포 범위는 **`rg-copilotlab-<id>`** 로 고정. 앱의 역할도 **그 RG 범위 Contributor**만.

## 참고
- Azure 로그인(OIDC): <https://learn.microsoft.com/azure/developer/github/connect-from-azure-openid-connect>
- federated credential: <https://learn.microsoft.com/entra/workload-id/workload-identity-federation>
