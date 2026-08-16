#!/usr/bin/env bash
# 선택(optional) MCP 서버를 Claude Code 에 추가하는 헬퍼 스크립트.
#
# 기본 서버 8종(notion, perplexity, context7, github, sequential-thinking,
# memory, filesystem, playwright)은 저장소의 .mcp.json 에 이미 정의되어 있으므로
# 이 스크립트를 실행할 필요가 없습니다. 아래 명령은 "추가로" 붙이고 싶은 서버용입니다.
#
#   ./scripts/mcp-setup.sh list        # 추가 가능한 서버 목록
#   ./scripts/mcp-setup.sh n8n         # n8n 워크플로 MCP 추가
#   ./scripts/mcp-setup.sh chrome      # Chrome DevTools MCP 추가
#   ./scripts/mcp-setup.sh exa         # Exa 웹검색 MCP 추가
#   ./scripts/mcp-setup.sh tavily      # Tavily 웹검색 MCP 추가
#   ./scripts/mcp-setup.sh notion-token  # Notion 을 OAuth 대신 내부 통합 토큰으로 추가
#
# 스코프 기본값은 --scope project(.mcp.json 에 기록, 팀 공유)입니다.
# 개인용으로만 쓰려면 SCOPE=local 또는 SCOPE=user 를 앞에 붙이세요.
#   SCOPE=user ./scripts/mcp-setup.sh exa

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCOPE="${SCOPE:-project}"
cd "$ROOT"

[ -f .env.mcp ] && { set -a; . ./.env.mcp; set +a; }

command -v claude >/dev/null || { echo "claude CLI 를 찾을 수 없습니다. https://code.claude.com/docs 참고" >&2; exit 1; }

need_env() {
  local var="$1"
  if [ -z "${!var:-}" ]; then
    echo "환경변수 $var 가 필요합니다. .env.mcp 에 값을 채운 뒤 다시 실행하세요." >&2
    exit 1
  fi
}

case "${1:-list}" in
  list)
    cat <<'TXT'
추가 가능한 선택 MCP 서버:

  n8n           n8n 워크플로 노드/문서 조회 및 워크플로 관리 (N8N_API_URL, N8N_API_KEY 필요)
  chrome        Chrome DevTools — 실브라우저 성능/네트워크/콘솔 디버깅 (키 불필요)
  exa           Exa 웹검색 + 코드 문서 검색 (EXA_API_KEY 필요)
  tavily        Tavily 웹검색/크롤 (TAVILY_API_KEY 필요)
  notion-token  Notion 내부 통합 토큰 방식 (OAuth 가 막힌 사내망/CI 용, NOTION_TOKEN 필요)

사용: ./scripts/mcp-setup.sh <이름>
TXT
    exit 0
    ;;

  n8n)
    need_env N8N_API_URL
    need_env N8N_API_KEY
    claude mcp add n8n --scope "$SCOPE" \
      --env "N8N_API_URL=$N8N_API_URL" \
      --env "N8N_API_KEY=$N8N_API_KEY" \
      -- npx -y n8n-mcp
    ;;

  chrome)
    claude mcp add chrome-devtools --scope "$SCOPE" -- npx -y chrome-devtools-mcp@latest --headless --isolated
    ;;

  exa)
    need_env EXA_API_KEY
    claude mcp add exa --scope "$SCOPE" --transport http \
      --header "Authorization: Bearer $EXA_API_KEY" \
      https://mcp.exa.ai/mcp
    ;;

  tavily)
    need_env TAVILY_API_KEY
    claude mcp add tavily --scope "$SCOPE" --transport http \
      --header "Authorization: Bearer $TAVILY_API_KEY" \
      https://mcp.tavily.com/mcp/
    ;;

  notion-token)
    need_env NOTION_TOKEN
    claude mcp add notion-token --scope "$SCOPE" \
      --env "NOTION_TOKEN=$NOTION_TOKEN" \
      -- npx -y @notionhq/notion-mcp-server
    ;;

  *)
    echo "알 수 없는 항목: $1 (./scripts/mcp-setup.sh list 로 목록 확인)" >&2
    exit 1
    ;;
esac

echo
echo "완료. 확인: claude mcp list"
