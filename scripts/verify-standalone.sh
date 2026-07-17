#!/usr/bin/env bash
# verify-standalone.sh — confirm OS repo is self-contained SSOT (no external skill deps)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MANIFEST="$ROOT/skills/MANIFEST.yaml"
FAIL=0

die() { echo "FAIL: $1" >&2; FAIL=1; }
ok() { echo "  OK: $1"; }

echo "=== AI Dev OS — Standalone verification ==="
echo "  repo: $ROOT"
echo ""

# 1. Manifest exists
[[ -f "$MANIFEST" ]] || die "skills/MANIFEST.yaml missing"
ok "MANIFEST.yaml present"

# Matt-core migration policy must be explicit before legacy skills are retired.
grep -qF 'engineering_source: mattpocock/skills' "$MANIFEST" \
  && ok "Matt Pocock engineering source declared" \
  || die "skills/MANIFEST.yaml missing Matt Pocock engineering source"
[[ -f "$ROOT/docs/MATT-POCOCK-MIGRATION.md" ]] \
  && ok "Matt migration inventory present" \
  || die "docs/MATT-POCOCK-MIGRATION.md missing"
grep -qF 'Matt Pocock skills are the engineering core' "$ROOT/templates/project-starter/AGENTS.md" \
  && ok "project template routes engineering to Matt skills" \
  || die "project template missing Matt engineering-core policy"

# 2. All manifest skills bundled
while IFS= read -r skill; do
  [[ -z "$skill" ]] && continue
  if [[ -f "$ROOT/skills/${skill}/SKILL.md" ]]; then
    ok "skill bundled: ${skill}"
  else
    die "skill missing: skills/${skill}/SKILL.md"
  fi
done < <(awk '/^required:/{p=1;next} /^[a-zA-Z#]/{if(p&&$1!="required:")p=0} p && /^  - /{gsub(/^  - /,""); print}' "$MANIFEST")

# 3. No external agent-skills load paths (allow "never" / "no external" warnings in docs)
_bad_refs="$(grep -rE '~/.agent-skills|agent-skills/shared|~/.gemini/config/skills|~/.grok/skills' "$ROOT/skills" 2>/dev/null \
  | grep -vE 'never |no external|No external|not external|symlink|Symlink|slash discovery|slash commands' || true)"
_bad_refs="$(printf '%s\n%s' "$_bad_refs" "$(grep -rE '~/.agent-skills|agent-skills/shared' "$ROOT/scripts" 2>/dev/null \
  | grep -v 'verify-standalone.sh' || true)")"
if [[ -n "$_bad_refs" ]]; then
  echo "$_bad_refs" >&2
  die "external agent-skills reference found in skills/ or scripts/"
else
  ok "no external agent-skills load paths"
fi

# 4. Core docs present
for doc in docs/STANDALONE.md docs/USER-FLOW.md docs/REQUIREMENT-CHECK.md docs/SETUP-ADS.md skills/MANIFEST.yaml; do
  [[ -f "$ROOT/$doc" ]] || die "missing $doc"
done
ok "core SSOT docs present"

# Secondary guides must route workflow policy to USER-FLOW instead of duplicating it.
for guide in docs/GETTING-STARTED.md docs/SETUP-ADS.md docs/PROJECT-KICKOFF.md docs/STANDALONE.md docs/TEAM-ONBOARDING.md; do
  if grep -qF 'Workflow SSOT: [USER-FLOW.md]' "$ROOT/$guide"; then
    ok "workflow SSOT routed: $guide"
  else
    die "$guide must link to USER-FLOW.md as the workflow SSOT"
  fi
done

# 5. CLI scripts executable
for s in install-cli.sh check-cli.sh check-integration.sh ads-preflight.sh new-project.sh task-run.sh \
  task-run-local.sh task-run-server.sh \
  task-run-poll.sh setup-task-run.sh setup-graphify.sh sync-project.sh \
  issue-spec-check.sh issue-context-pack.sh afk-state-sync.sh grill-intake.py \
  test-task-run-session.sh test-task-run-local.sh test-usage-snapshot.sh test-check-integration.sh \
  test-issue-spec-check.sh test-issue-context-pack.sh test-afk-state-sync.sh test-grill-intake.sh \
  test-ads-preflight.sh test-task-manager-skills.sh usage-feedback.sh observe.sh observe-event.sh test-observe.sh ai-paths.sh; do
  [[ -x "$ROOT/scripts/$s" ]] || die "not executable: scripts/$s"
done
ok "CLI scripts executable"
# merge policy lib (sourced; not required executable but must exist)
[[ -f "$ROOT/scripts/lib/task-run-merge.sh" ]] || die "missing: scripts/lib/task-run-merge.sh"
ok "task-run-merge policy lib present"

for s in resolve-skill-capability.sh test-resolve-skill-capability.sh test-sync-project.sh; do
  [[ -x "$ROOT/scripts/$s" ]] || die "not executable: scripts/$s"
done
ok "Matt capability resolver executable"

if "$ROOT/scripts/test-resolve-skill-capability.sh" >/dev/null 2>&1; then
  ok "test-resolve-skill-capability.sh"
else
  die "test-resolve-skill-capability.sh failed"
fi

if "$ROOT/scripts/test-sync-project.sh" >/dev/null 2>&1; then
  ok "test-sync-project.sh"
else
  die "test-sync-project.sh failed"
fi

if "$ROOT/scripts/test-task-run-session.sh" >/dev/null 2>&1; then
  ok "test-task-run-session.sh"
else
  die "test-task-run-session.sh failed"
fi

if "$ROOT/scripts/test-usage-snapshot.sh" >/dev/null 2>&1; then
  ok "test-usage-snapshot.sh"
else
  die "test-usage-snapshot.sh failed"
fi

if "$ROOT/scripts/test-observe.sh" >/dev/null 2>&1; then
  ok "test-observe.sh"
else
  die "test-observe.sh failed"
fi

if "$ROOT/scripts/test-check-integration.sh" >/dev/null 2>&1; then
  ok "test-check-integration.sh"
else
  die "test-check-integration.sh failed"
fi

for t in test-issue-spec-check.sh test-issue-context-pack.sh test-afk-state-sync.sh test-grill-intake.sh test-ads-preflight.sh test-codebase-survey.sh test-task-manager-skills.sh; do
  if "$ROOT/scripts/$t" >/dev/null 2>&1; then
    ok "$t"
  else
    die "$t failed"
  fi
done

# 6. check-cli (quiet)
if AI_DEV_OS_HOME="$ROOT" "$ROOT/scripts/check-cli.sh" --quiet; then
  ok "check-cli passes"
else
  die "check-cli failed — run install-cli.sh"
fi

echo ""
if [[ $FAIL -eq 0 ]]; then
  echo "=== STANDALONE OK — repo is self-contained SSOT ==="
  exit 0
else
  echo "=== STANDALONE FAILED — fix items above ==="
  exit 1
fi
