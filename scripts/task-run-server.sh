#!/usr/bin/env bash
# task-run-server.sh — DEPRECATED compatibility alias for task-run-local.sh
#
# Server-only AFK has been replaced by local tmux execution. This entrypoint
# remains so existing cron/docs keep working; it warns and delegates to local.
#
set -euo pipefail

_self="${BASH_SOURCE[0]}"
while [[ -L "$_self" ]]; do
  _dir="$(cd -P "$(dirname "$_self")" && pwd)"
  _self="$(readlink "$_self")"
  [[ $_self != /* ]] && _self="$_dir/$_self"
done
OS_HOME="$(cd "$(dirname "$_self")/.." && pwd)"
LOCAL="$OS_HOME/scripts/task-run-local.sh"

usage() {
  cat <<EOF
Task Run Server — DEPRECATED (compat alias)

Server-named AFK is deprecated. Use local tmux execution instead:

  task-run-local.sh [--agent agy|gemini] [--epic N]

This command forwards all arguments to task-run-local.sh after a deprecation
warning. Behaviour: sequential one-at-a-time, squash-merge to dev, done after
merge, refresh origin/dev, stop on unsafe. Never merges dev → main.

Skill: \$AI_DEV_OS_HOME/skills/task-run/SKILL.md
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

echo "WARN: task-run-server.sh is deprecated — use task-run-local.sh (local tmux AFK)." >&2
echo "      Forwarding to task-run-local.sh $*" >&2

[[ -x "$LOCAL" ]] || { echo "ERROR: Missing: $LOCAL" >&2; exit 1; }
exec "$LOCAL" "$@"
