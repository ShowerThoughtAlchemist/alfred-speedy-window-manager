#!/bin/zsh -f
# Tests that need no Accessibility access: the wm list, code lookup, Undo's history, the package,
# and the picker and switcher lists built from fake window data. Run with `./build.sh check` (it builds build/wmtool first).
cd "${0:A:h}/.."
root=$PWD bin="$root/build/wmtool" fx="$root/tests/fixtures" tmp="$root/tests/tmp"
[[ -x $bin ]] || { echo "Build first: ./build.sh check"; exit 1; }
rm -rf "$tmp"; mkdir -p "$tmp"
pass=0 fail=0
check() { # name expected actual
  if [[ $2 == "$3" ]]; then (( pass++ )); else (( fail++ )); print -r -- "FAIL $1: expected '$2', got '$3'"; fi
}
get() { plutil -extract "$1" raw -o - - 2>/dev/null }   # read a value from JSON on stdin
wm() { (cd workflow && "$bin" "$@") }

# wm list: exact code first, md combos, word search
for q a in l left-half r right-half c center ft first-third ctt center-two-thirds lqq second-fourth rqqq last-three-fourths \
           tl top-left th top-half am almost-maximize max maximize up vhalf:top dwn vhalf:bottom md display:other mdr display:right \
           '?' help help help maxi maximize; do
  check "list $q" $a "$(wm list $q | get items.0.arg)"
done
check "list md l"     display:other:left-half       "$(wm list 'md l' | get items.0.arg)"
check "list mdr ltt"  display:right:last-two-thirds "$(wm list 'mdr ltt' | get items.0.arg)"
check "md combo name" "Move to Other Display  ·  Centre Two Thirds  (md ctt)" "$(wm list 'md ctt' | get items.0.title)"
check "list smaller"  smaller                       "$(wm list smaller | get items.0.arg)"
check "list sm"       smaller                       "$(wm list sm | get items.0.arg)"
check "list bigger"   larger                        "$(wm list bigger | get items.0.arg)"
check "list big"      larger                        "$(wm list big | get items.0.arg)"
check "list larger"   larger                        "$(wm list larger | get items.0.arg)"
check "bigger title"  Bigger                        "$(wm list bigger | get items.0.title)"
check "list vm"       "No minimised windows" "$(wm list vm | get items.0.title)"
check "vm item"       "vm " "$(wm list 'bring back' | get items.0.autocomplete)"
check "list und"      undo "$(wm list und | get items.0.arg)"
check "list restore"  undo "$(wm list restore | get items.0.arg)"
check "list tile"     tile-all                      "$(wm list tile | get items.0.arg)"
check "list m"        maximize                      "$(wm list m | get items.0.arg)"
check "list m then md" display:other                "$(wm list m | get items.1.arg)"
check "list cp"       center-prominently            "$(wm list cp | get items.0.arg)"
check "list c"        center                        "$(wm list c | get items.0.arg)"
check "list top half" top-half "$(wm list 'top half' | get items.0.arg)"
# th is Top Half's code; the thirds are still there underneath, and one more letter brings them back to the top
check "th then thirds" yes "$(wm list th | grep -q 'first-third' && echo yes)"
check "list thi"      first-third "$(wm list thi | get items.0.arg)"
check "list t"        top-left    "$(wm list t | get items.0.arg)"
check "md th"         display:other:top-half "$(wm list 'md th' | get items.0.arg)"
check "md th name"    "Move to Other Display  ·  Top Half  (md th)" "$(wm list 'md th' | get items.0.title)"
check "wp th"         top-half "$(wm list th push | get items.0.arg)"
# Every layout has a code. Each code, second spelling and md combination finds its own row first.
for q a in bh bottom-half ch center-half lh left-half rh right-half tlq top-left trq top-right blq bottom-left brq bottom-right BRQ bottom-right \
           tls top-left-sixth tcs top-center-sixth trs top-right-sixth bls bottom-left-sixth bcs bottom-center-sixth brs bottom-right-sixth \
           ta tile-all ca cascade-all caa cascade-active-app; do
  check "list $q" $a "$(wm list $q | get items.0.arg)"
  check "resolve $q" $a "$(wm resolve $q)"
done
for q a in 'md bh' display:other:bottom-half 'mdl ch' display:left:center-half 'md lh' display:other:left-half 'md tl' display:other:top-left \
           'mdr brq' display:right:bottom-right 'mdu tcs' display:up:top-center-sixth 'mdd left-half' display:down:left-half; do
  check "list $q" $a "$(wm list "$q" | get items.0.arg)"
done
check "md only layouts" "" "$(wm list 'md max' | get items.0.arg | grep '^display:other:')"
check "md corner name"  "Move to Other Display  ·  Bottom Right Quarter  (md brq)" "$(wm list 'md brq' | get items.0.title)"
check "md corner sub"   "The window behind fills this display (⌥: it stays put)" "$(wm list 'md brq' | get items.0.subtitle)"
check "md half sub"     "The top window there takes the rest; the window behind fills this display (⌥: it stays put)" "$(wm list 'md bh' | get items.0.subtitle)"
check "wp md corner"    "Moves only this window; the window behind stays put" "$(wm list 'md brq' push | get items.0.subtitle)"
check "spot corner"     "2880 745 960 720" "$(wm spot bottom-right '1920 25 1920 1440')"
check "spot sixth"      "2560 25 640 720"  "$(wm spot top-center-sixth '1920 25 1920 1440')"
# No two codes clash, every code opens its own row, and only actions that aren't layouts go without one
check "codes" "ok" "$(cd workflow && python3 -I - "$bin" <<'PY'
import json, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
items = json.load(open("items.json"))["items"]
second = dict(re.findall(r'"(\w+)": "(\w+)"', re.search(r"let otherCodes.*?= \[(.*?)\]", open("wmtool.swift").read()).group(1)))
codes = {}
bad = []
for i in items:
    c = i.get("autocomplete", "").strip()
    if not c: continue
    if c in codes: bad.append("twice: " + c)
    codes[c] = i
    if "(" + c not in i["title"]: bad.append("not in title: " + c)
for s, c in second.items():
    if s in codes: bad.append("second spelling is also a code: " + s)
    if c not in codes: bad.append("second spelling of nothing: " + s)
    elif " / " + s + ")" not in codes[c]["title"]: bad.append("not in title: " + s)
want = {c: i["arg"] for c, i in codes.items() if i.get("arg")}
want.update({s: codes[c]["arg"] for s, c in second.items()})
top = lambda q: json.loads(subprocess.run([sys.argv[1], "list", q], capture_output=True).stdout)["items"][0].get("arg")
with ThreadPoolExecutor(4) as pool:
    for (q, a), got in zip(want.items(), pool.map(top, want)):
        if got != a: bad.append(f"{q} opens {got}")
plain = {i.get("arg") for i in items if not i.get("autocomplete")}
plain -= {"minimize", "smaller", "larger", "undo", "move-left", "move-right", "move-up", "move-down"}
bad += ["no code: " + str(a) for a in plain]
print("; ".join(bad) or "ok")
PY
)"
check "list centre half" center-half "$(wm list 'centre half' | get items.0.arg)"

# British, Canadian and US spellings all find the same row
for q a in centre center center center 'centre prominently' center-prominently 'center prominently' center-prominently \
           maximise maximize maximize maximize 'almost maximise' almost-maximize 'almost maximize' almost-maximize \
           minimise minimize minimize minimize; do
  check "spelling $q" $a "$(wm list $q | get items.0.arg)"
done
for q in unminimise unminimize minimised minimized; do
  check "spelling $q" "View Minimised Windows  (vm)" "$(wm list $q | get items.0.title)"
done

# wp: placement rows say only this window moves; rows that move several windows keep their own subtitle
check "wp subtitle"   "Moves only this window" "$(wm list l push | get items.0.subtitle)"
check "wp arg"        left-half "$(wm list l push | get items.0.arg)"
check "wp md"         "Moves only this window; the window behind stays put" "$(wm list md push | get items.0.subtitle)"
check "wp md layout"  "The window behind stays put; the top window there still takes the rest" "$(wm list 'mdr ltt' push | get items.0.subtitle)"
check "wp tile"       "Every window on this display in a grid" "$(wm list tile push | get items.0.subtitle)"
check "wp undo"       "Put back every window the last action moved" "$(wm list undo push | get items.0.subtitle)"
# mdv and friends: in both wm and wp, and they keep their own subtitles
for q a in mdv group:visible mdvs group:visible-swap mdvm group:visible-min mda group:all mdas group:all-swap mdam group:all-min; do
  check "wp $q" $a "$(wm list $q push | get items.0.arg)"
  check "wm $q" $a "$(wm list $q | get items.0.arg)"
done
check "wp mdv subtitle" "Every window you can see here moves, layout scaled to fit; windows already there stay underneath" "$(wm list mdv push | get items.0.subtitle)"
check "wm md unchanged" display:other "$(wm list md | get items.0.arg)"
# Typing "swap" finds both swaps, the visible one first
check "swap 0"        group:visible-swap "$(wm list swap | get items.0.arg)"
check "swap 1"        group:all-swap     "$(wm list swap | get items.1.arg)"
check "swap all"      group:all-swap     "$(wm list 'swap all' | get items.0.arg)"
check "swap screens"  group:visible-swap "$(wm list 'swap screens' | get items.0.arg)"
# The top layer: a window hidden behind two halves doesn't count; one peeking out by a third does
check "top layer halves" "0 1"   "$(wm top-layer '0 0 960 1000, 960 0 960 1000, 100 100 800 800')"
check "top layer peek"   "0 1"   "$(wm top-layer '0 0 1280 1000, 640 0 1280 1000')"
check "top layer sliver" "0"     "$(wm top-layer '0 0 1900 1000, 0 0 1920 1000')"
check "top layer 3%"     "0 1"   "$(wm top-layer '0 0 1862 1000, 0 0 1920 1000')"
check "top layer 2.4%"   "0"     "$(wm top-layer '0 0 1874 1000, 0 0 1920 1000')"
check "scaled half"      "1920 25 1280 1415" "$(wm scaled '0 25 960 1055' '0 25 1920 1055' '1920 25 2560 1415')"
check "scaled third"     "100 0 50 100"      "$(wm scaled '600 0 300 600' '0 0 1200 600' '0 0 200 100')"
# Layouts grow into empty space up to the next window, within a quarter of the screen; never into a bare screen
scr='0 39 1710 1073'
check "grow to window"  "0 548 855 564" "$(wm grow '0 575 855 537' $scr '0 39 853 509, 855 39 855 1073')"
check "grow empty"      "0 575 855 537" "$(wm grow '0 575 855 537' $scr '')"
check "grow too far"    "0 575 855 537" "$(wm grow '0 575 855 537' $scr '0 39 853 61')"
check "grow sideways"   "0 39 1000 536" "$(wm grow '0 39 855 536' $scr '1000 39 710 1073')"
# Windows sit as high as they can: a lower window that came up short moves up to the window above, never down
check "lift up"          "547"   "$(wm lift '0 600 855 400' 547)"
check "lift touching"    "stays" "$(wm lift '0 547 855 400' 547)"
check "lift never down"  "stays" "$(wm lift '0 500 855 400' 547)"
# A hidden Dock: its strip (bottom or side) is used; the menu bar never is
check "usable dock"      "0 39 1710 1016"    "$(wm usable '0 0 1710 1112' '0 39 1710 1016' 1)"
check "usable no dock"   "0 39 1710 1073"    "$(wm usable '0 0 1710 1112' '0 39 1710 1016' 0)"
check "usable side dock" "1710 -28 1920 1108" "$(wm usable '1710 -53 1920 1133' '1770 -28 1860 1108' 0)"
check "no var labels" 0 "$(grep -c '{var:' workflow/_remote/pages/*.data | awk -F: '{s+=$2} END {print s}')"
check "list empty"    60                           "$(wm list '' | plutil -extract items raw -o - - )"
check "no tile rows"  ""                            "$(wm list rows | get items.0.arg)"
check "no Rectangle"  0                             "$(grep -c 'Rectangle:' workflow/items.json)"

# Every row has its own icon, and the file exists
check "icons" "" "$(cd workflow && plutil -convert json -o - items.json >/dev/null; python3 -c "import json,os; print(' '.join(i.get('icon',{}).get('path','none') for i in json.load(open('items.json'))['items'] if not os.path.exists(i.get('icon',{}).get('path','none'))))")"
check "md combo icon" icons/md-right.png "$(wm list 'mdr ltt' | get items.0.icon.path)"

# Typed codes to actions
for c a in l left-half th top-half 'md ctt' display:other:center-two-thirds mdl display:left maximize maximize maximise maximize \
         centre center 'make larger' larger nonsense '' vm '' '' ''; do
  check "resolve $c" "$a" "$(wm resolve "$c")"
done

# Undo runs even with no window to place: it takes one step off the history
print -r -- '[[{"pid":999999,"before":{"x":0,"y":0,"w":500,"h":500},"after":{"x":0,"y":0,"w":600,"h":600}}],[{"pid":999999,"before":{"x":0,"y":0,"w":600,"h":600},"after":{"x":10,"y":10,"w":600,"h":600}}]]' >"$tmp/undo.json"
(cd workflow && alfred_workflow_cache="$tmp" "$bin" arrange undo)
check "undo pops a step" 1 "$(python3 -c 'import json,sys; print(len(json.load(open(sys.argv[1]))))' "$tmp/undo.json")"

# How far the placed window gives way when the filler can't fit: a left half (855 px) the filler would cut to 600 px
gw() { (cd workflow && fill_conflict=$1 give_way_percent=$2 "$bin" give-way $3 $4 0 855 1000 $5 0 $6 1000) }
check "give way default"  "0 0 641 1000"    "$(gw '' '' right 0 0 600)"
check "give way 25"       "0 0 641 1000"    "$(gw little 25 right 0 0 600)"
check "give way 40"       "0 0 600 1000"    "$(gw little 40% right 0 0 600)"
check "give way bad %"    "0 0 641 1000"    "$(gw little abc right 0 0 600)"
check "give way always"   "0 0 600 1000"    "$(gw always '' right 0 0 600)"
check "give way never"    "0 0 855 1000"    "$(gw never '' right 0 0 600)"
check "give way left"     "1069 0 641 1000" "$(gw little 25 left 855 1110 600)"
check "grow 25"           "0 0 1069 1000"   "$(gw little 25 right 0 0 1300)"
check "settings"          "three_display_list stage_manager dock_space fill_conflict give_way_percent fast_trigger" \
  "$(plutil -convert json -o - workflow/info.plist | python3 -c 'import json,sys; print(" ".join(c["variable"] for c in json.load(sys.stdin)["userconfigurationconfig"]))')"

# Codes whose letters aren't the title's initials say what they stand for; the keywords do too
check "letters mdvs" "Swap Visible Windows with Other Display  (mdvs = move display, visible, swap)" "$(wm list mdvs | get items.0.title)"
check "letters mda"  "Move All Windows to Other Display  (mda = move display, all)" "$(wm list mda | get items.0.title)"
check "letters lqq"  "Left Middle Quarter  (lqq = left, second quarter)" "$(wm list lqq | get items.0.title)"
check "letters ft"   "First Third  (ft)" "$(wm list ft | get items.0.title)"
check "keywords"     "Arrange window (wm = window move)|Push window (wp = window push)|Switch window (ws = window switch)" \
  "$(grep -o '<string>[A-Za-z]* window (w[mps] = window [a-z]*)</string>' workflow/info.plist | sed 's/<[^>]*>//g' | sort | paste -sd'|' -)"

# Which of the front app's windows an action is for. The first frame is what the system lists in front;
# then the app's windows, each with flags: s standard, m main, f focused, n minimised.
check "target normal"    0    "$(wm target '0 39 800 600' '0 39 800 600 sm, 900 39 800 600 s')"
check "target second"    1    "$(wm target '900 39 800 600' '0 39 800 600 sm, 900 39 800 600 s')"
check "target popup"     0    "$(wm target '1809 56 1488 218' '1710 31 1920 1049 sm')"
check "target bubble"    1    "$(wm target '100 100 300 200' '100 100 300 200 -, 0 39 1710 1073 sm')"
check "target dialog"    0    "$(wm target '100 100 300 200' '100 100 300 200 f, 0 39 1710 1073 sm')"
check "target no main"   0    "$(wm target '100 100 300 200' '100 100 300 200 -')"
check "target frame off" 0    "$(wm target '0 39 800 600' '6 45 788 588 s')"
check "target minimised" none "$(wm target '0 39 800 600' '0 39 800 600 smn')"
check "target none"      none "$(wm target '0 39 800 600' '900 500 300 200 s')"

# ws, the fill picker and the Back tiles list windows in their own right: not a popup the app doesn't report
check "is-window yes"     true  "$(wm is-window '0 39 800 600' '0 39 800 600, 900 39 800 600')"
check "is-window popup"   false "$(wm is-window '1809 56 1488 218' '1710 31 1920 1049')"
check "is-window unknown" true  "$(wm is-window '0 39 800 600' '')"

# Fill picker from a saved state: this display first, divider, other display
cp "$fx/fill.json" "$tmp/fill.json"
pick=$(cd workflow && alfred_workflow_cache="$tmp" "$bin" pick)
check "pick count"   4                    "$(print -r -- $pick | plutil -extract items raw -o - -)"
check "pick first"   Safari               "$(print -r -- $pick | get items.0.title)"
check "pick divider" "On Another Display" "$(print -r -- $pick | get items.2.title)"
check "pick last"    Mail                 "$(print -r -- $pick | get items.3.title)"
sub=$(print -r -- $pick | get items.0.subtitle)
check "pick side"    "Fill the right side" "${sub##*·  }"
check "pick where"   yes "$([[ $sub == 'On This Display  ·  '*'×'* ]] && echo yes)"
check "pick empty"   "Nothing to fill"    "$(cd workflow && alfred_workflow_cache="$tmp/none" "$bin" pick | get items.0.title)"

# ws switcher from fake windows
sw=$(cd workflow && wm_fake_windows="$fx/windows.json" "$bin" switch-list)
check "ws first"   Terminal             "$(print -r -- $sw | get items.0.title)"
check "ws second"  Finder               "$(print -r -- $sw | get items.1.title)"
check "ws divider" "On Another Display" "$(print -r -- $sw | get items.2.title)"
check "ws last"    Mail                 "$(print -r -- $sw | get items.3.title)"

# The package holds only what the workflow needs: no leftovers, no hidden files
./build.sh dist "$tmp/pkg.alfredworkflow" >/dev/null
check "package top level" "_remote icon.png icons info.plist items.json wmtool wmtool.swift" \
  "$(unzip -Z1 "$tmp/pkg.alfredworkflow" | cut -d/ -f1 | LC_ALL=C sort -u | tr '\n' ' ' | sed 's/ $//')"
check "package hidden files" "" "$(unzip -Z1 "$tmp/pkg.alfredworkflow" | grep -E '(^|/)\.' )"

# Launcher, first run: the list says it's setting up, compiles in the background, then lists as normal
d="$tmp/first-run"
check "first run message" "Setting up Speedy Window Manager…" "$(cd workflow && alfred_workflow_data="$d" ./wmtool list l | get items.0.title)"
for i in {1..300}; do [[ -x $d/wmtool && ! -d $d/compile.lock ]] && break; sleep 0.2; done
check "first run ready" left-half "$(cd workflow && alfred_workflow_data="$d" ./wmtool list l | get items.0.arg)"
# A compile that was stopped (its process is gone) doesn't block the next one or leave an old build running
d="$tmp/stopped"; mkdir -p "$d/compile.lock"; print 999999 >"$d/compile.lock/pid"
check "stopped compile" left-half "$(cd workflow && alfred_workflow_data="$d" ./wmtool resolve l)"
check "stopped compile rebuilt" yes "$([[ -x $d/wmtool && ! -d $d/compile.lock ]] && echo yes)"

# The workflow's version is the newest one in the changelog
check "version" "$(/usr/libexec/PlistBuddy -c 'Print :version' workflow/info.plist)" "$(sed -n 's/^## \([0-9][0-9.]*\).*/\1/p' CHANGELOG.md | head -1)"

# Launcher: no prebuilt binary ships, nothing personal in the repo, and no trace of the old name
check "no binary in workflow" "" "$(find workflow -type f -perm -u+x ! -name wmtool)"
check "no personal paths" "" "$(grep -rIlE '/Users/[A-Za-z]' --exclude-dir=.git --exclude-dir=build --exclude-dir=dist --exclude-dir=tmp . | grep -v run-tests.sh)"
check "no old name" "" "$(grep -rIli -e 'fast window manager' -e 'fast-window-manager' --exclude-dir=.git --exclude-dir=build --exclude-dir=dist --exclude-dir=tmp . | grep -v run-tests.sh)"

print "$pass passed, $fail failed"
(( fail == 0 ))
