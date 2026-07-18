#!/usr/bin/env bash
# bg-implement.sh — local tmux AFK: background sequential implement, check PR, merge
#
# Primary AFK entrypoint for /bg-implement. Runs on the local machine via tmux.
# Tasks run sequentially. Per task: implement → review → PR to dev →
# verify safety → squash-merge → mark done → next task.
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
Background Implement — AFK background task implementation runner (tmux + grok|agy)

Sequential only. Per task: implement via /implement → verify correctness & error safety → 
PR into dev → verify safety → squash-merge safely → mark done → next task.

Usage:
  $(basename "$0") [--agent grok|agy]              All ready-for-agent issues
  $(basename "$0") --agent agy --epic <N>            Epic #N children only
  $(basename "$0") --epic <N> --continue             Resume after interruption
  $(basename "$0") --attach                          Attach to running session
  $(basename "$0") --status                          Session health + queue
  $(basename "$0") --stop                            Kill tmux session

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
      [[ $# -ge 2 ]] || die "--agent requires grok or agy"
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
_observe_script_log_begin "bg-implement.sh" "$*"
trap '_observe_script_log_finish $?' EXIT

# Load last selection if it exists
LAST_SEL_FILE="$HOME/.gemini/bg-implement-last-selection.json"
DEFAULT_AGENT="grok"
DEFAULT_MODEL=""

if [[ -f "$LAST_SEL_FILE" ]]; then
  DEFAULT_AGENT="$(jq -r '.agent // "grok"' "$LAST_SEL_FILE" 2>/dev/null || echo "grok")"
  DEFAULT_MODEL="$(jq -r '.model // ""' "$LAST_SEL_FILE" 2>/dev/null || echo "")"
fi

if [[ -z "$DEFAULT_MODEL" ]]; then
  if [[ "$DEFAULT_AGENT" =~ ^agy || "$DEFAULT_AGENT" =~ ^gemini ]]; then
    DEFAULT_MODEL="Gemini 3.5 Flash (Low)"
  else
    DEFAULT_MODEL="grok-4.5"
  fi
fi

CHOSEN_AGENT="$AGENT_FLAG"
CHOSEN_MODEL=""

if [[ -t 0 ]] && [[ "$STATUS" == false ]] && [[ "$STOP" == false ]] && [[ "$ATTACH" == false ]]; then
  echo "=== Select Account ==="
  echo "  1) Grok Build (grok)"
  echo "  2) Gemini (agy)"
  echo -n "Select account [default: $DEFAULT_AGENT]: "
  read -r val_agent

  case "$val_agent" in
    1) CHOSEN_AGENT="grok" ;;
    2) CHOSEN_AGENT="agy" ;;
    "") CHOSEN_AGENT="$DEFAULT_AGENT" ;;
    *)
      if [[ "$val_agent" == "gemini" ]]; then
        CHOSEN_AGENT="agy"
      elif [[ -n "$val_agent" ]]; then
        CHOSEN_AGENT="$val_agent"
      else
        CHOSEN_AGENT="$DEFAULT_AGENT"
      fi
      ;;
  esac

  if [[ "$CHOSEN_AGENT" != "$DEFAULT_AGENT" ]]; then
    if [[ "$CHOSEN_AGENT" == "agy" || "$CHOSEN_AGENT" == "gemini" ]]; then
      DEFAULT_MODEL="Gemini 3.5 Flash (Low)"
    else
      DEFAULT_MODEL="grok-4.5"
    fi
  fi

  echo "=== Select Model ==="
  if [[ "$CHOSEN_AGENT" == "agy" || "$CHOSEN_AGENT" == "gemini" ]]; then
    echo "  Suggestions: Gemini 3.5 Flash (Low), Gemini 3.5 Flash (High), Gemini 3.5 Pro"
  else
    echo "  Suggestions: grok-4.5, grok-build"
  fi
  echo -n "Select model [default: $DEFAULT_MODEL]: "
  read -r val_model
  if [[ -z "$val_model" ]]; then
    CHOSEN_MODEL="$DEFAULT_MODEL"
  else
    CHOSEN_MODEL="$val_model"
  fi

  mkdir -p "$(dirname "$LAST_SEL_FILE")"
  jq -n --arg agent "$CHOSEN_AGENT" --arg model "$CHOSEN_MODEL" \
    '{agent: $agent, model: $model}' > "$LAST_SEL_FILE"
else
  if [[ -z "$CHOSEN_AGENT" ]]; then
    CHOSEN_AGENT="$DEFAULT_AGENT"
  fi
  CHOSEN_MODEL="$DEFAULT_MODEL"
fi

export TASK_RUN_MODEL="$CHOSEN_MODEL"
AGENT="$CHOSEN_AGENT"
_task_run_verify_agent "$AGENT"

# Override task-run names specifically for bg-implement
SLUG="bg-implement-$(_task_run_slug "$EPIC")"
SESSION="bg-implement-$(_task_run_session_name "$EPIC")"
HANDOFF_DIR="$(_task_run_handoff_dir "$PROJECT_ROOT")"
mkdir -p "$HANDOFF_DIR"
PROMPT_FILE="$HANDOFF_DIR/${SLUG}-prompt.txt"
LOG_FILE="$PROJECT_ROOT/work/task-run/${SLUG}-${AGENT}.log"
TS="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
AGENT_LABEL="$(_task_run_agent_label "$AGENT")"
VENUE="$(_task_run_execution_venue)"
MAX_P="$(_task_run_max_parallel)"

if [[ -n "$EPIC" ]]; then
  INVOCATION="/bg-implement ${EPIC}${CONTINUE:+ ${CONTINUE}}"
else
  INVOCATION="/bg-implement --ready${CONTINUE:+ ${CONTINUE}}"
fi

HEALTH="$(_task_run_session_health "$SESSION" "$LOG_FILE")"
READY_COUNT="$(_task_run_count_ready)"
LEGACY_PR_OPEN="$(_task_run_count_pr_open)"

if [[ "$STOP" == true ]]; then
  echo "=== Background Implement — stop ==="
  if [[ "$HEALTH" == "none" ]]; then
    info "No session: $SESSION"
    exit 0
  fi
  _task_run_kill_session "$SESSION"
  info "Killed session: $SESSION"
  exit 0
fi

if [[ "$STATUS" == true ]]; then
  echo "=== Background Implement — status ==="
  info "Project: $PROJECT_ROOT"
  info "Venue: $VENUE (sequential max $MAX_P)"
  info "Agent: $AGENT_LABEL ($AGENT)"
  info "Session: $SESSION"
  info "Health: $HEALTH"
  info "ready-for-agent: $READY_COUNT"
  [[ -f "$LOG_FILE" ]] && info "log: $LOG_FILE"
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

Run as background task manager until queue empty.
Load: \$AI_DEV_OS_HOME/skills/bg-implement/SKILL.md
Local mode: strictly sequential (one task at a time).
Per task: implement using /implement skill → verify correctness & error-safety → PR into dev → verify safety → squash-merge safely → mark done → next task.
Stop the queue on any unsafe merge or failure. Never merge dev → main.
EOF
  _task_run_prompt_suffix "$AGENT"
} >"$PROMPT_FILE"

EXEC_LINE="$(_task_run_agent_exec_line "$AGENT" "$PROMPT_FILE")"
RUNNER="$HANDOFF_DIR/${SLUG}-${AGENT}-runner.sh"
TASK_RUN_OBSERVE_RUN_ID=""
if command -v observe-event >/dev/null 2>&1 || [[ -x "$OS_HOME/scripts/observe-event.sh" ]]; then
  TASK_RUN_OBSERVE_RUN_ID="$("$OS_HOME/scripts/observe-event.sh" run-start --skill bg-implement --agent "$AGENT" 2>/dev/null || true)"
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
echo "=== Background Implement — ${AGENT} starting ==="
echo "Agent: ${AGENT_LABEL}"
echo "Log: ${LOG_FILE}"
echo ""
${EXEC_LINE} 2>&1 | tee -a "$LOG_FILE"
RUNNER
chmod +x "$RUNNER"

_task_run_touch_started "$PROJECT_ROOT" "$SLUG"
tmux new-session -d -s "$SESSION" -c "$PROJECT_ROOT" "$RUNNER"
info "tmux started: $SESSION"
info "Log: $LOG_FILE"
info "Attach: bg-implement --attach"
