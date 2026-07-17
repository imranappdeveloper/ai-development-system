#!/usr/bin/env bash
# task-run.sh — prepare AFK task manager handoff (prefer task-run-local.sh)
#
# Local implementation: task-run-local.sh (tmux + grok/agy auto-start).
# This script writes handoff files only — for manual paste if needed.
#
# Usage:
#   task-run-local.sh                      # preferred — all ready tickets
#   task-run-local.sh --epic <N>           # preferred — one epic
#   task-run.sh <epic> --local [--continue] [--detach]
#   task-run.sh --ready --local [--detach]
#
set -euo pipefail

_self="${BASH_SOURCE[0]}"
while [[ -L "$_self" ]]; do
  _dir="$(cd -P "$(dirname "$_self")" && pwd)"
  _self="$(readlink "$_self")"
  [[ $_self != /* ]] && _self="$_dir/$_self"
done
OS_HOME="$(cd "$(dirname "$_self")/.." && pwd)"

die() { echo "ERROR: $1" >&2; exit 1; }
info() { echo "  $1"; }

usage() {
  cat <<EOF
Task Run — AFK handoff helper

Prepares a new agent chat prompt for /task-run (task manager).

Usage:
  $(basename "$0") <epic> --local [--continue]
  $(basename "$0") <epic> --server [--continue] [--detach]   # deprecated → local
  $(basename "$0") --ready --local|--server [--detach]

  --local     Sequential one-at-a-time — local tmux AFK (default / preferred)
  --server    Deprecated alias for --local (compat)
  --continue  Resume after interruption (state sync)
  --detach    Start tmux session (prefer task-run-local.sh to auto-run agent)

Batch implementation runs locally via tmux. Use: task-run-local.sh

Skill: \$AI_DEV_OS_HOME/skills/task-run/SKILL.md
EOF
}

EPIC=""
MODE=""
CONTINUE=""
DETACH=false
READY=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --local) MODE="local"; shift ;;
    --server)
      echo "WARN: --server is deprecated; using --local (local tmux AFK)." >&2
      MODE="local"
      shift
      ;;
    --continue) CONTINUE="--continue"; shift ;;
    --detach) DETACH=true; shift ;;
    --ready) READY=true; shift ;;
    -*) die "Unknown option: $1" ;;
    *)
      if [[ -z "$EPIC" && "$READY" == false ]]; then
        EPIC="$1"
      else
        die "Unexpected argument: $1"
      fi
      shift
      ;;
  esac
done

# Default to local when mode omitted
if [[ -z "$MODE" ]]; then
  MODE="local"
fi

PROJECT_ROOT="$(pwd)"
[[ -d "$PROJECT_ROOT/.git" ]] || die "Not a git repo: $PROJECT_ROOT"
command -v gh >/dev/null 2>&1 || die "gh CLI required for task-run"

if [[ "$READY" == true ]]; then
  INVOCATION="/task-run --ready --${MODE}"
  SLUG="ready"
else
  [[ -n "$EPIC" ]] || die "Epic number required (or use --ready)"
  INVOCATION="/task-run ${EPIC} --${MODE}${CONTINUE:+ ${CONTINUE}}"
  SLUG="epic-${EPIC}"
fi

HANDOFF_DIR="$PROJECT_ROOT/work/task-run"
mkdir -p "$HANDOFF_DIR"
HANDOFF_FILE="$HANDOFF_DIR/${SLUG}-handoff.md"
TS="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

cat > "$HANDOFF_FILE" <<EOF
# Task run handoff — ${SLUG}
Generated: ${TS}
Project: ${PROJECT_ROOT}

## Paste into NEW agent chat

\`\`\`text
${INVOCATION}
project_root: ${PROJECT_ROOT}
AI_DEV_OS_HOME: ${AI_DEV_OS_HOME:-$OS_HOME}

Run as task manager until queue empty. Autonomous — no questions.
Load: \$AI_DEV_OS_HOME/skills/task-run/SKILL.md
Local sequential: one task at a time; squash-merge to dev; done after merge;
refresh origin/dev; stop on unsafe. Never merge dev → main.
\`\`\`

## Human phase complete

- Issues published with dependencies
- User chose: **${MODE}**${CONTINUE:+ (resume after interruption)}
- Agent marks \`done\` only after squash-merge — then refreshes local dev and picks next task
- Preferred launcher: task-run-local.sh
- Optional resume: task-run.sh ${EPIC:-} --${MODE} --continue
EOF

info "Handoff written: $HANDOFF_FILE"
echo ""
cat "$HANDOFF_FILE"
echo ""

if [[ "$DETACH" == true ]]; then
  command -v tmux >/dev/null 2>&1 || die "--detach requires tmux"
  SESSION="task-run-${SLUG}"
  if tmux has-session -t "$SESSION" 2>/dev/null; then
    info "tmux session exists: $SESSION — attach with: tmux attach -t $SESSION"
  else
    tmux new-session -d -s "$SESSION" -c "$PROJECT_ROOT" \
      "echo '=== Task Run AFK (local) ==='; echo ''; cat '$HANDOFF_FILE'; echo ''; echo 'Prefer: task-run-local.sh'; echo 'Or run agent and paste the block above.'; echo ''; exec bash"
    info "tmux started: $SESSION"
    info "Attach: tmux attach -t $SESSION"
  fi
fi

echo "Prefer: task-run-local.sh --agent grok|agy"
echo "Or open a new agent chat and paste the invocation block from the handoff file."
