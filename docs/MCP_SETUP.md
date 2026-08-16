# MCP 설정 가이드

이 저장소는 Claude Code 용 MCP(Model Context Protocol) 서버 8종을 프로젝트 스코프로 미리 구성해 두었습니다.
저장소를 클론하면 `.mcp.json` 이 함께 따라오므로, **API 키 1개만 채우면** 바로 사용할 수 있습니다.

---

## 1. 빠른 시작 (3단계)

```bash
# 1) 환경변수 파일 준비
cp .env.mcp.example .env.mcp
#    편집기로 .env.mcp 를 열어 PERPLEXITY_API_KEY 를 채웁니다.

# 2) 환경변수를 로드한 상태로 Claude Code 실행
set -a && source .env.mcp && set +a
claude

# 3) 최초 실행 시 "이 프로젝트의 .mcp.json 서버를 사용할까요?" 프롬프트에 Yes
#    그다음 세션 안에서 /mcp 를 입력해 notion, github 를 OAuth 로그인
```

상태 점검은 언제든 아래 명령으로 가능합니다.

```bash
./scripts/mcp-verify.sh     # 각 서버를 실제로 기동/호출해 확인
claude mcp list             # Claude Code 가 인식한 목록과 연결 상태
```

---

## 2. 구성된 서버 8종

| 서버 | 방식 | 인증 | 용도 |
|---|---|---|---|
| `notion` | 원격 HTTP | OAuth (`/mcp` 에서 로그인) | Notion 페이지·DB 검색/생성/수정, 회의록·보고서 축적 |
| `perplexity` | 로컬 stdio | `PERPLEXITY_API_KEY` | 실시간 웹 검색·리서치·추론 (`perplexity_search` / `_ask` / `_research` / `_reason`) |
| `context7` | 원격 HTTP | 불필요(키 넣으면 한도 상향) | 라이브러리·프레임워크 최신 공식 문서를 버전 맞춰 주입 |
| `github` | 원격 HTTP | OAuth (`/mcp` 에서 로그인) | 이슈·PR·코드 검색, 리뷰, CI 로그 확인 |
| `sequential-thinking` | 로컬 stdio | 불필요 | 복잡한 문제를 단계별로 분해해 사고 흐름을 구조화 |
| `memory` | 로컬 stdio | 불필요 | 세션 간 지식 그래프 저장 (`.mcp-memory.json`) |
| `filesystem` | 로컬 stdio | 불필요 | 프로젝트 디렉터리 한정 파일 읽기/쓰기 (샌드박스) |
| `playwright` | 로컬 stdio | 불필요 | 브라우저 자동화·E2E 테스트·스크린샷 |

### 왜 이 조합인가

- **요청하신 2종**: Notion(지식베이스 쓰기) + Perplexity(실시간 리서치) — "조사 → 정리 → Notion 축적" 파이프라인의 양 끝.
- **개발 필수 3종**: `github`(코드/PR 맥락), `context7`(환각 없는 최신 문서), `filesystem`(안전한 파일 접근).
- **작업 품질 2종**: `sequential-thinking`(다단계 추론), `memory`(세션 간 컨텍스트 유지).
- **검증 1종**: `playwright`(만든 것이 실제로 동작하는지 브라우저로 확인).

---

## 3. 인증 방법별 상세

### 3-1. Notion (OAuth)

`.mcp.json` 에 원격 서버 `https://mcp.notion.com/mcp` 로 등록되어 있습니다. 토큰 관리가 필요 없습니다.

1. `claude` 실행 → 세션 안에서 `/mcp` 입력
2. `notion` 선택 → `Authenticate` → 브라우저에서 워크스페이스 승인
3. **중요**: Notion 의 권한은 워크스페이스 전체가 아니라 **페이지 단위**입니다.
   Claude 가 접근해야 할 페이지/데이터베이스마다 Notion 에서
   `⋯` → `연결(Connections)` → 해당 통합 추가를 해줘야 검색·수정이 됩니다.
   "검색은 되는데 특정 DB 만 안 보인다"면 대부분 이 설정 누락입니다.

사내망 등으로 OAuth 브라우저 플로가 막힌 환경이라면 내부 통합 토큰 방식으로 대체합니다.

```bash
NOTION_TOKEN=ntn_xxx ./scripts/mcp-setup.sh notion-token
```

### 3-2. Perplexity (API 키)

1. https://www.perplexity.ai/account/api/group 에서 API 키 발급 (`pplx-` 로 시작)
2. `.env.mcp` 의 `PERPLEXITY_API_KEY=` 에 붙여넣기
3. `set -a && source .env.mcp && set +a` 로 로드한 뒤 `claude` 실행

키가 없으면 `perplexity` 서버 **하나만** 기동에 실패하고 나머지 7종은 정상 동작합니다.
(`claude mcp list` 에 `Missing environment variables: PERPLEXITY_API_KEY` 경고로 표시됨)

제공 도구:

- `perplexity_search` — 랭킹된 웹 검색 결과(제목/URL/스니펫)
- `perplexity_ask` — 실시간 웹 검색 기반 대화형 응답 (fast)
- `perplexity_research` — 인용 포함 심층 리서치 (high)
- `perplexity_reason` — 추론·문제해결 (medium)

> API 키 대신 Perplexity 원격 서버(`https://api.perplexity.ai/mcp`)를 Bearer 토큰으로 쓸 수도 있으나,
> 어차피 동일한 키가 필요하므로 로컬 stdio 방식을 기본으로 두었습니다.

### 3-3. GitHub (OAuth)

`/mcp` → `github` → `Authenticate`. GitHub 계정 승인 한 번으로 끝납니다.
(`gh` CLI 가 이미 인증돼 있어도 MCP 인증은 별도입니다.)

### 3-4. Context7 (선택)

키 없이도 동작하며, 요청 한도만 낮습니다. https://context7.com/dashboard 에서
무료 키를 받아 `.env.mcp` 의 `CONTEXT7_API_KEY` 에 넣으면 한도가 올라갑니다.

---

## 4. 선택 서버 추가

```bash
./scripts/mcp-setup.sh list          # 목록 확인
./scripts/mcp-setup.sh chrome        # Chrome DevTools (키 불필요)
./scripts/mcp-setup.sh n8n           # n8n 워크플로 (N8N_API_URL, N8N_API_KEY 필요)
./scripts/mcp-setup.sh exa           # Exa 웹검색 (EXA_API_KEY)
./scripts/mcp-setup.sh tavily        # Tavily 웹검색 (TAVILY_API_KEY)
```

기본 스코프는 `project`(= `.mcp.json` 에 기록되어 팀 공유)입니다.
개인 환경에서만 쓰려면 앞에 `SCOPE=user` 를 붙이세요.

```bash
SCOPE=user ./scripts/mcp-setup.sh exa
```

---

## 5. 스코프 정리

| 스코프 | 저장 위치 | 공유 범위 | 언제 쓰나 |
|---|---|---|---|
| `project` | 저장소의 `.mcp.json` | Git 으로 팀 전체 | 이 저장소 작업에 필요한 공통 서버 (← 현재 구성) |
| `user` | `~/.claude.json` | 내 계정의 모든 프로젝트 | 어디서나 쓰는 개인 도구 |
| `local` | 해당 프로젝트의 개인 설정 | 나 + 이 프로젝트만 | 실험용, 개인 토큰이 박힌 서버 |

`.claude/settings.json` 의 `enableAllProjectMcpServers: true` 덕분에 팀원이 클론한 뒤
서버를 하나하나 승인할 필요 없이 최초 1회 프롬프트만 수락하면 됩니다.

---

## 6. 보안 원칙

- **키는 `.mcp.json` 에 직접 쓰지 않습니다.** `${PERPLEXITY_API_KEY}` 형태의 환경변수 확장만 사용합니다.
- `.env.mcp`, `.mcp-memory.json`, `.claude/settings.local.json` 은 `.gitignore` 에 등록되어 있습니다.
- 커밋 전 확인: `git status` 에 `.env.mcp` 가 보이면 즉시 중단하고 `.gitignore` 를 점검하세요.
- `filesystem` 서버는 프로젝트 루트로 접근이 제한됩니다. 범위를 넓히려면 `.mcp.json` 의
  args 에 디렉터리를 추가하되, 홈 디렉터리 전체(`~`)를 넘기는 것은 피하세요.

---

## 7. 문제 해결

| 증상 | 원인 / 해결 |
|---|---|
| `⏸ Pending approval` | 프로젝트 `.mcp.json` 신뢰 승인이 안 된 상태. `claude` 를 대화형으로 한 번 실행해 프롬프트에 Yes. |
| `Missing environment variables: PERPLEXITY_API_KEY` | `.env.mcp` 를 로드하지 않고 `claude` 를 실행함. `set -a && source .env.mcp && set +a` 후 재실행. |
| Notion 검색은 되는데 특정 DB 가 안 보임 | 해당 페이지/DB 에 통합 연결이 안 됨. Notion 에서 `⋯ → 연결` 로 추가 (3-1 참고). |
| `npx` 서버가 느리게 뜸 | 최초 1회 패키지 다운로드. 이후 캐시되어 빨라집니다. |
| 원격 서버 401 | 정상 신호입니다(서버는 살아있고 인증만 필요). `/mcp` 에서 로그인하세요. |
| 도구가 너무 많아 컨텍스트를 잡아먹음 | `.claude/settings.json` 의 `enabledMcpjsonServers` 에서 당장 안 쓰는 서버 이름을 빼세요. |

---

## 8. 검증 기록

`scripts/mcp-verify.sh` 로 실제 확인한 결과 (구성 시점):

```
== stdio MCP 서버 ==
  ✔ sequential-thinking — sequential-thinking-server 0.2.0
  ✔ memory — memory-server 0.6.3
  ✔ filesystem — secure-filesystem-server 0.2.0
  ✔ playwright — Playwright 1.63.0-alpha-2026-08-05
  ! perplexity — PERPLEXITY_API_KEY 미설정으로 건너뜀

== 원격(HTTP) MCP 서버 ==
  ✔ notion — HTTP 401 (정상: OAuth/토큰 인증 필요)
  ✔ context7 — HTTP 200 (인증 없이 응답)
  ✔ github — HTTP 401 (정상: OAuth/토큰 인증 필요)
```

## 참고 문서

- [Claude Code MCP 문서](https://code.claude.com/docs/en/mcp)
- [Perplexity MCP 공식 문서](https://docs.perplexity.ai/docs/getting-started/integrations/mcp-server)
- [Notion MCP](https://developers.notion.com/docs/mcp)
- [Context7](https://context7.com)
