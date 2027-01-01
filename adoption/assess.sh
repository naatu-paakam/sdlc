#!/usr/bin/env bash
# adoption/assess.sh — collect facts about a repo for an SDLC adoption assessment.
#
# Usage:  bash adoption/assess.sh <path-to-repo> > /tmp/<project>-facts.md
#
# READ-ONLY: it never changes the repo and never prints secret values (the secret scan reports
# file:line only). Its only network calls are read-only GitHub API reads through an already
# signed-in `gh` (branch protection, merge settings, Dependabot counts); set ASSESS_OFFLINE=1 to skip
# them. The output is evidence for the agent, who scores it with adoption/_template.md.
# Works on macOS (BSD tools) and Linux.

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
if [ -f .githooks/pre-push ]; then
  echo "- pre-push hook: blocks pushes to main: $(grep -qE 'refs/heads/(main|\$PROTECTED_BRANCH)' .githooks/pre-push && echo yes || echo no); typecheck: $(grep -q 'tsc' .githooks/pre-push && echo yes || echo no); blocks on any test exit code: $(grep -qE 'RC.*-ne 0|\$\? -ne 0' .githooks/pre-push && echo yes || echo 'no (check how failures are detected)')"
fi
PM="unknown"; [ -f package-lock.json ] && PM=npm; [ -f pnpm-lock.yaml ] && PM=pnpm; [ -f yarn.lock ] && PM=yarn
echo "- Package manager: $PM"
if [ -f package.json ]; then
  echo "- package.json scripts: $(python3 -c "import json;print(', '.join(json.load(open('package.json')).get('scripts',{}).keys()))" 2>/dev/null)"
fi
echo

# ── GitHub (read-only API; skipped offline) ─────────────────────────────────────────
echo "## GitHub controls"
GH_REPO=$(git remote get-url origin 2>/dev/null | sed -nE 's#^(https://github\.com/|git@github\.com:|ssh://git@github\.com/)([^/]+/[^/]+)$#\2#p' | sed 's/\.git$//')
if [ "${ASSESS_OFFLINE:-0}" = "1" ]; then
  echo "- skipped (ASSESS_OFFLINE=1)"
elif [ -z "$GH_REPO" ]; then
  echo "- origin is not a GitHub repo (or no origin): skipped"
elif ! command -v gh >/dev/null 2>&1 || ! gh auth status >/dev/null 2>&1; then
  echo "- gh not installed or not signed in: skipped (check branch protection and Dependabot by hand)"
else
  http_status() { printf '%s' "$1" | grep -oE 'HTTP [0-9]{3}' | grep -oE '[0-9]{3}' | head -1; }
  REPO_INFO=$(gh api "repos/$GH_REPO" --jq '[.visibility, .default_branch, .allow_squash_merge, .allow_merge_commit, .allow_rebase_merge, .delete_branch_on_merge, (.security_and_analysis.secret_scanning.status // "n/a"), (.security_and_analysis.secret_scanning_push_protection.status // "n/a")] | map(tostring) | join(" ")' 2>/dev/null)
  if [ -n "$REPO_INFO" ]; then
    # shellcheck disable=SC2086
    set -- $REPO_INFO
    echo "- Repo: $GH_REPO; visibility: $1; default branch: \`$2\`"
    echo "- Merge settings: squash $3, merge commit $4, rebase $5; delete branch on merge: $6"
    echo "- Secret scanning: $7; push protection: $8"
    DEF_BRANCH=$2
  else
    echo "- Repo: $GH_REPO (details not readable with this token)"; DEF_BRANCH=main
  fi
  PROT=$(gh api "repos/$GH_REPO/branches/$DEF_BRANCH/protection" 2>&1 >/dev/null); PROT_RC=$?
  if [ $PROT_RC -eq 0 ]; then
    echo "- Branch protection on \`$DEF_BRANCH\`: enabled"
  else
    case "$(http_status "$PROT")" in
      404) echo "- Branch protection on \`$DEF_BRANCH\`: available but not enabled" ;;
      403) if printf '%s' "$PROT" | grep -qi "upgrade"; then
             echo "- Branch protection on \`$DEF_BRANCH\`: NOT AVAILABLE on this plan — needs documented compensating controls (07 §5)"
           else echo "- Branch protection on \`$DEF_BRANCH\`: not readable (403; needs admin rights)"; fi ;;
      *)   echo "- Branch protection on \`$DEF_BRANCH\`: unknown ($(http_status "$PROT"))" ;;
    esac
  fi
  DEPS=$(gh api "repos/$GH_REPO/dependabot/alerts?state=open&per_page=100" --paginate --jq '.[].security_advisory.severity' 2>&1); DEPS_RC=$?
  if [ $DEPS_RC -eq 0 ]; then
    SUMMARY=$(printf '%s\n' "$DEPS" | grep -E '^(critical|high|medium|low)$' | sort | uniq -c | awk '{printf "%s %s, ", $1, $2}' | sed 's/, $//')
    echo "- Open Dependabot alerts: ${SUMMARY:-none} (classify by whether each package reaches the browser or a deployed function — 07 §5)"
  else
    echo "- Open Dependabot alerts: not readable ($(http_status "$DEPS"); alerts disabled or token lacks access)"
  fi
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
  # Silent passes: `if (!…) return;` (one line, or `if (!…) {` followed within 3 lines by `return;`)
  SILENT=$(find "$TDIR" \( -name '*.spec.ts' -o -name '*.spec.js' \) -print 2>/dev/null | while read -r f; do
    awk -v f="$f" '
      /if[[:space:]]*\([[:space:]]*!/ { if ($0 ~ /\)[[:space:]]*\{?[^}]*return[[:space:]]*;?[[:space:]]*\}?[[:space:]]*$/) { print f ":" NR; next } ifl = NR }
      ifl && NR - ifl <= 3 && /^[[:space:]]*return[[:space:]]*;?[[:space:]]*}?[[:space:]]*$/ { print f ":" ifl; ifl = 0 }' "$f"
  done)
  echo "- Early-return skip candidates in specs (\`if (!…) return;\` passes while testing nothing — read each): $(printf '%s' "$SILENT" | grep -c . | tr -d ' ')"
  [ -n "$SILENT" ] && printf '%s\n' "$SILENT" | head -10 | sed 's/^/  - /'
  if [ -f tsconfig.json ]; then
    TS_INC=$(python3 - "$TDIR" <<'PY' 2>/dev/null
import re, sys
t = open("tsconfig.json").read()
m = re.search(r'"include"\s*:\s*\[(.*?)\]', t, re.S)
if not m: print("yes (no include list: TypeScript includes everything)")
else:
    inc = re.findall(r'"([^"]+)"', m.group(1))
    print("yes" if any(i.startswith(sys.argv[1]) or i.startswith("**") for i in inc) else "no (include: " + ", ".join(inc) + ")")
PY
)
    echo "- Root tsconfig typechecks $TDIR/: ${TS_INC:-unknown}; $TDIR/tsconfig.json: $(yes_no "$TDIR/tsconfig.json")"
  fi
  echo "- Hardcoded password-like literals in tests (count): $(grep -rnEi "password['\"]?\s*[:=,]\s*['\"][^'\"\$]{6,}['\"]" "$TDIR" 2>/dev/null | grep -v process.env | wc -l | tr -d ' ')"
fi
echo "- Unit tests (vitest/jest config): $(ls vitest.config.* jest.config.* 2>/dev/null | tr '\n' ' ' || true)"
VC=$(ls vitest.config.* 2>/dev/null | head -1)
[ -n "$VC" ] && echo "  - vitest \`include\` scoped (so it doesn't run Playwright specs): $(grep -q 'include' "$VC" && echo yes || echo no)"
if [ -n "${PWC:-}" ]; then
  echo "- Live / preview runs: E2E_BASE_URL in config: $(grep -q E2E_BASE_URL "$PWC" && echo yes || echo no); test:e2e:live script: $(grep -q '"test:e2e:live"' package.json 2>/dev/null && echo yes || echo no)"
fi
echo "- Cleanup for interrupted runs (test:e2e:cleanup script): $(grep -q '"test:e2e:cleanup"' package.json 2>/dev/null && echo yes || echo no)"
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
NF_DIR=$(grep -A5 '^\[functions\]' netlify.toml 2>/dev/null | grep -E '^\s*directory' | head -1 | sed -E 's/.*= *"?([^"]*)"?.*/\1/')
NF_DIR=${NF_DIR:-netlify/functions}
if [ -d "$NF_DIR" ]; then
  echo "- Deployed Netlify function paths (probe each on production; name its caller — 07 §5):"
  for fn in "$NF_DIR"/*; do
    [ -e "$fn" ] || continue
    name=$(basename "$fn"); name=${name%.*}
    wrap=$(grep -rlE "serverless-http|from ['\"]express['\"]|require\(['\"]express['\"]\)" "$fn" 2>/dev/null | head -1)
    echo "  - /.netlify/functions/$name${wrap:+  ⚠ wraps a whole web server (Express/serverless-http) — is it used?}"
  done
fi
echo "- Netlify linked locally (.netlify/state.json): $(yes_no .netlify/state.json)"
echo
echo "_End of facts. Score them with adoption/_template.md; verify anything surprising by reading the files._"
