#!/usr/bin/env bash
# Connections: what this computer is talking to right now, and what on it is listening. Sourced by
# commands/connections/*. Runs on bash 3.2 (the tests use fake ss and geoiplookup on macOS). See
# docs/connections.md.
#
# Everything here is read from this computer and nothing is asked of anyone else: the sockets come from ss
# (iproute2: https://man7.org/linux/man-pages/man8/ss.8.html), which names the program for sockets that are
# yours; the country an address is in comes from the table geoiplookup reads on this disk (the geoip and
# geoip-database packages), when it is installed; where a country is drawn comes from
# default/connections/countries.tsv; and where "here" is comes from tzdata's zone.tab, for the time zone this
# computer keeps. No name is looked up for an address: that would tell a name server what you are looking at.

connections_lib_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
connections_zoneinfo=${TAKUMI_ZONEINFO:-/usr/share/zoneinfo}

# connections_countries: the table of where countries are drawn, or nothing.
connections_countries() {
  local f
  for f in "${TAKUMI_CONNECTIONS_DATA:-}" /usr/share/takumi/default/connections/countries.tsv "$connections_lib_dir/../default/connections/countries.tsv"; do
    [[ -n "$f" && -f "$f" ]] && { printf '%s' "$f"; return 0; }
  done
  return 0
}

# connections_places: true when this computer can say which country an address is in.
connections_places() { command -v geoiplookup >/dev/null 2>&1; }

# connections_country <address>: its country's two letters, or nothing. Asked of the table on this disk.
connections_country() {
  local tool=geoiplookup out
  case "$1" in *:*) tool=geoiplookup6 ;; esac
  command -v "$tool" >/dev/null 2>&1 || return 0
  out=$("$tool" "$1" 2>/dev/null | sed -n 's/^GeoIP Country.*Edition: \([A-Z][A-Z]\),.*/\1/p' | head -n 1) || true
  printf '%s' "$out"
}

# connections_here: "city<TAB>lat<TAB>lon" for the time zone this computer keeps, from zone.tab (ISO 6709:
# +DDMM+DDDMM or +DDMMSS+DDDMMSS), or nothing when the zone has no place (UTC).
connections_here() {
  local z
  z=$(timedatectl show -p Timezone --value 2>/dev/null || true)
  [[ -n "$z" ]] || z=$(readlink /etc/localtime 2>/dev/null | sed -n 's|.*/zoneinfo/||p' || true)
  [[ -n "$z" && -f "$connections_zoneinfo/zone.tab" ]] || return 0
  awk -F '\t' -v z="$z" '
    function deg(s, whole,   sign, d, m, sec) {
      sign = substr(s, 1, 1) == "-" ? -1 : 1; s = substr(s, 2)
      d = substr(s, 1, whole); m = substr(s, whole + 1, 2); sec = substr(s, whole + 3, 2)
      return sign * (d + m / 60 + (sec == "" ? 0 : sec / 3600))
    }
    $3 == z && !done {
      i = match(substr($2, 2), /[+-]/); lat = substr($2, 1, i); lon = substr($2, i + 1)
      city = z; sub(/.*\//, "", city); gsub(/_/, " ", city)
      printf "%s\t%.2f\t%.2f\n", city, deg(lat, 2), deg(lon, 3); done = 1
    }' "$connections_zoneinfo/zone.tab"
}

# connections_parse <links|doors>: ss's lines on standard input as
# "proto<TAB>address<TAB>port<TAB>kind<TAB>what<TAB>program<TAB>pid<TAB>way", one socket a line.
#   links  the far end of a socket that is connected. kind: self (this computer), network (an address only
#          this network uses, or one spoken to everything on it) or world. way: out, or in when the far
#          end came to a port of this computer's; the port is then this computer's.
#   doors  the near end of a socket that is listening. kind: self (only this computer can knock) or network.
# what is the port in words, for the ports with one meaning; otherwise "port N".
connections_parse() {
  awk -v mode="$1" '
    function what(port, proto) {
      if (port == 443 && proto == "udp") return "the web, sealed (QUIC)"
      if (port == 443 || port == 8443) return "the web, sealed"
      if (port == 80 || port == 8080) return "the web, in the open"
      if (port == 22) return "a remote shell"
      if (port == 53) return "looking up names"
      if (port == 853) return "looking up names, sealed"
      if (port == 123) return "setting the clock"
      if (port == 67 || port == 68 || port == 546 || port == 547) return "an address from the network"
      if (port == 993 || port == 995 || port == 143 || port == 110) return "fetching mail"
      if (port == 587 || port == 465 || port == 25) return "sending mail"
      if (port == 5353 || port == 1900 || port == 5355) return "finding devices nearby"
      if (port == 631) return "printing"
      if (port == 5222 || port == 5223) return "messages"
      if (port == 3478 || port == 5349) return "a call"
      if (port == 51820) return "WireGuard"
      if (port == 1194) return "OpenVPN"
      if (port == 1716) return "your phone"
      if (port == 3389) return "a remote desktop"
      if (port == 5900) return "a shared screen"
      return "port " port
    }
    function kind(a,   p) {
      if (a ~ /^127\./ || a == "::1") return "self"
      if (a ~ /^10\./ || a ~ /^192\.168\./ || a ~ /^169\.254\./) return "network"
      if (a ~ /^172\./) { split(a, p, "."); if (p[2] >= 16 && p[2] <= 31) return "network" }
      if (a ~ /^100\./) { split(a, p, "."); if (p[2] >= 64 && p[2] <= 127) return "network" }
      if (a ~ /^2(2[4-9]|3[0-9])\./ || a == "255.255.255.255") return "network"
      if (a ~ /^[fF][eE][89abAB]/ || a ~ /^[fF][cdCD]/ || a ~ /^[fF][fF]/) return "network"
      return "world"
    }
    {
      proto = $1; end = mode == "doors" ? $5 : $6
      if (proto != "tcp" && proto != "udp") next
      i = 0; for (j = length(end); j > 0; j--) if (substr(end, j, 1) == ":") { i = j; break }
      if (i == 0) next
      addr = substr(end, 1, i - 1); port = substr(end, i + 1)
      gsub(/^\[|\]$/, "", addr); sub(/%.*$/, "", addr); sub(/^::ffff:/, "", addr)
      if (port !~ /^[0-9]+$/) next
      program = ""; pid = ""; way = "out"
      if (match($0, /users:\(\("[^"]*",pid=[0-9]+/)) {
        u = substr($0, RSTART + 9, RLENGTH - 9); program = u; sub(/".*/, "", program); pid = u; sub(/.*pid=/, "", pid)
      }
      if (mode == "doors") {
        k = (addr ~ /^127\./ || addr == "::1") ? "self" : "network"
        key = proto SUBSEP port SUBSEP k SUBSEP program
        if (key in seen) next
        seen[key] = 1; addr = (addr == "*" || addr == "0.0.0.0" || addr == "::") ? "" : addr
      } else {
        if (addr == "*" || addr == "0.0.0.0" || addr == "::" || port == 0) next
        k = kind(addr)
        # A far port picked at random against a near port that means something is someone coming in: it is
        # read by the near port, the one that says what it is for.
        near = $5; sub(/.*:/, "", near)
        if (port + 0 >= 32768 && near ~ /^[0-9]+$/ && near + 0 < 32768) { way = "in"; port = near }
      }
      printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", proto, addr, port, k, what(port + 0, proto), program, pid, way
    }'
}

# connections_now: one JSON object for this moment.
#   { "at": seconds, "places": can a country be told, "here": {city, lat, lon} or null,
#     "links": [{proto, to, port, kind, what, way, program, pid, code, country, lat, lon}],
#     "doors": [{proto, on, port, kind, what, program, pid}] }
# code, country, lat and lon are null for a link that is not to the world, or whose country is not known.
connections_now() {
  local links doors here table tmp addr code city lat lon
  command -v ss >/dev/null 2>&1 || return 1
  links=$(ss -H -tun -p 2>/dev/null | connections_parse links) || true
  doors=$(ss -H -tuln -p 2>/dev/null | connections_parse doors) || true
  table=$(connections_countries)
  tmp=$(mktemp "${TMPDIR:-/tmp}/takumi-connections.XXXXXX")
  if connections_places; then
    while IFS= read -r addr; do
      [[ -n "$addr" ]] || continue
      code=$(connections_country "$addr")
      [[ -n "$code" ]] && printf '%s\t%s\n' "$addr" "$code" >> "$tmp"
    done <<< "$(printf '%s\n' "$links" | awk -F '\t' '$4 == "world" && !($2 in seen) { seen[$2] = 1; print $2 }')"
  fi
  here=$(connections_here)
  IFS=$'\t' read -r city lat lon <<< "$here" || true
  jq -n -c --rawfile links <(printf '%s\n' "$links") --rawfile doors <(printf '%s\n' "$doors") \
     --rawfile codes "$tmp" --rawfile table <([[ -n "$table" ]] && grep -v '^#' "$table" || true) \
     --arg city "${city:-}" --arg lat "${lat:-}" --arg lon "${lon:-}" \
     --arg at "${TAKUMI_NOW:-$(date +%s)}" --arg places "$(connections_places && echo yes || echo no)" '
    def rows: split("\n") | map(select(length > 0) | split("\t"));
    ($codes | rows | map({key: .[0], value: .[1]}) | from_entries) as $code
    | ($table | rows | map({key: .[0], value: {lat: (.[1] | tonumber), lon: (.[2] | tonumber), country: .[3]}}) | from_entries) as $where
    | { at: ($at | tonumber), places: ($places == "yes"),
        here: (if $lat == "" then null else {city: $city, lat: ($lat | tonumber), lon: ($lon | tonumber)} end),
        links: ($links | rows | map(($code[.[1]] // null) as $c | ($where[$c // ""] // {}) as $w
          | {proto: .[0], to: .[1], port: (.[2] | tonumber), kind: .[3], what: .[4], way: (.[7] // "out"),
             program: (.[5] // ""), pid: ((.[6] // "") | if . == "" then null else tonumber end),
             code: $c, country: ($w.country // null), lat: ($w.lat // null), lon: ($w.lon // null)})),
        doors: ($doors | rows | map({proto: .[0], on: .[1], port: (.[2] | tonumber), kind: .[3], what: .[4],
             program: (.[5] // ""), pid: ((.[6] // "") | if . == "" then null else tonumber end)})) }'
  rm -f "$tmp"
}

# connections_said: connections_now's JSON on standard input, as lines to read: a sentence, then a line a
# connection, then what is listening.
connections_said() {
  jq -r '
    def who: if .program == "" then "a program that is not yours" else .program end;
    def far: if .kind == "self" then "this computer" elif .kind == "network" then "this network" else (.country // .code // "somewhere not known") end;
    (.links | length) as $n
    | (if $n == 0 then "Nothing is connected right now"
       else "\($n) connection\(if $n == 1 then "" else "s" end) · \(.links | map(.program) | unique | length) program\(if (.links | map(.program) | unique | length) == 1 then "" else "s" end)"
            + ((.links | map(select(.code != null) | .code) | unique | length) as $c | if $c > 0 then " · \($c) countr\(if $c == 1 then "y" else "ies" end)" else "" end) end),
      (.links[] | "\(who) \(if .way == "in" then "from" else "to" end) \(far): \(.what) (\(.to) \(.proto) \(.port))"),
      (if (.doors | length) > 0 then "Listening:" else empty end),
      (.doors[] | "\(who) on \(.proto) \(.port): \(.what), for \(if .kind == "self" then "this computer only" else "the network" end)")'
}
