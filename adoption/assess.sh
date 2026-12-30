#!/usr/bin/env bash
# adoption/assess.sh — collect facts about a repo for an SDLC adoption assessment.
#
# Usage:  bash adoption/assess.sh <path-to-repo> > /tmp/<project>-facts.md
#
# READ-ONLY: it never changes the repo, never calls the network, never prints secret values
# (the secret scan reports file:line only). The output is evidence for the agent, who scores it
# with adoption/_template.md. Works on macOS (BSD tools) and Linux.

set -u
REPO="${1:-}"
if [ -z "$REPO" ] || [ ! -d "$REPO" ]; then
  echo "Usage: bash adoption/assess.sh <path-to-repo>" >&2; exit 1
fi
cd "$REPO" || exit 1

yes_no() { [ -e "$1" ] && echo "yes" || echo "no"; }
count() { "$@" 2>/dev/null | wc -l | tr -d ' '; }
code_dirs() { for d in src client server netlify supabase e2e tests scripts public shared; do [ -d "$d" ] && printf '%s ' "$d"; done; }
CODE_DIRS=$(code_dirs)

echo "# Facts: $(basename "$(pwd)")"
echo
echo "Collected $(date +%Y-%m-%d) by adoption/assess.sh (read-only)."
echo

# ── Repo ─────────────────────────────────────────────────────────────────────────
echo "## Repo"
if git rev-parse --git-dir >/dev/null 2>&1; then
  echo "- Git: yes; branch \`$(git branch --show-current)\`; last commit $(git log -1 --format=%cd --date=short 2>/dev/null)"
  echo "- Commits in the last 90 days: $(count git log --since=90.days --oneline)"
  echo "- Uncommitted changes: $(count git status --porcelain)"
  echo "- Hooks path: \`$(git config core.hooksPath || echo default)\`; .githooks/pre-push: $(yes_no .githooks/pre-push); .husky: $(yes_no .husky)"
else
  echo "- Git: no"
fi
echo "- CI workflows (.github/workflows): $(count ls .github/workflows)"
PM="unknown"; [ -f package-lock.json ] && PM=npm; [ -f pnpm-lock.yaml ] && PM=pnpm; [ -f yarn.lock ] && PM=yarn
echo "- Package manager: $PM"
if [ -f package.json ]; then
  echo "- package.json scripts: $(python3 -c "import json;print(', '.join(json.load(open('package.json')).get('scripts',{}).keys()))" 2>/dev/null)"
fi
echo

# ── Instruction files ───────────────────────────────────────────────────────────
echo "## Agent instruction files"
for f in AGENTS.md CLAUDE.md .cursorrules .github/copilot-instructions.md; do
  if [ -f "$f" ]; then
    echo "- $f: yes, $(wc -l < "$f" | tr -d ' ') lines; security gate: $(grep -qi "security gate" "$f" && echo yes || echo no); test rule: $(grep -qiE "playwright|test before push|TC-" "$f" && echo yes || echo no)"
  else
    echo "- $f: no"
  fi
done
echo "- Repo-local agent memory (.agent/memory): $(yes_no .agent/memory)"
echo

# ── Docs ─────────────────────────────────────────────────────────────────────────
echo "## Docs"
for p in README.md CONTRIBUTING.md TESTS.md docs/guides docs/features docs/adr docs/releases docs/configuration.md docs/lessons-learned.md; do
  echo "- $p: $(yes_no "$p")"
done
CL=$(find . -path ./node_modules -prune -o -iname 'CHANGELOG*.md' -print 2>/dev/null | head -1)
echo "- CHANGELOG: ${CL:-no}"
[ -d docs/guides ] && echo "- Role guides: $(ls docs/guides | tr '\n' ' ')"
[ -d docs/adr ] && echo "- ADRs: $(count ls docs/adr/ADR-*)"
echo

# ── Environment and secrets ─────────────────────────────────────────────────────
echo "## Environment and secrets"
echo "- .env.example: $(yes_no .env.example)$( [ -f .env.example ] && echo ", $(grep -cE '^[A-Z_]+=' .env.example | tr -d ' ') variables, comment lines: $(grep -c '^#' .env.example | tr -d ' ')")"
if [ -f .gitignore ]; then
  for pat in ".env" ".notes" ".agent" "test-results" "playwright-report"; do
    echo "- .gitignore covers \`$pat\`: $(grep -qxF -e "$pat" -e "$pat/" -e "/$pat" -e "/$pat/" -e "$pat*" .gitignore && echo yes || echo no)"
  done
fi
if [ -f .env.example ]; then
  RISKY=$(grep -E '^VITE_[A-Z_]*(SECRET|SERVICE|PRIVATE|API_KEY)[A-Z_]*=' .env.example | cut -d= -f1 | tr '\n' ' ')
  echo "- VITE_ variables named like secrets (check they're never imported by site code): ${RISKY:-none}"
fi
echo "- Tracked .env file: $(git ls-files --error-unmatch .env >/dev/null 2>&1 && echo 'YES — CRITICAL' || echo no)"
echo "- Secret-like strings in tracked code (file:line only, values not shown):"
HITS=$(git grep -nE "eyJhbGci[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{20,}|sb_secret_[A-Za-z0-9]{8,}|re_[A-Za-z0-9]{20,}|sk_live_[A-Za-z0-9]+|ghp_[A-Za-z0-9]{20,}|sk-ant-[A-Za-z0-9-]{10,}" -- $CODE_DIRS 2>/dev/null | cut -d: -f1,2 | head -20)
[ -n "$HITS" ] && echo "$HITS" | sed 's/^/  - /' || echo "  - none"
PERS=$(git grep -nE "@(gmail|hotmail|yahoo|outlook)\.com|/Users/[a-z]|C:\\\\Users" -- . ':!*.lock' ':!package-lock.json' ':!pnpm-lock.yaml' 2>/dev/null | grep -viE 'e\.g\.|placeholder|<name>' | cut -d: -f1,2)
echo "- Personal emails / local paths in tracked files (file:line; seed data and tests count too):"
[ -n "$PERS" ] && echo "$PERS" | head -20 | sed 's/^/  - /' || echo "  - none"
echo

# ── Testing ──────────────────────────────────────────────────────────────────────
echo "## Testing"
PWC=$(ls playwright.config.* 2>/dev/null | head -1)
echo "- Playwright config: ${PWC:-no}"
if [ -n "$PWC" ]; then
  echo "  - baseURL: $(grep -oE "localhost:[0-9]+" "$PWC" | sort -u | tr '\n' ' ')"
  echo "  - retries: $(grep -oE "retries:\s*[0-9]+" "$PWC" | head -1 | grep -oE '[0-9]+')"
  echo "  - workers: $(grep -oE "workers:\s*[0-9]+" "$PWC" | head -1 | grep -oE '[0-9]+' || echo default)"
  echo "  - globalSetup: $(grep -q globalSetup "$PWC" && echo yes || echo no); globalTeardown: $(grep -q globalTeardown "$PWC" && echo yes || echo no); webServer: $(grep -q webServer "$PWC" && echo yes || echo no)"
fi
VPORT=$(grep -hoE "port:\s*[0-9]+" vite.config.* 2>/dev/null | head -1 | grep -oE '[0-9]+')
echo "- Dev server port (vite.config): ${VPORT:-unknown}"
TDIR=e2e; [ -d "$TDIR" ] || TDIR=tests
if [ -d "$TDIR" ]; then
  SPECS=$(find "$TDIR" -name '*.spec.ts' -o -name '*.spec.js' | wc -l | tr -d ' ')
  TESTS=$(grep -rhoE "^\s*test(\.(only|skip|fixme))?\(" "$TDIR" 2>/dev/null | wc -l | tr -d ' ')
  TC=$(grep -rhoE "test(\.(only|skip|fixme))?\(\s*[\"'\`]TC-" "$TDIR" 2>/dev/null | wc -l | tr -d ' ')
  echo "- Spec files: $SPECS; tests: $TESTS; titled TC-: $TC"
  echo "- Helpers folder: $(yes_no "$TDIR/helpers")"
  echo "- .only left in tests: $(grep -rnE "test\.only\(" "$TDIR" 2>/dev/null | wc -l | tr -d ' ')"
  echo "- Hardcoded password-like literals in tests (count): $(grep -rnEi "password['\"]?\s*[:=,]\s*['\"][^'\"\$]{6,}['\"]" "$TDIR" 2>/dev/null | grep -v process.env | wc -l | tr -d ' ')"
fi
echo "- Unit tests (vitest/jest config): $(ls vitest.config.* jest.config.* 2>/dev/null | tr '\n' ' ' || true)"
echo

# ── Database ─────────────────────────────────────────────────────────────────────
echo "## Database (from migration files; the live database may differ — audit it too)"
MIG=supabase/migrations
if [ -d "$MIG" ]; then
  echo "- Migration files: $(ls "$MIG"/*.sql 2>/dev/null | wc -l | tr -d ' '); newest: $(ls "$MIG" | tail -1)"
  F=$(cat "$MIG"/*.sql 2>/dev/null)
  c() { printf '%s' "$F" | grep -ciE "$1" | tr -d ' '; }
  echo "- create table: $(c 'create table'); enable row level security: $(c 'enable row level security'); create policy: $(c 'create policy')"
  echo "- create function: $(c 'create (or replace )?function'); security definer: $(c 'security definer'); revoke ... from public: $(c 'revoke .* from public')"
  echo "- on delete set null: $(c 'on delete set null'); on delete cascade: $(c 'on delete cascade'); triggers: $(c 'create trigger')"
  echo "- Duplicate migration version prefixes: $(ls "$MIG" | cut -d_ -f1 | sort | uniq -d | tr '\n' ' ')"
else
  echo "- supabase/migrations: no"
fi
[ -d supabase/functions ] && echo "- Edge functions: $(ls supabase/functions | tr '\n' ' ')"
echo

# ── Deploy ───────────────────────────────────────────────────────────────────────
echo "## Deploy"
if [ -f netlify.toml ]; then
  echo "- netlify.toml: yes; build: \`$(grep -E '^\s*command' netlify.toml | head -1 | sed 's/.*= *//')\`; publish: \`$(grep -E '^\s*publish' netlify.toml | head -1 | sed 's/.*= *//')\`"
  for h in Content-Security-Policy X-Frame-Options Strict-Transport-Security X-Content-Type-Options Referrer-Policy; do
    echo "  - header $h: $(grep -q "$h" netlify.toml && echo yes || echo no)"
  done
  echo "  - SPA fallback: $(grep -q 'index.html' netlify.toml && echo yes || echo no)"
else
  echo "- netlify.toml: no"
fi
[ -d netlify/functions ] && echo "- Netlify functions: $(ls netlify/functions | tr '\n' ' ')"
echo "- Netlify linked locally (.netlify/state.json): $(yes_no .netlify/state.json)"
echo
echo "_End of facts. Score them with adoption/_template.md; verify anything surprising by reading the files._"
