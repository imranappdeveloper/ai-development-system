#!/usr/bin/env bash
# test-task-run-local.sh — public-seam checks for local tmux AFK
# Covers: local startup, sequential behavior, safe merge, dev refresh, stop-on-unsafe
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export AI_DEV_OS_HOME="$ROOT"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fail=0
assert() {
  local desc="$1"
  local got="$2"
  local want="$3"
  if [[ "$got" == "$want" ]]; then
    echo "  OK: $desc"
  else
    echo "  FAIL: $desc (got='$got' want='$want')" >&2
    fail=1
  fi
}

assert_match() {
  local desc="$1"
  local got="$2"
  local pat="$3"
  if [[ "$got" =~ $pat ]]; then
    echo "  OK: $desc"
  else
    echo "  FAIL: $desc (got='$got' ~ /$pat/)" >&2
    fail=1
  fi
}

assert_file() {
  local desc="$1"
  local path="$2"
  if [[ -f "$path" ]]; then
    echo "  OK: $desc"
  else
    echo "  FAIL: $desc (missing $path)" >&2
    fail=1
  fi
}

assert_exec() {
  local desc="$1"
  local path="$2"
  if [[ -x "$path" ]]; then
    echo "  OK: $desc"
  else
    echo "  FAIL: $desc (not executable: $path)" >&2
    fail=1
  fi
}

echo "=== test-task-run-local ==="

# --- Public entrypoints exist ---
assert_file "task-run-local.sh exists" "$ROOT/scripts/task-run-local.sh"
assert_exec "task-run-local.sh executable" "$ROOT/scripts/task-run-local.sh"
assert_file "task-run-merge lib exists" "$ROOT/scripts/lib/task-run-merge.sh"
assert_file "task-run-server still present (compat)" "$ROOT/scripts/task-run-server.sh"

# shellcheck source=scripts/lib/task-run-merge.sh
source "$ROOT/scripts/lib/task-run-merge.sh"
# shellcheck source=scripts/lib/task-run-session.sh
source "$ROOT/scripts/lib/task-run-session.sh"

# --- 1. Local startup (public seam) ---
echo "--- local startup ---"
assert "execution venue is local" "$(_task_run_execution_venue)" "local"
assert "max parallel is 1" "$(_task_run_max_parallel)" "1"

# Help / usage mentions local + sequential (not server-only parallel)
help_out="$("$ROOT/scripts/task-run-local.sh" --help 2>&1 || true)"
assert_match "local help mentions local" "$help_out" "local"
assert_match "local help mentions sequential|one at a time" "$help_out" "(sequential|one at a time|one-at-a-time|max.?1)"
assert_match "local help mentions merge" "$help_out" "(squash-?merge|merge after|merge safely)"

# Deprecated server entry warns and points at local
server_help="$("$ROOT/scripts/task-run-server.sh" --help 2>&1 || true)"
assert_match "server help deprecation notice" "$server_help" "(deprecated|compat|local)"

# task-run.sh defaults to local (not require --server)
tr_help="$("$ROOT/scripts/task-run.sh" --help 2>&1 || true)"
assert_match "task-run help prefers local" "$tr_help" "local"

# Dry local startup without live agent: --status path must not require Ubuntu-only wording
# and must accept project root checks. Use a temp git repo.
mkdir -p "$TMP/proj/work/task-run"
(
  cd "$TMP/proj"
  git init -q
  git checkout -b main -q 2>/dev/null || true
  git commit --allow-empty -m init -q
  # --status should work without starting agent when gh/tmux may be partial
)
# Session naming still stable
assert "session name epic" "$(_task_run_session_name "7")" "task-run-epic-7"
assert "session name ready" "$(_task_run_session_name "")" "task-run-ready"

# --- 2. Sequential behavior ---
echo "--- sequential behavior ---"
assert "launcher concurrency is exactly 1" "$(_task_run_max_parallel)" "1"

# Invocation builder uses --local not --server
inv="$(_task_run_build_invocation "" "")"
assert_match "invocation is /task-run --ready --local" "$inv" "--local"
if [[ "$inv" == *"--server"* ]]; then
  echo "  FAIL: invocation must not use --server (got='$inv')" >&2
  fail=1
else
  echo "  OK: invocation is not --server"
fi
inv_epic="$(_task_run_build_invocation "12" " --continue")"
assert_match "epic invocation local continue" "$inv_epic" "/task-run 12 --local"

# --- 3. Safe merge decision ---
echo "--- safe merge ---"
# Args: mergeable checks ai_review base head
assert "safe when all green into dev" \
  "$(_task_run_merge_safety MERGEABLE SUCCESS SAFE dev "issue/1-x")" "safe"

assert "unsafe on conflict" \
  "$(_task_run_merge_safety CONFLICTING SUCCESS SAFE dev "issue/1-x")" "unsafe-conflict"

assert "unsafe on failed checks" \
  "$(_task_run_merge_safety MERGEABLE FAILURE SAFE dev "issue/1-x")" "unsafe-checks"

assert "unsafe on pending checks" \
  "$(_task_run_merge_safety MERGEABLE PENDING SAFE dev "issue/1-x")" "unsafe-checks"

assert "unsafe on blocking AI review" \
  "$(_task_run_merge_safety MERGEABLE SUCCESS BLOCKING dev "issue/1-x")" "unsafe-ai-review"

assert "unsafe on AI review NONE (fail closed)" \
  "$(_task_run_merge_safety MERGEABLE SUCCESS NONE dev "issue/1-x")" "unsafe-ai-review"

assert "unsafe on AI review SKIPPED (fail closed)" \
  "$(_task_run_merge_safety MERGEABLE SUCCESS SKIPPED dev "issue/1-x")" "unsafe-ai-review"

assert "queue stops on AI NONE" \
  "$(_task_run_queue_action "$(_task_run_merge_safety MERGEABLE SUCCESS NONE dev "issue/1-x")")" "stop-unsafe"

assert "queue stops on AI SKIPPED" \
  "$(_task_run_queue_action "$(_task_run_merge_safety MERGEABLE SUCCESS SKIPPED dev "issue/1-x")")" "stop-unsafe"

assert "unsafe base main" \
  "$(_task_run_merge_safety MERGEABLE SUCCESS SAFE main "issue/1-x")" "unsafe-base"

assert "forbidden dev→main" \
  "$(_task_run_is_forbidden_merge dev main && echo yes || echo no)" "yes"

assert "allowed issue→dev" \
  "$(_task_run_is_forbidden_merge "issue/1-x" dev && echo yes || echo no)" "no"

# Done only after merge
assert "done eligible when MERGED" "$(_task_run_done_eligibility MERGED)" "eligible"
assert "done wait when OPEN" "$(_task_run_done_eligibility OPEN)" "wait"
assert "done not when NONE" "$(_task_run_done_eligibility NONE)" "not-ready"
assert "done not when CLOSED" "$(_task_run_done_eligibility CLOSED)" "not-ready"

# --- 4. Dev refresh ---
echo "--- dev refresh ---"
# Fixture: clean repo with origin/dev
mkdir -p "$TMP/devrepo"
(
  cd "$TMP/devrepo"
  git init -q
  git checkout -b dev -q 2>/dev/null || git checkout -b dev
  git commit --allow-empty -m "dev base" -q
  # Simulate origin as a bare clone
  git clone --bare -q . "$TMP/origin.git"
  git remote add origin "$TMP/origin.git"
  git fetch origin -q
  # Advance origin/dev
  git clone -q "$TMP/origin.git" "$TMP/advance"
  cd "$TMP/advance"
  git checkout dev -q
  git commit --allow-empty -m "remote advance" -q
  git push origin dev -q
)
plan="$(_task_run_refresh_dev_plan "$TMP/devrepo")"
assert_match "refresh plan fetches origin/dev" "$plan" "fetch"
assert_match "refresh plan updates local dev" "$plan" "(checkout|ff-only|merge|reset|pull)"

# Execute refresh against fixture
set +e
_task_run_refresh_dev "$TMP/devrepo" >/dev/null 2>&1
rc=$?
set -e
assert "refresh_dev succeeds on clean fixture" "$rc" "0"
# After refresh, local dev should include remote tip
local_tip="$(git -C "$TMP/devrepo" rev-parse dev 2>/dev/null || echo missing)"
remote_tip="$(git -C "$TMP/devrepo" rev-parse origin/dev 2>/dev/null || echo missing)"
assert "local dev matches origin/dev after refresh" "$local_tip" "$remote_tip"

# --- 5. Stop-on-unsafe ---
echo "--- stop-on-unsafe ---"
assert "queue continues after safe merge" \
  "$(_task_run_queue_action safe)" "continue"
assert "queue stops on conflict" \
  "$(_task_run_queue_action unsafe-conflict)" "stop-unsafe"
assert "queue stops on failed checks" \
  "$(_task_run_queue_action unsafe-checks)" "stop-unsafe"
assert "queue stops on AI block" \
  "$(_task_run_queue_action unsafe-ai-review)" "stop-unsafe"
assert "queue stops on failure" \
  "$(_task_run_queue_action failure)" "stop-failure"
assert "queue stops on forbidden base" \
  "$(_task_run_queue_action unsafe-base)" "stop-unsafe"

# Blocker satisfaction: only MERGED unblocks (done after merge)
assert "blocker satisfied only when MERGED" \
  "$(_task_run_blocker_satisfied MERGED && echo yes || echo no)" "yes"
assert "blocker NOT satisfied when OPEN" \
  "$(_task_run_blocker_satisfied OPEN && echo yes || echo no)" "no"

# Docs/skills public seams
echo "--- docs/skills seams ---"
for f in \
  "$ROOT/docs/AFK-TASK-RUN.md" \
  "$ROOT/skills/task-run/SKILL.md" \
  "$ROOT/skills/work-to-pr-v2/SKILL.md" \
  "$ROOT/AGENTS.md" \
  "$ROOT/templates/project-starter/AGENTS.md"
do
  if grep -qE 'local tmux|local AFK|task-run-local' "$f" 2>/dev/null; then
    echo "  OK: local AFK mentioned in $(basename "$(dirname "$f")")/$(basename "$f")"
  else
    echo "  FAIL: local AFK missing in $f" >&2
    fail=1
  fi
done

# Must not claim server-only as the primary policy in AFK SSOT
if grep -qE 'Server Only|server only|server-only' "$ROOT/docs/AFK-TASK-RUN.md" \
  && ! grep -qE 'local' "$ROOT/docs/AFK-TASK-RUN.md"; then
  echo "  FAIL: AFK-TASK-RUN still server-only without local" >&2
  fail=1
else
  echo "  OK: AFK-TASK-RUN not exclusively server-only"
fi

# Sequential + merge-before-done in task-run skill
if grep -qE 'one at a time|strictly sequential|max.?1|sequential only' "$ROOT/skills/task-run/SKILL.md"; then
  echo "  OK: task-run skill sequential"
else
  echo "  FAIL: task-run skill missing sequential policy" >&2
  fail=1
fi

if grep -qE 'done only after merge|mark done only after merge|after squash-merge|after merge' "$ROOT/skills/task-run/SKILL.md" \
  || grep -qE 'done only after merge|Mark `done` when.*merg|after.*squash-merge' "$ROOT/skills/work-to-pr-v2/SKILL.md"; then
  echo "  OK: done-after-merge policy documented"
else
  echo "  FAIL: done-after-merge policy missing from skills" >&2
  fail=1
fi

if grep -qE 'Never merge dev to main|never.*dev.*→.*main|Never.*dev → main' \
  "$ROOT/skills/task-run/SKILL.md" "$ROOT/skills/work-to-pr-v2/SKILL.md" "$ROOT/docs/AFK-TASK-RUN.md"; then
  echo "  OK: never merge dev→main"
else
  echo "  FAIL: never merge dev→main missing" >&2
  fail=1
fi

echo ""
if [[ $fail -eq 0 ]]; then
  echo "=== test-task-run-local PASSED ==="
  exit 0
fi
echo "=== test-task-run-local FAILED ===" >&2
exit 1
