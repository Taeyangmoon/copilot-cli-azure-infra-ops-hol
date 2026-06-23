# 부록 B — Azure MCP 서버 연결 · Appendix B

> ⏱️ 선택(시간 여유 조, ~20분) · 난이도 🟡
> **목표:** Copilot CLI에 **Azure MCP 서버**를 붙여, Azure를 다루는 **구조화된 도구**(리소스 그룹·스토리지·모니터·쿼리 등)를
> Copilot이 직접 사용하게 한다. (자연어 → `az` 보다 더 정확·일관)

## MCP가 뭔가요
**MCP(Model Context Protocol)** 는 AI에게 "도구"를 표준 방식으로 제공하는 규약입니다.
**Azure MCP 서버**는 Azure 리소스·서비스용 도구 모음을 노출해, Copilot이 추측 대신 **정의된 도구**로 작업합니다.

## 연결 방법 (둘 중 하나)

### 방법 1 — CLI 안에서 `/mcp`
`copilot` 실행 후:
```
/mcp
```
→ 안내에 따라 Azure MCP 서버를 추가합니다. (서버 시작 명령: `npx -y @azure/mcp@latest server start`)

### 방법 2 — 설정 파일에 등록
`~/.copilot/mcp-config.json` 에 추가(이미 다른 서버가 있으면 `mcpServers` 안에 병합):
```json
{
  "mcpServers": {
    "azure": {
      "command": "npx",
      "args": ["-y", "@azure/mcp@latest", "server", "start"]
    }
  }
}
```
저장 후 `copilot` 를 **재시작**하면 인식됩니다. 인증은 터미널의 **`az login`** 컨텍스트를 사용합니다.

## ⌨️ 해보기
> - `Azure MCP 도구로 내 구독의 리소스 그룹을 나열해줘.`
> - `Azure MCP로 rg-copilotlab-<id> 의 스토리지 계정 보안 설정을 점검해줘.`
> - `Azure MCP의 모니터 도구로 KQL을 만들어 최근 활동을 조회해줘.`

- MCP 도구 사용도 **승인 게이트**가 동일하게 적용됩니다(읽기/쓰기 확인).

## ✅ 확인
- Copilot이 `az` 셸 대신 **Azure MCP 도구**를 호출해 같은 결과를 더 구조적으로 반환.

## 🔒 안전
- MCP 도구도 결국 **내 `az login` 권한**(Reader + 랩 RG Contributor)에 종속 → 운영 변경 불가 원칙 그대로.

## 참고
- Azure MCP 서버: <https://learn.microsoft.com/azure/developer/azure-mcp-server/>
- 코딩 에이전트 연결 예: <https://learn.microsoft.com/azure/developer/azure-mcp-server/how-to/github-copilot-coding-agent>
