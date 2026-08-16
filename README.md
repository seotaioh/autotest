# autotest

n8n

## MCP 설정

Claude Code 용 MCP 서버 8종이 프로젝트 스코프(`.mcp.json`)로 구성되어 있습니다.

| 서버 | 인증 | 용도 |
|---|---|---|
| `notion` | OAuth | Notion 페이지·DB 검색/생성/수정 |
| `perplexity` | `PERPLEXITY_API_KEY` | 실시간 웹 검색·리서치·추론 |
| `context7` | 불필요 | 라이브러리 최신 공식 문서 주입 |
| `github` | OAuth | 이슈·PR·코드 검색 및 리뷰 |
| `sequential-thinking` | 불필요 | 다단계 추론 구조화 |
| `memory` | 불필요 | 세션 간 지식 그래프 |
| `filesystem` | 불필요 | 프로젝트 한정 파일 접근 |
| `playwright` | 불필요 | 브라우저 자동화·E2E |

### 시작하기

```bash
cp .env.mcp.example .env.mcp     # PERPLEXITY_API_KEY 채우기
set -a && source .env.mcp && set +a
claude                            # 최초 실행 시 .mcp.json 신뢰 승인 → /mcp 로 notion·github 로그인
```

```bash
./scripts/mcp-verify.sh          # 서버 상태 점검
./scripts/mcp-setup.sh list      # 선택 서버(n8n, chrome, exa, tavily) 추가
```

자세한 내용은 [docs/MCP_SETUP.md](docs/MCP_SETUP.md) 를 참고하세요.
