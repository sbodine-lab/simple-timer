#!/bin/zsh
# Every check there is. Each part is its own program with its own settings, so they run side by side
# and never touch the ones of the real app. What a part had to say is in build/<part>.log.
#
#   ./test.sh                what can be checked without a window
#   ./test.sh app            opens the whole app, uses it and presses everything
#   ./test.sh cost           how much of the Mac it uses while open
#   ./test.sh setup D        pictures of every page, into the folder D
#   ./test.sh settings D     only Settings, in every state
#   ./test.sh hands D        pictures of things being touched
#   ./test.sh moves D        Pip's moves, frame by frame
#   ./test.sh gallery D      pictures of the timer in every theme
#   ./test.sh sheets D       the same on one page for each set, light and dark
#   ./test.sh themes         writes every theme's colors to build/themes.json
#   ./test.sh worlds D [P]   pictures of the town in every world, with everyone who visits (P is one part: all, rest, guests, small, moments)
#   ./test.sh sounds D       every sound as a file
#   ./test.sh paper          asks the real news sites for their headlines once (the only part that goes online)
#   ./test.sh saved D P      opens a copy of the saved settings in the file P, with pictures into D
#   ./test.sh all D          all checks and all pictures
#
# NOBUILD=1 uses what was built last. FLAGS=-Onone builds faster. FIRM=1 is more
# contrast. PHOTO=1 takes the pictures from the screen, with shadows and glass.
set -e
cd "${0:A:h}"
mkdir -p build
if [[ ! $NOBUILD ]]; then
  swiftc ${=FLAGS:--O} -swift-version 5 -target $(uname -m)-apple-macos14.0 $(ls Sources/*.swift | grep -v main.swift) Tests/*.swift -o build/tests
fi
part() {
  local n=$1; shift
  cp -f build/tests "build/test-$n"
  "./build/test-$n" "$@" > "build/$n.log" 2>&1 || { echo "FAILED $n"; grep -h FAIL "build/$n.log" || tail -5 "build/$n.log"; return 1; }
}
logic() { part logic logic || { tail -2 build/logic.log; return 1; }; part work work || { tail -2 build/work.log; return 1; }; tail -2 build/logic.log; tail -1 build/work.log; }
app() {
  local jobs=() bad=0
  part use use & jobs+=($!)
  part feel feel & jobs+=($!)
  part ui ui --start 10m & jobs+=($!)
  for j in $jobs; do wait $j || bad=1; done
  grep -hv "^  menu\|FAIL" build/{use,feel,ui}.log
  return $bad
}
gallery() {
  part g1 gallery "$1" original snow mono tide & part g2 gallery "$1" horizon clay matcha &
  part g3 gallery "$1" blossom christmas aurora lavender & part g5 gallery "$1" sizes &
  part g4 gallery "$1" moon citrus melon & part g6 gallery "$1" cobalt cloud &
  part g7 gallery "$1" frost cocoa bubblegum caramel & part g8 gallery "$1" puddle thunder lagoon sandbar & part g9 gallery "$1" ember pine orbit comet &
  part g10 gallery "$1" apple wheat pumpkin & part g11 gallery "$1" phantom maple plum &
}
setup() {
  local bad=0
  part settings settings "$1" --start 10m & local other=$!
  part setup setup "$1" --start 10m || bad=1
  wait $other || bad=1
  return $bad
}
hands() { part hands hands "$1" --start 10m; }
moves() { part moves moves "$1"; cat build/moves.log; }
[[ $2 ]] && mkdir -p "$2"
case ${1:-logic} in
  build) ;;
  logic) logic ;;
  app) app ;;
  cost) part cost cost; cat build/cost.log ;;
  saved) part saved saved "$3" "$2"; cat build/saved.log ;;
  sounds) part sounds sounds "$2" ;;
  paper) part paper paper; cat build/paper.log ;;
  worlds) part worlds worlds "$2" ${3:-} ;;
  setup) setup "$2" ;;
  settings) part settings settings "$2" --start 10m; cat build/settings.log ;;
  hands) hands "$2" ;;
  moves) moves "$2" ;;
  gallery) gallery "$2"; wait ;;
  sheets) part sheets sheets "$@[2,-1]" ;;
  themes) part themes themes "$PWD/build/themes.json" ;;
  # The app goes last, because it times things.
  all) setup "$2" & hands "$2" & moves "$2" & gallery "$2"; bad=0; logic || bad=1; wait; app || bad=1; exit $bad ;;
  *) sed -n '2,23s/^# \{0,1\}//p' "$0"; exit 1 ;;
esac
