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
mkdir -p "$work/old/src"
cp "$k" "$work/old/kiln"; cp "$home/src/kiln.vibe" "$work/old/src/"
want "Vibe too old"      2 "Kiln needs Vibe"         -- env KILN_VIBEC=false "$work/old/kiln" help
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
want "zero radius"       1 'part "bead" has no surface' -- "$k" build "$b/point.vibe" --out "$work"
want "collapsed mesh"    1 'part "line" has no surface' -- "$k" build "$b/line.vibe" --out "$work" --no-pictures
want "flat box"          1 'part "plate" is flat. Give it a positive thickness' -- "$k" build "$b/flat_box.vibe" --out "$work"
want "flat disc"         1 'part "disc" is flat. Give it a positive thickness' -- "$k" build "$b/flat_disc.vibe" --out "$work" --no-pictures
want "open mesh warned"  0 "is not closed"           -- "$k" build "$b/open.vibe" --out "$work"
want "keeps all"         0 "8664 triangles"          -- "$k" build "$b/solid.vibe" --out "$work" --full
rm -rf "$work/bare"
want "no pictures"       0 "s for the file"          -- "$k" build "$b/good.vibe" --out "$work/bare" --large --no-pictures
if [ "$(ls "$work/bare")" = "good.glb" ] && cmp "$work/good.glb" "$work/bare/good.glb"; then echo "ok   writes only the same .glb"
else echo "FAIL writes only the .glb"; ls "$work/bare"; bad=1; fi

# joins NAME EXIT_CODE TEXT LINE...: a model of a box and an open cup, and then these lines
joins() {
    name=$1; code=$2; text=$3; shift 3
    f="$work/join-$(printf '%s' "$name" | tr ' ' '-').vibe"
    cat > "$f" <<'END'
<<"kiln.vibe"

@ model (k *%Kiln) v {
  $ red s64 = k.paint(0xC8412E, 0.4)
  $ rz [12]f32 = [0.0, 0.0,  30.0, 0.0,  30.0, 60.0,  27.0, 60.0,  27.0, 5.0,  0.0, 5.0]
  $ cup s64 = k.part("cup", mesh_lathe(&rz[0], 6, 64), red)
  $ peg s64 = k.part("peg", mesh_cylinder(4.0, 20.0, 24), red)
END
    printf '  %s\n' "$@" >> "$f"
    echo "}" >> "$f"
    want "$name" "$code" "$text" -- "$k" build "$f" --out "$work"
}
joins "tilted flat disc"  1 'part "washer" is flat'        '$~ m %Mesh = mesh_cylinder(8.0, 0.0, 24)' 'mesh_rotate_x(&m, 31.0)' 'mesh_rotate_y(&m, 17.0)' 'k.part("washer", m, red)'
joins "thin solid"        0 'closed     3 of 3'            'k.part("foil", mesh_box(20.0, 12.0, 0.000001), red)'
joins "flat open sheet"   0 'closed     2 of 3'            '$~ m %Mesh = mesh_box(20.0, 12.0, 1.0)' 'm.nt = 2' 'k.part("label", m, red)'
joins "a join"            0 "nothing: every piece"         'k.place(k.bottom(peg, 0.0, 0.0), k.side(cup, 0.0, 0.5), SINK)'
joins "misses the part"   1 'part "peg" has no surface 9.0 mm right'  'k.top(peg, 9.0, 0.0)'
joins "no such part"      1 "there is no part number 7"    'k.side(7, 0.0, 0.5)'
joins "height in mm"      1 'part "cup" goes from 0'       'k.side(cup, 0.0, 30.0)'
joins "open part"         1 'part "lid" is open'           '$~ m %Mesh = mesh_box(9.0, 9.0, 9.0)' 'm.nt -= 1' 'k.side(k.part("lid", m, red), 0.0, 0.5)'
joins "spot out of date"  1 'part "peg" has moved'         '$ s %Spot = k.top(peg, 0.0, 0.0)' 'k.place(k.bottom(peg, 0.0, 0.0), k.side(cup, 0.0, 0.5), SINK)' 'k.place(s, k.side(cup, 90.0, 0.5), SINK)'
joins "onto itself"       1 'both spots are on part "peg"' 'k.place(k.bottom(peg, 0.0, 0.0), k.top(peg, 0.0, 0.0), SINK)'
joins "sunk without end"  1 'part "peg" has a point that is not a sensible number' '$~ none = 0.0' 'k.place(k.bottom(peg, 0.0, 0.0), k.side(cup, 0.0, 0.5), 1.0 / none)'
joins "sunk by no number" 1 'part "peg" has a point that is not a sensible number' '$~ none = 0.0' 'k.place(k.bottom(peg, 0.0, 0.0), k.side(cup, 0.0, 0.5), none / none)'
joins "bar inside out"    1 "can't leave \"cup\" that way"  'k.bar("rail", k.side(cup, 0.0, 0.5), k.side(cup, 180.0, 0.5), 2.0, 0.0, SINK, red)'
joins "thin wall"         0 'the end of "peg" is not inside "cup"' 'k.place(k.bottom(peg, 0.0, 0.0), k.side(cup, 0.0, 0.5), 4.0)'
joins "bar too wide"      0 'the end of "grip" is not inside "cup"' 'k.bar("grip", k.side(cup, 0.0, 0.8), k.side(cup, 0.0, 0.3), 9.0, 25.0, SINK, red)'
joins "too few copies"    1 'part "peg" can be repeated'   'k.around(peg, cup, 1)'

wait
for f in "$here"/test_*.vibe; do
    n=$(basename "$f" .vibe)
    echo "== $n"
    if tail -1 "$work/$n.log" | grep -q "^ok   $n"; then echo "ok   $n"; else cat "$work/$n.log"; bad=1; fi
done

# validate FILE: the glTF validator must find no errors in it; warnings are listed with their count
validate() {
    report=$("$validator" -o "$1" 2>/dev/null); rc=$?
    found=$(printf '%s\n' "$report" | awk -F '"' '/"code":/ { c = $4 } /"severity": [01]/ { n[c]++ } END { for (c in n) printf " %s x%d", c, n[c] }')
    if [ "$rc" -eq 0 ] && printf '%s' "$report" | grep -qF '"numErrors": 0'; then echo "ok   $(basename "$1") in the glTF validator, warnings:${found:- none}"
    else echo "FAIL $(basename "$1") in the glTF validator (exit $rc):$found"; bad=1; fi
}
echo "== the examples"
validator=${KILN_GLTF_VALIDATOR:-$(command -v gltf_validator)}
for f in "$home"/examples/*.vibe; do
    n=$(basename "$f" .vibe)
    want "$n builds"               0 "  model  "      -- "$k" build "$f" --out "$work" --no-pictures
    want "$n.glb has true numbers" 0 "ok    $n.glb"   -- "$work/test_export" "$work" "$work/$n.glb"
    [ -z "$validator" ] || validate "$work/$n.glb"
done
[ -n "$validator" ] || echo "skipped the glTF validator: put gltf_validator on your PATH or set KILN_GLTF_VALIDATOR to its path"

[ "$bad" -eq 0 ] && echo "all tests passed" || echo "some tests FAILED"
exit "$bad"
