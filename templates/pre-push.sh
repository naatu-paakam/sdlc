#!/usr/bin/env bash
# .githooks/pre-push — enable with:  git config core.hooksPath .githooks && chmod +x .githooks/pre-push
# (or add to package.json: "prepare": "git config core.hooksPath .githooks && chmod +x .githooks/pre-push")
#
# 1. Dev server must be up (tests run against it)    2. No other Playwright run active
# 3. Secret scan of tracked files                     4. Full suite: block only on real failures
# 5. Reminder when src/ changed without docs/
#
# If you already ran the full suite yourself, push with --no-verify (the suite takes a while).
# Long hooks + SSH: GIT_SSH_COMMAND="ssh -o ServerAliveInterval=30 -o ServerAliveCountMax=20" git push

set -e
PORT="${DEV_PORT:-5176}"                 # <set your dev server port>
SRC_DIRS="src client netlify supabase e2e scripts public"

if ! curl -s -o /dev/null -w "%{http_code}" "http://localhost:$PORT" | grep -q "200"; then
  echo "❌ Dev server is not running on port $PORT. Start it first: npm run dev"
  exit 1
fi

if pgrep -f "playwright test" >/dev/null; then
  echo "❌ Another Playwright run is active. One run at a time (shared database)."
  exit 1
fi

echo "🔒 Secret scan…"
EXISTING=$(for d in $SRC_DIRS; do [ -d "$d" ] && echo "$d"; done)
if [ -n "$EXISTING" ] && grep -rnE "eyJ[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{20,}|sb_secret_[A-Za-z0-9]|re_[A-Za-z0-9]{16,}|sk_live_|ghp_[A-Za-z0-9]{20,}" \
     $EXISTING --include="*.ts" --include="*.tsx" --include="*.js" --include="*.sql" --include="*.json" \
     --exclude-dir=node_modules 2>/dev/null; then
  echo "❌ Possible secret found above. Remove it, rotate it, and use .env instead."
  exit 1
fi

echo "🧪 Running the full Playwright suite…"
set +e
OUT=$(npx playwright test --reporter=line 2>&1)
set -e
echo "$OUT" | tail -40

FAILED=$(echo "$OUT" | grep -E "^[[:space:]]*[0-9]+ failed" | grep -oE "[0-9]+" | head -1)
FAILED=${FAILED:-0}
if [ "$FAILED" -gt 0 ]; then
  echo "❌ $FAILED test(s) failed. Push blocked."
  exit 1
fi
FLAKY=$(echo "$OUT" | grep -E "^[[:space:]]*[0-9]+ flaky" | grep -oE "[0-9]+" | head -1)
[ -n "$FLAKY" ] && echo "⚠️  $FLAKY flaky test(s): name them in the PR and re-run them with --retries=0."

UPSTREAM=$(git rev-parse --abbrev-ref --symbolic-full-name @{u} 2>/dev/null || echo "origin/main")
SRC_CHANGED=$(git diff --name-only "$UPSTREAM"...HEAD 2>/dev/null | grep -cE "^(src|client|netlify|supabase)/" || true)
DOCS_CHANGED=$(git diff --name-only "$UPSTREAM"...HEAD 2>/dev/null | grep -cE "^docs/|CHANGELOG|TESTS.md" || true)
if [ "${SRC_CHANGED:-0}" -gt 0 ] && [ "${DOCS_CHANGED:-0}" -eq 0 ]; then
  echo ""
  echo "⚠️  Code changed but no docs/ were updated. Update the role guides, CHANGELOG and TESTS.md."
  echo "   (Reminder only — push is not blocked.)"
fi

echo "✅ Tests passed. Proceeding with push."
exit 0
