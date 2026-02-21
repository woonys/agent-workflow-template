# Agent Workflow Template

> GitHub Actions + Claude Code 기반 자율 에이전트 파이프라인 템플릿

어떤 프로젝트에서든 **Strategist → PM → Developer → QA → Human Merge** 파이프라인을 즉시 구축할 수 있는 범용 템플릿입니다.

---

## 파이프라인 개요

```
[Strategist] 주간 경쟁사 분석 → 이슈 생성 (agent:ready 라벨)
     ↓
[PM] 이슈 트리아지 → 영역 라벨 배정 (agent:{area})
     ↓
[Developer] 자동 구현 → Draft PR 생성 (agent:review 라벨)
     ↓
[QA] 자동 코드 리뷰 → APPROVE / REQUEST_CHANGES
     ↓                         ↓
[사람이 머지]          [Review Fix Agent] → 수정 후 재리뷰
```

## 라벨 상태 머신

```
(없음) → agent:ready → agent:{area} → agent:in-progress → agent:review → agent:approved
                                                                  ↓
                                                          agent:review-fix → (재리뷰)
```

- `agent:failed` — 에이전트 실패 시 사람 개입 필요

---

## 빠른 시작

### 1. 사전 준비

GitHub 리포에 Secret 2개 등록:

| Secret | 설명 |
|--------|------|
| `ANTHROPIC_API_KEY` | Anthropic API 키 (Claude 에이전트 실행용) |
| `AGENT_PAT` | GitHub PAT (`repo` + `workflow` scope, bot-to-bot 체인 트리거용) |

### 2. config.yaml 작성

`examples/` 디렉토리에서 가장 가까운 예시를 복사하여 수정:

```yaml
# config.yaml
github_owner: "your-org"
github_repo: "your-repo"
project_name: "Your Project"
language: "TypeScript"  # or "Dart", "Python", etc.
framework: "Next.js 14"  # or "Flutter 3.x", "FastAPI", etc.

# Commands
lint_command: "pnpm lint"
test_command: "pnpm test"
build_command: "pnpm build"
install_command: "pnpm install --frozen-lockfile"

# Agent routing labels (area → agent file name)
routing_labels:
  - label: "agent:frontend"
    agent: "frontend-developer"
  - label: "agent:backend"
    agent: "backend-developer"
  - label: "agent:design"
    agent: "designer"

default_agent: "frontend-developer"

# Competitors for strategist
competitors:
  - "competitor1.com"
  - "competitor2.com"
```

### 3. setup.sh 실행

```bash
./scripts/setup.sh --config config.yaml --output /path/to/your/repo
```

### 4. 라벨 생성

리포에 push 후 GitHub Actions에서 `setup-labels.yml`을 수동 실행:

```
Actions → Setup Agent Labels → Run workflow
```

### 5. 테스트

이슈 생성 + `agent:ready` 라벨 → PM 트리아지 자동 실행 확인

---

## 디렉토리 구조

```
agent-workflow-template/
├── README.md                           # 이 파일
├── CLAUDE.md.template                  # 프로젝트 컨텍스트 템플릿
├── .claude/
│   ├── settings.json                   # 표준 권한 (그대로 사용)
│   └── agents/
│       ├── _shared-context.md.template
│       ├── pm.md.template
│       ├── developer.md.template
│       ├── designer.md.template
│       ├── qa-engineer.md.template
│       ├── devops-engineer.md.template
│       ├── growth-marketer.md.template
│       ├── biz-strategist.md.template
│       └── domain-expert.md.template
├── .github/
│   ├── labeler.yml.template
│   └── workflows/
│       ├── setup-labels.yml
│       ├── agent-strategist.yml
│       ├── agent-pm.yml
│       ├── agent-developer.yml
│       ├── agent-qa.yml
│       ├── agent-review-fix.yml
│       ├── ci.yml.template
│       ├── auto-pr.yml
│       ├── main-guard.yml
│       └── pr-automation.yml
├── examples/
│   ├── nextjs/
│   │   └── config.yaml
│   └── flutter/
│       └── config.yaml
└── scripts/
    └── setup.sh
```

## 플레이스홀더

| 플레이스홀더 | 설명 |
|------------|------|
| `{{GITHUB_OWNER}}` | GitHub owner (org 또는 user) |
| `{{GITHUB_REPO}}` | 리포지토리 이름 |
| `{{PROJECT_NAME}}` | 프로젝트 표시명 |
| `{{LANGUAGE}}` | 주 언어 (TypeScript, Dart 등) |
| `{{FRAMEWORK}}` | 프레임워크 (Next.js, Flutter 등) |
| `{{LINT_COMMAND}}` | 린트 명령어 |
| `{{TEST_COMMAND}}` | 테스트 명령어 |
| `{{BUILD_COMMAND}}` | 빌드 명령어 |
| `{{INSTALL_COMMAND}}` | 의존성 설치 명령어 |
| `{{ROUTING_LABELS}}` | 라우팅 라벨 JSON 배열 |
| `{{LABEL_TO_AGENT_MAP}}` | JS 객체 형태의 라벨→에이전트 매핑 |
| `{{DEFAULT_AGENT_FILE}}` | 기본 에이전트 파일명 |

---

## 커스터마이징 가이드

### 에이전트 추가/제거

1. `.claude/agents/` 에 에이전트 정의 파일 추가
2. `setup-labels.yml`에 라우팅 라벨 추가
3. `agent-developer.yml`의 `labelToAgent` 맵에 추가
4. `agent-review-fix.yml`의 `labelToAgent` 맵에 추가
5. `agent-pm.yml`의 트리아지 영역 목록에 추가

### CI 파이프라인 변경

`ci.yml.template`은 프레임워크별로 완전히 다르므로, 프로젝트에 맞게 직접 작성하는 것을 권장합니다.

### 에이전트 모델 변경

각 워크플로우의 `claude_args`에서 모델 변경:
- `claude-sonnet-4-6` — 기본 (비용/성능 균형)
- `claude-opus-4-6` — 복잡한 작업
- `claude-haiku-4-5` — 간단한 작업 (PM 트리아지 등)

---

## 적용 사례

| 프로젝트 | 프레임워크 | 라우팅 라벨 |
|----------|-----------|-----------|
| gwansang-chatbot | Next.js | frontend, backend, prompt, growth, design |
| kegel-exercise | Flutter | flutter, growth, design |

---

## 주의사항

- 어떤 에이전트도 PR을 머지하지 않습니다 (사람 승인 게이트)
- `ANTHROPIC_API_KEY`는 반드시 Secret으로 관리하세요
- bot-to-bot 체인이 필요한 경우 `AGENT_PAT` + `allowed_bots: "claude"` 설정 필요
- 월간 Strategist 실행 횟수는 6회로 제한됩니다
