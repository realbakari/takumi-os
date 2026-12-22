#!/usr/bin/env bash
# The terminal's engine (native/terminal, docs/terminal.md): built the same way by the installer, by an update in
# its new room, and by takumi terminal build. Sourced; runs on bash 3.2.

# terminal_qmake: Qt 6's qmake, whatever it is called here.
terminal_qmake() { local q; for q in qmake6 /usr/lib/qt6/bin/qmake6 qmake; do command -v "$q" >/dev/null && { printf '%s\n' "$q"; return 0; }; done; return 1; }
# terminal_jobs: how many files to compile at once. One takes up to 700 MB, so memory decides before processors do:
# with four at once a 4 GB laptop ran out, the compiler was killed, and the old terminal opened with no word why.
terminal_jobs() {
  local free cpus n
  cpus=$(nproc 2>/dev/null || echo 2)
  free=$(awk '/^MemAvailable:/ { print int($2 / 1024) }' "${TAKUMI_MEMINFO:-/proc/meminfo}" 2>/dev/null || true)
  n=$(( ${free:-1600} / 800 )); (( n >= 1 )) || n=1; (( n <= cpus )) || n=$cpus
  printf '%s\n' "$n"
}
# terminal_make <folder> <log>: builds terminal.pro there, into Takumi/Terminal. Stopped halfway, it goes on one file
# at a time before it gives up. What the compiler said is in <log>.
terminal_make() {
  local dir=$1 log=$2 qmake jobs
  : > "$log"
  qmake=$(terminal_qmake) || { echo "qmake6 (qt6-base) is missing" > "$log"; return 3; }
  command -v make >/dev/null && command -v c++ >/dev/null || { echo "make and a C++ compiler (base-devel) are missing" > "$log"; return 3; }
  jobs=$(terminal_jobs)
  (cd "$dir" && "$qmake" terminal.pro && make -j"$jobs") >> "$log" 2>&1 && return 0
  (( jobs > 1 )) || return 1
  echo "takumi: once more, one file at a time" >> "$log"
  (cd "$dir" && make -j1) >> "$log" 2>&1
}
# The engine you built yourself, when the system has none: in your own cache, for the Takumi it was built from.
terminal_own() { printf '%s\n' "${XDG_CACHE_HOME:-$HOME/.cache}/takumi/terminal-engine"; }
terminal_commit() { local c; c=$(cat "${TAKUMI_COMMIT_FILE:-/usr/share/takumi/commit}" 2>/dev/null || true); printf '%s\n' "${c:-none}"; }
# terminal_engine <checkout>: the folder QML finds Takumi.Terminal in: a checkout's own build, the system's, or yours.
terminal_engine() {
  local m own; own=$(terminal_own)
  for m in "$1/native/terminal" "${TAKUMI_QML_DIR:-/usr/lib/qt6/qml}"; do [[ -f "$m/Takumi/Terminal/qmldir" ]] && { (cd "$m" && pwd); return 0; }; done
  [[ -f "$own/Takumi/Terminal/qmldir" && "$(cat "$own/commit" 2>/dev/null)" == "$(terminal_commit)" ]] && { printf '%s\n' "$own"; return 0; }
  return 1
}
