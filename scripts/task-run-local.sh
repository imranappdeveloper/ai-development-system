#!/usr/bin/env bash
# task-run-local.sh — local tmux AFK: sequential tasks, squash-merge, done after merge
#
# Primary AFK entrypoint. Runs on the local machine (Mac or Linux) via tmux.
# Tasks run strictly one at a time. Per task: implement → review → PR to dev →
# verify conflict-free + required checks + no blocking AI review → squash-merge →
# mark done → refresh local dev from origin/dev → next task.
# Stops the queue on any unsafe merge or failure. Never merges dev → main.
#
set -euo pipefail

_self="${BASH_SOURCE[0]}"
while [[ -L "$_self" ]]; do
  _dir="$(cd -P "$(dirname "$_self")" && pwd)"
  _self="$(readlink "$_self")"
  [[ $_self != /* ]] && _self="$_dir/$_self"
done
OS_HOME="$(cd "$(dirname "$_self")/.." && pwd)"
LIB_AGENT="$OS_HOME/scripts/lib/task-run-agent.sh"
LIB_SESSION="$OS_HOME/scripts/lib/task-run-session.sh"
LIB_MERGE="$OS_HOME/scripts/lib/task-run-merge.sh"

die() { echo "ERROR: $1" >&2; exit 1; }
info() { echo "  $1"; }
warn() { echo "  WARN: $1"; }

usage() {
  cat <<EOF
Task Run Local — AFK on this machine (tmux + agy/gemini)

Sequential only (one at a time). Per task: test/review → PR into dev →
verify conflict-free + required CI/checks + no blocking AI review →
squash-merge safely → mark done only after merge → refresh local dev
from origin/dev → next task. Stops the queue on any unsafe merge or failure.
Never merges dev → main.

Usage:
  $(basename "$0") [--agent agy|gemini]            All ready-for-agent issues
  $(basename "$0") --agent agy --epic <N>            Epic #N children only
  $(basename "$0") --epic <N> --continue             Resume after interruption
  $(basename "$0") --attach                          Attach to running session
  $(basename "$0") --status                          Session health + queue
  $(basename "$0") --stop                            Kill tmux session

Auto-poll: task-run-poll.sh (cron/systemd) — starts this local runner
Skill: \$AI_DEV_OS_HOME/skills/task-run/SKILL.md
EOF
}

EPIC=""
CONTINUE=""
ATTACH=false
STATUS=false
STOP=false
FORCE=false
AGENT_FLAG=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --agent)
      [[ $# -ge 2 ]] || die "--agent requires agy or gemini"
      AGENT_FLAG="$2"
      shift 2
      ;;
    --epic)
      [[ $# -ge 2 ]] || die "--epic requires a number"
      EPIC="$2"
      shift 2
      ;;
    --continue) CONTINUE=" --continue"; shift ;;
    --attach) ATTACH=true; shift ;;
    --status) STATUS=true; shift ;;
    --stop) STOP=true; shift ;;
    --force) FORCE=true; shift ;;
    -*) die "Unknown option: $1" ;;
    *) die "Unexpected argument: $1" ;;
  esac
done

[[ -f "$LIB_AGENT" ]] || die "Missing: $LIB_AGENT"
[[ -f "$LIB_SESSION" ]] || die "Missing: $LIB_SESSION"
[[ -f "$LIB_MERGE" ]] || die "Missing: $LIB_MERGE"
# shellcheck source=scripts/lib/task-run-agent.sh
source "$LIB_AGENT"
# shellcheck source=scripts/lib/task-run-session.sh
source "$LIB_SESSION"
# shellcheck source=scripts/lib/task-run-merge.sh
source "$LIB_MERGE"

PROJECT_ROOT="$(pwd)"
[[ -d "$PROJECT_ROOT/.git" ]] || die "Not a git repo: $PROJECT_ROOT"
command -v tmux >/dev/null 2>&1 || die "tmux required for local AFK"
command -v gh >/dev/null 2>&1 || die "gh CLI required"

export OBSERVE_PROJECT_ROOT="$PROJECT_ROOT"
# shellcheck source=scripts/lib/observe-script-log.sh
source "$OS_HOME/scripts/lib/observe-script-log.sh"
_observe_script_log_begin "task-run-local.sh" "$*"
trap '_observe_script_log_finish $?' EXIT

AGENT="$(_task_run_resolve_agent "$PROJECT_ROOT" "$AGENT_FLAG")"
_task_run_verify_agent "$AGENT"

SLUG="$(_task_run_slug "$EPIC")"
SESSION="$(_task_run_session_name "$EPIC")"
HANDOFF_DIR="$(_task_run_handoff_dir "$PROJECT_ROOT")"
mkdir -p "$HANDOFF_DIR"
PROMPT_FILE="$HANDOFF_DIR/${SLUG}-prompt.txt"
LOG_FILE="$(_task_run_log_file "$PROJECT_ROOT" "$SLUG" "$AGENT")"
TS="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
AGENT_LABEL="$(_task_run_agent_label "$AGENT")"
VENUE="$(_task_run_execution_venue)"
MAX_P="$(_task_run_max_parallel)"

INVOCATION="$(_task_run_build_invocation "$EPIC" "$CONTINUE")"

HEALTH="$(_task_run_session_health "$SESSION" "$LOG_FILE")"
READY_COUNT="$(_task_run_count_ready)"
LEGACY_PR_OPEN="$(_task_run_count_pr_open)"

if [[ "$STOP" == true ]]; then
  echo "=== Task Run Local — stop ==="
  if [[ "$HEALTH" == "none" ]]; then
    info "No session: $SESSION"
    exit 0
  fi
  _task_run_kill_session "$SESSION"
  info "Killed session: $SESSION"
  exit 0
fi

if [[ "$STATUS" == true ]]; then
  echo "=== Task Run Local — status ==="
  info "Project: $PROJECT_ROOT"
  info "Venue: $VENUE (sequential max $MAX_P)"
  info "Agent: $AGENT_LABEL ($AGENT)"
  info "Session: $SESSION"
  info "Health: $HEALTH (stale after ${TASK_RUN_STALE_MINUTES}m idle log)"
  info "ready-for-agent: $READY_COUNT"
  [[ "${LEGACY_PR_OPEN:-0}" -gt 0 ]] && info "legacy pr-open (repair on state sync): $LEGACY_PR_OPEN"
  [[ -f "$LOG_FILE" ]] && info "log: $LOG_FILE"
  [[ -f "$(_task_run_started_marker "$PROJECT_ROOT" "$SLUG")" ]] && info "prior run: yes (--continue on poll restart)"
  case "$HEALTH" in
    healthy) info "action: none — agent running" ;;
    stale) info "action: run task-run-poll.sh or --stop then restart" ;;
    none)
      action="$(_task_run_poll_action "$PROJECT_ROOT" "$SLUG" "$HEALTH" "$READY_COUNT")"
      info "action: $action"
      ;;
  esac
  exit 0
fi

if [[ "$ATTACH" == true ]]; then
  tmux has-session -t "$SESSION" 2>/dev/null || die "No session: $SESSION (run without --attach first)"
  exec tmux attach -t "$SESSION"
fi

if [[ "$HEALTH" == "healthy" && "$FORCE" != true ]]; then
  info "Session healthy: $SESSION — use --attach or --force to restart"
  exit 0
fi

if [[ "$HEALTH" == "stale" ]]; then
  warn "Stale session $SESSION — killing before restart"
  _task_run_kill_session "$SESSION"
fi

{
  cat <<EOF
${INVOCATION}
project_root: ${PROJECT_ROOT}
AI_DEV_OS_HOME: ${AI_DEV_OS_HOME:-$OS_HOME}

Run as task manager until queue empty. Autonomous — no questions.
Load: \$AI_DEV_OS_HOME/skills/task-run/SKILL.md
Local mode: strictly sequential (one task at a time). No parallel worktrees.
Per task: implement + test + review → PR into dev → verify conflict-free +
required CI/checks + no blocking AI review → squash-merge safely → mark done
only after merge → refresh local dev from origin/dev → next task.
Stop the queue on any unsafe merge or failure. Never merge dev → main.
EOF
  _task_run_prompt_suffix "$AGENT"
} >"$PROMPT_FILE"

HANDOFF_FILE="$HANDOFF_DIR/${SLUG}-handoff.md"
cat >"$HANDOFF_FILE" <<EOF
# Task run local — ${SLUG}
Generated: ${TS}
Project: ${PROJECT_ROOT}
Agent: **${AGENT_LABEL}** (\`${AGENT}\`)
Mode: **local** (tmux + auto-start, sequential, merge-before-done)

## Session

- tmux: \`${SESSION}\`
- log: \`${LOG_FILE}\`
- prompt: \`${PROMPT_FILE}\`

## Commands

\`\`\`bash
task-run-local.sh --agent ${AGENT} --attach
task-run-local.sh --agent ${AGENT} --status
task-run-local.sh --agent ${AGENT} --stop
task-run-poll.sh --agent ${AGENT}
\`\`\`

## Resume after interruption

\`\`\`bash
task-run-local.sh --agent ${AGENT}${EPIC:+ --epic ${EPIC}} --continue
\`\`\`

Ready: ${READY_COUNT}
EOF

EXEC_LINE="$(_task_run_agent_exec_line "$AGENT" "$PROMPT_FILE")"
RUNNER="$HANDOFF_DIR/${SLUG}-${AGENT}-runner.sh"
TASK_RUN_OBSERVE_RUN_ID=""
if command -v observe-event >/dev/null 2>&1 || [[ -x "$OS_HOME/scripts/observe-event.sh" ]]; then
  TASK_RUN_OBSERVE_RUN_ID="$("$OS_HOME/scripts/observe-event.sh" run-start --skill task-run --agent "$AGENT" 2>/dev/null || true)"
fi
cat >"$RUNNER" <<RUNNER
#!/usr/bin/env bash
set -euo pipefail
cd "$PROJECT_ROOT"
export AI_DEV_OS_HOME="${AI_DEV_OS_HOME:-$OS_HOME}"
export OBSERVE_PROJECT_ROOT="$PROJECT_ROOT"
export OBSERVE_RUN_ID="${TASK_RUN_OBSERVE_RUN_ID}"
export PATH="\$HOME/.local/bin:\$PATH"
_obs_run_end() {
  local rc=\$1
  if [[ -n "\${OBSERVE_RUN_ID:-}" ]] && command -v observe-event >/dev/null 2>&1; then
    local st=ok
    [[ \$rc -eq 0 ]] || st=fail
    observe-event.sh run-end --run-id "\$OBSERVE_RUN_ID" --status "\$st" || true
  fi
}
trap '_obs_run_end \$?' EXIT
echo "=== Task Run Local — ${AGENT} starting ==="
echo "Agent: ${AGENT_LABEL}"
echo "Venue: local sequential (max ${MAX_P})"
echo "Invocation: ${INVOCATION}"
echo "Log: ${LOG_FILE}"
echo ""
${EXEC_LINE} 2>&1 | tee -a "$LOG_FILE"
RUNNER
chmod +x "$RUNNER"

echo "=== Task Run Local ==="
info "Project: $PROJECT_ROOT"
info "Agent: $AGENT_LABEL"
info "Mode: local (sequential one-at-a-time; squash-merge; done after merge)"
info "Queue: ${EPIC:+epic #${EPIC}}${EPIC:-all ready-for-agent}"
info "Ready: $READY_COUNT"

_task_run_touch_started "$PROJECT_ROOT" "$SLUG"
tmux new-session -d -s "$SESSION" -c "$PROJECT_ROOT" "$RUNNER"
info "tmux started: $SESSION"
info "Log: $LOG_FILE"
info "Attach: task-run-local.sh --attach"
echo ""
cat "$HANDOFF_FILE"
