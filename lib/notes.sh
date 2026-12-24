#!/usr/bin/env bash
# Notes (docs/notes.md): somewhere to write a thing down, kept as plain files that are yours. Sourced by
# commands/notes/* and commands/palette/notes, never run; needs lib/words.sh and lib/clock.sh (the clock's
# format, the moment now), and jq. Runs on bash 3.2 with GNU or BSD tools: the tests run it on macOS.
#
#   ~/Documents/Notes/<title>.md     a note: one Markdown file, as written. Its first line is its title and its
#                                    name is that title made safe. Files, a backup, a sync folder and any editor
#                                    see it. The folder is made when the first note is kept.
#   ~/.config/takumi/notes.toml      folder = "~/Sync/Notes" names another folder. Not there unless you write it.
#   ~/.config/takumi/notes/pinned    the notes kept at the top, one file name a line: not in a note's text, not
#                                    in its name.
#
# A note is a file ending .md or .txt that sits in the folder itself. Hidden files, links, other kinds of file
# and folders inside it are left alone and never listed. A note's id is its file name, and only a file name is
# an id (notes_id_ok): nothing outside the folder can be named.
#
# Nothing here loses writing: a note is written into a new file beside it that then takes its place or its new
# name, never over another note; a note whose file changed since it was read is not written over (7); a note
# taken out goes to the Trash, never past it.

notes_config="$HOME/.config/takumi/notes.toml"
notes_dir="$HOME/.config/takumi/notes"
notes_pins="$notes_dir/pinned"
notes_said=""     # what the last change has to say, in words
notes_id=""       # and the note it was about, by the name it now has
notes_seen=""     # and that note's mark (notes_mark) after it

# jq's side of it: a title, a file name, an excerpt, a date in words, text without capitals or accents.
IFS= read -r -d '' notes_jq <<'JQ' || true
def trim: sub("^\\s+"; "") | sub("\\s+$"; "");
def lines: gsub("\r\n?"; "\n") | split("\n");
# A line as the list shows it: single spaces, no control characters, $n letters at most.
def cut($n): explode | map(if . < 32 or . == 127 then 32 else . end) | implode | gsub("\\s+"; " ") | trim | .[0:$n];
# A first line without the marks of a Markdown heading: "# Shopping list" reads "Shopping list". A line that is
# only those marks stays as it is.
def heading: sub("^﻿"; "") | trim | (sub("^#{1,6}\\s+"; "") | trim) as $t | if $t == "" then . else $t end;
def written: map(select(test("\\S")));
# A note's title is its first line with anything on it; its excerpt the next such line.
def title: lines | written | (.[0] // "") | heading | cut(200);
def excerpt: lines | written | (.[1] // "") | cut(140);
# Words are counted as what stands between spaces and has a letter or a digit in it: a heading's "#" is none.
def count: [scan("\\S*[\\p{L}\\p{N}]\\S*")] | length;
# A file name from a title: nothing a folder, a sync service or another system refuses, not hidden, 80 letters
# and 180 bytes at most, so there is room for a number and the ending. "Note" when nothing is left.
def filename: explode | map(select(. >= 32 and . != 127)) | implode
  | gsub("[/\\\\:]"; "-") | gsub("[*?\"<>|]"; "") | gsub("\\s+"; " ")
  | sub("^[. ]+"; "") | sub("[. ]+$"; "") | .[0:80] | until(utf8bytelength <= 180; .[0:-1])
  | sub("[. ]+$"; "") | if . == "" then "Note" else . end;
# Latin letters without their accents, for fold: each word is a plain letter, ":" and the letters that read as it.
def foldmap: "a:àáâãäåāąÀÁÂÃÄÅĀĄ c:çćčÇĆČ d:đďĐĎ e:èéêëēęěÈÉÊËĒĘĚ g:ğĞ i:ìíîïīıİÌÍÎÏĪ l:łŁ n:ñńňÑŃŇ o:òóôõöøōőÒÓÔÕÖØŌŐ r:řŘ s:šśşșŠŚŞȘ t:ťțţŤȚŢ u:ùúûüūůűÙÚÛÜŪŮŰ y:ýÿÝ z:žźżŽŹŻ"
  | split(" ") | map(split(":") | .[0] as $to | (.[1] | explode | map({key: ([.] | implode), value: $to}))) | flatten | from_entries;
# fold($m): lower case and without accents, written as one letter or as a letter and its mark, so "café",
# "CAFE" and "Café" all read "cafe". Plain text takes the short way.
def fold($m): if test("[^\\x01-\\x7F]") then (explode | map(select(. < 768 or . > 879) | [.] | implode | $m[.] // .) | join("")) else . end
  | ascii_downcase;
# A word as a pattern that finds only itself.
def literal: gsub("(?<c>[\\\\^$.|?*+()\\[\\]{}])"; "\\\(.c)");
# A moment as the list says it: "Today 14:05", "Yesterday", "3 December", and with its year when it is another.
def localday: localtime | mktime / 86400 | floor;
def clock($twelve): localtime as $b | $b[3] as $h | "\(if $b[4] < 10 then "0" else "" end)\($b[4])" as $m
  | if $twelve then "\(if $h % 12 == 0 then 12 else $h % 12 end):\($m) \(if $h < 12 then "AM" else "PM" end)"
    else "\(if $h < 10 then "0" else "" end)\($h):\($m)" end;
def when($now; $say): . as $at | (($now | localday) - ($at | localday)) as $ago
  | if $ago == 0 then ($at | clock($say.twelve)) as $t | $say.today | sub("\\{time\\}"; $t)
    elif $ago == 1 then $say.yesterday
    else ($at | localtime) as $b | (if $b[0] == ($now | localtime | .[0]) then $say.day else $say.dated end)
      | sub("\\{day\\}"; "\($b[2])") | sub("\\{month\\}"; if $say.numbered then "\($b[1] + 1)月" else $at | strflocaltime("%B") end)
      | sub("\\{year\\}"; "\($b[0])") end;
# The files as stat names them ("<seconds>\t./<name>" a line) with what each one holds, read a line at a time.
def table($t): $t | split("\n") | map(select(. != "") | split("\t") | {id: (.[1:] | join("\t") | sub("^\\./"; "")), modified: (.[0] | tonumber)});
def held: reduce inputs as $l ({}; (input_filename | sub("^\\./"; "")) as $k | .[$k][.[$k] | length] = ($l | sub("\r$"; "")));
def pins($p): $p | split("\n") | map(select(. != ""));
JQ

# notes_setting <key>: a value from notes.toml without its quotes, or nothing.
notes_setting() {
  local line
  [[ -f "$notes_config" ]] || return 0
  line=$(grep -m 1 -E "^[[:space:]]*$1[[:space:]]*=" "$notes_config" 2>/dev/null) || return 0
  line=${line#*=}
  line=$(printf '%s' "$line" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
  case "$line" in
    \"*) line=${line#\"}; line=${line%%\"*} ;;
    *) line=${line%%#*}; line=$(printf '%s' "$line" | sed -e 's/[[:space:]]*$//') ;;
  esac
  printf '%s' "$line"
}

# notes_folder: where notes live, without a slash at its end. The folder notes.toml names (from the home folder
# when it starts with ~/ or with no slash at all), else Notes in Documents, wherever Documents is here.
notes_folder() {
  local f d=""
  f=$(notes_setting folder)
  case "$f" in
    "")
      if command -v xdg-user-dir >/dev/null; then d=$(xdg-user-dir DOCUMENTS 2>/dev/null || true); fi
      d=${d%/}
      # xdg-user-dir answers the home folder itself when no Documents is set.
      [[ "$d" == /* && "$d" != "${HOME%/}" ]] || d="${HOME%/}/Documents"
      f="$d/Notes" ;;
    "~") f=${HOME%/} ;;
    \~/*) f="${HOME%/}/${f#\~/}" ;;
    /*) ;;
    *) f="${HOME%/}/$f" ;;
  esac
  while [[ "$f" == */ && "$f" != / ]]; do f=${f%/}; done
  printf '%s' "$f"
}

# notes_id_ok <id>: a file name and nothing more, that of a note: no slash, not hidden (so neither . nor ..),
# no control characters, ending .md or .txt, short enough to be a name.
notes_id_ok() {
  [[ -n "$1" && "$1" != */* && "$1" != .* && "$1" != *[[:cntrl:]]* && ${#1} -le 255 ]] || return 1
  case "$1" in *.[mM][dD] | *.[tT][xX][tT]) return 0 ;; esac
  return 1
}
# notes_is_note <folder> <id>: there is such a note: a file of its own in the folder, not a link to one.
notes_is_note() { notes_id_ok "$2" && [[ -f "$1/$2" && ! -L "$1/$2" ]]; }

# notes_stat <file>…: "<seconds it was last changed at>\t<name>" a line, with GNU stat or BSD's.
notes_stat() {
  if stat -c %Y / >/dev/null 2>&1; then stat -c '%Y	%n' "$@"; else stat -f '%m	%N' "$@"; fi
}
notes_mode() { stat -c %a "$1" 2>/dev/null || stat -f %Lp "$1" 2>/dev/null || true; }
# notes_mark <file>: a mark of what the file holds (its checksum and its length). The window is given it with a
# note's text and gives it back when it saves: a different mark by then means the file changed in between.
# The time alone would not say so for a change within the same second.
notes_mark() { cksum < "$1" | tr -s ' \t' '-'; }
# notes_is_text <file>: it is text Notes can show and write back as it was (UTF-8).
notes_is_text() {
  command -v iconv >/dev/null || return 0
  iconv -f UTF-8 -t UTF-8 < "$1" >/dev/null 2>&1
}

# notes_files: run inside the folder; the notes there as ./<name>, one a line. Names with a line end in them are
# no ids and are left out.
notes_files() {
  local f
  for f in ./*.[mM][dD] ./*.[tT][xX][tT]; do
    notes_is_note . "${f#./}" && printf '%s\n' "$f"
  done
  return 0
}

notes_pinned() { [[ -f "$notes_pins" ]] && cat "$notes_pins" 2>/dev/null; return 0; }
# notes_pins_write: the ids on stdin become the list, written beside it and moved into place.
notes_pins_write() {
  mkdir -p "$notes_dir" || return 1
  awk 'NF && !seen[$0]++' > "$notes_pins.new" && mv -f "$notes_pins.new" "$notes_pins"
}
# notes_pins_rename <old id> <new id>: a pinned note keeps its pin under its new name. An empty new id drops it.
notes_pins_rename() {
  [[ -f "$notes_pins" ]] || return 0
  grep -Fxq -- "$1" "$notes_pins" 2>/dev/null || return 0
  OLD=$1 NEW=$2 awk '$0 == ENVIRON["OLD"] { if (ENVIRON["NEW"] != "") print ENVIRON["NEW"]; next } { print }' "$notes_pins" | notes_pins_write
}

# What the list says of a day, in the person's language, and the clock's format.
notes_say() {
  local today yesterday day dated twelve=false numbered=false
  words -v today "Today {time}"; words -v yesterday "Yesterday"; words -v day "{day} {month}"; words -v dated "{day} {month} {year}"
  [[ "$(clock_format)" == 12h ]] && twelve=true
  case "$(words_language)" in ja* | zh*) numbered=true ;; esac   # their months are numbers (lib/words.sh, words_day)
  T=$today Y=$yesterday D=$day E=$dated jq -cn --argjson twelve "$twelve" --argjson numbered "$numbered" \
    '{today: env.T, yesterday: env.Y, day: env.D, dated: env.E, twelve: $twelve, numbered: $numbered}'
}

# notes_list_json [words…]: one line, {folder, total, query, notes: [...], problem}. Each note is {id (its file
# name), title, excerpt (the first line with anything on it after the title, cut), modified (seconds), when (that
# moment in words: "Today 14:05", "Yesterday", "3 December"), pinned, words}. Pinned notes first, then the newest.
# With words, only the notes that hold every one of them, in the title or the text, whatever the capitals and
# accents; a note whose title holds them all comes first, and the excerpt is the first line after the title that
# holds one of them. total is how many notes the folder has, found or not. Returns 6, with problem saying why and
# nothing listed, when the folder is there and cannot be read.
notes_list_json() {
  local folder query="$*" names out say f
  local -a files
  folder=$(notes_folder)
  if [[ ! -e "$folder" ]]; then
    F=$folder Q=$query jq -cn '{folder: env.F, total: 0, query: env.Q, notes: [], problem: ""}'; return 0
  fi
  if ! names=$(cd "$folder" 2>/dev/null && ls >/dev/null 2>&1 && notes_files); then
    F=$folder Q=$query P=$(words "Notes cannot read {folder}" folder="$folder") jq -cn '{folder: env.F, total: 0, query: env.Q, notes: [], problem: env.P}'
    return 6
  fi
  if [[ -z "$names" ]]; then
    F=$folder Q=$query jq -cn '{folder: env.F, total: 0, query: env.Q, notes: [], problem: ""}'; return 0
  fi
  say=$(notes_say)
  files=(); while IFS= read -r f; do files+=("$f"); done <<< "$names"
  # One stat and one jq for the whole folder, however many notes it has. A note that cannot be read is listed
  # by its name alone. The months' names are the language's.
  __words_names
  out=$(cd "$folder" && F=$folder Q=$query T=$(notes_stat "${files[@]}" 2>/dev/null || true) P=$(notes_pinned) NOW=$(clock_now) \
    LC_ALL=$__words_place jq -cnR --argjson say "$say" "$notes_jq"'
      foldmap as $m | (env.NOW | tonumber) as $now | pins(env.P) as $pins
      | (env.Q | fold($m) | [scan("\\S+")] | map(literal)) as $find
      | held as $held
      | [table(env.T)[] | . as $f | ($held[$f.id] // []) as $l | ($l | written) as $w
          | (($w[0] // "") | heading | cut(200)) as $title
          | {id: $f.id, title: (if $title == "" then ($f.id | sub("\\.[A-Za-z]+$"; "")) else $title end),
             excerpt: (($w[1] // "") | cut(140)), modified: $f.modified, when: ($f.modified | when($now; $say)),
             pinned: ($f.id as $i | $pins | index($i) != null), words: ($l | map(count) | add // 0)}
          | if ($find | length) == 0 then . + {rank: 0}
            else (.title | fold($m)) as $t | ($l | join("\n") | fold($m)) as $all
              | select(all($find[]; . as $p | ($t | test($p)) or ($all | test($p))))
              | . + {rank: (if all($find[]; . as $p | $t | test($p)) then 0 else 1 end),
                     excerpt: ((first($w[1:][] | select(fold($m) as $x | any($find[]; . as $p | $x | test($p)))) // $w[1] // "") | cut(140))}
            end]
      | {folder: env.F, total: (table(env.T) | length), query: env.Q,
         notes: (sort_by([.rank, (.pinned | not), -.modified, .title]) | map(del(.rank))), problem: ""}' "${files[@]}" 2>/dev/null </dev/null) || true
  if [[ -z "$out" ]]; then
    F=$folder Q=$query P=$(words "Notes cannot read {folder}" folder="$folder") jq -cn '{folder: env.F, total: 0, query: env.Q, notes: [], problem: env.P}'
    return 6
  fi
  printf '%s\n' "$out"
}

# notes_show_json <id>: one line, {id, title, text, modified, seen, pinned, words}. text is what the file holds
# without the line end that closes it, its lines ending as Unix ends them; seen is the file's mark, for
# notes_save. Returns 4 when there is no such note, 6 when the file is not text Notes can write back as it was.
notes_show_json() {
  local folder f
  folder=$(notes_folder); f="$folder/$1"
  notes_is_note "$folder" "$1" && [[ -r "$f" ]] || { notes_said=$(words "That note is no longer in Notes"); return 4; }
  notes_is_text "$f" || { notes_said=$(words "{name} is not plain text, so Notes leaves it as it is" name="$1"); return 6; }
  I=$1 S=$(notes_mark "$f") M=$(notes_stat "$f" | cut -f1) P=$(notes_pinned) jq -cRs "$notes_jq"'
    (gsub("\r\n?"; "\n") | sub("\n$"; "")) as $text
    | ($text | title) as $title
    | {id: env.I, title: (if $title == "" then (env.I | sub("\\.[A-Za-z]+$"; "")) else $title end), text: $text,
       modified: (env.M | tonumber), seen: env.S, pinned: (env.I as $i | pins(env.P) | index($i) != null), words: ($text | count)}' "$f"
}

# notes_free <folder> <base> <ending> [the note's own file]: a name for it that no other file has: "Shopping
# list.md", then "Shopping list 2.md". The note's own file is not in its way (a change of capitals alone, where
# the disk does not tell them apart).
notes_free() {
  local n=2 name="$2.$3"
  while [[ -e "$1/$name" || -L "$1/$name" ]]; do
    [[ -n "${4:-}" && "$1/$name" -ef "$4" ]] && break
    name="$2 $n.$3"; n=$((n + 1))
  done
  printf '%s' "$name"
}

# notes_save: a note on stdin as JSON, {id, text, seen, mine}. Without an id it is a new note. text is the whole
# note; seen the mark notes_show_json gave with it. Sets notes_id to the name the note now has, notes_seen to
# its mark and notes_said. Returns
#   0  kept. A new first line renames the file, never over another (a number is added), and a pin follows it.
#   2  not a note: no JSON object with a text, or an id that is no file name.
#   5  nothing to keep: the text is empty. Nothing is written; the window takes an emptied note out instead.
#   7  the file changed since it was read (its mark is not seen). Nothing is written, unless mine is true: then
#      this text takes the file's place.
#   1  it could not be written. What was there is still there.
notes_save() {
  local in folder id seen mine old="" tmp ext=md base name title was="" mode
  in=$(cat)
  jq -e 'type == "object" and (.text | type) == "string"' <<< "$in" >/dev/null 2>&1 || { notes_said=$(words "That is not a note"); return 2; }
  id=$(jq -r '.id // "" | tostring' <<< "$in"); seen=$(jq -r '.seen // "" | tostring' <<< "$in"); mine=$(jq -r '.mine == true' <<< "$in")
  if [[ -n "$id" ]]; then notes_id_ok "$id" || { notes_said=$(words "That is not a note’s name"); return 2; }; fi
  jq -e '.text | test("\\S")' <<< "$in" >/dev/null 2>&1 || { notes_said=$(words "A note with nothing in it is not kept"); return 5; }
  folder=$(notes_folder)
  mkdir -p "$folder" 2>/dev/null || { notes_said=$(words "Notes cannot write in {folder}" folder="$folder"); return 1; }
  if [[ -n "$id" ]]; then
    ext=${id##*.}
    if [[ -e "$folder/$id" || -L "$folder/$id" ]]; then
      notes_is_note "$folder" "$id" || { notes_said=$(words "That is not a note’s name"); return 2; }
      old="$folder/$id"
    fi
  fi
  if [[ -n "$old" && $mine != true && "$(notes_mark "$old")" != "$seen" ]]; then
    notes_id=$id; notes_said=$(words "This note changed on the disk since it was opened"); return 7
  fi
  # The whole note into a new file beside where it goes, ending in one line end. Hidden, so nothing lists it.
  tmp=$(mktemp "$folder/.takumi-note.XXXXXX" 2>/dev/null) || { notes_said=$(words "Notes cannot write in {folder}" folder="$folder"); return 1; }
  if ! jq -rj '.text | gsub("\r\n?"; "\n") | sub("\n*$"; "\n")' <<< "$in" > "$tmp"; then
    rm -f "$tmp"; notes_said=$(words "The note could not be written"); return 1
  fi
  if [[ -n "$old" ]] && cmp -s "$tmp" "$old"; then   # nothing changed: the file keeps its time
    rm -f "$tmp"; notes_id=$id; notes_seen=$(notes_mark "$old"); notes_said=$(words "Kept"); return 0
  fi
  title=$(jq -r "$notes_jq"'.text | title' <<< "$in")
  [[ -n "$old" ]] && was=$(jq -rRs "$notes_jq"'title' "$old" 2>/dev/null || true)
  if [[ -n "$old" && "$title" == "$was" ]]; then name=$id   # the first line is as it was: the file keeps its name
  else
    base=$(T=$title jq -rn "$notes_jq"'env.T | filename')
    name=$(notes_free "$folder" "$base" "$ext" "$old")
  fi
  mode=""; [[ -n "$old" ]] && mode=$(notes_mode "$old")
  [[ -n "$mode" ]] || mode=$(printf '%o' $(( 0666 & ~$(umask) )))
  chmod "$mode" "$tmp" 2>/dev/null || true
  if [[ -n "$old" && "$name" == "$id" ]]; then
    mv -f "$tmp" "$old" || { rm -f "$tmp"; notes_said=$(words "The note could not be written"); return 1; }
  elif [[ -n "$old" && "$folder/$name" -ef "$old" ]]; then   # the same file under other capitals
    mv -f "$tmp" "$old" && mv -f "$old" "$folder/$name" || { rm -f "$tmp"; notes_said=$(words "The note could not be written"); return 1; }
    notes_pins_rename "$id" "$name" || true
  else
    # A new name: taken only if no file has it. A link is made or it is not, with nothing in between; where
    # the disk makes no links, the file is moved without replacing one.
    if ln "$tmp" "$folder/$name" 2>/dev/null; then rm -f "$tmp"
    elif [[ ! -e "$folder/$name" && ! -L "$folder/$name" ]] && mv -n "$tmp" "$folder/$name" 2>/dev/null && [[ ! -e "$tmp" ]]; then :
    else rm -f "$tmp"; notes_said=$(words "The note could not be written"); return 1; fi
    if [[ -n "$old" ]]; then rm -f "$old"; notes_pins_rename "$id" "$name" || true; fi   # the old name: its text is in the new file
  fi
  notes_id=$name; notes_seen=$(notes_mark "$folder/$name"); notes_said=$(words "Kept")
}

# notes_add: text on stdin becomes a new note. Sets notes_id and notes_said ("Kept “buy stamps” in Notes").
notes_add() {
  local rc=0 in title
  in=$(jq -Rs '{id: "", text: (gsub("\r\n?"; "\n") | sub("^\\s*\n"; "") | sub("\\s+$"; ""))}') || return 1
  notes_save <<< "$in" || rc=$?
  case "$rc" in
    0) title=$(jq -r "$notes_jq"'.text | title' <<< "$in")
       notes_said=$(words "Kept “{title}” in Notes" title="$title") ;;
    5) notes_said=$(words "There is nothing to write down") ;;
  esac
  return "$rc"
}

# notes_trash <file>: into the Trash, where Files can put it back: through gio, and when gio is missing or
# refuses (a folder on a disk with no Trash of its own), into the home's Trash by hand as freedesktop.org's
# Trash specification lays it out: the file under files/, and under info/ where it was and when it went.
notes_trash() {
  local trash name n=2 base ext uri
  if command -v gio >/dev/null && gio trash -- "$1" 2>/dev/null; then return 0; fi
  [[ -e "$1" ]] || return 0
  trash="${XDG_DATA_HOME:-$HOME/.local/share}/Trash"
  mkdir -p "$trash/files" "$trash/info" || return 1
  name=$(basename "$1"); base=${name%.*}; ext=${name##*.}
  while [[ -e "$trash/files/$name" || -e "$trash/info/$name.trashinfo" ]]; do name="$base $n.$ext"; n=$((n + 1)); done
  uri=$(P=$1 jq -rn 'env.P | split("/") | map(@uri) | join("/")')
  printf '[Trash Info]\nPath=%s\nDeletionDate=%s\n' "$uri" "$(date +%Y-%m-%dT%H:%M:%S)" > "$trash/info/$name.trashinfo" || return 1
  mv "$1" "$trash/files/$name" 2>/dev/null || { rm -f "$trash/info/$name.trashinfo"; return 1; }
}

# notes_remove <id> [seen]: the note goes to the Trash and its pin with it. 4 if missing, 7 if changed.
notes_remove() {
  local folder title
  folder=$(notes_folder)
  notes_is_note "$folder" "$1" || { notes_said=$(words "That note is no longer in Notes"); return 4; }
  title=$(jq -rRs "$notes_jq"'title' "$folder/$1" 2>/dev/null || true); [[ -n "$title" ]] || title=${1%.*}
  if [[ -n ${2:-} && "$(notes_mark "$folder/$1")" != "$2" ]]; then
    notes_said=$(words "This note changed on the disk since it was opened"); return 7
  fi
  notes_trash "$folder/$1" || { notes_said=$(words "The note could not be moved to the Trash"); return 1; }
  notes_pins_rename "$1" "" || true
  notes_id=$1; notes_said=$(words "“{title}” is in the Trash" title="$title")
}

# notes_pin <id> on|off|flip: a pinned note is listed before the others.
notes_pin() {
  local folder to=$2
  folder=$(notes_folder)
  notes_is_note "$folder" "$1" || { notes_said=$(words "That note is no longer in Notes"); return 4; }
  if [[ "$to" == flip ]]; then
    if grep -Fxq -- "$1" "$notes_pins" 2>/dev/null; then to=off; else to=on; fi
  fi
  if [[ "$to" == on ]]; then { notes_pinned; printf '%s\n' "$1"; } | notes_pins_write || { notes_said=$(words "The pin could not be kept"); return 1; }
  else notes_pinned | ID=$1 awk '$0 != ENVIRON["ID"]' | notes_pins_write || { notes_said=$(words "The pin could not be kept"); return 1; }; fi
  notes_id=$1
  if [[ "$to" == on ]]; then notes_said=$(words "Pinned to the top"); else notes_said=$(words "Unpinned"); fi
}

# notes_rows <query>: the Palette's rows, as JSON lines (commands/palette/notes says which).
notes_rows() {
  local q=$1 text="" list
  q=$(printf '%s' "$q" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
  (( ${#q} >= 3 )) || return 0
  case "$q" in
    [nN][oO][tT][eE]:*) text=${q#*:} ;;
    [nN][oO][tT][eE]" "*) text=${q#* } ;;
  esac
  text=$(printf '%s' "$text" | sed -e 's/^[[:space:]]*//')
  if [[ -n "$text" ]]; then
    T=$text S=$(words "Notes · a new note") jq -cn '{id: "notes:new", title: ("New note: " + env.T), subtitle: env.S, glyph: "edit", kind: "Notes",
      keywords: "note new write", run: ["takumi", "notes", "add", env.T], score: 0.92, steady: true}'
  fi
  list=$(notes_list_json "$q" 2>/dev/null) || return 0
  # A note by its title: its start, or the start of each word typed. From four letters, by its text too.
  Q=$q jq -c "$notes_jq"'
    foldmap as $m | (env.Q | fold($m) | gsub("\\s+"; " ") | trim) as $q | ($q | split(" ")) as $words
    | def named: fold($m) as $k | ($k | startswith($q)) or all($words[]; . as $w | (" " + $k) | contains(" " + $w));
    [.notes[] | . + {named: (.title | named)} | select(.named or (env.Q | length) >= 4)] | sort_by(.named | not) | .[0:3] | to_entries[]
    | .value as $n | (0.9 - .key * 0.05 - (if $n.named then 0 else 0.1 end)) as $s
    | {id: ("notes:" + $n.id), title: $n.title, subtitle: ("Notes · " + (if $n.excerpt != "" then $n.excerpt else $n.when end)),
       glyph: "doc", kind: "Notes", keywords: ($n.title | fold($m)), run: ["takumi", "notes", "open", $n.id], score: $s, steady: true}' <<< "$list"
}
