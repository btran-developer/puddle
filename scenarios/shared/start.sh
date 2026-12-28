# For the start of each scenario, which sources it: empties the test copy, and opens it for the agent. The runner sets PROJECT and RUN, and stops whatever is left running.
set -euo pipefail
test_copy="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/dist/test"
puddle="$test_copy/Puddle.app/Contents/MacOS/Puddle"
if [[ ! -x "$puddle" ]]; then echo "no test copy yet. Run scripts/build.sh --test" >&2; exit 1; fi
if pgrep -f "$puddle" >/dev/null; then echo "the test copy is still open" >&2; exit 1; fi
rm -rf "$test_copy/data"

open_puddle() {
  "$puddle" --test-skill "$PROJECT"
  "$puddle" --test-state >"$RUN/state-before.json"
  # Allowed from the start, because nobody is there to answer the question.
  "$puddle" -allowedProjects "(\"$PROJECT\")" >"$RUN/puddle.log" 2>&1 </dev/null &
  for _ in {1..50}; do
    if (cd "$PROJECT" && "$test_copy/Puddle.app/Contents/Helpers/puddle" notes) >"$RUN/notes-before.txt" 2>/dev/null; then return 0; fi
    sleep 0.2
  done
  echo "the test copy didn't answer" >&2
  return 1
}
