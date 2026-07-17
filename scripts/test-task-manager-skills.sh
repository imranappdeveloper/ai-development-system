#!/usr/bin/env bash
# test-task-manager-skills.sh — deterministic contract for add-task / plan-task
# binding preflight, original-request resume, manifest registration, installer discovery.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MANIFEST="$ROOT/skills/MANIFEST.yaml"
INSTALL_CLI="$ROOT/scripts/install-cli.sh"
ADD_SKILL="$ROOT/skills/add-task/SKILL.md"
PLAN_SKILL="$ROOT/skills/plan-task/SKILL.md"
fail=0

ok() { echo "  OK: $1"; }
bad() { echo "  FAIL: $1" >&2; fail=1; }

assert_file() {
  local f="$1"
  [[ -f "$f" ]] && ok "exists: ${f#"$ROOT"/}" || bad "missing: ${f#"$ROOT"/}"
}

assert_grep() {
  local file="$1"
  local pattern="$2"
  local label="$3"
  if grep -qE -e "$pattern" -- "$file"; then
    ok "$label"
  else
    bad "$label (pattern: $pattern)"
  fi
}

assert_not_grep() {
  local file="$1"
  local pattern="$2"
  local label="$3"
  if grep -qE -e "$pattern" -- "$file"; then
    bad "$label (forbidden: $pattern)"
  else
    ok "$label"
  fi
}

# Like assert_grep but tries alternate patterns without double-failing.
assert_grep_any() {
  local file="$1"
  local label="$2"
  shift 2
  local p
  for p in "$@"; do
    if grep -qE -e "$p" -- "$file"; then
      ok "$label"
      return 0
    fi
  done
  bad "$label (none of ${#} patterns matched)"
}

manifest_required_list() {
  awk '/^required:/{p=1;next} /^[a-zA-Z#]/{if(p&&$1!="required:")p=0} p && /^  - /{gsub(/^  - /,""); print}' "$MANIFEST"
}

manifest_retained_list() {
  awk '/^retained_ads_utilities:/{p=1;next} /^[a-zA-Z#]/{if(p&&$1!="retained_ads_utilities:")p=0} p && /^  - /{gsub(/^  - /,""); print}' "$MANIFEST"
}

# Same extraction as install-cli.sh / check-cli.sh
installer_required_list() {
  awk '/^required:/{p=1;next} /^[a-zA-Z#]/{if(p&&$1!="required:")p=0} p && /^  - /{gsub(/^  - /,""); print}' "$MANIFEST"
}

echo "=== test-task-manager-skills ==="

# --- files ---
assert_file "$MANIFEST"
assert_file "$INSTALL_CLI"
assert_file "$ADD_SKILL"
assert_file "$PLAN_SKILL"

# --- manifest registration ---
req="$(manifest_required_list)"
ret="$(manifest_retained_list)"
printf '%s\n' "$req" | grep -qx 'add-task' && ok "MANIFEST required: add-task" || bad "MANIFEST required missing add-task"
printf '%s\n' "$req" | grep -qx 'plan-task' && ok "MANIFEST required: plan-task" || bad "MANIFEST required missing plan-task"
printf '%s\n' "$ret" | grep -qx 'add-task' && ok "MANIFEST retained: add-task" || bad "MANIFEST retained missing add-task"
printf '%s\n' "$ret" | grep -qx 'plan-task' && ok "MANIFEST retained: plan-task" || bad "MANIFEST retained missing plan-task"

# Installer discoverability: required list extraction includes both skills
inst="$(installer_required_list)"
printf '%s\n' "$inst" | grep -qx 'add-task' && ok "installer-required list includes add-task" || bad "installer-required list missing add-task"
printf '%s\n' "$inst" | grep -qx 'plan-task' && ok "installer-required list includes plan-task" || bad "installer-required list missing plan-task"
grep -qF 'MANIFEST.yaml' "$INSTALL_CLI" && ok "install-cli.sh reads MANIFEST.yaml" || bad "install-cli.sh does not reference MANIFEST"
grep -qE '_link_skill_dir|ln -sfn' "$INSTALL_CLI" && ok "install-cli.sh links skill dirs" || bad "install-cli.sh missing skill linking"

# --- shared binding contract (both skills) ---
for skill_file in "$ADD_SKILL" "$PLAN_SKILL"; do
  name="$(basename "$(dirname "$skill_file")")"

  assert_grep "$skill_file" 'DEFAULT_CLIENT' "$name: mentions DEFAULT_CLIENT"
  assert_grep "$skill_file" 'DEFAULT_PROJECT' "$name: mentions DEFAULT_PROJECT"
  assert_grep "$skill_file" 'setup-repo-binding' "$name: mentions setup-repo-binding"
  assert_grep "$skill_file" 'setup-repo-binding --check' "$name: mentions setup-repo-binding --check"
  assert_grep "$skill_file" 'list-clients' "$name: mentions list-clients"
  assert_grep "$skill_file" 'list-projects' "$name: mentions list-projects"
  assert_grep "$skill_file" 'add-client' "$name: mentions add-client"
  assert_grep "$skill_file" 'add-project' "$name: mentions add-project"

  # Valid binding fast path — no extra confirmation
  assert_grep "$skill_file" 'no (extra|additional) (question|confirmation)|without (extra|additional) (question|confirmation)|add no (extra|additional)' \
    "$name: valid binding adds no extra user confirmation"

  # Interactive: setup then resume original request
  assert_grep "$skill_file" 'interactive' "$name: mentions interactive path"
  assert_grep "$skill_file" 'resume|resum' "$name: specifies resume after setup"
  assert_grep "$skill_file" 'original (user )?request|parsed goal|original goal' \
    "$name: preserves original request/goal across setup"

  # Non-interactive remediation
  assert_grep "$skill_file" 'non-interactive|noninteractive' "$name: mentions non-interactive path"
  assert_grep "$skill_file" 'setup-repo-binding' "$name: remediation names setup-repo-binding"

  # Cancellation creates nothing
  assert_grep "$skill_file" 'cancel' "$name: mentions cancellation"

  # Never probe with throwaway Task
  assert_grep_any "$skill_file" "$name: forbids Task as hierarchy probe" \
    'Never create a (throwaway |dummy )?task|never create a Task as|No throwaway tasks|not create a throwaway' \
    'throwaway|probe|dummy task'

  # Secrets never exposed
  assert_grep "$skill_file" 'Supabase|API keys|Authorization' "$name: secrets policy present"
  assert_not_grep "$skill_file" 'eyJ[A-Za-z0-9_-]{10,}|sk-[A-Za-z0-9]{10,}' \
    "$name: no embedded credential-like tokens"

  # Status vs estimate independence
  assert_grep "$skill_file" 'Estimate.*status|status.*Estimate|Independent of workflow status|does not set status|never implies workflow status' \
    "$name: estimate independent of workflow status"
done

# --- add-task specific ---
assert_grep "$ADD_SKILL" 'add-task' "add-task: references CLI"
assert_grep "$ADD_SKILL" 'binding' "add-task: binding section"
assert_grep "$ADD_SKILL" '--estimate' "add-task: estimate flag preserved"
assert_grep "$ADD_SKILL" '--status' "add-task: status flag preserved"
assert_grep "$ADD_SKILL" '--due-date' "add-task: due-date preserved"
assert_grep "$ADD_SKILL" '--due-time' "add-task: due-time preserved"
assert_grep "$ADD_SKILL" 'To Do|Plan|Working|Blocker|Done' "add-task: workflow statuses preserved"

# --- plan-task specific ---
assert_grep "$PLAN_SKILL" '15.?60' "plan-task: 15–60 minute tasks"
assert_grep "$PLAN_SKILL" '\*\*Prompt:\*\*' "plan-task: structured Prompt block"
assert_grep "$PLAN_SKILL" '- \[ \]' "plan-task: checklist format"
assert_grep "$PLAN_SKILL" 'preview|Does this plan look right' "plan-task: mandatory preview"
assert_grep "$PLAN_SKILL" 'yes' "plan-task: confirmation gate"
assert_grep "$PLAN_SKILL" 'Due date|due-date|due date' "plan-task: per-task due date rules"
assert_grep "$PLAN_SKILL" 'does not propagate|not propagate|do not auto-apply|only if explicitly|only when set' \
  "plan-task: goal deadlines do not auto-apply to every task"
assert_grep "$PLAN_SKILL" 'binding|setup-repo-binding' "plan-task: binding before plan create"
assert_grep "$PLAN_SKILL" 'before.*(preview|creat)|validat.*binding|binding.*before' \
  "plan-task: validates binding before create/preview"

# --- binding resume behavioral contract (skill text as executable spec) ---
# These phrases are the agent-facing contract; agents implement them.
assert_grep "$ADD_SKILL" 'preserve|preserves|preserving' "add-task: preserve request language"
assert_grep "$PLAN_SKILL" 'preserve|preserves|preserving' "plan-task: preserve request language"

# Interactive success path: run setup, then continue original flow without re-asking goal
for skill_file in "$ADD_SKILL" "$PLAN_SKILL"; do
  name="$(basename "$(dirname "$skill_file")")"
  # Must not invent hierarchy when binding missing non-interactively
  assert_grep_any "$skill_file" "$name: non-interactive never infers hierarchy" \
    'never (prompt|infer|guess)|do not (prompt|infer|guess)|Never (prompt|infer|guess|silently)' \
    'never create hierarchy|do not.*create hierarchy|Never invent hierarchy'
done

# Hierarchy ancestry fail-closed
for skill_file in "$ADD_SKILL" "$PLAN_SKILL"; do
  name="$(basename "$(dirname "$skill_file")")"
  assert_grep "$skill_file" 'ambiguous|fail safely|fail closed|fail-closed|Never invent hierarchy' \
    "$name: hierarchy ambiguity fails closed"
done

# --- frontmatter ---
assert_grep "$ADD_SKILL" '^name: add-task' "add-task: frontmatter name"
assert_grep "$PLAN_SKILL" '^name: plan-task' "plan-task: frontmatter name"

[[ "$fail" -eq 0 ]] || { echo "=== FAILED ($fail) ==="; exit 1; }
echo "=== ALL OK ==="
