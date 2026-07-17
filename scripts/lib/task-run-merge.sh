#!/usr/bin/env bash
# task-run-merge.sh — local AFK sequential merge policy (sourceable public seams)
# Used by task-run-local.sh and unit tests. No network required for pure decisions.

# Local is the only supported AFK venue.
_task_run_execution_venue() {
  echo "local"
}

# Strictly one task at a time. The local launcher reads this value directly.
_task_run_max_parallel() {
  echo 1
}

# Build agent invocation for local sequential AFK.
# $1 epic (optional empty)  $2 continue suffix (e.g. " --continue" or empty)
_task_run_build_invocation() {
  local epic="${1:-}"
  local cont="${2:-}"
  if [[ -n "$epic" ]]; then
    echo "/task-run ${epic} --local${cont}"
  else
    echo "/task-run --ready --local${cont}"
  fi
}

# Forbidden merge pairs: never merge dev into main (or any PR with base=main head=dev).
# Args: head base
_task_run_is_forbidden_merge() {
  local head="$1"
  local base="$2"
  if [[ "$base" == "main" && ( "$head" == "dev" || "$head" == "origin/dev" ) ]]; then
    return 0
  fi
  return 1
}

# Merge safety gate — pure function of PR signals.
# Args: mergeable checks ai_review base head
#   mergeable: MERGEABLE|CONFLICTING|UNKNOWN
#   checks:    SUCCESS|FAILURE|PENDING|NONE
#   ai_review: SAFE only permits merge; BLOCKING|SKIPPED|NONE|UNKNOWN → unsafe-ai-review
#   base:      branch name
#   head:      branch name
# Prints: safe | unsafe-conflict | unsafe-checks | unsafe-ai-review | unsafe-base | unsafe-head
_task_run_merge_safety() {
  local mergeable="${1:-UNKNOWN}"
  local checks="${2:-NONE}"
  local ai_review="${3:-NONE}"
  local base="${4:-}"
  local head="${5:-}"

  if [[ "$base" != "dev" ]]; then
    echo "unsafe-base"
    return 0
  fi

  if _task_run_is_forbidden_merge "$head" "$base"; then
    echo "unsafe-base"
    return 0
  fi

  if [[ "$head" == "main" || "$head" == "dev" || "$head" == "origin/dev" || "$head" == "origin/main" ]]; then
    echo "unsafe-head"
    return 0
  fi

  case "$mergeable" in
    CONFLICTING)
      echo "unsafe-conflict"
      return 0
      ;;
    MERGEABLE) ;;
    *)
      echo "unsafe-conflict"
      return 0
      ;;
  esac

  case "$checks" in
    SUCCESS) ;;
    NONE)
      # No required checks configured — treat as pass (repo has no CI).
      ;;
    FAILURE|PENDING|*)
      echo "unsafe-checks"
      return 0
      ;;
  esac

  # Fail closed: only explicit SAFE permits merge.
  # BLOCKING | NONE | SKIPPED | UNKNOWN | anything else → stop the queue.
  case "$ai_review" in
    SAFE) ;;
    BLOCKING|NONE|SKIPPED|UNKNOWN|*)
      echo "unsafe-ai-review"
      return 0
      ;;
  esac

  echo "safe"
}

# Queue policy after a merge attempt outcome.
# Arg: safety or failure token
_task_run_queue_action() {
  local outcome="$1"
  case "$outcome" in
    safe|continue) echo "continue" ;;
    failure|stop-failure) echo "stop-failure" ;;
    unsafe-*|stop-unsafe) echo "stop-unsafe" ;;
    *) echo "stop-failure" ;;
  esac
}

# Done eligibility from PR state (done only after merge).
_task_run_done_eligibility() {
  local pr_state="$1"
  case "$pr_state" in
    MERGED) echo "eligible" ;;
    OPEN) echo "wait" ;;
    *) echo "not-ready" ;;
  esac
}

# Blocker satisfaction: dependents wait until predecessor PR is MERGED.
_task_run_blocker_satisfied() {
  local pr_state="$1"
  [[ "$pr_state" == "MERGED" ]]
}

# Plan string for refreshing local dev from origin/dev (testable).
_task_run_refresh_dev_plan() {
  local project="${1:-.}"
  if [[ ! -d "$project/.git" ]]; then
    echo "fail:not-a-git-repo"
    return 0
  fi
  if [[ -n "$(git -C "$project" status --porcelain 2>/dev/null || true)" ]]; then
    # Allow empty porcelain only; dirty tree is fail-closed for auto refresh
    echo "fail:dirty-worktree"
    return 0
  fi
  echo "fetch origin dev && checkout dev && ff-only origin/dev"
}

# Refresh local dev to match origin/dev (fast-forward only).
# Returns 0 on success, non-zero on failure.
_task_run_refresh_dev() {
  local project="${1:-.}"
  local plan
  plan="$(_task_run_refresh_dev_plan "$project")"
  if [[ "$plan" == fail:* ]]; then
    echo "ERROR: refresh_dev: ${plan#fail:}" >&2
    return 1
  fi

  git -C "$project" fetch origin dev 2>/dev/null \
    || git -C "$project" fetch origin 2>/dev/null \
    || { echo "ERROR: fetch origin failed" >&2; return 1; }

  # Ensure local dev exists
  if ! git -C "$project" show-ref --verify --quiet refs/heads/dev; then
    if git -C "$project" show-ref --verify --quiet refs/remotes/origin/dev; then
      git -C "$project" checkout -B dev origin/dev >/dev/null 2>&1 \
        || { echo "ERROR: cannot create local dev from origin/dev" >&2; return 1; }
    else
      echo "ERROR: origin/dev missing" >&2
      return 1
    fi
  else
    git -C "$project" checkout dev >/dev/null 2>&1 \
      || { echo "ERROR: cannot checkout dev" >&2; return 1; }
    # Fast-forward only — never invent merge commits on dev during AFK refresh
    if git -C "$project" merge --ff-only origin/dev >/dev/null 2>&1; then
      :
    elif git -C "$project" rev-parse --verify origin/dev >/dev/null 2>&1; then
      # If already equal, ff-only may no-op fail on some git versions — check equality
      local a b
      a="$(git -C "$project" rev-parse dev)"
      b="$(git -C "$project" rev-parse origin/dev)"
      if [[ "$a" != "$b" ]]; then
        echo "ERROR: cannot fast-forward dev to origin/dev" >&2
        return 1
      fi
    else
      echo "ERROR: origin/dev missing after fetch" >&2
      return 1
    fi
  fi
  return 0
}

