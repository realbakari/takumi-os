# Pulse: what this computer is doing right now, program by program. Everything is read from /proc (proc(5),
# https://man7.org/linux/man-pages/man5/proc.5.html; pressure from https://docs.kernel.org/accounting/psi.html):
# two looks a moment apart say how much of the processor each program took between them. Processes are
# gathered into programs by who started them, so a browser's forty helpers are one line. Nothing is kept
# between runs and nothing is asked of anyone. TAKUMI_PROC names another /proc (the tests' fake one).

pulse_proc() { printf '%s' "${TAKUMI_PROC:-/proc}"; }

# Milliseconds now. TAKUMI_NOW (seconds) stands in for the clock in tests.
pulse_ms() {
  if [[ -n "${TAKUMI_NOW:-}" ]]; then printf '%s000' "$TAKUMI_NOW"; return 0; fi
  local n; n=$(date +%s%3N 2>/dev/null) || n=""
  [[ "$n" =~ ^[0-9]+$ ]] && printf '%s' "$n" || printf '%s000' "$(date +%s)"
}

# The names apps give themselves, a line each: "<the program's file name, 15 letters at most>\t<Name>", read
# from the desktop entries on this computer. /proc keeps 15 letters of a program's name, so that is what is matched.
pulse_names() {
  local dirs=() d
  for d in "${TAKUMI_APPLICATIONS:-/usr/share/applications}" "$HOME/.local/share/applications" /var/lib/flatpak/exports/share/applications; do
    [[ -d "$d" ]] && dirs+=("$d")
  done
  (( ${#dirs[@]} )) || return 0
  find "${dirs[@]}" -maxdepth 1 -name '*.desktop' -print0 2>/dev/null | xargs -0 awk '
    FNR == 1 { name = ""; done = 0 }
    /^\[/ && !/^\[Desktop Entry\]/ { done = 1 }
    done { next }
    /^Name=/ && name == "" { name = substr($0, 6) }
    /^Exec=/ && name != "" {
      n = split(substr($0, 6), w, " "); e = w[1]; sub(/.*\//, "", e); gsub(/"/, "", e)
      if (e != "" && e != "takumi" && e != "env" && e != "sh" && e != "bash" && e != "flatpak" && !(e in seen)) { seen[e] = 1; printf "%s\t%s\n", substr(e, 1, 15), name }
      done = 1
    }' 2>/dev/null || true
}

# pulse_whole <proc> <pid>: a program's whole name when /proc cut it at 15 letters ("gnome-control-c"): the file
# name of its own first word, when that begins with the 15 letters kept. Nothing otherwise.
pulse_whole() {
  local comm="" argv0=""
  IFS= read -r comm < "$1/$2/comm" 2>/dev/null || return 1
  (( ${#comm} == 15 )) || return 1
  IFS= read -r -d '' argv0 < "$1/$2/cmdline" 2>/dev/null || [[ -n "$argv0" ]] || return 1
  argv0=${argv0%% *}; argv0=${argv0##*/}
  [[ "$argv0" == "$comm"?* ]] || return 1
  printf '%s\n' "$argv0"
}

# One look at the computer, as tagged lines:
#   A <ms>                       when
#   T <all jiffies> <idle> <cores> <boot time>
#   S <a line of /proc/<pid>/stat>
#   U <pid> <uid>
#   Q <pid> <name>               a Quickshell window of Takumi's, by the title its file gives it
#   N <pid> <name>               a name /proc cut at 15 letters, whole (pulse_whole)
#   M <MemTotal|MemAvailable|SwapTotal|SwapFree> <kB>
#   X <cpu|memory|io> <share of the last ten seconds something waited, 0-100>
#   D <bytes read> <bytes written>   whole disks, since boot
#   W <bytes in> <bytes out>         every network but the loopback, since boot
pulse_look() {
  local proc f pid cmd file title
  proc=$(pulse_proc)
  [[ -r "$proc/stat" ]] || return 1
  printf 'A %s\n' "$(pulse_ms)"
  awk '$1 == "cpu" { t = 0; for (i = 2; i <= NF; i++) t += $i; all = t; idle = $5 + $6 }
       /^cpu[0-9]/ { cores++ } $1 == "btime" { boot = $2 }
       END { printf "T %d %d %d %d\n", all, idle, cores ? cores : 1, boot }' "$proc/stat"
  cat "$proc"/[0-9]*/stat 2>/dev/null | sed 's/^/S /' || true
  grep -H '^Uid:' "$proc"/[0-9]*/status 2>/dev/null | awk -v p="$proc/" '{ sub(p, "", $1); sub(/\/status:Uid:/, "", $1); print "U", $1, $2 }' || true
  # Takumi's own windows are all Quickshell: each is named by the title in the file it runs.
  while IFS= read -r f; do
    pid=${f%/comm}; pid=${pid##*/}
    cmd=$(tr '\0' '\n' < "$proc/$pid/cmdline" 2>/dev/null) || continue
    file=$(awk 'prev == "-p" { print; exit } { prev = $0 }' <<< "$cmd")
    if [[ -n "$file" && -r "$file" ]]; then
      title=$(sed -n 's/^ *title: "\([^"]*\)".*/\1/p' "$file" 2>/dev/null | head -n 1)
      [[ -n "$title" ]] && printf 'Q %s %s\n' "$pid" "$title"
    fi
  done < <(grep -lx -e qs -e quickshell "$proc"/[0-9]*/comm 2>/dev/null || true)
  # /proc keeps 15 letters of a name: a name that long is read whole from the program's own first word.
  while IFS= read -r f; do
    pid=${f%/comm}; pid=${pid##*/}
    title=$(pulse_whole "$proc" "$pid") && printf 'N %s %s\n' "$pid" "$title"
  done < <(grep -lxE '.{15}' "$proc"/[0-9]*/comm 2>/dev/null || true)
  awk '$1 ~ /^(MemTotal|MemAvailable|SwapTotal|SwapFree):$/ { sub(":", "", $1); print "M", $1, $2 }' "$proc/meminfo" 2>/dev/null || true
  for f in cpu memory io; do
    [[ -r "$proc/pressure/$f" ]] && awk -v k="$f" '$1 == "some" { sub("avg10=", "", $2); print "X", k, $2 }' "$proc/pressure/$f"
  done
  [[ -r "$proc/diskstats" ]] && awk '$3 ~ /^(sd[a-z]+|vd[a-z]+|xvd[a-z]+|nvme[0-9]+n[0-9]+|mmcblk[0-9]+)$/ { r += $6; w += $10 } END { printf "D %.0f %.0f\n", r * 512, w * 512 }' "$proc/diskstats"
  [[ -r "$proc/net/dev" ]] && awk -F '[: ]+' 'NR > 2 { sub(/^ +/, ""); split($0, a, /[: ]+/); if (a[1] != "lo") { i += a[2]; o += a[10] } } END { printf "W %.0f %.0f\n", i, o }' "$proc/net/dev"
  return 0
}

# Two looks read into programs, as tab-separated lines: one "H" line for the computer, then a "P" line a
# program. $1 the earlier look, $2 the later one, $3 the names (pulse_names), $4 this person's uid.
#
# A process belongs to the program that started it: it is followed up through its parents until the next one
# up is the desktop itself (the session, the compositor, the shell's Quickshell), the computer's first process,
# or a command line's shell. So a browser's helpers are the browser, and what you run in a terminal is itself.
#   H at cores cpu memTotal memUsed swapTotal swapUsed waitCpu waitMemory waitDisk diskRead diskWrite netIn netOut processes
#   P id name pids cpu memory started kind startTicks      kind: mine | desktop | system | kernel
pulse_gather() {
  awk -F '\t' -v me="$4" -v tick="$(getconf CLK_TCK 2>/dev/null || echo 100)" -v page="$(getconf PAGESIZE 2>/dev/null || echo 4096)" '
    function stat(line, into,    a, b, rest, f) {
      a = index(line, "("); b = 0
      while ((f = index(substr(line, b + 1), ")")) > 0) b += f
      into["pid"] = substr(line, 1, a - 2) + 0; into["comm"] = substr(line, a + 1, b - a - 1)
      split(substr(line, b + 2), rest, " ")
      into["ppid"] = rest[2] + 0; into["ticks"] = rest[12] + rest[13]; into["start"] = rest[20]; into["rss"] = rest[22] * page
    }
    BEGIN {
      n = split("systemd init niri greetd sshd login sddm gdm qs quickshell kthreadd tmux: server", r, " "); for (i = 1; i <= n; i++) root[r[i]] = 1
      n = split("bash zsh sh fish dash nu ksh tmux", r, " "); for (i = 1; i <= n; i++) shell[r[i]] = 1
      n = split("systemd niri qs quickshell pipewire pipewire-pulse wireplumber dbus-daemon dbus-broker dbus-broker-lau xdg-desktop-por xdg-document-po xdg-permission- Xwayland xwayland-satell swayidle mako", r, " "); for (i = 1; i <= n; i++) desk[r[i]] = 1
    }
    FILENAME == ARGV[3] { if ($1 != "") named[$1] = $2; next }
    { tag = substr($0, 1, 1); body = substr($0, 3) }
    FILENAME == ARGV[1] {
      if (tag == "S") { stat(body, s); was[s["pid"] " " s["start"]] = s["ticks"] }
      else if (tag == "T") { split(body, w, " "); wasAll = w[1]; wasIdle = w[2] }
      else if (tag == "A") wasAt = body + 0
      else if (tag == "D") { split(body, w, " "); wasRead = w[1]; wasWrite = w[2]; hadDisk = 1 }
      else if (tag == "W") { split(body, w, " "); wasIn = w[1]; wasOut = w[2]; hadNet = 1 }
      next
    }
    tag == "S" { stat(body, s); p = s["pid"]; comm[p] = s["comm"]; ppid[p] = s["ppid"]; ticks[p] = s["ticks"]; start[p] = s["start"]; rss[p] = s["rss"]; count++ }
    tag == "U" { split(body, w, " "); uid[w[1]] = w[2] }
    tag == "Q" { i = index(body, " "); window[substr(body, 1, i - 1)] = substr(body, i + 1) }
    tag == "N" { i = index(body, " "); whole[substr(body, 1, i - 1)] = substr(body, i + 1) }
    tag == "T" { split(body, w, " "); all = w[1]; idle = w[2]; cores = w[3]; boot = w[4] }
    tag == "A" { at = body + 0 }
    tag == "M" { split(body, w, " "); mem[w[1]] = w[2] * 1024 }
    tag == "X" { split(body, w, " "); wait[w[1]] = w[2] }
    tag == "D" { split(body, w, " "); read = w[1]; write = w[2] }
    tag == "W" { split(body, w, " "); netIn = w[1]; netOut = w[2] }
    END {
      span = all - wasAll; if (span <= 0) span = 1
      secs = (at - wasAt) / 1000; if (secs <= 0) secs = 1
      for (p in comm) {
        g = p
        if (p == 2 || ppid[p] == 2) g = 2
        else while (1) {
          up = ppid[g]
          if (up <= 2 || !(up in comm) || (comm[up] in root) || (comm[up] in shell)) break
          g = up
        }
        members[g]++
        key = p " " start[p]
        took[g] += (key in was) ? (ticks[p] > was[key] ? ticks[p] - was[key] : 0) : 0
        held[g] += rss[p]
      }
      busy = 100 * (1 - (idle - wasIdle) / span); if (busy < 0) busy = 0; if (busy > 100) busy = 100
      printf "H\t%.0f\t%d\t%.1f\t%.0f\t%.0f\t%.0f\t%.0f\t%.1f\t%.1f\t%.1f\t%.0f\t%.0f\t%.0f\t%.0f\t%d\n", at / 1000, cores, busy,
        mem["MemTotal"], mem["MemTotal"] - mem["MemAvailable"], mem["SwapTotal"], mem["SwapTotal"] - mem["SwapFree"],
        wait["cpu"], wait["memory"], wait["io"],
        hadDisk ? (read - wasRead) / secs : 0, hadDisk ? (write - wasWrite) / secs : 0, hadNet ? (netIn - wasIn) / secs : 0, hadNet ? (netOut - wasOut) / secs : 0, count
      for (g in members) {
        c = comm[g]
        if (g == 2) { name = "Linux"; kind = "kernel" }
        else {
          name = (g in window) ? window[g] : ((c in named) ? named[c] : ((g in whole) ? whole[g] : c))
          if (!(g in window) && (c == "qs" || c == "quickshell")) name = "Takumi"
          kind = (uid[g] != me) ? "system" : (((c in desk) && !(g in window)) ? "desktop" : "mine")
        }
        gsub(/[\t\n]/, " ", name)
        printf "P\t%d\t%s\t%d\t%.1f\t%.0f\t%.0f\t%s\t%.0f\n", g, name, members[g], 100 * took[g] / span, held[g], boot + start[g] / tick, kind, start[g]
      }
    }' "$1" "$2" "$3"
}

# What Pulse draws, as one JSON line, from two looks ($1 earlier, $2 later; each a file):
#   {at, cores, cpu, memory: {total, used, swapTotal, swapUsed}, waiting: {cpu, memory, disk},
#    disk: {read, write}, net: {in, out}, processes, programs: [{id, name, processes, cpu, memory, started, kind, startTicks}],
#    mine: [[id, startTicks, name]]}
# cpu is a share of the whole processor, every core together, 0 to 100. memory is what a program holds in
# memory now in bytes; what programs share is counted for each. disk and net are bytes a second. Programs
# come busiest first, then by memory, sixty at most; `rest` says what the others add up to. `mine` is every program of
# yours, however many, by who it is, so the window can say which started or quit since it opened.
pulse_read() {
  local names
  names=$(mktemp "${TMPDIR:-/tmp}/takumi-pulse.XXXXXX")
  pulse_names > "$names"
  pulse_gather "$1" "$2" "$names" "${TAKUMI_UID:-$(id -u)}" | jq -Rsc '
    def tenth: tonumber | (. * 10 | round) / 10;   # computed, so 25.0 is written 25
    [split("\n")[] | select(length > 0) | split("\t")] as $l
    | ($l[] | select(.[0] == "H")) as $h
    | [$l[] | select(.[0] == "P") | {id: (.[1] | tonumber), name: .[2], processes: (.[3] | tonumber), cpu: (.[4] | tenth),
                                     memory: (.[5] | tonumber), started: (.[6] | tonumber), kind: .[7], startTicks: (.[8] | tonumber)}]
      | sort_by([-.cpu, -.memory]) as $p
    | {at: ($h[1] | tonumber), cores: ($h[2] | tonumber), cpu: ($h[3] | tenth),
       memory: {total: ($h[4] | tonumber), used: ($h[5] | tonumber), swapTotal: ($h[6] | tonumber), swapUsed: ($h[7] | tonumber)},
       waiting: {cpu: ($h[8] | tenth), memory: ($h[9] | tenth), disk: ($h[10] | tenth)},
       disk: {read: ([($h[11] | tonumber), 0] | max), write: ([($h[12] | tonumber), 0] | max)},
       net: {in: ([($h[13] | tonumber), 0] | max), out: ([($h[14] | tonumber), 0] | max)},
       processes: ($h[15] | tonumber),
       programs: $p[:60],
       mine: [$p[] | select(.kind == "mine") | [.id, .startTicks, .name]],
       rest: {programs: ([($p | length) - 60, 0] | max), cpu: (([$p[60:][].cpu] | add // 0) * 10 | round / 10), memory: ([$p[60:][].memory] | add // 0)}}'
  local rc=$?
  rm -f "$names"
  return $rc
}

# The pids of one program and their start ticks: $1 the program's id, $2 its start ticks when selected.
# Nothing for the kernel, another person's program, or an id that is no longer there.
pulse_members() {
  local look
  look=$(pulse_look) || return 1
  awk -v want="$1" -v expected="${2:-}" -v me="${TAKUMI_UID:-$(id -u)}" '
    BEGIN {
      n = split("systemd init niri greetd sshd login sddm gdm qs quickshell kthreadd tmux: server", r, " "); for (i = 1; i <= n; i++) root[r[i]] = 1
      n = split("bash zsh sh fish dash nu ksh tmux", r, " "); for (i = 1; i <= n; i++) shell[r[i]] = 1
    }
    /^S / { line = substr($0, 3); a = index(line, "("); b = 0
            while ((f = index(substr(line, b + 1), ")")) > 0) b += f
            p = substr(line, 1, a - 2) + 0; comm[p] = substr(line, a + 1, b - a - 1); split(substr(line, b + 2), rest, " "); ppid[p] = rest[2] + 0; start[p] = rest[20] }
    /^U / { uid[$2] = $3 }
    END {
      if (want <= 2 || !(want in comm) || (expected != "" && expected != start[want])) exit
      for (p in comm) {
        if (p == 2 || ppid[p] == 2 || uid[p] != me) continue
        g = p
        while (1) { up = ppid[g]; if (up <= 2 || !(up in comm) || (comm[up] in root) || (comm[up] in shell)) break; g = up }
        if (g == want) print p, start[p]
      }
    }' <<< "$look"
}

# A count of bytes in words: "412 MB", "3.2 GB".
pulse_bytes() {
  awk -v b="$1" 'BEGIN { split("B KB MB GB TB", u, " "); i = 1; while (b >= 1000 && i < 5) { b /= 1024; i++ }
                         if (i > 3 && b < 10) printf "%.1f %s\n", b, u[i]; else printf "%.0f %s\n", b, u[i] }'
}

# What pulse_read said, for a person: a sentence, then a line a program that is doing something or holding a lot.
pulse_said() {
  jq -r '
    def size: if . >= 1073741824 then "\((. / 107374182.4 | round) / 10) GB" else "\(. / 1048576 | round) MB" end;
    (.memory.used * 100 / ([.memory.total, 1] | max) | round) as $full
    | (if .waiting.memory >= 5 then "programs are waiting for memory"
       elif .waiting.disk >= 20 then "programs are waiting for the disk"
       elif .waiting.cpu >= 40 then "programs are waiting for the processor"
       else "nothing is waiting" end) as $wait
    | (.programs[0] // null) as $top
    | (if $top != null and $top.cpu >= 3 then "\($top.name) is doing the most: \($top.cpu | round)% of the processor"
       else "The computer is resting" end)
      + " · memory is \($full)% full · \($wait)",
      (.programs[] | select(.cpu >= 0.5 or .memory >= 209715200)
       | "\(.name)  \(.cpu)%  \(.memory | size)" + (if .processes > 1 then "  \(.processes) processes" else "" end))'
}
