#!/usr/bin/env bash
# Sum up the logs of 4_test.sh; fails if a test failed that is not listed in
# tests/known_deviations.txt, or if a test directory did not finish.
. "$(dirname "$0")/env.sh"
cd "$TESTS/logs" || exit 1
out=$TESTS/summary.txt
bad=0
{
  if [ -f unit.log ]; then
    line=$(grep -E 'tests passed' unit.log | tail -n 1)
    echo "unit tests: ${line:-did not run}"
    grep -qE '100% tests passed' unit.log || echo "BAD"
  fi
  ls | grep -E '\.log$' | grep -vx 'unit.log' | sort | xargs -r awk -F'\t' -v variant="$QE_VARIANT" '
    FILENAME == ARGV[1] {                      # the list of known deviations
      if ($0 !~ /^#/ && ($1 == variant || $1 == "all")) known[$2] = 1
      next
    }
    FNR == 1 {
      if (dir != "") finish(); dir = FILENAME; sub(/\.log$/, "", dir); done = 0; nf = 0
      g = (dir == "plugins" ? 3 : (dir ~ /^environ-/ ? 2 : 1))   # which set of tests
    }
    /: \*\*FAILED\*\*\.$/ { name = $0; sub(/: \*\*FAILED\*\*\.$/, "", name); failed[++nf] = name }
    /^All done\./ {
      done = 1
      n = split($0, w, " ")
      for (i = 1; i <= n; i++) if (w[i] == "out" && w[i+1] == "of") { p = w[i-1]; t = w[i+2] }
      passed[g] += p; total[g] += t
      if (p != t) printf "%s: %d of %d passed\n", dir, p, t
    }
    function finish(   i) {
      if (!done) { printf "%s: DID NOT FINISH\nBAD\n", dir; return }
      for (i = 1; i <= nf; i++)
        if (failed[i] in known) { printf "  known deviation: %s\n", failed[i]; nknown[g]++ }
        else printf "  FAILED: %s\nBAD\n", failed[i]
    }
    END {
      if (dir != "") finish()
      title[1] = "test-suite"; title[2] = "Environ test-suite"; title[3] = "plugin checks"
      for (g = 1; g <= 3; g++) if (total[g] > 0)
        printf "%s (%s): %d of %d tests passed, %d known deviations\n", title[g], variant, passed[g], total[g], nknown[g]
    }' "$REPO/tests/known_deviations.txt"
} > "$out.tmp"
grep -qx BAD "$out.tmp" && bad=1
grep -vx BAD "$out.tmp" > "$out"; rm -f "$out.tmp"
cat "$out"
if [ "${GITHUB_ACTIONS:-}" = true ]; then
  # on GitHub: the summary on the page of the run, and each unexpected
  # failure as an annotation, with what differs
  { echo "### $QE_VARIANT"; echo '```'; cat "$out"; echo '```'; } >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
  grep -E '^  FAILED: |: DID NOT FINISH$' "$out" | while IFS= read -r line; do
    name=${line#  FAILED: }
    detail=$(grep -hF -A4 -- "$name: **FAILED**." ./*.log 2>/dev/null | sed 1d |
      sed '/^[[:space:]]*$/,$d' | tr -s ' \n' ' ' | cut -c1-300)
    echo "::error title=test-suite ($QE_VARIANT)::${line#  } $detail"
  done
fi
exit $bad
