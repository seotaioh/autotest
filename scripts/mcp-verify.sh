#!/usr/bin/env bash
# MCP 서버 상태 점검 스크립트
#
#   ./scripts/mcp-verify.sh
#
# stdio 서버는 실제로 프로세스를 띄워 MCP initialize 핸드셰이크를 수행하고,
# 원격(HTTP) 서버는 엔드포인트에 initialize 요청을 보내 응답 코드를 확인합니다.
# 401 은 "서버는 살아있고 인증만 필요" 라는 뜻이므로 정상으로 간주합니다.

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROBE="$(mktemp -t mcp-probe-XXXXXX.mjs)"
trap 'rm -f "$PROBE"' EXIT

[ -f "$ROOT/.env.mcp" ] && { set -a; . "$ROOT/.env.mcp"; set +a; }

pass=0; fail=0
ok()   { printf '  \033[32m✔\033[0m %s\n' "$1"; pass=$((pass+1)); }
bad()  { printf '  \033[31m✘\033[0m %s\n' "$1"; fail=$((fail+1)); }
warn() { printf '  \033[33m!\033[0m %s\n' "$1"; }

cat > "$PROBE" <<'EOF'
import { spawn } from 'node:child_process';
const [cmd, ...args] = process.argv.slice(2);
const p = spawn(cmd, args, { stdio: ['pipe', 'pipe', 'ignore'], env: process.env });
const t = setTimeout(() => { console.log('TIMEOUT'); p.kill(); process.exit(1); }, 120000);
let buf = '';
p.on('error', () => { console.log('SPAWN_ERROR'); process.exit(1); });
p.on('exit', (c) => { if (c !== null) { console.log('EXIT ' + c); process.exit(1); } });
p.stdout.on('data', (d) => {
  buf += d;
  for (const line of buf.split('\n')) {
    if (!line.trim()) continue;
    try {
      const m = JSON.parse(line);
      if (m.id === 1 && m.result) {
        console.log(`${m.result.serverInfo?.name ?? 'unknown'} ${m.result.serverInfo?.version ?? ''}`);
        clearTimeout(t); p.kill(); process.exit(0);
      }
    } catch { /* 부분 수신 라인 무시 */ }
  }
});
p.stdin.write(JSON.stringify({
  jsonrpc: '2.0', id: 1, method: 'initialize',
  params: { protocolVersion: '2025-06-18', capabilities: {}, clientInfo: { name: 'verify', version: '1' } },
}) + '\n');
EOF

echo
echo "== stdio MCP 서버 =="
probe_stdio() {
  local name="$1"; shift
  local out; out="$(node "$PROBE" "$@" 2>/dev/null)"
  if [ -n "$out" ] && [ "${out#TIMEOUT}" = "$out" ] && [ "${out#EXIT}" = "$out" ] && [ "${out#SPAWN_ERROR}" = "$out" ]; then
    ok "$name — $out"
  else
    bad "$name — 기동 실패 (${out:-무응답})"
  fi
}

probe_stdio "sequential-thinking" npx -y @modelcontextprotocol/server-sequential-thinking
probe_stdio "memory"              npx -y @modelcontextprotocol/server-memory
probe_stdio "filesystem"          npx -y @modelcontextprotocol/server-filesystem "$ROOT"
probe_stdio "playwright"          npx -y @playwright/mcp@latest --headless --isolated

if [ -n "${PERPLEXITY_API_KEY:-}" ]; then
  probe_stdio "perplexity" npx -y @perplexity-ai/mcp-server
else
  warn "perplexity — PERPLEXITY_API_KEY 미설정으로 건너뜀 (.env.mcp 참고)"
fi

echo
echo "== 원격(HTTP) MCP 서버 =="
probe_http() {
  local name="$1" url="$2"
  local code
  code="$(curl -s -o /dev/null -w '%{http_code}' -X POST "$url" \
    -H 'Content-Type: application/json' \
    -H 'Accept: application/json, text/event-stream' \
    --max-time 30 \
    -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"verify","version":"1"}}}')"
  case "$code" in
    200|202) ok  "$name — HTTP $code (인증 없이 응답)" ;;
    401|403) ok  "$name — HTTP $code (정상: OAuth/토큰 인증 필요)" ;;
    *)       bad "$name — HTTP $code" ;;
  esac
}

probe_http "notion"   "https://mcp.notion.com/mcp"
probe_http "context7" "https://mcp.context7.com/mcp"
probe_http "github"   "https://api.githubcopilot.com/mcp/"

echo
echo "성공 $pass / 실패 $fail"
echo "Claude Code 안에서의 최종 확인은 'claude mcp list' 또는 세션 중 '/mcp' 를 사용하세요."
[ "$fail" -eq 0 ]
