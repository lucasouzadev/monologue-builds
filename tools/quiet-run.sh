#!/usr/bin/env bash
# Runs a command from the private source WITHOUT echoing its output: this
# repository is public, and test/compiler output can quote source lines.
# Prints only the exit status, counters and failing file/test names. Set
# VERBOSE=1 to print the whole log (author's explicit choice, per run).
# Usage: quiet-run.sh "<label>" <command...>
set -uo pipefail
label="$1"; shift
log="$(mktemp)"
trap 'rm -f "$log"' EXIT
"$@" >"$log" 2>&1
code=$?
if [ "$code" -eq 0 ]; then
  echo "PASS  $label"
  grep -E '^\s*(Test Files|Tests|Test Suites:|Tests:)\s|^# (tests|pass|fail) ' "$log" | cut -c1-120 || true
  exit 0
fi
# eslint: "file:line:col  rule" for every error, never the message (eslint quotes source code in it, and in a multi-line message the rule id
# sits after the code excerpt). The structured report is the only safe way to read the rule, so lint, once it has failed, runs again with
# the JSON formatter and only paths, positions and rule ids (checked against a strict pattern) are printed.
lint_detail() {
  local report; report="$(mktemp)"
  pnpm exec eslint . --quiet -f json >"$report" 2>/dev/null
  node - "$report" "$PWD" <<'JS' || echo "(no per-error detail: eslint returned no report)"
const [file, root] = process.argv.slice(2);
const report = JSON.parse(require("fs").readFileSync(file, "utf8"));
const rows = [];
for (const f of report) {
  const path = (f.filePath.startsWith(root + "/") ? f.filePath.slice(root.length + 1) : f.filePath).replace(/[^\x20-\x7e]/g, "?");
  for (const m of f.messages) {
    if (m.severity !== 2) continue;
    const rule = m.ruleId && /^[@a-z0-9/_-]{1,80}$/.test(m.ruleId) ? m.ruleId : m.fatal ? "parse-error" : "unknown-rule";
    rows.push(`  ${path}:${m.line}:${m.column}  ${rule}`);
  }
}
console.log(`eslint: ${rows.length} error(s)`);
console.log(rows.slice(0, 40).join("\n"));
if (rows.length > 40) console.log(`  ... +${rows.length - 40} more`);
JS
  rm -f "$report"
}

echo "::error title=$label::failed with exit code $code"
if [ "${VERBOSE:-}" = 1 ]; then cat "$log"; exit "$code"; fi
{
  grep -E '^\s*(Test Files|Tests|Test Suites:|Tests:)\s|^# (tests|pass|fail) ' "$log"
  grep -E '^not ok ' "$log" | cut -c1-120
  grep -E '^\s*(FAIL|×|✗)\s' "$log"
  grep -oE '[^ ]+\([0-9]+,[0-9]+\): error TS[0-9]+' "$log"
  grep -E '^(ERROR|FAILED|AssertionError)' "$log" | cut -c1-100
} 2>/dev/null | cut -c1-200 | head -40
if [ "$label" = lint ]; then lint_detail; fi
echo "(details withheld: this log is public. Re-run with verbose=true if you accept that.)"
exit "$code"
