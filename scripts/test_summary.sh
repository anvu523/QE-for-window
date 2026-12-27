#!/usr/bin/env bash
# Sum up the logs of 4_test.sh; fails if a test failed that is not listed in
# tests/known_deviations.txt, or if a test directory did not finish.
. "$(dirname "$0")/env.sh"
cd "$TESTS/logs" || exit 1
out=$TESTS/summary.txt
bad=0
: > "$out.failed"     # "log of the test directory, test" for each unexpected failure
{
  if [ -f unit.log ]; then
    line=$(grep -E 'tests passed' unit.log | tail -n 1)
    echo "unit tests: ${line:-did not run}"
    grep -qE '100% tests passed' unit.log || echo "BAD"
  fi
  ls | grep -E '\.log$' | grep -vx 'unit.log' | sort | xargs -r awk -F'\t' -v variant="$QE_VARIANT" -v list="$out.failed" '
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
      if (!done) { printf "%s: DID NOT FINISH\nBAD\n", dir; printf "%s\t\n", dir > list; return }
      for (i = 1; i <= nf; i++)
        if (failed[i] in known) { printf "  known deviation: %s\n", failed[i]; nknown[g]++ }
        else { printf "  FAILED: %s\nBAD\n", failed[i]; printf "%s\t%s\n", dir, failed[i] > list }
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

# What the run of each unexpected failure printed last: a log of this script
# (on GitHub, the log of the job) then shows why, without the files of the test
last_lines() { tail -n "$1" "$2" | cut -c1-200 | sed 's/^/  | /'; }   # how many, file
ends_of() { # log of the test directory, test as testcode names it (empty: the directory did not finish)
  local t=$1 name=$2 d input args stem f
  case "$t" in
    plugins)   return 0 ;;                 # its log has what the programs printed
    environ-*) d=$TESTS/environ-suite/${t#environ-} ;;
    *)         d=$TESTS/test-suite/$t ;;
  esac
  if [ -z "$name" ]; then
    echo "--- $t: end of the log"
    last_lines 8 "$t.log"
    f=$(ls -t "$d"/test.out.* 2>/dev/null | head -n 1)      # the run that was going on
    [ -n "$f" ] || return 0
    stem=${f##*/test.out.}
  else
    # "directory - input" or "directory - input (arg(s): arguments)"; testcode
    # calls the files test.out.DATE.inp=INPUT[.args=ARGUMENTS], with _ for blanks
    input=${name#* - }; args=""
    case "$input" in
      *" (arg(s): "*")") args=${input#* (arg(s): }; args=${args%)}; input=${input%% (arg(s): *} ;;
    esac
    stem="*.inp=$input${args:+.args=$args}"; stem=${stem// /_}; stem=${stem//\//_}
  fi
  # $stem without quotes: its * stands for the date
  for f in "$d"/test.out.$stem "$d"/test.err.$stem; do
    [ -s "$f" ] || continue
    echo "--- ${name:-$t}: end of ${f##*/}"
    last_lines 25 "$f"
  done
  # QE's file of error messages, once for a directory
  case " $crash_shown " in *" $t "*) return 0 ;; esac
  crash_shown="$crash_shown $t"
  if [ -s "$d/CRASH" ]; then
    echo "--- $t: end of CRASH (the errors of all runs in that folder)"
    last_lines 12 "$d/CRASH"
  fi
}
crash_shown=""
n=0     # directories that did not finish: all of them
while IFS=$'\t' read -r t name; do
  if [ -z "$name" ]; then n=$((n+1)); ends_of "$t" ""; fi
done < "$out.failed"
m=0     # tests that failed: the first ten
while IFS=$'\t' read -r t name; do
  [ -n "$name" ] || continue
  m=$((m+1))
  if [ $m -le 10 ]; then ends_of "$t" "$name"; fi
done < "$out.failed"
if [ $m -gt 10 ]; then echo "--- $((m-10)) more failures: see the files of the tests"; fi
if [ $((n+m)) -gt 0 ]; then echo "---"; fi
rm -f "$out.failed"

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
