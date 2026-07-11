#!/usr/bin/env bash
# sync-project.sh — pull OS + project, refresh CLI/skills, re-bind project (ai-new)
#
# Usage:
#   sync-project.sh                    # from project dir — sync OS then project
#   sync-project.sh /path/to/project
#   sync-project.sh --os-only          # machine/OS only (no project)
#   sync-project.sh --project-only     # project only (skip OS pull/install)
#   sync-project.sh --pull-project     # also fast-forward project source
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
warn() { echo "  WARN: $1"; }

usage() {
  cat <<EOF
Sync Project — update AI Dev OS and refresh an existing project binding

Usage:
  $(basename "$0")                         Sync OS + current project
  $(basename "$0") <project-dir>           Sync OS + named project
  $(basename "$0") --os-only               OS pull + install-cli only
  $(basename "$0") --project-only          Project only (skip OS steps)
  $(basename "$0") --skip-os-pull          install-cli without OS git pull
  $(basename "$0") --pull-project          Also fast-forward project source before binding
  $(basename "$0") --skip-project-pull     Deprecated no-op (project pull is off by default)
  $(basename "$0") --verbose               Show nested installer and ai-new output

Skill: \$AI_DEV_OS_HOME/skills/sync-project/SKILL.md
EOF
}

OS_ONLY=false
PROJECT_ONLY=false
SKIP_OS_PULL=false
PULL_PROJECT=false
VERBOSE=false
PROJECT_DIR=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --os-only) OS_ONLY=true; shift ;;
    --project-only) PROJECT_ONLY=true; shift ;;
    --skip-os-pull) SKIP_OS_PULL=true; shift ;;
    --pull-project) PULL_PROJECT=true; shift ;;
    --skip-project-pull) PULL_PROJECT=false; shift ;;
    --verbose) VERBOSE=true; shift ;;
    -*) die "Unknown option: $1" ;;
    *)
      [[ -z "$PROJECT_DIR" ]] || die "Unexpected argument: $1"
      PROJECT_DIR="$1"
      shift
      ;;
  esac
done

[[ "$OS_ONLY" == true && "$PROJECT_ONLY" == true ]] && die "Use only one of --os-only or --project-only"

if [[ -z "$PROJECT_DIR" ]]; then
  PROJECT_DIR="$(pwd)"
else
  PROJECT_DIR="$(cd "$PROJECT_DIR" && pwd)"
fi

[[ -d "$PROJECT_DIR" ]] || die "Not a directory: $PROJECT_DIR"

echo "=== Sync Project ==="
info "OS: $OS_HOME"
info "Project: $PROJECT_DIR"

# --- OS sync ---
if [[ "$PROJECT_ONLY" != true ]]; then
  echo ""
  echo "--- OS ---"
  if [[ "$SKIP_OS_PULL" != true ]]; then
    if [[ -d "$OS_HOME/.git" ]]; then
      info "git pull (OS)..."
      git -C "$OS_HOME" pull --ff-only \
        || die "OS git pull failed. Resolve the OS checkout, then run /sync-project again."
    else
      warn "OS repo is not a git checkout — skip pull"
    fi
  fi
  [[ -x "$OS_HOME/scripts/install-cli.sh" ]] || die "Missing: $OS_HOME/scripts/install-cli.sh"
  info "install-cli.sh..."
  if [[ "$VERBOSE" == true ]]; then
    "$OS_HOME/scripts/install-cli.sh"
  else
    INSTALL_LOG="$(mktemp)"
    if ! "$OS_HOME/scripts/install-cli.sh" >"$INSTALL_LOG" 2>&1; then
      cat "$INSTALL_LOG" >&2
      rm -f "$INSTALL_LOG"
      die "install-cli.sh failed"
    fi
    rm -f "$INSTALL_LOG"
  fi
  if AI_DEV_OS_HOME="$OS_HOME" "$OS_HOME/scripts/check-cli.sh" --quiet 2>/dev/null; then
    info "check-cli: OK"
  else
    warn "check-cli failed — run: source ~/.bashrc && check-cli"
  fi
fi

if [[ "$OS_ONLY" == true ]]; then
  echo ""
  echo "=== OS sync complete ==="
  exit 0
fi

# --- Project sync ---
echo ""
echo "--- Project ---"
if [[ -d "$PROJECT_DIR/.git" ]]; then
  if [[ "$PULL_PROJECT" == true ]]; then
    info "git pull (project)..."
    git -C "$PROJECT_DIR" pull --ff-only \
      || die "Project git pull failed. Resolve the project checkout or rerun without --pull-project."
  else
    info "project source pull: skipped (use --pull-project to opt in)"
  fi
else
  warn "project is not a git repo — skip pull"
fi

AI_NEW="${AI_DEV_OS_HOME:-$OS_HOME}/scripts/new-project.sh"
[[ -x "$AI_NEW" ]] || AI_NEW="$(command -v ai-new 2>/dev/null || true)"
[[ -n "$AI_NEW" && -x "$AI_NEW" ]] || die "ai-new not found — run install-cli.sh"

info "ai-new (merge OS blocks)..."
if [[ "$VERBOSE" == true ]]; then
  ( cd "$PROJECT_DIR" && "$AI_NEW" . )
else
  AI_NEW_LOG="$(mktemp)"
  if ! ( cd "$PROJECT_DIR" && "$AI_NEW" . ) >"$AI_NEW_LOG" 2>&1; then
    cat "$AI_NEW_LOG" >&2
    rm -f "$AI_NEW_LOG"
    die "ai-new failed"
  fi
  rm -f "$AI_NEW_LOG"
  info "project binding: updated"
fi

echo ""
echo "--- Matt capabilities ---"
CAPABILITY_RESOLVER="${AI_DEV_OS_HOME:-$OS_HOME}/scripts/resolve-skill-capability.sh"
MATT_MISSING=0
if [[ -x "$CAPABILITY_RESOLVER" ]]; then
  while IFS= read -r capability; do
    [[ -z "$capability" ]] && continue
    if "$CAPABILITY_RESOLVER" "$capability" >/dev/null 2>&1; then
      info "$capability: OK"
    else
      warn "$capability: missing"
      MATT_MISSING=$((MATT_MISSING + 1))
    fi
  done < <(awk '
    /^capabilities:/ { in_capabilities=1; next }
    in_capabilities && /^[a-zA-Z_]/ { in_capabilities=0 }
    in_capabilities && /^  [a-z-]+:/ { gsub(/:/, "", $1); print $1 }
  ' "${AI_DEV_OS_HOME:-$OS_HOME}/skills/MANIFEST.yaml")
else
  warn "Matt capability resolver missing"
  MATT_MISSING=1
fi

if [[ -f "${AI_DEV_OS_HOME:-$OS_HOME}/scripts/lib/observe-projects.sh" ]]; then
  # shellcheck source=scripts/lib/observe-projects.sh
  source "${AI_DEV_OS_HOME:-$OS_HOME}/scripts/lib/observe-projects.sh"
  _observe_projects_register "$PROJECT_DIR" 2>/dev/null && info "observe dashboard: project registered" || true
fi

echo ""
echo "--- Integration check ---"
CHECK_INTEGRATION="${AI_DEV_OS_HOME:-$OS_HOME}/scripts/check-integration.sh"
INTEGRATION_SUMMARY="⚠️ Integration check unavailable"
if [[ -x "$CHECK_INTEGRATION" ]]; then
  if INTEGRATION_SUMMARY="$("$CHECK_INTEGRATION" "$PROJECT_DIR" --quiet)"; then
    info "$INTEGRATION_SUMMARY"
  else
    warn "$INTEGRATION_SUMMARY"
    "$CHECK_INTEGRATION" "$PROJECT_DIR" || true
  fi
else
  warn "check-integration.sh missing — run install-cli.sh"
fi

echo ""
echo "=== Sync complete ==="
echo "  ✅ AI Dev OS updated"
echo "  ✅ CLI refreshed"
echo "  ✅ Project instructions merged"
if [[ "$MATT_MISSING" -eq 0 ]]; then
  echo "  ✅ Matt capabilities available"
else
  echo "  ⚠️  Matt capabilities missing: $MATT_MISSING"
fi
echo "  $INTEGRATION_SUMMARY"
if [[ ! -f "$PROJECT_DIR/docs/agents/issue-tracker.md" ]]; then
  echo ""
  echo "Next: /setup-matt-pocock-skills"
fi
echo ""
echo "Skill: \$AI_DEV_OS_HOME/skills/sync-project/SKILL.md"
