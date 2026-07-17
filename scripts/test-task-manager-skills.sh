#!/usr/bin/env bash
# test-task-manager-skills.sh — deterministic contract for add-task / plan-task / plan-work
# binding preflight, original-request resume, manifest registration, installer discovery,
# plan-work scope shapes, preview/create gates, dependencies, progressive roadmaps
# (issue #4), reconciliation, and secret policy.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MANIFEST="$ROOT/skills/MANIFEST.yaml"
INSTALL_CLI="$ROOT/scripts/install-cli.sh"
ADD_SKILL="$ROOT/skills/add-task/SKILL.md"
PLAN_SKILL="$ROOT/skills/plan-task/SKILL.md"
PLAN_WORK_SKILL="$ROOT/skills/plan-work/SKILL.md"
PLAN_WORK_TEMPLATE="$ROOT/skills/plan-work/roadmap-template.md"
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
assert_file "$PLAN_WORK_SKILL"
assert_file "$PLAN_WORK_TEMPLATE"

# --- manifest registration ---
req="$(manifest_required_list)"
ret="$(manifest_retained_list)"
printf '%s\n' "$req" | grep -qx 'add-task' && ok "MANIFEST required: add-task" || bad "MANIFEST required missing add-task"
printf '%s\n' "$req" | grep -qx 'plan-task' && ok "MANIFEST required: plan-task" || bad "MANIFEST required missing plan-task"
printf '%s\n' "$req" | grep -qx 'plan-work' && ok "MANIFEST required: plan-work" || bad "MANIFEST required missing plan-work"
printf '%s\n' "$ret" | grep -qx 'add-task' && ok "MANIFEST retained: add-task" || bad "MANIFEST retained missing add-task"
printf '%s\n' "$ret" | grep -qx 'plan-task' && ok "MANIFEST retained: plan-task" || bad "MANIFEST retained missing plan-task"
printf '%s\n' "$ret" | grep -qx 'plan-work' && ok "MANIFEST retained: plan-work" || bad "MANIFEST retained missing plan-work"

# Installer discoverability: required list extraction includes all three skills
inst="$(installer_required_list)"
printf '%s\n' "$inst" | grep -qx 'add-task' && ok "installer-required list includes add-task" || bad "installer-required list missing add-task"
printf '%s\n' "$inst" | grep -qx 'plan-task' && ok "installer-required list includes plan-task" || bad "installer-required list missing plan-task"
printf '%s\n' "$inst" | grep -qx 'plan-work' && ok "installer-required list includes plan-work" || bad "installer-required list missing plan-work"
grep -qF 'MANIFEST.yaml' "$INSTALL_CLI" && ok "install-cli.sh reads MANIFEST.yaml" || bad "install-cli.sh does not reference MANIFEST"
grep -qE '_link_skill_dir|ln -sfn' "$INSTALL_CLI" && ok "install-cli.sh links skill dirs" || bad "install-cli.sh missing skill linking"

# --- shared binding contract (all task-manager skills) ---
for skill_file in "$ADD_SKILL" "$PLAN_SKILL" "$PLAN_WORK_SKILL"; do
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
    'Never create a (throwaway |dummy )?task|never create a Task as|No throwaway tasks|not create a throwaway|never use dummy Tasks' \
    'throwaway|probe|dummy task|dummy Tasks'

  # Secrets never exposed
  assert_grep "$skill_file" 'Supabase|API keys|Authorization' "$name: secrets policy present"
  assert_not_grep "$skill_file" 'eyJ[A-Za-z0-9_-]{10,}|sk-[A-Za-z0-9]{10,}' \
    "$name: no embedded credential-like tokens"

  # Status vs estimate independence
  assert_grep "$skill_file" 'Estimate.*status|status.*Estimate|Independent of workflow status|does not set status|never implies workflow status|estimate never implies' \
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

# --- plan-work: registration / discoverability triggers ---
assert_grep "$PLAN_WORK_SKILL" '^name: plan-work' "plan-work: frontmatter name"
assert_grep "$PLAN_WORK_SKILL" 'plan work|plan-work|large planning|Project planning|Epic' \
  "plan-work: discoverability triggers present"
assert_grep "$PLAN_WORK_SKILL" 'orchestration|above `?plan-task`?|above plan-task|above `?add-task`?' \
  "plan-work: positioned above plan-task/add-task"

# --- plan-work: binding preflight (issue #3 contract) ---
assert_grep "$PLAN_WORK_SKILL" 'setup-repo-binding --check' "plan-work: binding check command"
assert_grep "$PLAN_WORK_SKILL" 'before.*(preview|creat|infer|gather)|binding.*first|Step 0' \
  "plan-work: binding before planning/writes"
assert_grep "$PLAN_WORK_SKILL" 'non-interactive|noninteractive' "plan-work: non-interactive fail-closed path"
assert_grep "$PLAN_WORK_SKILL" 'resume|resum' "plan-work: interactive resume"
assert_grep "$PLAN_WORK_SKILL" 'original (user )?request|parsed goal|original goal' \
  "plan-work: preserves original request"

# --- plan-work: four scope shapes ---
assert_grep "$PLAN_WORK_SKILL" 'Standalone Task|standalone Task' "plan-work: scope shape standalone Task"
assert_grep "$PLAN_WORK_SKILL" 'Feature/?Epic|feature/Epic|Feature.*Epic' "plan-work: scope shape feature/Epic"
assert_grep "$PLAN_WORK_SKILL" 'Existing Epic|existing Epic|Epic expansion' "plan-work: scope shape existing Epic expansion"
assert_grep "$PLAN_WORK_SKILL" 'Project-scale|Project scale|new Project' "plan-work: scope shape Project-scale"

# --- plan-work: feature → Epic mapping; no new entities ---
assert_grep "$PLAN_WORK_SKILL" 'feature maps to (an )?Epic|Features map to Epics|map.*feature.*Epic' \
  "plan-work: features map to Epics"
assert_grep_any "$PLAN_WORK_SKILL" "plan-work: forbids Feature/Subtask/native Dependency entities" \
  'no Feature|Do not introduce Feature|not introduce Feature' \
  'no Subtask|not introduce Subtask|Do not introduce.*Subtask' \
  'no native Dependency|not introduce.*Dependency|Do not introduce.*Dependency'

# --- plan-work: mandatory preview / no-write-before-confirmation ---
assert_grep "$PLAN_WORK_SKILL" 'mandatory preview|Always preview|Never skip the preview|preview before' \
  "plan-work: mandatory preview"
assert_grep "$PLAN_WORK_SKILL" 'before any (remote )?writes|before.*creat|no.*writes? before|creates nothing until' \
  "plan-work: no writes before confirmation"
assert_grep "$PLAN_WORK_SKILL" 'yes|confirm' "plan-work: confirmation gate"
assert_grep "$PLAN_WORK_SKILL" 'reject|change|tell me what to change|creates nothing' \
  "plan-work: rejection/change creates nothing"

# --- plan-work: preview content ---
assert_grep "$PLAN_WORK_SKILL" 'inferred scope|Inferred scope|Scope:' "plan-work: preview shows inferred scope"
assert_grep "$PLAN_WORK_SKILL" 'Client' "plan-work: preview shows Client"
assert_grep "$PLAN_WORK_SKILL" 'Project' "plan-work: preview shows Project"
assert_grep "$PLAN_WORK_SKILL" 'Epic' "plan-work: preview shows Epic hierarchy"
assert_grep "$PLAN_WORK_SKILL" 'Priority|priority' "plan-work: preview shows priorities"
assert_grep "$PLAN_WORK_SKILL" 'Estimate|estimate' "plan-work: preview shows estimates"
assert_grep "$PLAN_WORK_SKILL" 'Status|status' "plan-work: preview shows statuses"
assert_grep "$PLAN_WORK_SKILL" 'Total (Estimate|effort)|total (estimate|effort)' \
  "plan-work: preview shows total effort"
assert_grep "$PLAN_WORK_SKILL" 'Dependenc' "plan-work: preview shows dependencies"

# --- plan-work: Task size/format/field rules (reuse plan-task) ---
assert_grep "$PLAN_WORK_SKILL" '15.?60' "plan-work: 15–60 minute tasks"
assert_grep "$PLAN_WORK_SKILL" '\*\*Prompt:\*\*' "plan-work: structured Prompt block"
assert_grep "$PLAN_WORK_SKILL" '- \[ \]' "plan-work: checklist format"
assert_grep "$PLAN_WORK_SKILL" '3.?7' "plan-work: 3–7 checklist items"
assert_grep "$PLAN_WORK_SKILL" 'To Do' "plan-work: default status To Do"
assert_grep "$PLAN_WORK_SKILL" 'estimate never implies|does not set status.*Plan|never implies workflow status' \
  "plan-work: estimate never implies Plan status"
assert_grep "$PLAN_WORK_SKILL" 'only if explicitly|only when.*(explicit|set|assign)|do not auto-apply|not propagate' \
  "plan-work: schedules only when explicitly assigned"
assert_grep "$PLAN_WORK_SKILL" 'action|Action verb|action-oriented' "plan-work: action-oriented titles"
assert_grep "$PLAN_WORK_SKILL" 'add-task' "plan-work: creates via add-task"

# --- plan-work: dependencies / cycles / topological order ---
assert_grep "$PLAN_WORK_SKILL" '\*\*Dependencies:\*\*' "plan-work: Dependencies section in descriptions"
assert_grep "$PLAN_WORK_SKILL" 'None|blocker titles|blocker' "plan-work: preview dependency None or titles"
assert_grep "$PLAN_WORK_SKILL" 'topological|dependency order|Create in.*order' \
  "plan-work: create in topological/dependency order"
assert_grep "$PLAN_WORK_SKILL" 'cycle|reject.*cycle|cycles' "plan-work: reject cycles before writes"
assert_grep "$PLAN_WORK_SKILL" 'stable (IDs?|identifiers)|created IDs' \
  "plan-work: use stable IDs after blockers created"

# --- plan-work: Epic-before-Task creation ---
assert_grep "$PLAN_WORK_SKILL" 'add-epic' "plan-work: uses add-epic"
assert_grep "$PLAN_WORK_SKILL" 'add-epic.*--create|--create' "plan-work: add-epic --create"
assert_grep "$PLAN_WORK_SKILL" 'Epic.*before|before Tasks|resolve/create.*Epic|create missing Epic' \
  "plan-work: Epic before Task creation"
assert_grep_any "$PLAN_WORK_SKILL" "plan-work: never dummy Tasks as probes" \
  'never use dummy Tasks|Never create a (throwaway |dummy )?task|no throwaway|not.*probe'

# --- plan-work: Project-scale first-Epic-only ---
assert_grep "$PLAN_WORK_SKILL" 'first actionable Epic|first Epic' \
  "plan-work: Project-scale details first actionable Epic only"
assert_grep "$PLAN_WORK_SKILL" 'placeholder|Do not create placeholder|no placeholder' \
  "plan-work: no placeholder Tasks for later Epics"
assert_grep "$PLAN_WORK_SKILL" 'ordered Epic|Epic roadmap|roadmap' \
  "plan-work: ordered Epic roadmap in Project-scale preview"

# --- plan-work: scope inference (prefer infer; at most one question) ---
assert_grep "$PLAN_WORK_SKILL" 'infer' "plan-work: infers scope"
assert_grep "$PLAN_WORK_SKILL" 'one question|at most one|one clarifying' \
  "plan-work: at most one clarifying question when ambiguous"
assert_grep "$PLAN_WORK_SKILL" 'standalone Task|delegate.*add-task' \
  "plan-work: standalone delegates to add-task contract"

# --- plan-work: bounded context gathering ---
assert_grep "$PLAN_WORK_SKILL" 'CONTEXT\.md' "plan-work: reads CONTEXT.md"
assert_grep "$PLAN_WORK_SKILL" 'README' "plan-work: reads README"
assert_grep "$PLAN_WORK_SKILL" 'git (log|diff|history)' "plan-work: recent git history/diff"
assert_grep "$PLAN_WORK_SKILL" 'directly relevant|\.ai-task-manager|bounded' \
  "plan-work: bounded context only"

# --- plan-work: confirmation / cancellation / change ---
assert_grep "$PLAN_WORK_SKILL" 'Creates nothing|create nothing|creates nothing' \
  "plan-work: cancellation/change creates nothing"
assert_grep "$PLAN_WORK_SKILL" 'regenerat|return.*preview|preview again|updated preview' \
  "plan-work: change regenerates preview"

# --- plan-work: create reporting + partial failure ---
assert_grep "$PLAN_WORK_SKILL" 'ID|created|resolved' "plan-work: reports created/resolved IDs"
assert_grep "$PLAN_WORK_SKILL" 'total (estimate|effort)|Total (Estimate|effort)' \
  "plan-work: reports total estimate"
assert_grep "$PLAN_WORK_SKILL" 'next Epic|awaiting|expand' \
  "plan-work: reports next Epic awaiting expansion when applicable"
assert_grep "$PLAN_WORK_SKILL" 'partial|succeed|stop' \
  "plan-work: partial write failure reports success and stops"

# --- plan-work: durable roadmap path / slug (issue #4) ---
assert_grep "$PLAN_WORK_SKILL" 'work/plans/' "plan-work: roadmap under work/plans/"
assert_grep "$PLAN_WORK_SKILL" 'project-slug|project_slug' "plan-work: project-slug path segment"
assert_grep "$PLAN_WORK_SKILL" 'lowercase|Lowercase' "plan-work: slug lowercase"
assert_grep "$PLAN_WORK_SKILL" 'hyphen' "plan-work: slug hyphenation"
assert_grep "$PLAN_WORK_SKILL" 'canonical.*Project|bound Project name|DEFAULT_PROJECT' \
  "plan-work: slug from canonical bound Project name"
assert_grep "$PLAN_WORK_SKILL" 'roadmap-template\.md|skills/plan-work/roadmap-template' \
  "plan-work: registers roadmap template asset path"
assert_grep "$PLAN_WORK_TEMPLATE" 'roadmap_version' "roadmap-template: roadmap_version field"
assert_grep "$PLAN_WORK_TEMPLATE" 'project_slug' "roadmap-template: project_slug field"
assert_grep "$PLAN_WORK_TEMPLATE" 'local_key' "roadmap-template: local_key field"
assert_grep "$PLAN_WORK_TEMPLATE" 'remote_epic_id' "roadmap-template: remote_epic_id field"
assert_grep "$PLAN_WORK_TEMPLATE" 'remote_task_id' "roadmap-template: remote_task_id field"
assert_grep "$PLAN_WORK_TEMPLATE" 'list-epics' "roadmap-template: list-epics reconciliation"
assert_grep "$PLAN_WORK_TEMPLATE" 'list-tasks' "roadmap-template: list-tasks reconciliation"
assert_not_grep "$PLAN_WORK_TEMPLATE" 'eyJ[A-Za-z0-9_-]{10,}|sk-[A-Za-z0-9]{10,}|SUPABASE_ANON_KEY=|Authorization: Bearer' \
  "roadmap-template: no embedded secrets"

# --- plan-work: roadmap structure / metadata ---
assert_grep "$PLAN_WORK_SKILL" 'roadmap_version' "plan-work: roadmap_version metadata"
assert_grep "$PLAN_WORK_SKILL" 'client_name|canonical Client' "plan-work: records Client name"
assert_grep "$PLAN_WORK_SKILL" 'project_name|canonical Project' "plan-work: records Project name"
assert_grep "$PLAN_WORK_SKILL" 'created_at|ISO-8601|timestamps' "plan-work: created/updated timestamps"
assert_grep "$PLAN_WORK_SKILL" 'updated_at|updated timestamps' "plan-work: updated timestamp"
assert_grep "$PLAN_WORK_SKILL" 'local_key' "plan-work: stable local keys"
assert_grep "$PLAN_WORK_SKILL" 'outcome' "plan-work: Epic outcome"
assert_grep "$PLAN_WORK_SKILL" 'boundar|non-goals|non goals' "plan-work: Epic boundaries/non-goals"
assert_grep "$PLAN_WORK_SKILL" 'acceptance' "plan-work: Epic acceptance criteria"
assert_grep "$PLAN_WORK_SKILL" 'remote_epic_id' "plan-work: remote Epic ID field"
assert_grep "$PLAN_WORK_SKILL" 'remote_task_id' "plan-work: remote Task ID field"
assert_grep "$PLAN_WORK_SKILL" 'depends_on_local|depends_on_remote|dependency local' \
  "plan-work: dependency local keys / remote IDs"

# --- plan-work: state machine ---
assert_grep "$PLAN_WORK_SKILL" 'roadmap' "plan-work: Epic state roadmap"
assert_grep "$PLAN_WORK_SKILL" 'detailed' "plan-work: Epic state detailed"
assert_grep "$PLAN_WORK_SKILL" 'creating' "plan-work: Epic state creating"
assert_grep "$PLAN_WORK_SKILL" 'created' "plan-work: Epic/Task state created"
assert_grep "$PLAN_WORK_SKILL" 'partial' "plan-work: Epic state partial"
assert_grep "$PLAN_WORK_SKILL" 'planned' "plan-work: Task state planned"
assert_grep "$PLAN_WORK_SKILL" 'Allowed transitions|allowed transitions|→' \
  "plan-work: documents allowed state transitions"
assert_grep "$PLAN_WORK_TEMPLATE" 'roadmap \| detailed \| creating \| created \| partial|roadmap.*detailed.*creating' \
  "roadmap-template: Epic state vocabulary"
assert_grep "$PLAN_WORK_TEMPLATE" 'planned \| created|planned.*created' \
  "roadmap-template: Task state vocabulary"

# --- plan-work: atomic write / checkpoint ---
assert_grep "$PLAN_WORK_SKILL" 'atomic|rename' "plan-work: atomic write (temp + rename)"
assert_grep "$PLAN_WORK_SKILL" 'temporary|temp file|\.tmp' "plan-work: temporary file before rename"
assert_grep "$PLAN_WORK_SKILL" 'checkpoint' "plan-work: checkpoint after remote success"
assert_grep "$PLAN_WORK_SKILL" 'truncated' "plan-work: never leave truncated roadmap"
assert_grep "$PLAN_WORK_SKILL" 'only after.*confirm|after.*confirmation|before confirmation' \
  "plan-work: roadmap write only after confirmation"
assert_grep "$PLAN_WORK_SKILL" 'unchanged|leave.*roadmap' \
  "plan-work: rejection leaves roadmap unchanged"

# --- plan-work: initial Project-scale flow ---
assert_grep "$PLAN_WORK_SKILL" 'first actionable Epic|first Epic' \
  "plan-work: initial flow details first actionable Epic"
assert_grep "$PLAN_WORK_SKILL" 'placeholder|Do not create placeholder|no placeholder' \
  "plan-work: no placeholder Tasks for later Epics"
assert_grep "$PLAN_WORK_SKILL" 'Initial Project-scale|Project-scale flow|ordered Epic roadmap' \
  "plan-work: initial Project-scale algorithm present"
assert_grep "$PLAN_WORK_SKILL" 'Remaining roadmap|next Epic|awaiting' \
  "plan-work: reports remaining Epics / next expansion"

# --- plan-work: expansion flow ---
assert_grep "$PLAN_WORK_SKILL" 'expand next Epic|plan next Epic' \
  "plan-work: expand next Epic trigger"
assert_grep "$PLAN_WORK_SKILL" 'named Epic|named expansion' \
  "plan-work: named Epic expansion"
assert_grep "$PLAN_WORK_SKILL" 'delta preview' \
  "plan-work: mandatory delta preview on expansion"
assert_grep "$PLAN_WORK_SKILL" 'Later expansion|expansion flow' \
  "plan-work: later expansion algorithm"
assert_grep "$PLAN_WORK_SKILL" 'preserve.*created|Preserv.*created|already-`?created`?' \
  "plan-work: preserves already-created Task records/IDs"
assert_grep "$PLAN_WORK_SKILL" 'fail closed|Ambigu' \
  "plan-work: expansion ambiguity fails closed"
assert_grep "$PLAN_WORK_SKILL" 'refresh.*context|bounded.*refresh|adapt to current' \
  "plan-work: expansion refreshes bounded repository context"

# --- plan-work: list-epics / list-tasks JSON reconciliation ---
assert_grep "$PLAN_WORK_SKILL" 'list-epics' "plan-work: list-epics reconciliation"
assert_grep "$PLAN_WORK_SKILL" 'list-tasks' "plan-work: list-tasks reconciliation"
assert_grep "$PLAN_WORK_SKILL" 'list-epics.*--json|--json' "plan-work: list-epics --json"
assert_grep "$PLAN_WORK_SKILL" 'list-tasks.*--json|--json' "plan-work: list-tasks --json"
assert_grep "$PLAN_WORK_SKILL" 'epic_id' "plan-work: uses epic_id from JSON"
assert_grep "$PLAN_WORK_SKILL" 'task_id' "plan-work: uses task_id from JSON"
assert_grep "$PLAN_WORK_SKILL" 'before.*(every|write|retry)|before every write' \
  "plan-work: reconcile before writes/retries"

# --- plan-work: unique adoption / conflicts / drift ---
assert_grep "$PLAN_WORK_SKILL" 'unique.*case-insensitive|case-insensitive.*match' \
  "plan-work: Epic unique case-insensitive name adoption"
assert_grep "$PLAN_WORK_SKILL" 'unique.*title|exact.*title|normalized title' \
  "plan-work: Task unique exact title adoption"
assert_grep "$PLAN_WORK_SKILL" 'fail closed' "plan-work: fail closed on conflicts"
assert_grep "$PLAN_WORK_SKILL" 'drift' "plan-work: reports drift"
assert_grep "$PLAN_WORK_SKILL" 'never guess|do not silently|never overwrite|not silently recreat' \
  "plan-work: never guess/overwrite/silent recreate"
assert_grep "$PLAN_WORK_SKILL" 'do (\*\*)?not(\*\*)? delete|not delete|Never delete' \
  "plan-work: does not delete remote drift records"

# --- plan-work: partial retry / dependency safety ---
assert_grep "$PLAN_WORK_SKILL" 'partial' "plan-work: partial failure state"
assert_grep "$PLAN_WORK_SKILL" 'retry' "plan-work: retry after partial failure"
assert_grep "$PLAN_WORK_SKILL" 'skip.*already|already confirmed|continue from' \
  "plan-work: retry skips confirmed records"
assert_grep "$PLAN_WORK_SKILL" 'topological|dependency order|dependency-safe' \
  "plan-work: dependency-safe create order"
assert_grep "$PLAN_WORK_SKILL" 'cycle' "plan-work: reject dependency cycles"

# --- plan-work: secret exclusion ---
assert_grep "$PLAN_WORK_SKILL" 'credentials|API keys|Authorization' \
  "plan-work: secrets policy present"
assert_grep "$PLAN_WORK_SKILL" 'roadmap' "plan-work: secrets policy covers roadmaps"
assert_not_grep "$PLAN_WORK_SKILL" 'eyJ[A-Za-z0-9_-]{10,}|sk-[A-Za-z0-9]{10,}' \
  "plan-work: no embedded credential-like tokens"

# --- plan-work: boundaries (no app/schema/UI changes from this skill) ---
assert_grep "$PLAN_WORK_SKILL" 'Flutter|database|schema|Do not modify Task Manager' \
  "plan-work: boundaries exclude app/schema/UI mutation"
assert_grep "$PLAN_WORK_SKILL" 'no.*delete|not.*delete|direct remote deletes' \
  "plan-work: no direct remote deletes"

# --- binding resume behavioral contract (skill text as executable spec) ---
assert_grep "$ADD_SKILL" 'preserve|preserves|preserving' "add-task: preserve request language"
assert_grep "$PLAN_SKILL" 'preserve|preserves|preserving' "plan-task: preserve request language"
assert_grep "$PLAN_WORK_SKILL" 'preserve|preserves|preserving' "plan-work: preserve request language"

# Interactive success path: run setup, then continue original flow without re-asking goal
for skill_file in "$ADD_SKILL" "$PLAN_SKILL" "$PLAN_WORK_SKILL"; do
  name="$(basename "$(dirname "$skill_file")")"
  # Must not invent hierarchy when binding missing non-interactively
  assert_grep_any "$skill_file" "$name: non-interactive never infers hierarchy" \
    'never (prompt|infer|guess)|do not (prompt|infer|guess)|Never (prompt|infer|guess|silently)' \
    'never create hierarchy|do not.*create hierarchy|Never invent hierarchy'
done

# Hierarchy ancestry fail-closed
for skill_file in "$ADD_SKILL" "$PLAN_SKILL" "$PLAN_WORK_SKILL"; do
  name="$(basename "$(dirname "$skill_file")")"
  assert_grep "$skill_file" 'ambiguous|fail safely|fail closed|fail-closed|Never invent hierarchy' \
    "$name: hierarchy ambiguity fails closed"
done

# --- frontmatter ---
assert_grep "$ADD_SKILL" '^name: add-task' "add-task: frontmatter name"
assert_grep "$PLAN_SKILL" '^name: plan-task' "plan-task: frontmatter name"
assert_grep "$PLAN_WORK_SKILL" '^name: plan-work' "plan-work: frontmatter name (repeat)"

[[ "$fail" -eq 0 ]] || { echo "=== FAILED ($fail) ==="; exit 1; }
echo "=== ALL OK ==="
