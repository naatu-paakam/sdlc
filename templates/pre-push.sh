#!/usr/bin/env bash
# .githooks/pre-push — enable with:  git config core.hooksPath .githooks && chmod +x .githooks/pre-push
# Better: let `npm install` do it — package.json: "prepare": "git config core.hooksPath .githooks"
#
# 1. Refuse pushes to main (every main commit deploys production; on GitHub Free private repos there
#    is no branch protection, so this hook is the guard)
# 2. Secret scan of the commits being pushed (prints commit + file only, never the matched text)
# 3. Typecheck, tests included          4. Full suite — any non-zero exit blocks
# 5. Reminder when code changed without docs
#
# Already ran the full suite green on this exact commit?   SKIP_E2E=1 git push
#   (skips step 4 only; 1–3 still run — don't use --no-verify, it skips everything)
# Long hooks + SSH: GIT_SSH_COMMAND="ssh -o ServerAliveInterval=30 -o ServerAliveCountMax=20" git push

set -e
PORT="${DEV_PORT:-5176}"                              # <set your dev server port>
PROTECTED_BRANCH="${PROTECTED_BRANCH:-main}"
SCAN_DIRS="src client server shared netlify supabase e2e scripts public"
DOC_PATTERN="^docs/|CHANGELOG|TESTS.md"
SECRET_RE='eyJ[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{20,}|sb_secret_[A-Za-z0-9]{8,}|re_[A-Za-z0-9]{16,}|sk_live_[A-Za-z0-9]+|sk-ant-[A-Za-z0-9-]{10,}|ghp_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|postgres(ql)?://[^:@/ ]+:[^@/ ]+@'
ZERO=0000000000000000000000000000000000000000
PUSHED_RANGES=""

# ── 1 + 2: per ref being pushed ─────────────────────────────────────────────────────
while read -r local_ref local_sha remote_ref remote_sha; do
  if [ "$remote_ref" = "refs/heads/$PROTECTED_BRANCH" ]; then
    echo "❌ Direct push to $PROTECTED_BRANCH blocked: every $PROTECTED_BRANCH commit deploys production."
    echo "   Push a branch and open a PR."
    exit 1
  fi
  [ "$local_sha" = "$ZERO" ] && continue              # deleting a remote branch: nothing to scan

  if [ "$remote_sha" = "$ZERO" ]; then
    RANGE="$local_sha --not --remotes"                # new branch: commits no remote has yet
  else
    RANGE="$remote_sha..$local_sha"
  fi
  PUSHED_RANGES="$PUSHED_RANGES|$RANGE"

  echo "🔒 Secret scan of ${local_ref#refs/heads/} (every pushed commit)…"
  # shellcheck disable=SC2086  # RANGE is deliberately split into revision arguments
  HITS=$(git log -p --no-color --format='@@commit %h' $RANGE -- $SCAN_DIRS 2>/dev/null |
    awk -v re="$SECRET_RE" '
      /^@@commit /        { c = $2; next }
      /^\+\+\+ b\//       { f = substr($0, 7); next }
      /^\+/ && $0 ~ re    { print "   " c "  " f }' | sort -u)
  if [ -n "$HITS" ]; then
    echo "$HITS"
    echo "❌ Possible secret added in the commits above (file names only; values not shown)."
    echo "   Remove it from history (not just the tip), rotate it, keep it in .env / hosting env."
    exit 1
  fi
done

# ── 3: typecheck (app, and the tests if they have their own tsconfig) ────────────────
if [ -f tsconfig.json ]; then
  echo "🔎 Typecheck…"
  npx tsc --noEmit -p . || { echo "❌ Typecheck failed."; exit 1; }
  if [ -f e2e/tsconfig.json ]; then
    npx tsc --noEmit -p e2e || { echo "❌ Typecheck of e2e/ failed."; exit 1; }
  fi
fi

# ── 4: full suite ───────────────────────────────────────────────────────────────────
if [ "${SKIP_E2E:-0}" = "1" ]; then
  echo "⏭  SKIP_E2E=1 — suite skipped. Say in the PR which commit it last ran green on."
else
  if ! curl -s -o /dev/null -w "%{http_code}" "http://localhost:$PORT" | grep -q "200"; then
    echo "❌ Dev server is not running on port $PORT. Start it first: npm run dev"
    exit 1
  fi
  if pgrep -f "playwright test" >/dev/null; then
    echo "❌ Another Playwright run is active. One run at a time (shared database)."
    exit 1
  fi
  echo "🧪 Running the full Playwright suite…"
  set +e
  OUT=$(npx playwright test --reporter=line 2>&1)
  RC=$?
  set -e
  echo "$OUT" | tail -40
  # Any non-zero exit blocks: failures, and also global-setup errors, compile errors, interruptions.
  # There are no "known failures" — fix or delete a failing test in the PR that finds it.
  if [ "$RC" -ne 0 ]; then
    echo "❌ Playwright exited with $RC (failures, setup error or interrupted). Push blocked."
    exit 1
  fi
  FLAKY=$(echo "$OUT" | grep -E "^[[:space:]]*[0-9]+ flaky" | grep -oE "[0-9]+" | head -1)
  [ -n "$FLAKY" ] && echo "⚠️  $FLAKY flaky test(s): name them in the PR and re-run them with --retries=0."
fi

# ── 5: docs reminder (never blocks) ─────────────────────────────────────────────────
UPSTREAM=$(git rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null || echo "origin/$PROTECTED_BRANCH")
CHANGED=$(git diff --name-only "$UPSTREAM"...HEAD 2>/dev/null || true)
SRC_CHANGED=$(printf '%s\n' "$CHANGED" | grep -cE "^(src|client|server|netlify|supabase)/" || true)
DOCS_CHANGED=$(printf '%s\n' "$CHANGED" | grep -cE "$DOC_PATTERN" || true)
if [ "${SRC_CHANGED:-0}" -gt 0 ] && [ "${DOCS_CHANGED:-0}" -eq 0 ]; then
  echo ""
  echo "⚠️  Code changed but no docs were updated. Update the role guides, CHANGELOG and TESTS.md."
  echo "   (Reminder only — push is not blocked.)"
fi

echo "✅ Checks passed. Proceeding with push."
exit 0
