#!/bin/sh
# Runs every test: sh tests/run.sh. Exits 1 if any fails. Results go in out/tests.
set -u
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
home=${here%/*}
work="$home/out/tests"
mkdir -p "$work"
bad=0

if [ -n "${KILN_VIBEC:-}" ]; then vibec=$KILN_VIBEC
elif [ -x "$home/../vibe/vibec" ]; then vibec="$home/../vibe/vibec"
else vibec=vibec; fi

# the test programs run side by side; each writes its own log
for f in "$here"/test_*.vibe; do
    n=$(basename "$f" .vibe)
    ( if "$vibec" "$f" -I "$home/lib" -o "$work/$n" && "$work/$n" "$work"; then echo "ok   $n"; else echo "FAIL $n"; fi ) > "$work/$n.log" 2>&1 &
done

# want NAME EXIT_CODE TEXT -- COMMAND: the command must end with that code and print that text
want() {
    name=$1; code=$2; text=$3; shift 4
    got=$("$@" 2>&1); rc=$?
    if [ "$rc" -eq "$code" ] && printf '%s' "$got" | grep -qF -- "$text"; then echo "ok   $name"
    else echo "FAIL $name (exit $rc, wanted $code and \"$text\")"; printf '%s\n' "$got" | tail -5; bad=1; fi
}
echo "== the kiln command"
b="$here/bad"
k="$home/kiln"
want "help"              0 "kiln build"              -- "$k" help
want "unknown command"   2 "no command called"       -- "$k" bake
want "missing file"      1 "no file called"          -- "$k" build nowhere.vibe
want "bad option value"  2 "whole number"            -- "$k" build x.vibe --time soon
want "a good model"      0 "closed     2 of 2"       -- "$k" build "$b/good.vibe" --out "$work"
want "does not compile"  1 "did not compile"         -- "$k" build "$b/typo.vibe" --out "$work"
want "never ends"        1 "longer than 3 s"         -- "$k" build "$b/forever.vibe" --out "$work" --time 3
want "eats memory"       1 "MB"                      -- "$k" build "$b/hungry.vibe" --out "$work" --memory 256 --time 20
want "no parts"          1 "no parts"                -- "$k" build "$b/empty.vibe" --out "$work"
want "crash names line"  1 "crash.vibe:"             -- "$k" build "$b/crash.vibe" --out "$work"
want "says what joins"   0 "nothing: every piece" -- "$k" build "$b/good.vibe" --out "$work"
want "says what floats"  0 "FLOATING: knob, nearest is block, 5.0 mm away" -- "$k" build "$b/floating.vibe" --out "$work"
want "words in a file"   0 "slice      at z"       -- cat "$work/floating.txt"
want "open mesh warned"  0 "is not closed"           -- "$k" build "$b/open.vibe" --out "$work"

wait
for f in "$here"/test_*.vibe; do
    n=$(basename "$f" .vibe)
    echo "== $n"
    if tail -1 "$work/$n.log" | grep -q "^ok   $n"; then echo "ok   $n"; else cat "$work/$n.log"; bad=1; fi
done

[ "$bad" -eq 0 ] && echo "all tests passed" || echo "some tests FAILED"
exit "$bad"
