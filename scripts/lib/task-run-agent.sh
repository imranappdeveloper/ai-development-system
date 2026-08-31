#!/usr/bin/env bash
# task-run-agent.sh — resolve and launch agy (Gemini) for AFK task manager
# Source from task-run-local.sh / task-run-poll.sh (task-run-server.sh is deprecated alias)

_task_run_resolve_agent() {
  local project_dir="$1"
  local flag_agent="${2:-}"
  local agent=""

  if [[ -n "$flag_agent" ]]; then
    agent="$flag_agent"
  elif [[ -n "${TASK_RUN_AGENT:-}" ]]; then
    agent="$TASK_RUN_AGENT"
  fi
  _task_run_read_agent_from_yaml() {
    local f="$1"
    [[ -f "$f" ]] || return 0
    awk '
      /^task_run:/ { in_tr=1; next }
      in_tr && /^[a-zA-Z]/ && $0 !~ /^[[:space:]]/ { in_tr=0 }
      in_tr && /^[[:space:]]+agent:/ {
        gsub(/^[[:space:]]+agent:[[:space:]]*/, "")
        gsub(/"/, "")
        gsub(/\047/, "")
        print
        exit
      }
    ' "$f" 2>/dev/null || true
  }
  if [[ -z "$agent" ]]; then
    agent="$(_task_run_read_agent_from_yaml "$project_dir/ai-dev-os.local.yaml")"
  fi
  if [[ -z "$agent" ]]; then
    agent="$(_task_run_read_agent_from_yaml "$project_dir/ai-dev-os.yaml")"
  fi
  if [[ -z "$agent" ]]; then
    if command -v agy >/dev/null 2>&1; then
      agent="agy"
    elif command -v gemini >/dev/null 2>&1; then
      agent="agy"
    elif command -v grok >/dev/null 2>&1; then
      agent="agy"
    else
      agent="agy"
    fi
  fi

  case "$agent" in
    agy|gemini)
      echo "agy"
      ;;
    grok)
      echo "WARN: grok is deprecated (subscription ended); using agy (Gemini) instead." >&2
      echo "agy"
      ;;
    *)
      echo "ERROR: unknown agent '$agent' (use agy or gemini)" >&2
      return 1
      ;;
  esac
}

_task_run_verify_agent() {
  local agent="$1"
  case "$agent" in
    grok)
      echo "WARN: grok is deprecated; verifying agy (Gemini) CLI" >&2
      if command -v agy >/dev/null 2>&1 || command -v gemini >/dev/null 2>&1; then
        return 0
      else
        echo "ERROR: agy CLI not found — install Antigravity CLI (agy)" >&2
        return 1
      fi
      ;;
    agy|gemini)
      if command -v agy >/dev/null 2>&1 || command -v gemini >/dev/null 2>&1; then
        return 0
      else
        echo "ERROR: agy CLI not found — install Antigravity CLI (agy)" >&2
        return 1
      fi
      ;;
    *)
      echo "ERROR: unknown agent '$agent' (use agy or gemini)" >&2
      return 1
      ;;
  esac
}

_task_run_agent_label() {
  case "$1" in
    grok) echo "Grok (deprecated -> agy)" ;;
    agy|gemini) echo "Antigravity / Gemini (agy)" ;;
    *) echo "$1" ;;
  esac
}

_task_run_prompt_suffix() {
  local agent="${1:-agy}"
  case "$agent" in
    grok)
      cat <<'EOF'
Agent runtime: Antigravity / Gemini (agy) [grok mapped to agy]. Spawn per-issue subagents with invoke_subagent or Task tool.
EOF
      ;;
    agy|gemini|*)
      cat <<'EOF'
Agent runtime: Antigravity / Gemini (agy). Spawn per-issue subagents with invoke_subagent or Task tool.
EOF
      ;;
  esac
}

# Writes agent launch command to stdout (for embedding in runner script)
_task_run_agent_exec_line() {
  local agent="${1:-agy}"
  local prompt_file="$2"
  local model="${3:-${TASK_RUN_MODEL:-}}"
  local print_timeout="${TASK_RUN_PRINT_TIMEOUT:-24h}"
  
  local model_flag=""
  if [[ -n "$model" ]]; then
    model_flag=" --model $(printf '%q' "$model")"
  fi

  case "$agent" in
    grok)
      printf 'exec agy --dangerously-skip-permissions --print --print-timeout %q%s "$(cat %q)"' \
        "$print_timeout" "$model_flag" "$prompt_file"
      ;;
    agy|gemini|*)
      printf 'exec agy --dangerously-skip-permissions --print --print-timeout %q%s "$(cat %q)"' \
        "$print_timeout" "$model_flag" "$prompt_file"
      ;;
  esac
}