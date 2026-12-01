#!/usr/bin/env bash
# Runs one CI check and records its result for the summary on the run's page
# (see .github/workflows/ci.yml). Prints the check's own output as it runs.
# Usage: tool/ci_check.sh <package> "<what is checked>" <command...>
#   run from the repository root; the command runs inside <package>.
# Locally it just runs the command (no summary file is written).
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
package="$1"; what="$2"; shift 2

log="$(mktemp)"
start=$SECONDS
(cd "$root/$package" && "$@") 2>&1 | tee "$log"
status=${PIPESTATUS[0]}
secs=$((SECONDS - start))

# A short result from the tool's last line: the test count, or what analysis found.
detail="$(grep -Eo '\+[0-9]+( ~[0-9]+)?( -[0-9]+)?: (All tests passed!|Some tests failed\.)' "$log" | tail -1)"
[[ -z "$detail" ]] && detail="$(grep -Eo 'No issues found!|[0-9]+ issues? found' "$log" | tail -1)"
detail="${detail//|/\\|}"
rm -f "$log"

if [[ -n "${CI_RESULTS:-}" ]]; then
  if [[ $status -eq 0 ]]; then mark="✅"; else mark="❌"; fi
  printf '| %s | `%s` | %s | %s | %ss |\n' "$mark" "$package" "$what" "$detail" "$secs" >> "$CI_RESULTS"
fi
exit "$status"
