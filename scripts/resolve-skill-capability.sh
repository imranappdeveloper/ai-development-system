#!/usr/bin/env bash
# Resolve an ADS workflow capability to its explicitly invoked Matt skill.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MANIFEST="$ROOT/skills/MANIFEST.yaml"
CAPABILITY="${1:-}"
FORMAT="${2:-text}"

usage() {
  echo "Usage: resolve-skill-capability.sh <capability> [--json]" >&2
  echo "Capabilities are defined in skills/MANIFEST.yaml." >&2
}

[[ -n "$CAPABILITY" ]] || { usage; exit 64; }
[[ -f "$MANIFEST" ]] || { echo "ERROR: missing $MANIFEST" >&2; exit 1; }
[[ "$FORMAT" == "text" || "$FORMAT" == "--json" ]] || { usage; exit 64; }

SKILL="$(awk -v capability="$CAPABILITY" '
  /^capabilities:/ { in_capabilities=1; next }
  in_capabilities && /^[a-zA-Z_]/ { in_capabilities=0 }
  in_capabilities && $1 == capability ":" { print $2; exit }
' "$MANIFEST")"

[[ -n "$SKILL" ]] || {
  [[ "$FORMAT" == "--json" ]] \
    && printf '{"capability":"%s","error":"unknown capability"}\n' "$CAPABILITY" \
    || echo "ERROR: unknown capability: $CAPABILITY" >&2
  exit 64
}

FOUND=""
SEARCH_ROOTS=()
[[ -n "${MATT_SKILLS_HOME:-}" ]] && SEARCH_ROOTS+=("$MATT_SKILLS_HOME")
SEARCH_ROOTS+=(
  "$HOME/.agents/skills"
  "$HOME/.codex/skills"
  "$HOME/.grok/skills"
  "$HOME/.gemini/config/skills"
)

for skill_root in "${SEARCH_ROOTS[@]}"; do
  if [[ -f "$skill_root/$SKILL/SKILL.md" ]]; then
    FOUND="$skill_root/$SKILL/SKILL.md"
    break
  fi
done

if [[ -n "$FOUND" ]]; then
  if [[ "$FORMAT" == "--json" ]]; then
    printf '{"capability":"%s","skill":"%s","invocation":"/%s","available":true,"path":"%s"}\n' \
      "$CAPABILITY" "$SKILL" "$SKILL" "$FOUND"
  else
    printf '%s: /%s (available: %s)\n' "$CAPABILITY" "$SKILL" "$FOUND"
  fi
  exit 0
fi

if [[ "$FORMAT" == "--json" ]]; then
  printf '{"capability":"%s","skill":"%s","invocation":"/%s","available":false}\n' \
    "$CAPABILITY" "$SKILL" "$SKILL"
else
  printf '%s: /%s (missing)\n' "$CAPABILITY" "$SKILL"
  echo "Install the pinned mattpocock/skills selection, then retry." >&2
fi
exit 2
