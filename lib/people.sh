#!/usr/bin/env bash
# People (docs/people.md): the people you keep, each with a name and what you know of them, the time where they are
# and how far their birthday is, and vCard files in and out. Sourced by commands/people/*, never run; needs
# lib/clock.sh (places, time zones, the clock's format) and lib/words.sh, and jq. Runs on bash 3.2 with GNU or BSD
# tools: the tests run it on macOS.
#
#   ~/.config/takumi/people/people.json   a JSON list, one object a person: id, name, role, email, phone, handle,
#                                         city, zone, birthday, group, pinned, notes. Yours alone (the folder 0700,
#                                         the file 0600), written whole into a new file that then takes its place;
#                                         anything else an object holds is kept as it is.
#   ~/.config/takumi/people/photos/       a person's photo, <id>.jpg, .png or .webp: a copy of the picture chosen,
#                                         yours alone (0600), one a person; it goes when they do.
#   ~/.local/share/takumi/people.json     where it was first kept. That folder is Takumi's own checkout, replaced
#                                         whole by a reinstall, so the first reading moves the file out of it.
#
# A birthday is kept as YYYY-MM-DD, or --MM-DD when the year is not known. A file that is not a list of objects is
# never written over: every function that would change it returns 6 instead.

people_dir="$HOME/.config/takumi/people"
people_store="$people_dir/people.json"
people_old="$HOME/.local/share/takumi/people.json"
people_photos="$people_dir/photos"
people_photo_most=8388608    # a photo's size at most, in bytes (8 MB)
people_said=""    # what the last change has to say, in words
people_id=""      # and the person it was about

# jq's side of it: a line and a note made safe to keep, a person with every field in place, birthdays, vCards.
IFS= read -r -d '' people_jq <<'JQ' || true
# One line of text: no control characters, single spaces, 200 letters at most.
def line: (if type == "string" then . elif type == "number" then tostring else "" end)
  | explode | map(if . < 32 or . == 127 then 32 else . end) | implode
  | gsub(" +"; " ") | sub("^ "; "") | sub(" $"; "") | .[0:200];
# Several lines: line ends as \n, no other control characters, 4000 letters at most.
def note: (if type == "string" then . else "" end)
  | gsub("\r\n?"; "\n") | explode | map(if . == 9 then 32 else . end | select(. == 10 or (. >= 32 and . != 127))) | implode
  | sub("^[ \n]+"; "") | sub("[ \n]+$"; "") | .[0:4000];
# A group or several: "Family,Work" reads "Family, Work".
def groups: line | split(",") | map(sub("^ "; "") | sub(" $"; "") | select(. != "")) | join(", ");
def digits: gsub("[^0-9+]"; "");
# Latin letters without their accents, for fold: each word is a plain letter, ":" and the letters that read as it.
def foldmap: "a:àáâãäåāąÀÁÂÃÄÅĀĄ c:çćčÇĆČ d:đďĐĎ e:èéêëēęěÈÉÊËĒĘĚ g:ğĞ i:ìíîïīıİÌÍÎÏĪ l:łŁ n:ñńňÑŃŇ o:òóôõöøōőÒÓÔÕÖØŌŐ r:řŘ s:šśşșŠŚŞȘ t:ťțţŤȚŢ u:ùúûüūůűÙÚÛÜŪŮŰ y:ýÿÝ z:žźżŽŹŻ ss:ß ae:æÆ oe:œŒ"
  | split(" ") | map(split(":") | .[0] as $to | (.[1] | explode | map({key: ([.] | implode), value: $to}))) | flatten | from_entries;
# fold($m): lower case, without accents, dots or apostrophes, "_" and "-" as spaces: "São Paulo" reads "sao paulo".
def fold($m): explode | map([.] | implode | $m[.] // .) | join("") | ascii_downcase
  | gsub("[.'\u2019]"; "") | gsub("[_ -]+"; " ") | sub("^ "; "") | sub(" $"; "");
def person: {id: (.id // "" | tostring), name: (.name | line), role: (.role | line), email: (.email | line),
  phone: (.phone | line), handle: (.handle | line), city: (.city | line), zone: (.zone | line),
  birthday: (.birthday | line), group: (.group | line), pinned: (.pinned == true), notes: (.notes | note)};
# The file as it must be: one list of objects. Each gets an id that is its own: one that is missing, odd or taken
# becomes p<place in the list>, the same at every reading until the next change writes it down.
def people: if type != "array" or any(.[]; type != "object") then error("not a list of people") else . end
  | . as $all
  | reduce range(0; length) as $i ({out: [], seen: {}};
      $all[$i] as $p
      | ($p.id | if type == "string" and test("^[A-Za-z0-9_-]{1,40}$") then . else "" end) as $id
      | (if $id != "" and (.seen[$id] | not) then $id
         else ("p\($i + 1)" | until(. as $c | ($all | any(.[]; .id == $c)) | not; . + "x")) end) as $use
      | .out += [$p + {id: $use}] | .seen[$use] = true)
  | .out;

def leap($y): ($y % 4 == 0 and $y % 100 != 0) or $y % 400 == 0;
def monthdays($y; $m): if $m == 2 then (if $y == null or leap($y) then 29 else 28 end)
  elif $m == 4 or $m == 6 or $m == 9 or $m == 11 then 30 else 31 end;
# A kept birthday as {year, month, day}, the year null when it has none; null when it is not a date.
def born: (capture("^(?<y>[0-9]{4})-(?<m>[0-9]{2})-(?<d>[0-9]{2})$") // capture("^(?:--)?(?<m>[0-9]{2})-(?<d>[0-9]{2})$") // null)
  | if . == null then null else {year: (if .y then (.y | tonumber) else null end), month: (.m | tonumber), day: (.d | tonumber)} end
  | if . == null or .month < 1 or .month > 12 or .day < 1 or .day > monthdays(.year; .month) or (.year != null and .year < 1) then null else . end;
def dayno($y; $m; $d): [$y, $m - 1, $d, 12, 0, 0, 0, 0] | mktime / 86400 | floor;
# The next time a birthday comes, from today {year, month, day}: {in: days, turns: years or null}. Someone born on
# 29 February has it on 28 February in a year without one.
def coming($t): . as $b | dayno($t.year; $t.month; $t.day) as $now
  | first(($t.year, $t.year + 1) as $y
      | (if $b.month == 2 and $b.day == 29 and (leap($y) | not) then 28 else $b.day end) as $d
      | dayno($y; $b.month; $d) as $n | select($n >= $now)
      | {in: ($n - $now), turns: (if $b.year != null and $y > $b.year then $y - $b.year else null end)});

# ---- vCard 4.0 out (RFC 6350)
# A text value: backslash, comma and line end escaped (section 3.4); a field of a compound value, ";" too.
def vtext: gsub("\\\\"; "\\\\") | gsub(","; "\\,") | gsub("\n"; "\\n");
def vfield: vtext | gsub(";"; "\\;");
def two: tostring | if length < 2 then "0" + . else . end;
def four: tostring | until(length >= 4; "0" + .);
# A line longer than 75 octets continues on the next after a space, never inside a character (section 3.2).
def vfold: explode
  | reduce .[] as $c ({lines: [], cur: [], n: 0};
      (if $c < 128 then 1 elif $c < 2048 then 2 elif $c < 65536 then 3 else 4 end) as $w
      | if .n + $w > 75 then .lines += [.cur | implode] | .cur = [32, $c] | .n = 1 + $w
        else .cur += [$c] | .n += $w end)
  | .lines + [.cur | implode] | join("\r\n");
# $kind is the kind of that person's photo (jpg, png, webp) or null. The picture itself is too long a line to
# pass through here: a line of ours marks its place, and people_vcards writes it there.
def vcard($kind): . as $p | ($p.birthday | born) as $b
  | ["BEGIN:VCARD", "VERSION:4.0", "FN:" + ($p.name | vtext)]
    + (if $p.role != "" then ["TITLE:" + ($p.role | vtext)] else [] end)
    + (if $p.email != "" then ["EMAIL:" + ($p.email | vtext)] else [] end)
    + (if $p.phone != "" then ["TEL:" + ($p.phone | vtext)] else [] end)
    + (if $b != null then ["BDAY:" + (if $b.year != null then ($b.year | four) else "--" end) + ($b.month | two) + ($b.day | two)]
       elif $p.birthday != "" then ["BDAY;VALUE=text:" + ($p.birthday | vtext)] else [] end)
    + (if $p.city != "" then ["ADR:;;;" + ($p.city | vfield) + ";;;"] else [] end)
    + (if $p.zone != "" then ["TZ:" + ($p.zone | vtext)] else [] end)
    + (if $p.group != "" then ["CATEGORIES:" + ($p.group | split(", ") | map(vtext) | join(","))] else [] end)
    + (if $p.notes != "" then ["NOTE:" + ($p.notes | vtext)] else [] end)
    + (if $p.handle != "" then ["X-TAKUMI-HANDLE:" + ($p.handle | vtext)] else [] end)
    + (if $kind != null then ["X-TAKUMI-PHOTO-HERE:" + $p.id + "." + $kind] else [] end)
    + ["END:VCARD"]
  | map(vfold + "\r\n") | join("");

# ---- vCard 3.0 and 4.0 in: unfolded lines, one a property
def unesc: gsub("\\\\(?<c>.)"; if .c == "n" or .c == "N" then "\n" else .c end);
# A value cut at each separator that no backslash stands before; the pieces keep their escapes.
def parts($sep): ($sep | explode[0]) as $s
  | reduce explode[] as $c ({out: [], cur: [], esc: false};
      if .esc then .cur += [$c] | .esc = false
      elif $c == 92 then .cur += [$c] | .esc = true
      elif $c == $s then .out += [.cur | implode] | .cur = []
      else .cur += [$c] end)
  | .out + [.cur | implode];
# [group.]NAME[;parameters]:value. A parameter's value may be quoted, with ":" and ";" inside it.
def cline: (capture("^(?:[A-Za-z0-9-]+\\.)?(?<name>[A-Za-z0-9-]+)(?<params>(?:;(?:[^\":;]|\"[^\"]*\")*)*):(?<value>.*)$") // null)
  | if . == null then null else .name |= ascii_upcase end;
def cards: reduce (split("\n")[] | sub("\r$"; "") | cline | select(. != null)) as $l ({out: [], cur: null};
    if $l.name == "BEGIN" then (if ($l.value | ascii_upcase) == "VCARD" then .cur = [] else . end)
    elif $l.name == "END" then (if ($l.value | ascii_upcase) == "VCARD" and .cur != null then .out += [.cur] | .cur = null else . end)
    elif .cur != null then .cur += [$l] else . end)
  | .out;
def pick($n): map(select(.name == $n));
# The one marked preferred (PREF=1, or TYPE=pref in 3.0), else the first.
def best: (map(select(.params | test("pref"; "i"))) + .) | (.[0].value // "");
def vperson: . as $c
  | ($c | pick("FN") | best | unesc | line) as $fn
  | ($c | pick("N") | best | parts(";") | map(parts(",") | map(unesc) | join(" "))) as $n
  | ($c | pick("TITLE") | best | unesc | line) as $title
  | ($c | pick("ORG") | best | (parts(";")[0] // "") | unesc | line) as $org
  | ($c | pick("BDAY") | .[0] // null) as $bd
  | ($bd.value // "" | sub("T.*$"; "")) as $bv
  # The address: town, region and country, each of its pieces kept ("Ikeja, Lagos"). The town is where they are;
  # the region and the country help find the time zone when the town alone does not, and then go.
  | ($c | pick("ADR") | best | parts(";")) as $adr
  | def adrpart($i): ($adr[$i] // "") | parts(",") | map(unesc | line) | map(select(. != "")) | join(", ");
    ([adrpart(3), adrpart(4), adrpart(6)]) as $where
  # Every number: the preferred one is the phone, the others go into the notes, each with what the card calls it.
  | (env.PEOPLE_TEL // "{}" | fromjson) as $tw
  | ($c | pick("TEL")) as $tels
  | (($tels | map(select(.params | test("pref"; "i")))) + $tels | .[0] // null) as $chosen
  | ($tels | if $chosen == null then -1 else index([$chosen]) end) as $ci
  | def number: .value | unesc | sub("^tel:"; ""; "i") | line;
    def kind: (.params | ascii_downcase) as $p
      | if ($p | test("cell|mobile|iphone")) then ($tw.mobile // "mobile") elif ($p | test("fax")) then ($tw.fax // "fax")
        elif ($p | test("work")) then ($tw.work // "work") elif ($p | test("home")) then ($tw.home // "home") else "" end;
    ($chosen // {value: ""} | number) as $phone
  | ([$tels | to_entries[] | select(.key != $ci) | .value | select((number | digits) != "" and (number | digits) != ($phone | digits))
      | ([kind, number] | map(select(. != "")) | join(" "))] | unique) as $others
  | {version: ($c | pick("VERSION") | best | line),
     name: (if $fn != "" then $fn else ([$n[1], $n[2], $n[0]] | map(select(. != null and . != "")) | join(" ") | line) end),
     role: ([$title, $org] | map(select(. != "")) | if length == 2 and .[0] == .[1] then [.[0]] else . end | join(", ") | line),
     email: ($c | pick("EMAIL") | best | unesc | line),
     phone: $phone,
     handle: ($c | pick("X-TAKUMI-HANDLE") | best | unesc | line),
     city: ($where | map(select(. != "")) | .[0] // "" | line),
     adr_region: $where[1], adr_country: $where[2],
     zone: ($c | pick("TZ") | map(select(.params | test("utc-offset|uri"; "i") | not)) | best | unesc | line),
     birthday: (if ($bv | test("^[0-9]{4}-?[0-9]{2}-?[0-9]{2}$")) then ($bv | gsub("-"; "") | .[0:4] + "-" + .[4:6] + "-" + .[6:8] | if born == null then "" else . end)
                elif ($bv | test("^--[0-9]{2}-?[0-9]{2}$")) then ($bv | gsub("-"; "") | "--" + .[0:2] + "-" + .[2:4] | if born == null then "" else . end)
                elif $bd != null and ($bd.params | test("VALUE=text"; "i")) then ($bd.value | unesc | line)
                else "" end),
     group: ($c | pick("CATEGORIES") | map(.value | parts(",") | map(unesc | line)) | flatten | map(select(. != "")) | join(", ")),
     pinned: false,
     # A picture inside the card, as base64: 4.0's "data:" value or 3.0's ENCODING=b. people_cards kept the
     # whole line in a file and passes its start on as X-TAKUMI-PHOTO-<file>; this says which file, and how many
     # octets of it come before the picture. One that is an address is left where it is: nothing is fetched.
     photo: ($c | map(select(.name | test("^X-TAKUMI-PHOTO-[0-9]+$"))
         | (.name | sub("^X-TAKUMI-PHOTO-"; "") | tonumber) as $file | .value as $all | ($all | cline) as $l
         | select($l != null and $l.name == "PHOTO")
         | (($all | length) - ($l.value | length)) as $before
         | if ($l.value | test("^data:image/[A-Za-z0-9.+-]+;base64,"; "i")) then {file: $file, skip: ($before + ($l.value | capture("^(?<h>[^,]*,)").h | length))}
           elif ($l.params | test(";ENCODING=(b|base64)(;|$)"; "i")) then {file: $file, skip: $before}
           else empty end) | first // null),
     notes: ([($c | pick("NOTE") | map(.value | unesc) | join("\n\n")),
              (if ($others | length) > 0 then ($tw.other // "Other numbers: {list}") | split("{list}") | join($others | join(", ")) else "" end)]
             | map(select(. != "")) | join("\n\n") | note)};
JQ

# ---- The file

# people_read: the file as one line of JSON, a list of objects, each with an id of its own. No file, or an empty
# one, is nobody. Returns 6, printing nothing, when the file is anything else.
people_read() {
  people_move || return 6
  [[ -f "$people_store" ]] || { echo '[]'; return 0; }
  grep -q '[^[:space:]]' "$people_store" 2>/dev/null || { echo '[]'; return 0; }
  jq -cs "$people_jq"'if length != 1 then error("not one list") else .[0] | people end' "$people_store" 2>/dev/null || return 6
}
# people_move: a file from where People first kept it comes to where it is kept now, byte for byte, and only once
# the new one is in place does the old one go. With a file in both places the new one is used and the old is left.
people_move() {
  local tmp="$people_store.new.$$"
  [[ -f "$people_old" && ! -e "$people_store" ]] || return 0
  ( mkdir -p "${people_dir%/*}"; umask 077; mkdir -p "$people_dir" && cat "$people_old" > "$tmp" ) 2>/dev/null && cmp -s "$people_old" "$tmp" && mv -f "$tmp" "$people_store" \
    || { rm -f "$tmp"; return 1; }
  rm -f "$people_old"
}
# people_write: the list on its input becomes the file. It is written beside it under a mask that leaves it yours
# alone from its first byte, and then renamed over it, so a reader sees the old list or the new one, never half.
people_write() {
  local tmp="$people_store.new.$$"
  ( mkdir -p "${people_dir%/*}"; umask 077; mkdir -p "$people_dir" ) || return 1
  if ! ( umask 077; jq 'if type != "array" then error("not a list") else . end' > "$tmp" ) 2>/dev/null || [[ ! -s "$tmp" ]]; then
    rm -f "$tmp"; return 1
  fi
  mv -f "$tmp" "$people_store"
}
people_unreadable() {
  # The folder as a person reads it, ~ for home. (A ~ in ${x/#$HOME/~} is expanded again by bash 5.2.)
  local f=$people_store
  [[ "$f" != "$HOME"/* ]] || f="~${f#"$HOME"}"
  words "People cannot read {file}: it is not a list of people. It is left as it is; mend it or move it away." file="$f"
}
# people_new_id <the list>: eight hex digits no one in it has.
people_new_id() {
  local id
  while :; do
    id=$(od -An -N4 -tx1 /dev/urandom | tr -d ' \n')
    [[ ${#id} -eq 8 && "$1" != *"\"id\":\"$id\""* ]] && { echo "$id"; return 0; }
  done
}
# people_name <the list> <id>: that person's name, or nothing.
people_name() { ID=$2 jq -r "$people_jq"'first(.[] | select(.id == env.ID) | .name | line) // ""' <<< "$1"; }

# ---- Where someone is

people_zone_ok() { local re='^[A-Za-z0-9_+-]+(/[A-Za-z0-9_+-]+)*$'; [[ "$1" =~ $re && -f "$TAKUMI_ZONEINFO/$1" ]]; }
# people_place <town> [region] [country]: "zone<TAB>city<TAB>country" when the place means one time zone, from the
# zone table and Takumi's table of cities alone: a person's town is never sent anywhere to be looked up. The town
# is tried first, then each part of it ("Ikeja, Lagos, Nigeria": Ikeja, then Lagos), then the region, then the
# country, when it has one zone. Only a name the tables know whole is sure. Otherwise it prints the candidates of
# the first that found any, and returns 4 when they are each named whole (a country with several zones, two cities
# of one name), 3 when they only start that way ("did you mean"), 1 when nothing is known.
people_place() {
  local a p found n kind rc=1 first="" pieces=()
  for a in "$@"; do
    [[ -n "${a//[[:space:],]/}" ]] || continue
    pieces+=("$a")
    if [[ "$a" == *,* ]]; then
      while IFS= read -r p; do [[ -n "$p" ]] && pieces+=("$p"); done <<< "$(printf '%s' "$a" | tr ',' '\n' | sed 's/^ *//; s/ *$//')"
    fi
  done
  (( ${#pieces[@]} )) || return 1
  for p in "${pieces[@]}"; do
    found=$(clock_match "$p"); [[ -n "$found" ]] || continue
    n=$(printf '%s\n' "$found" | grep -c .); kind=${found%%$'\t'*}
    if [[ "$kind" == exact ]] && (( n == 1 )); then printf '%s\n' "${found#*$'\t'}"; return 0; fi
    if [[ -z "$first" ]]; then
      first=$(printf '%s\n' "$found" | cut -f2-)
      if [[ "$kind" == exact ]]; then rc=4; else rc=3; fi
    fi
  done
  [[ -n "$first" ]] && printf '%s\n' "$first"
  return "$rc"
}
# people_resolve <people, as person makes them>: the same, each zone one this computer knows: the kept one, else
# the one the city means (or, for a card just read, its region or country: adr_region and adr_country, which go),
# else "". The three are kept apart by the unit separator (octal 037): a tab is blank to read, and runs of it fold.
people_resolve() {
  local z c r k found good='{}' from='{}'
  while IFS= read -r z; do
    [[ -n "$z" ]] && people_zone_ok "$z" && good=$(Z=$z jq -c '. + {(env.Z): true}' <<< "$good")
  done <<< "$(jq -r '[.[].zone | select(. != "")] | unique | .[]' <<< "$1")"
  while IFS=$'\037' read -r c r k; do
    [[ -n "$c$r$k" ]] || continue
    found=$(people_place "$c" "$r" "$k") || continue
    from=$(W="$c"$'\037'"$r"$'\037'"$k" Z=${found%%$'\t'*} jq -c '. + {(env.W): env.Z}' <<< "$from")
  done <<< "$(jq -r --argjson good "$good" '[.[] | select((.city != "" or (.adr_region // "") != "" or (.adr_country // "") != "") and ($good[.zone] | not))
      | [.city, (.adr_region // ""), (.adr_country // "")] | join("\u001f")] | unique | .[]' <<< "$1")"
  jq -c --argjson good "$good" --argjson from "$from" 'map(.zone = (if $good[.zone] then .zone
      else ($from[[.city, (.adr_region // ""), (.adr_country // "")] | join("\u001f")] // "") end) | del(.adr_region, .adr_country))' <<< "$1"
}

# ---- Birthdays

# people_birthday <text>: a birthday as it is kept, from the ways it is written: 1990-03-14, 19900314, 03-14,
# --03-14, 14 March, 14 Mar 1990, March 14, March 14 1990. Nothing for nothing. Returns 1 for anything else, a day
# the month has not (29 February in a year without one), or a day still to come.
people_birthday() {
  local t y="" m="" d="" max today
  local iso='^([0-9]{4})-([0-9]{1,2})-([0-9]{1,2})$' basic='^([0-9]{4})([0-9]{2})([0-9]{2})$' short='^(--)?([0-9]{1,2})-?([0-9]{1,2})$'
  local dm='^([0-9]{1,2}) ([a-z]+)( ([0-9]{4}))?$' md='^([a-z]+) ([0-9]{1,2})( ([0-9]{4}))?$'
  t=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | tr ',.\t' '   ' | tr -s ' ' | sed 's/^ //; s/ $//')
  [[ -n "$t" ]] || return 0
  if [[ "$t" =~ $iso || "$t" =~ $basic ]]; then y=${BASH_REMATCH[1]}; m=${BASH_REMATCH[2]}; d=${BASH_REMATCH[3]}
  elif [[ "$t" =~ $short ]]; then
    m=${BASH_REMATCH[2]}; d=${BASH_REMATCH[3]}
    # "314" and "1403" say nothing certain; without a year the month and the day are two digits each, or apart.
    [[ "$t" == *-* || ( ${#m} -eq 2 && ${#d} -eq 2 ) ]] || return 1
  elif [[ "$t" =~ $dm ]]; then d=${BASH_REMATCH[1]}; m=$(people_month "${BASH_REMATCH[2]}") || return 1; y=${BASH_REMATCH[4]}
  elif [[ "$t" =~ $md ]]; then m=$(people_month "${BASH_REMATCH[1]}") || return 1; d=${BASH_REMATCH[2]}; y=${BASH_REMATCH[4]}
  else return 1; fi
  m=$((10#$m)); d=$((10#$d))
  (( m >= 1 && m <= 12 && d >= 1 )) || return 1
  case $m in 4|6|9|11) max=30 ;; 2) max=29 ;; *) max=31 ;; esac
  if [[ -n "$y" ]]; then
    y=$((10#$y)); (( y >= 1 )) || return 1
    if (( m == 2 )) && ! (( (y % 4 == 0 && y % 100 != 0) || y % 400 == 0 )); then max=28; fi
  fi
  (( d <= max )) || return 1
  if [[ -n "$y" ]]; then
    t=$(printf '%04d-%02d-%02d' "$y" "$m" "$d"); today=$(clock_today)
    [[ ! "$t" > "$today" ]] || return 1
    printf '%s\n' "$t"
  else printf -- '--%02d-%02d\n' "$m" "$d"; fi
}
people_month() {
  case "$1" in
    jan|january) echo 1 ;; feb|february) echo 2 ;; mar|march) echo 3 ;; apr|april) echo 4 ;; may) echo 5 ;; jun|june) echo 6 ;;
    jul|july) echo 7 ;; aug|august) echo 8 ;; sep|sept|september) echo 9 ;; oct|october) echo 10 ;; nov|november) echo 11 ;;
    dec|december) echo 12 ;; *) return 1 ;;
  esac
}

# ---- What the window reads

# people_list_json: one line, {format, offset, today, people: [...], problem}. format is 12h or 24h and offset
# this computer's seconds east of UTC, so the window tells the time anywhere from its own clock. Each person is
# the kept fields and: zone (the kept one, or the one the city means), offset (seconds east of UTC there, or
# null), diff ("+9 h", "same time", or ""), born ({year, month, day, in, turns}, or null without a birthday that
# is a date), photo (the whole path of their picture, or "") with photoAt (a word that changes when the picture
# does) and key (the name as fold reads it). Pinned people first, then by key. Returns 6, with
# problem saying why and nobody listed, when the file cannot be read.
people_list_json() {
  local raw eff z off here map='{}'
  if ! raw=$(people_read); then
    P=$(people_unreadable) jq -cn '{format: "", offset: 0, today: "", people: [], problem: env.P}'
    return 6
  fi
  here=$(clock_offset)
  eff=$(people_resolve "$(jq -c "$people_jq"'map(person)' <<< "$raw")")
  while IFS= read -r z; do
    [[ -n "$z" ]] || continue
    off=$(clock_offset "$z")
    map=$(Z=$z D=$(clock_diff $(( off - here ))) jq -c --argjson o "$off" '. + {(env.Z): {offset: $o, diff: env.D}}' <<< "$map")
  done <<< "$(jq -r '[.[].zone | select(. != "")] | unique | .[]' <<< "$eff")"
  F=$(clock_format) T=$(clock_today) jq -c --argjson here "$here" --argjson zones "$map" --slurpfile ph <(people_photo_table) "$people_jq"'
    foldmap as $m | ($ph | map({key: .id, value: .}) | from_entries) as $photos | (env.T | split("-") | map(tonumber) | {year: .[0], month: .[1], day: .[2]}) as $t
    | [range(0; length) as $i | .[$i] as $p | ($p.birthday | born) as $b
       | $p + {key: ($p.name | fold($m)), offset: ($zones[$p.zone].offset // null), diff: ($zones[$p.zone].diff // ""),
               born: (if $b == null then null else $b + ($b | coming($t)) end),
               photo: ($photos[$p.id].path // ""), photoAt: ($photos[$p.id].at // "")}]
    | sort_by([(.pinned | not), .key, .name])
    | {format: env.F, offset: $here, today: env.T, people: ., problem: ""}' <<< "$eff"
}

# ---- Changing it
# Each returns 0 with people_said (and people_id) set, or: 2 not a person · 4 no such person, or already here ·
# 5 no name, or not a birthday · 6 the file cannot be read · 1 it could not be written.

# people_save: a person as a JSON object on its input, never in arguments. With an id, that person's fields are
# given are replaced, and the fields left out and whatever else the kept object held stay; without one, a new person. The zone is the one given when
# this computer knows it, else the one kept while the city stays, else the one the city means.
people_save() {
  local in raw norm id name city zone="" bday was found rc note="" new
  in=$(jq -c "$people_jq"'select(type == "object") | (keys) as $has
    | (person | del(.pinned)) + {group: (.group | groups), pinned: (if has("pinned") then .pinned == true else null end), has: $has}' 2>/dev/null || true)
  [[ -n "$in" ]] || { people_said=$(words "That is not a person"); return 2; }
  raw=$(people_read) || { people_said=$(people_unreadable); return 6; }
  norm=$(jq -c "$people_jq"'map(person)' <<< "$raw")
  id=$(jq -r .id <<< "$in"); name=$(jq -r .name <<< "$in"); city=$(jq -r .city <<< "$in")
  if [[ -n "$id" && "$(ID=$id jq -r 'any(.[]; .id == env.ID)' <<< "$raw")" != true ]]; then
    people_said=$(words "That person is no longer in People"); return 4
  fi
  # A change says only what it changes: what the object leaves out stays as it is kept.
  if [[ -n "$id" ]]; then
    in=$(ID=$id jq -c --argjson n "$in" 'first(.[] | select(.id == env.ID)) as $was
      | $n + ($was | with_entries(select(.key as $k | ($n.has | index($k)) == null and ($n | has($k)) and $k != "pinned" and $k != "id")))' <<< "$norm")
    name=$(jq -r .name <<< "$in"); city=$(jq -r .city <<< "$in")
  fi
  [[ -n "$name" ]] || { people_said=$(words "A person needs a name"); return 5; }
  # A birthday that is given is read; one left out stays as it is kept, whatever it says.
  if [[ "$(jq -r '.has | index("birthday") != null' <<< "$in")" != true ]]; then bday=$(jq -r .birthday <<< "$in")
  else bday=$(people_birthday "$(jq -r .birthday <<< "$in")") || { people_said=$(words "A birthday is written like 1990-03-14, 03-14 or 14 March, and is not still to come"); return 5; }; fi
  if [[ -n "$city" ]]; then
    zone=$(jq -r 'if (.has | index("zone")) != null then .zone else "" end' <<< "$in")
    people_zone_ok "$zone" || zone=""
    if [[ -z "$zone" && -n "$id" ]]; then
      was=$(ID=$id C=$city jq -r 'first(.[] | select(.id == env.ID and .city == env.C) | .zone) // ""' <<< "$norm")
      if [[ -n "$was" ]] && people_zone_ok "$was"; then zone=$was; fi
    fi
    if [[ -z "$zone" ]]; then
      rc=0; found=$(people_place "$city") || rc=$?
      case $rc in
        0) zone=${found%%$'\t'*} ;;
        4) note=$(words "{place} has several time zones: try {zones}" place="$city" zones="$(clock_several "$found")") ;;
        3) note=$(words "no time zone found for {place}: did you mean {zones}?" place="$city" zones="$(clock_several "$found")") ;;
        *) note=$(words "no time zone found for {place}: a large city nearby gives their time" place="$city") ;;
      esac
    fi
  fi
  if [[ -z "$id" ]]; then
    if [[ "$(jq -r --argjson n "$in" "$people_jq"'any(.[]; (.name | ascii_downcase) == ($n.name | ascii_downcase)
          and ((.email != "" and (.email | ascii_downcase) == ($n.email | ascii_downcase))
            or (.phone != "" and (.phone | digits) == ($n.phone | digits))
            or (.email == "" and .phone == "" and $n.email == "" and $n.phone == "")))' <<< "$norm")" == true ]]; then
      people_said=$(words "{name} is in People already" name="$name"); return 4
    fi
    new=$(people_new_id "$raw")
  else new=$id; fi
  Z=$zone B=$bday NEW=$new jq --argjson n "$in" '
    ($n | del(.pinned, .has) + {zone: env.Z, birthday: env.B, id: env.NEW}) as $e
    | if $n.id == "" then . + [$e + {pinned: ($n.pinned == true)}]
      else map(if .id == $n.id then . + $e + (if $n.pinned != null then {pinned: $n.pinned} else {} end) else . end) end' <<< "$raw" \
    | people_write || { people_said=$(words "People could not be saved"); return 1; }
  people_id=$new
  if [[ -n "$note" ]]; then people_said=$(words "Saved {name} · {note}" name="$name" note="$note"); else people_said=$(words "Saved {name}" name="$name"); fi
}

# people_remove <id>
people_remove() {
  local raw name
  raw=$(people_read) || { people_said=$(people_unreadable); return 6; }
  [[ "$(ID=$1 jq -r 'any(.[]; .id == env.ID)' <<< "$raw")" == true ]] || { people_said=$(words "That person is no longer in People"); return 4; }
  name=$(people_name "$raw" "$1")
  ID=$1 jq 'map(select(.id != env.ID))' <<< "$raw" | people_write || { people_said=$(words "People could not be saved"); return 1; }
  people_photo_drop "$1"
  people_id=$1; people_said=$(words "Removed {name}" name="$name")
}

# people_pin <id> on|off: a pinned person is listed before the others.
people_pin() {
  local raw name
  raw=$(people_read) || { people_said=$(people_unreadable); return 6; }
  [[ "$(ID=$1 jq -r 'any(.[]; .id == env.ID)' <<< "$raw")" == true ]] || { people_said=$(words "That person is no longer in People"); return 4; }
  name=$(people_name "$raw" "$1")
  ID=$1 ON=$2 jq 'map(if .id == env.ID then .pinned = (env.ON == "on") else . end)' <<< "$raw" | people_write || { people_said=$(words "People could not be saved"); return 1; }
  people_id=$1
  if [[ "$2" == on ]]; then people_said=$(words "{name} is kept at the top" name="$name"); else people_said=$(words "{name} is back among the others" name="$name"); fi
}

# ---- A person's photo

# people_image_kind <file>: jpg, png or webp, by the file's first bytes and never by its name. Returns 1 for
# anything else.
people_image_kind() {
  local h
  h=$(od -An -N12 -tx1 "$1" 2>/dev/null | tr -d ' \n')
  case "$h" in
    ffd8ff*) echo jpg ;;
    89504e470d0a1a0a*) echo png ;;
    52494646????????57454250) echo webp ;;
    *) return 1 ;;
  esac
}
# people_photo_ok <file>: true for a picture People keeps that is no larger than a photo may be.
people_photo_ok() {
  local size
  people_image_kind "$1" >/dev/null || return 1
  size=$(wc -c < "$1" | tr -d ' ')
  (( size <= people_photo_most ))
}
# people_photo_of <id>: the whole path of that person's photo. Returns 1, printing nothing, when they have none.
people_photo_of() {
  local e
  for e in jpg png webp; do
    [[ -f "$people_photos/$1.$e" ]] && { printf '%s\n' "$people_photos/$1.$e"; return 0; }
  done
  return 1
}
# people_photo_drop <id> [kind to keep]: that person's photo goes, in every kind but the one named.
people_photo_drop() {
  local id=${1:?} e
  for e in jpg png webp; do
    [[ "$e" == "${2:-}" ]] || rm -f "${people_photos:?}/${id:?}.${e:?}"
  done
}
# people_photo_put <id> <file>: a copy of the picture becomes that person's photo, yours alone from its first
# byte and renamed into place; a photo of another kind they had goes. Returns 5 when it is not a picture People
# keeps or is too large, 1 when it could not be written. The id is one people_read gave.
people_photo_put() {
  local id=${1:?} kind tmp
  people_photo_ok "$2" || return 5
  kind=$(people_image_kind "$2")
  ( mkdir -p "${people_dir%/*}"; umask 077; mkdir -p "$people_photos" ) || return 1
  tmp="${people_photos:?}/.${id:?}.new.$$"
  if ! ( umask 077; cat "$2" > "$tmp" ) 2>/dev/null || ! mv -f "$tmp" "$people_photos/$id.$kind"; then rm -f "$tmp"; return 1; fi
  people_photo_drop "$id" "$kind"
}
# people_photo_table: one JSON line a photo, {id, path, at}; at is its time and size, so it changes when the
# picture does.
people_photo_table() {
  local f files=()
  for f in "$people_photos"/*.jpg "$people_photos"/*.png "$people_photos"/*.webp; do
    if [[ -f "$f" ]]; then files+=("$f"); fi
  done
  (( ${#files[@]} > 0 )) || return 0
  if stat -c %Y / >/dev/null 2>&1; then stat -c '%Y-%s %n' "${files[@]}"; else stat -f '%m-%z %N' "${files[@]}"; fi \
    | jq -Rc 'capture("^(?<at>[0-9]+-[0-9]+) (?<path>.*/(?<id>[A-Za-z0-9_-]+)\\.(?:jpg|png|webp))$")'
}
# people_unbase64 <from> <to>: base64 back into bytes, with GNU's base64 or BSD's.
people_unbase64() { base64 -d < "$1" > "$2" 2>/dev/null || base64 -D < "$1" > "$2" 2>/dev/null; }

# people_photo <id> <file>: that picture is the person's photo from now on, in place of the one they had.
# Returns 0 with people_said set, or: 2 no such file · 4 no such person · 5 not a JPEG, PNG or WebP picture, or
# larger than 8 MB · 6 the file of people cannot be read · 1 it could not be written.
people_photo() {
  local raw name rc=0
  raw=$(people_read) || { people_said=$(people_unreadable); return 6; }
  [[ "$(ID=$1 jq -r 'any(.[]; .id == env.ID)' <<< "$raw")" == true ]] || { people_said=$(words "That person is no longer in People"); return 4; }
  [[ -f "$2" && -r "$2" ]] || { people_said=$(words "There is no file {file}" file="$2"); return 2; }
  name=$(people_name "$raw" "$1")
  if ! people_image_kind "$2" >/dev/null; then
    people_said=$(words "{file} is not a JPEG, PNG or WebP picture" file="$(basename "$2")"); return 5
  fi
  if ! people_photo_ok "$2"; then
    people_said=$(words "{file} is larger than 8 MB: a smaller copy will do for a photo" file="$(basename "$2")"); return 5
  fi
  # An id that was only made up at this reading is written down first, so the photo stays this person's.
  if [[ "$(ID=$1 jq -r 'any(.[]?; .id? == env.ID)' "$people_store" 2>/dev/null)" != true ]]; then
    people_write <<< "$raw" || { people_said=$(words "People could not be saved"); return 1; }
  fi
  people_photo_put "$1" "$2" || rc=$?
  if (( rc != 0 )); then people_said=$(words "The photo could not be saved"); return 1; fi
  people_id=$1; people_said=$(words "{name} has a photo" name="$name")
}
# people_photo_remove <id>: their photo goes. Returns 0, 4 or 6 as people_photo does.
people_photo_remove() {
  local raw name
  raw=$(people_read) || { people_said=$(people_unreadable); return 6; }
  [[ "$(ID=$1 jq -r 'any(.[]; .id == env.ID)' <<< "$raw")" == true ]] || { people_said=$(words "That person is no longer in People"); return 4; }
  name=$(people_name "$raw" "$1"); people_id=$1
  if ! people_photo_of "$1" >/dev/null; then people_said=$(words "{name} has no photo" name="$name"); return 0; fi
  people_photo_drop "$1"
  people_said=$(words "The photo of {name} is taken off" name="$name")
}

# ---- vCards (RFC 6350)

# people_vcards <ids, one a line; none for everyone>: their cards as vCard 4.0, UTF-8, each line ended CRLF, a
# person's photo inside their card.
# Returns 6 when the file cannot be read, 4 when nobody was meant.
people_vcards() {
  local raw eff
  raw=$(people_read) || return 6
  eff=$(people_resolve "$(IDS=$1 jq -c "$people_jq"'(env.IDS | split("\n") | map(select(. != ""))) as $ids
    | map(person) | map(select(($ids | length) == 0 or (.id as $i | $ids | index($i) != null)))' <<< "$raw")")
  [[ "$eff" != "[]" ]] || return 4
  # A photo goes in where the card marks its place: vCard 4.0's "data:" address with the picture in base64 (RFC
  # 6350 section 6.2.4, RFC 2397), folded as every line is. It never passes through a variable or an argument.
  jq -rj --slurpfile ph <(people_photo_table) "$people_jq"'
      ($ph | map({key: .id, value: (.path | sub("^.*\\."; ""))}) | from_entries) as $kind | .[] | vcard($kind[.id] // null)' <<< "$eff" \
    | D=$people_photos LC_ALL=C awk '
      /^X-TAKUMI-PHOTO-HERE:[A-Za-z0-9_-]+\.(jpg|png|webp)\r$/ {
        name = $0; sub(/^[^:]*:/, "", name); sub(/\r$/, "", name)
        kind = name; sub(/^.*\./, "", kind)
        printf "PHOTO:data:image/%s;base64,\r\n", (kind == "jpg" ? "jpeg" : kind)
        cmd = "base64 < \"$D\"/" name " | tr -d \"\\r\\n\" | fold -w 74"
        while ((cmd | getline line) > 0) printf " %s\r\n", line
        close(cmd)
        next
      }
      { print }'
}

# people_cards <file.vcf> [folder]: the people in a vCard file as {people: [...], left: n}: version 3.0 and 4.0
# cards with a name; left counts the cards that were neither. Folded lines are joined first, by octets, so a
# character a careless writer folded in two is whole again. Returns 5 when what it then reads is not UTF-8.
# With a folder, a picture inside the n-th person's card is written there as <n>.b64, still base64, and their
# photo is n; without one, and for everyone else, photo is null. A picture is megabytes on one line, so its
# line goes to a file of its own as it is read and only its first 400 octets go on with the rest.
people_cards() {
  local lines dir=${2:-} got n file skip
  lines=$( umask 077; LC_ALL=C awk -v d="$dir" '
    function flush() {
      if (!have) return
      if (photo) {
        if (f != "") close(f)
        gsub(/[\200-\377]/, "?", buf)
        print "X-TAKUMI-PHOTO-" k ":" substr(buf, 1, 400)
      } else if (buf !~ /^([A-Za-z0-9-]+\.)?[Xx]-[Tt][Aa][Kk][Uu][Mm][Ii]-[Pp][Hh][Oo][Tt][Oo]-/) print buf
    }
    NR == 1 { sub(/^\357\273\277/, "") }
    { sub(/\r$/, "") }
    have && /^[ \t]/ {
      piece = substr($0, 2)
      if (!photo) buf = buf piece
      else { if (length(buf) < 400) buf = buf piece; if (f != "") printf "%s", piece > f }
      next
    }
    {
      flush(); have = 1; buf = $0; photo = 0; f = ""
      if (buf ~ /^([A-Za-z0-9-]+\.)?[Pp][Hh][Oo][Tt][Oo][;:]/) {
        photo = 1; k++
        if (d != "") { f = d "/" k ".line"; printf "%s", buf > f }
      }
    }
    END { flush() }' "$1" \
    | LC_ALL=C grep -iE '^(X-TAKUMI-PHOTO-[0-9]+|([A-Za-z0-9-]+\.)?(BEGIN|END|VERSION|FN|N|TEL|EMAIL|BDAY|NOTE|TITLE|ORG|ADR|TZ|CATEGORIES|X-TAKUMI-HANDLE))[;:]' || true)
  if command -v iconv >/dev/null; then printf '%s' "$lines" | iconv -f UTF-8 -t UTF-8 >/dev/null 2>&1 || return 5; fi
  # The first line is the people; after it one line a picture: whose, in which file, after how many octets.
  # What a card calls its other numbers, in the person's language.
  got=$(PEOPLE_TEL=$(jq -cn --arg mobile "$(words "mobile")" --arg work "$(words "work")" --arg home "$(words "home")" --arg fax "$(words "fax")" \
      --arg other "$(words "Other numbers: {list}")" '{mobile: $mobile, work: $work, home: $home, fax: $fax, other: $other}') \
    jq -Rsr "$people_jq"'cards | map(vperson)
    | (map(select((.version == "3.0" or .version == "4.0") and .name != "") | del(.version))) as $in
    | ({people: ($in | to_entries | map(.key as $n | .value | .photo |= (if . != null then $n else null end))),
        left: (map(select((.version != "3.0" and .version != "4.0") or .name == "")) | length)} | tojson),
      ($in | to_entries[] | select(.value.photo != null) | "\(.key) \(.value.photo.file) \(.value.photo.skip)")' <<< "$lines") || return 1
  if [[ -n "$dir" ]]; then
    while read -r n file skip; do
      [[ -n "$n" && -f "$dir/$file.line" ]] || continue
      ( umask 077; tail -c +$(( skip + 1 )) "$dir/$file.line" | LC_ALL=C tr -cd 'A-Za-z0-9+/=' > "$dir/$n.b64" )
    done <<< "$(tail -n +2 <<< "$got")"
    head -n 1 <<< "$got"
  else head -n 1 <<< "$got" | jq -c '.people |= map(.photo = null)'; fi
}

# people_import <file.vcf>: its people join the list, one card or thousands (a phone's, Google's or iCloud's
# export). A card for someone already here is merged, not doubled: the same name as fold reads it, and no email
# or phone that differs from the one kept. A merge fills in what the kept person lacks and changes nothing they
# have: a picture inside the card too, for a person who has no photo. A picture that is an address is not
# fetched. people_said says how many came, were filled in, were here already, and were left out.
people_import() {
  local work rc=0
  [[ -f "$1" && -r "$1" ]] || { people_said=$(words "There is no file {file}" file="$1"); return 2; }
  people_read >/dev/null || { people_said=$(people_unreadable); return 6; }
  # The cards' pictures wait in a folder of their own, yours alone, that goes when the import ends.
  work="$people_dir/.import.$$"
  ( mkdir -p "${people_dir%/*}"; umask 077; mkdir -p "$work" ) || { people_said=$(words "People could not be saved"); return 1; }
  people_import_from "$1" "$work" || rc=$?
  rm -rf "${people_dir:?}/.import.$$"
  return "$rc"
}
people_import_from() {
  local raw got eff ids n add fill same left bit work=$2 b k valid="" has id
  raw=$(people_read) || { people_said=$(people_unreadable); return 6; }
  got=$(people_cards "$1" "$work") || { people_said=$(words "{file} is not a vCard file in UTF-8" file="$(basename "$1")"); return 5; }
  # Only what is a picture People keeps is kept: the rest of the card comes without it.
  for b in "$work"/*.b64; do
    [[ -f "$b" ]] || continue
    k=${b##*/}; k=${k%.b64}
    if people_unbase64 "$b" "$work/$k.bin" && people_photo_ok "$work/$k.bin"; then valid+="$k,"; fi
  done
  has=$(people_photo_table | jq -sc 'map({key: .id, value: true}) | from_entries')
  left=$(jq -r .left <<< "$got")
  eff=$(people_resolve "$(jq -c .people <<< "$got")")
  n=$(jq -r length <<< "$eff")
  ids=$(od -An -N$(( n * 4 + 4 )) -tx1 /dev/urandom | tr -d ' \n' | fold -w 8 | jq -R . | jq -sc .)
  # All of it reaches jq on its input: an address book is longer than an argument may be.
  got=$(printf '%s\n' "$raw" "$eff" "$ids" "[${valid%,}]" "$has" | jq -cs "$people_jq"'
    .[1] as $new | .[2] as $ids | (.[3] | map({key: tostring, value: true}) | from_entries) as $ok | .[4] as $has | .[0]
    | foldmap as $m
    | def agree($a; $b): $a == "" or $b == "" or $a == $b;
      # What the card knows and the kept person does not.
      def lacks($kept; $card): ["role", "email", "phone", "handle", "city", "birthday", "group", "notes"]
        | map(select(($kept[.] // "") == "" and ($card[.] // "") != "")) as $keys
        | ($keys | map({key: ., value: $card[.]}) | from_entries)
          + (if ($keys | index("city")) != null and $card.zone != "" then {zone: $card.zone} else {} end);
      . as $kept | ($kept | map(person)) as $known
      | reduce range(0; $new | length) as $i (
          {list: $kept, known: $known, add: 0, fill: 0, same: 0, photos: [], has: $has,
           at: (reduce range(0; $known | length) as $k ({}; .[$known[$k].name | fold($m)] += [$k])),
           used: ($kept | map({key: .id, value: true}) | from_entries)};
          $new[$i] as $p | ($p.name | fold($m)) as $key
          | (if $p.photo != null and $ok[$p.photo | tostring] then $p.photo else null end) as $ph
          | .known as $kn | .has as $h
          | ((.at[$key] // []) | map(select(agree($kn[.].email | ascii_downcase; $p.email | ascii_downcase) and agree($kn[.].phone | digits; $p.phone | digits))) | first // null) as $at
          | if $at == null then
              .used as $used
              | ($ids[$i] | until($used[.] | not; . + "x")) as $id
              | .at[$key] += [.list | length] | .used[$id] = true
              | .list += [($p | del(.photo)) + {id: $id}] | .known += [$p] | .add += 1
              | if $ph != null then .photos += [{id: $id, n: $ph}] | .has[$id] = true else . end
            else lacks($kn[$at]; $p) as $more | .list[$at].id as $kid
              | ($ph != null and ($h[$kid] | not)) as $face
              | if ($more | length) == 0 and ($face | not) then .same += 1
                else .list[$at] += $more | .known[$at] += $more | .fill += 1
                  | if $face then .photos += [{id: $kid, n: $ph}] | .has[$kid] = true else . end
                end
            end)
      | {list, add, fill, same, photos}')
  add=$(jq -r .add <<< "$got"); fill=$(jq -r .fill <<< "$got"); same=$(jq -r .same <<< "$got")
  if (( add + fill > 0 )); then
    jq .list <<< "$got" | people_write || { people_said=$(words "People could not be saved"); return 1; }
    while IFS=$'\t' read -r id k; do
      if [[ -n "$id" ]]; then people_photo_put "$id" "$work/$k.bin" || true; fi
    done <<< "$(jq -r '.photos[] | "\(.id)\t\(.n)"' <<< "$got")"
  fi
  people_said=""
  if (( add > 0 )); then words_n -v bit "$add" "Added {n} person" "Added {n} people"; people_said=$bit; fi
  if (( fill > 0 )); then words_n -v bit "$fill" "{n} filled in" "{n} filled in"; people_said+="${people_said:+ · }$bit"; fi
  if (( same > 0 )); then words_n -v bit "$same" "{n} was here already" "{n} were here already"; people_said+="${people_said:+ · }$bit"; fi
  if (( left > 0 )); then words_n -v bit "$left" "{n} card left out: no name, or not vCard 3.0 or 4.0" "{n} cards left out: no name, or not vCard 3.0 or 4.0"; people_said+="${people_said:+ · }$bit"; fi
  if (( add + fill + same == 0 )); then
    words -v bit "No one was found in {file}" file="$(basename "$1")"; people_said="$bit${people_said:+ · $people_said}"
    return 4
  fi
}

# ---- Reaching someone

# people_field <id> <email|phone|handle|name>: what is kept of that person, or nothing. Returns 4 for no such
# person, 6 when the file cannot be read.
people_field() {
  local raw
  raw=$(people_read) || return 6
  [[ "$(ID=$1 jq -r 'any(.[]; .id == env.ID)' <<< "$raw")" == true ]] || return 4
  ID=$1 F=$2 jq -r "$people_jq"'first(.[] | select(.id == env.ID) | person | .[env.F] // "")' <<< "$raw"
}
# people_address <email>: true when it can go after "mailto:" as it is: one address, nothing that would be read
# as more of the link (RFC 6068 keeps "?", "&" and "%" for that).
people_address() { local re='^[^[:space:]@?&%#,;<>"]+@[^[:space:]@?&%#,;<>"]+$'; [[ "$1" =~ $re ]]; }

# ---- The Palette's rows

# people_rows <query>: JSON lines for the Palette. A name, or its start, offers that person: their page, an email
# to them, their number or handle copied; three people at most. "birthday" lists the ones in the next thirty
# days. Nothing for anything else, or when the file cannot be read.
people_rows() {
  local raw
  raw=$(people_read) || return 0
  [[ "$raw" != "[]" ]] || return 0
  Q=$1 T=$(clock_today) jq -c "$people_jq"'
    foldmap as $m | (env.Q | fold($m)) as $q
    | (env.T | split("-") | map(tonumber) | {year: .[0], month: .[1], day: .[2]}) as $t
    | map(person | select(.name != "") | . + {key: (.name | fold($m))})
    | if ($q | test("^(birthdays?|whose birthday.*|upcoming birthdays?)$")) then
        map(. as $p | (.birthday | born) as $b | select($b != null) | $p + ($b | coming($t)) | select(.in <= 30)) | sort_by(.in) | .[0:6]
        | to_entries[]
        | .value as $p
        | {id: ("people:birthday:" + $p.id),
           title: ($p.name + (if $p.in == 0 then ": birthday today" elif $p.in == 1 then ": birthday tomorrow" else ": birthday in " + ($p.in | tostring) + " days" end)),
           subtitle: ("People" + (if $p.turns != null then " · turns " + ($p.turns | tostring) else "" end)),
           glyph: "calendar", kind: "People", keywords: "birthday birthdays upcoming", run: ["takumi", "people", "open", $p.id],
           score: (0.95 - .key * 0.01), steady: true}
      elif ($q | length) < 2 then empty
      else
        ($q | split(" ")) as $words
        | map(select(.key as $k | ($k | startswith($q)) or all($words[]; . as $w | (" " + $k) | contains(" " + $w))))
        | sort_by([(.key | startswith($q) | not), (.pinned | not), .key]) | .[0:3]
        | to_entries[]
        | .value as $p | (0.9 - .key * 0.05) as $s
        | {id: ("people:" + $p.id), title: $p.name,
           subtitle: ("People" + (if $p.role != "" then " · " + $p.role elif $p.city != "" then " · " + $p.city else "" end)),
           glyph: "person", kind: "People", keywords: $p.key, run: ["takumi", "people", "open", $p.id], score: $s, steady: true},
          (if ($p.email | test("^[^\\s@?&%#,;<>\"]+@[^\\s@?&%#,;<>\"]+$")) then
             {id: ("people:email:" + $p.id), title: ("Email " + $p.name), subtitle: $p.email, glyph: "mail", kind: "People",
              keywords: ($p.key + " email mail write"), run: ["takumi", "people", "email", $p.id], score: ($s - 0.01), steady: true} else empty end),
          (if $p.phone != "" then
             {id: ("people:phone:" + $p.id), title: ("Copy " + $p.name + "’s number"), subtitle: $p.phone, glyph: "phone", kind: "People",
              keywords: ($p.key + " phone number call copy"), run: ["takumi", "people", "copy", $p.id, "phone"], score: ($s - 0.02), steady: true} else empty end)
      end' <<< "$raw"
}

# people_file_name <name>: a file name from a person's name: no slashes or colons, not hidden, 80 letters at most.
people_file_name() { N=$1 jq -rn 'env.N | gsub("[/\\\\:]"; "-") | sub("^[. ]+"; "") | .[0:80] | if . == "" then "Person" else . end'; }
# people_export_to <base>: a place in Downloads for <base>.vcf that is over no file: "Ana Silva.vcf", then
# "Ana Silva 2.vcf".
people_export_to() {
  local d="$HOME/Downloads" out n=2
  mkdir -p "$d"
  out="$d/$1.vcf"
  while [[ -e "$out" ]]; do out="$d/$1 $n.vcf"; n=$((n + 1)); done
  printf '%s\n' "$out"
}
