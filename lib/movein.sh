#!/usr/bin/env bash
# Moving in from an old Mac or Windows computer: where its files are, what is worth bringing, and copying it
# into this home without ever replacing a file. Sourced by commands/movein/*; runs on bash 3.2 (the tests use
# fake rsync, gio, udisksctl, nmcli and flatpak on macOS). See docs/movein.md.
#
# A place is a folder this computer can read: a network share gvfs opened (the old computer shares its user
# folder over SMB), a USB drive udisks opened, or a cloud folder. Inside it an old home is a folder holding
# Documents, Desktop or Pictures: Users/<name> on a whole Windows or Mac disk, or the shared folder itself.

movein_lib=$(dirname "${BASH_SOURCE[0]}")
movein_state="$HOME/.local/state/takumi/movein"
movein_ram="${XDG_RUNTIME_DIR:-/tmp}/takumi-movein"      # passwords on their way to Firefox: memory, never the disk
movein_partial=".takumi-movein-partial"                   # rsync keeps a file cut short here, never under its own name
movein_mark=" (from old computer)"

# The table of apps people used and what Takumi has for each: beside this library (a checkout), else installed.
movein_table() {
  local f
  for f in "$movein_lib/../default/movein/apps.tsv" /usr/share/takumi/movein/apps.tsv; do [[ -f "$f" ]] && { printf '%s\n' "$f"; return 0; }; done
  return 1
}
movein_shelf() {
  local f
  for f in "$movein_lib/../install/shelf.tsv" /usr/share/takumi/shelf.tsv; do [[ -f "$f" ]] && { printf '%s\n' "$f"; return 0; }; done
  return 1
}

# The folders worth bringing: kind, the name in this home, and where an old home keeps it (a | between). Windows
# 10 and 11 often keep Desktop, Documents and Pictures inside OneDrive; a Mac calls Videos "Movies".
movein_kinds() {
  cat <<'KINDS'
documents	Documents	Documents|OneDrive/Documents
desktop	Desktop	Desktop|OneDrive/Desktop
pictures	Pictures	Pictures|OneDrive/Pictures
music	Music	Music
videos	Videos	Videos|Movies
downloads	Downloads	Downloads
KINDS
}
movein_kind_ok() { [[ " documents desktop pictures music videos downloads everything " == *" $1 "* ]]; }
movein_kind_label() { [[ "$1" == everything ]] && { echo "Everything"; return; }; movein_kinds | awk -F '\t' -v k="$1" '$1 == k { print $2 }'; }

# movein_sources <home> <kind>: the folders of that kind in an old home, one a line. "everything" is the home
# itself, for a drive or a cloud that holds files but none of the usual folders.
movein_sources() {
  local home=$1 kind=$2 cands c
  if [[ "$kind" == everything ]]; then printf '%s\n' "$home"; return 0; fi
  cands=$(movein_kinds | awk -F '\t' -v k="$kind" '$1 == k { print $3 }')
  local IFS='|'
  for c in $cands; do [[ -d "$home/$c" ]] && printf '%s\n' "$home/$c"; done
  return 0
}

# movein_dest <kind> <place name>: where a kind goes in this home.
movein_dest() {
  if [[ "$1" == everything ]]; then printf '%s/Documents/%s\n' "$HOME" "${2:-Old computer}"; return; fi
  printf '%s/%s\n' "$HOME" "$(movein_kind_label "$1")"
}

# movein_name <folder>: what a person calls it: its own name, or for a network folder gvfs opened
# (smb-share:server=old-pc,share=mira) the shared folder's.
movein_name() {
  local n=${1%/}; n=${n##*/}
  case "$n" in smb-share:*) printf '%s\n' "${n#smb-share:}" | tr ',' '\n' | sed -n 's/^share=//p' | head -n 1 ;; *) printf '%s\n' "$n" ;; esac
}

# movein_has_home <folder>: true when it looks like someone's home folder.
movein_has_home() { [[ -d "$1/Documents" || -d "$1/Desktop" || -d "$1/Pictures" || -d "$1/OneDrive/Documents" ]]; }

# movein_os <home>: windows, mac, or unknown when it cannot be told (a folder copied to a stick).
movein_os() {
  if [[ -d "$1/AppData" || -f "$1/NTUSER.DAT" || -f "$1/ntuser.dat" || -d "$1/../../Windows" ]]; then echo windows
  elif [[ -d "$1/Library" || -d "$1/../../Applications" ]]; then echo mac
  else echo unknown; fi
}

# movein_homes <place>: the old homes in a place, as "os<tab>name<tab>path". A whole disk keeps them in
# Users/; a shared user folder or a copy on a stick is one itself, or holds one a level down.
movein_homes() {
  local root=${1%/} d n found=no
  if [[ -d "$root/Users" ]]; then
    for d in "$root/Users"/*/; do
      d=${d%/}; n=${d##*/}
      case "$n" in Public|Default|"Default User"|"All Users"|Shared|Guest|.localized|defaultuser0|WDAGUtilityAccount) continue ;; esac
      movein_has_home "$d" || continue
      printf '%s\t%s\t%s\n' "$(movein_os "$d")" "$n" "$d"; found=yes
    done
  fi
  [[ $found == yes ]] && return 0
  if movein_has_home "$root"; then printf '%s\t%s\t%s\n' "$(movein_os "$root")" "$(movein_name "$root")" "$root"; return 0; fi
  for d in "$root"/*/; do
    d=${d%/}
    movein_has_home "$d" || continue
    printf '%s\t%s\t%s\n' "$(movein_os "$d")" "${d##*/}" "$d"; found=yes
  done
  [[ $found == yes ]] && return 0
  # Files, but none of the usual folders: the place itself, brought as one folder.
  [[ -n "$(ls -A "$root" 2>/dev/null)" ]] && printf '%s\t%s\t%s\n' unknown "$(movein_name "$root")" "$root"
  return 0
}

# movein_list <folder>: every file below it, "size<tab>seconds<tab>path from the folder". Links are left out:
# Windows' "My Music" inside Documents is a link to Music, and following it would bring the music twice.
movein_list() {
  local d=${1%/}
  [[ -d "$d" ]] || return 0
  if find "$d" -maxdepth 0 -printf '' >/dev/null 2>&1; then
    find "$d" -type f -printf '%s\t%T@\t%P\n' 2>/dev/null | awk -F '\t' -v OFS='\t' '{ sub(/\..*/, "", $2); print }'
  else
    find "$d" -type f -exec stat -f '%z	%m	%N' {} + 2>/dev/null | awk -v p="$d/" '{
      i = index($0, "\t"); s = substr($0, 1, i - 1); r = substr($0, i + 1); j = index(r, "\t")
      m = substr(r, 1, j - 1); n = substr(r, j + 1); if (index(n, p) == 1) n = substr(n, length(p) + 1); print s "\t" m "\t" n }'
  fi
}

# What is never worth bringing: the old system's notes about its folders, Office's lock files, the Trash, and
# a Mac's photo library as a whole (its pictures are brought on their own: movein_photo_libraries).
movein_junk_awk='
  function junk(p,   n) {
    n = p; sub(/.*\//, "", n)
    if (n == ".DS_Store" || n == "Thumbs.db" || n == "desktop.ini" || n == "Desktop.ini" || n == ".localized" || n == "Icon\r") return 1
    if (n ~ /^\._/ || n ~ /^~\$/) return 1
    if (p ~ /(^|\/)(\$RECYCLE\.BIN|\.Trash|\.Trashes|\.Spotlight-V100|\.fseventsd|System Volume Information|\.takumi-movein-partial)(\/|$)/) return 1
    if (p ~ /\.photoslibrary\//) return 1
    return 0
  }'

# movein_plan <from> <to>: what copying one folder into another does, file by file, never replacing one:
#   copy <rel> <size>             not here yet
#   same <rel> <size>             here already, the same size and time (brought before, or a copy cut short and
#                                 carried on)
#   clash <rel> <size> <new rel>  a different file has its name here: it comes as "<name> (from old computer)"
movein_plan() {
  local from=${1%/} to=${2%/} src dst
  src=$(mktemp "${TMPDIR:-/tmp}/takumi-movein.XXXXXX"); dst=$(mktemp "${TMPDIR:-/tmp}/takumi-movein.XXXXXX")
  movein_list "$from" > "$src"
  movein_list "$to" > "$dst"
  awk -F '\t' -v OFS='\t' -v mark="$movein_mark" "$movein_junk_awk"'
    function same(r, s, m) { return (r in size) && size[r] == s && (mtime[r] - m <= 2 && m - mtime[r] <= 2) }
    function named(r, k,   dir, base, ext, i) {
      dir = ""; base = r; i = 0
      while (match(substr(base, i + 1), /\//)) i += RSTART
      if (i > 0) { dir = substr(r, 1, i); base = substr(r, i + 1) }
      ext = ""
      if (match(base, /\.[^.]+$/) && RSTART > 1) { ext = substr(base, RSTART); base = substr(base, 1, RSTART - 1) }
      return dir base substr(mark, 1, length(mark) - 1) (k > 1 ? " " k : "") ")" ext
    }
    FILENAME == ARGV[1] { size[$3] = $1; mtime[$3] = $2; next }
    { if (junk($3)) next; n++; rel[n] = $3; sz[n] = $1; mt[n] = $2; if (!($3 in size)) taken[$3] = 1 }
    END {
      for (i = 1; i <= n; i++) {
        r = rel[i]
        if (!(r in size)) { print "copy", r, sz[i]; continue }
        if (same(r, sz[i], mt[i])) { print "same", r, sz[i]; continue }
        for (k = 1; ; k++) {
          c = named(r, k)
          if (c in size) { if (same(c, sz[i], mt[i])) { print "same", r, sz[i]; break } continue }
          if (c in taken) continue
          taken[c] = 1; print "clash", r, sz[i], c; break
        }
      }
    }' "$dst" "$src"
  rm -f "$src" "$dst"
}

# movein_photo_libraries <pictures folder>: a Mac keeps Photos' pictures inside "Photos Library.photoslibrary",
# among its database and thumbnails. Its originals are what is brought: "<library><tab><originals folder>".
# With "Optimize Mac Storage" in iCloud Photos, most originals are in iCloud and not on the Mac at all.
movein_photo_libraries() {
  local l o
  for l in "${1%/}"/*.photoslibrary; do
    [[ -d "$l" ]] || continue
    for o in "$l/originals" "$l/Masters"; do [[ -d "$o" ]] && { printf '%s\t%s\n' "$(basename "$l" .photoslibrary)" "$o"; break; }; done
  done
  return 0
}

# movein_pairs <home> <place name> <kind...>: every "kind<tab>from<tab>to" a bring copies.
movein_pairs() {
  local home=$1 place=$2 kind src dest lib orig; shift 2
  for kind; do
    dest=$(movein_dest "$kind" "$place")
    while IFS= read -r src; do
      [[ -n "$src" ]] || continue
      printf '%s\t%s\t%s\n' "$kind" "$src" "$dest"
      [[ "$kind" == pictures ]] || continue
      while IFS=$'\t' read -r lib orig; do
        [[ -n "$orig" ]] && printf '%s\t%s\t%s\n' "$kind" "$orig" "$dest/$lib"
      done < <(movein_photo_libraries "$src")
    done < <(movein_sources "$home" "$kind")
  done
}

# movein_bytes <folder>: how much it holds, in bytes (du counts in kilobytes on GNU and BSD alike).
movein_bytes() { { du -sk "$1" 2>/dev/null || echo 0; } | awk 'NR == 1 { printf "%.0f\n", $1 * 1024 }'; }

# movein_human <bytes>: "41 GB", "7.3 GB", "800 MB": decimal, as a Mac and Files say it.
movein_human() {
  declare -F words_size >/dev/null || . "$(dirname "${BASH_SOURCE[0]}")/words.sh"
  words_size "$(awk -v b="${1:-0}" 'function dec(x,   s) { if (x >= 10) return sprintf("%d", x + 0.5); s = sprintf("%.1f", x); sub(/\.0$/, "", s); return s }
    BEGIN { if (b >= 1e12) print dec(b / 1e12) " TB"; else if (b >= 1e9) print dec(b / 1e9) " GB"; else if (b >= 1e6) print dec(b / 1e6) " MB"; else if (b >= 1e3) print dec(b / 1e3) " KB"; else print b " bytes" }')"
}

# movein_free: bytes free in this home.
movein_free() { { df -Pk "$HOME" 2>/dev/null || true; } | awk 'NR == 2 && $4 ~ /^[0-9]+$/ { printf "%.0f\n", $4 * 1024 }'; }

# movein_lines <file>: a text file the old computer wrote, as plain lines: Windows PowerShell writes UTF-16
# with a byte order mark unless told otherwise, and every Windows line ends in a carriage return.
movein_lines() {
  local head
  head=$(LC_ALL=C od -An -tx1 -N2 "$1" 2>/dev/null | tr -d ' \n')
  if [[ "$head" == fffe ]] && command -v iconv >/dev/null; then iconv -f UTF-16LE -t UTF-8 "$1" 2>/dev/null
  elif [[ "$head" == feff ]] && command -v iconv >/dev/null; then iconv -f UTF-16BE -t UTF-8 "$1" 2>/dev/null
  else cat "$1"; fi | LC_ALL=C sed $'1s/^\xef\xbb\xbf//; s/\r$//'
}

# movein_where_files <home>: the folders a person saves an export to, nearest first.
movein_where_files() { local d; for d in Desktop Documents Downloads OneDrive/Desktop OneDrive/Documents; do [[ -d "$1/$d" ]] && printf '%s\n' "$1/$d"; done; return 0; }

# --- Apps ---------------------------------------------------------------------------------------------------

# The lines Takumi shows people to list their apps; the file they write is found on their Desktop.
movein_apps_file=apps-for-takumi.txt
movein_windows_apps_line="Get-ItemProperty HKLM:\\Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\*, HKLM:\\Software\\Wow6432Node\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\*, HKCU:\\Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\* | Where-Object DisplayName | Select-Object -ExpandProperty DisplayName | Sort-Object -Unique | Out-File -Encoding utf8 \$HOME\\Desktop\\$movein_apps_file"
movein_mac_apps_line="ls /Applications ~/Applications > ~/Desktop/$movein_apps_file"

# movein_app_names <home>: the names of the apps the old computer had, one a line, from the list the person
# made, and from the disk itself when the whole disk is here (Program Files, /Applications).
# A Mac's list is `ls` of two folders: its headers ("/Applications:") and blank lines are not apps, and when
# it names any .app only those are (Utilities and "Chrome Apps.localized" are folders). Program Files keeps
# some apps a level down in their maker's folder (Google/Chrome, Adobe/Adobe Photoshop 2024): a folder with
# no program of its own but folders inside is read for those, named with the maker ("Google Chrome").
movein_app_names() {
  local home=${1%/} d f g v list
  {
    while IFS= read -r d; do
      f="$d/$movein_apps_file"; [[ -f "$f" ]] || continue
      list=$(movein_lines "$f" | sed 's/[[:space:]]*$//' | awk '$0 !~ /:$/ && $0 !~ /\.localized$/')
      if grep -q '\.app$' <<< "$list"; then grep '\.app$' <<< "$list"; else printf '%s\n' "$list"; fi
    done < <(movein_where_files "$home")
    for d in "$home/../../Applications" "$home/Applications"; do
      [[ -d "$d" ]] || continue
      for f in "$d"/*.app; do [[ -e "$f" ]] && printf '%s\n' "${f##*/}"; done
    done
    for d in "$home/../../Program Files" "$home/../../Program Files (x86)" "$home/AppData/Local/Programs"; do
      [[ -d "$d" ]] || continue
      for f in "$d"/*; do
        [[ -d "$f" ]] || continue
        v=${f##*/}
        case "$v" in "Common Files"|WindowsApps|ModifiableWindowsApps|"Windows "*|WindowsPowerShell|"Uninstall Information"|"Internet Explorer"|"Reference Assemblies"|MSBuild|dotnet) continue ;; esac
        if ! ls "$f"/*.exe >/dev/null 2>&1 && ls -d "$f"/*/ >/dev/null 2>&1; then
          for g in "$f"/*/; do g=${g%/}; g=${g##*/}; case "$g" in "$v"*) printf '%s\n' "$g" ;; *) printf '%s %s\n' "$v" "$g" ;; esac; done
        else printf '%s\n' "$v"; fi
      done
    done
  } | sed 's/\.app$//; s/^[[:space:]]*//; s/[[:space:]]*$//' | awk 'NF && !seen[tolower($0)]++'
}

# movein_apps_match: names on stdin; for each app the table knows, one line
#   used<tab>here<tab>how<tab>what<tab>why
# where how is shelf, flathub, web, ships, palette or none, and what is the Flathub ID, address, app or
# words for it. Then "other<tab>name" for each app nothing here matches, leaving out what Windows itself
# installs beside apps (runtimes, drivers, updates).
movein_apps_match() {
  local table shelf
  table=$(movein_table) || return 1
  shelf=$(movein_shelf || echo /dev/null)
  awk -F '\t' -v OFS='\t' '
    FILENAME == ARGV[1] { if ($0 !~ /^#/ && NF >= 2) shelf[$1] = $2; next }
    FILENAME == ARGV[2] {
      if ($0 ~ /^#/ || NF < 4) next
      rows++; pat[rows] = $1; used[rows] = $2; here[rows] = $3; how[rows] = $4; why[rows] = $5; next
    }
    function hit(name, p,   n, i, a, w) {
      n = split(p, a, "|")
      for (i = 1; i <= n; i++) {
        w = a[i]
        if (substr(w, 1, 1) == "=") { if (name == substr(w, 2)) return 1 }
        else if (index(" " name " ", " " w) > 0 || index(name, w) == 1) return 1
      }
      return 0
    }
    {
      name = tolower($0); gsub(/[[:space:]]+/, " ", name)
      if (name ~ /(redistributable|runtime|driver|update|sdk|webview|\.net|visual c\+\+|helper|service pack|hotfix|language pack|vc_redist|directx|intel\(r\)|nvidia|realtek|amd |microsoft gameinput|windows (sdk|driver|subsystem)|bonjour|apple (mobile|application) support)/) next
      for (r = 1; r <= rows; r++) if (hit(name, pat[r])) break
      if (r > rows) { if (!seen["o:" name]++) print "other", $0; next }
      if (seen[r]++) next
      h = how[r]; what = ""
      if (h == "shelf") { what = shelf[here[r]]; h = (what ~ /^https?:/) ? "web" : "flathub" }
      else if (index(h, ":")) { what = substr(h, index(h, ":") + 1); h = substr(h, 1, index(h, ":") - 1) }
      print used[r], here[r], h, (what == "" ? "-" : what), why[r]
    }' "$shelf" "$table" -
}

# movein_have <how> <what> <name>: true when this computer has it already.
movein_have() {
  case "$1" in
    ships|none|palette) return 0 ;;
    flathub) command -v flatpak >/dev/null && [[ " $(flatpak list --app --columns=application 2>/dev/null | tr '\n' ' ') " == *" $2 "* ]] ;;
    web) local slug; slug=$(printf '%s' "$3" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9][^a-z0-9]*/-/g; s/^-//; s/-$//')
         [[ -f "$HOME/.local/share/applications/takumi-web-$slug.desktop" ]] ;;
    *) return 1 ;;
  esac
}

# --- Bookmarks and passwords -------------------------------------------------------------------------------

# movein_browsers <home>: what the old browsers left that Firefox can take, one "kind<tab>from<tab>path" a line:
# Chrome's, Edge's and Brave's own bookmarks file (read straight from the disk), and the bookmarks (HTML) and
# passwords (CSV) a person exported to their Desktop, Documents or Downloads. Passwords are never read from a
# browser's own files: Chrome and Edge lock them to the old computer's sign-in.
movein_browsers() {
  local home=${1%/} d f from head
  for d in "AppData/Local/Google/Chrome/User Data|Chrome" "AppData/Local/Microsoft/Edge/User Data|Edge" "AppData/Local/BraveSoftware/Brave-Browser/User Data|Brave" \
           "Library/Application Support/Google/Chrome|Chrome" "Library/Application Support/Microsoft Edge|Edge" "Library/Application Support/BraveSoftware/Brave-Browser|Brave"; do
    from=${d##*|}; d=${d%|*}
    for f in "$home/$d/Default/Bookmarks" "$home/$d"/Profile*/Bookmarks; do
      [[ -f "$f" ]] && printf 'bookmarks\t%s\t%s\n' "$from" "$f"
    done
  done
  while IFS= read -r d; do
    for f in "$d"/*.html "$d"/*.htm "$d"/*.csv; do
      [[ -f "$f" ]] || continue
      head=$(LC_ALL=C head -c 400 "$f" 2>/dev/null | tr -d '\r' | tr '[:upper:]' '[:lower:]')
      from=$(movein_browser_from "$f")
      case "$f" in
        *.html|*.htm) [[ "$head" == *"netscape-bookmark-file"* ]] && printf 'bookmarks\t%s\t%s\n' "$from" "$f" ;;
        *.csv) head=${head%%$'\n'*}
               [[ "$head" == *password* && ( "$head" == *url* || "$head" == *website* ) ]] && printf 'passwords\t%s\t%s\n' "$from" "$f" ;;
      esac
    done
  done < <(movein_where_files "$home")
  return 0
}
# movein_browser_from <file>: which browser made an export, from its name ("Chrome Passwords.csv",
# "Safari Bookmarks.html", "bookmarks_06_12_2026.html" is Chrome's and Edge's), else "your browser".
movein_browser_from() {
  local n; n=$(basename "$1" | tr '[:upper:]' '[:lower:]')
  case "$n" in
    *chrome*) echo Chrome ;; *edge*) echo Edge ;; *safari*) echo Safari ;; *firefox*) echo Firefox ;; *brave*) echo Brave ;;
    *opera*) echo Opera ;; passwords.csv) echo "Safari or Passwords" ;; bookmarks_*.html) echo "Chrome or Edge" ;; *) echo "your browser" ;;
  esac
}
# movein_count <kind> <file>: bookmarks or passwords in it.
movein_count() {
  case "$1:$2" in
    bookmarks:*.html|bookmarks:*.htm) grep -oi '<a [^>]*href=' "$2" 2>/dev/null | wc -l | tr -d ' ' ;;
    bookmarks:*) jq '[.. | objects | select(.type? == "url")] | length' "$2" 2>/dev/null || echo 0 ;;
    passwords:*) awk 'NR > 1 && NF' "$2" 2>/dev/null | wc -l | tr -d ' ' ;;
  esac
}
# movein_bookmarks_html <Chrome's Bookmarks file>: the same bookmarks as the HTML every browser imports, the
# bookmarks bar marked as the toolbar so Firefox puts it there.
movein_bookmarks_html() {
  jq -r '
    def esc: tostring | gsub("&"; "&amp;") | gsub("<"; "&lt;") | gsub(">"; "&gt;") | gsub("\""; "&quot;");
    def node: if .type == "folder" then "<DT><H3>" + (.name | esc) + "</H3>\n<DL><p>\n" + ([.children[]? | node] | join("")) + "</DL><p>\n"
              elif .type == "url" then "<DT><A HREF=\"" + (.url | esc) + "\">" + (.name | esc) + "</A>\n" else "" end;
    "<!DOCTYPE NETSCAPE-Bookmark-file-1>\n<META HTTP-EQUIV=\"Content-Type\" CONTENT=\"text/html; charset=UTF-8\">\n<TITLE>Bookmarks</TITLE>\n<H1>Bookmarks</H1>\n<DL><p>\n"
    + (if .roots.bookmark_bar then "<DT><H3 PERSONAL_TOOLBAR_FOLDER=\"true\">" + (.roots.bookmark_bar.name // "Bookmarks bar" | esc) + "</H3>\n<DL><p>\n"
         + ([.roots.bookmark_bar.children[]? | node] | join("")) + "</DL><p>\n" else "" end)
    + ([.roots.other, .roots.synced | select(. != null) | select((.children // []) | length > 0) | node] | join(""))
    + "</DL><p>"' "$1"
}

# movein_forget <file>: a passwords file gone for good: written over first where that means something (a
# disk or a stick; flash may still keep an old copy, which only erasing the whole drive reaches), then removed.
movein_forget() {
  [[ -f "$1" ]] || return 0
  if command -v shred >/dev/null; then shred -u -z -n 1 "$1" 2>/dev/null && return 0; fi
  local n; n=$(wc -c < "$1" | tr -d ' ')
  { head -c "$n" /dev/zero > "$1"; } 2>/dev/null || true
  rm -f "$1"
}

# --- The wallpaper -----------------------------------------------------------------------------------------

# movein_wallpaper <home>: the picture Windows shows as the wallpaper (a JPEG it keeps, under no extension, as
# TranscodedWallpaper). A Mac keeps its choice in a database of its own, and Apple's own wallpapers are not
# pictures to take; there, any picture brought can become a theme (takumi theme from).
movein_wallpaper() {
  local f
  for f in "$1/AppData/Roaming/Microsoft/Windows/Themes/TranscodedWallpaper" "$1"/AppData/Roaming/Microsoft/Windows/Themes/CachedFiles/*.jpg; do
    [[ -s "$f" ]] && { printf '%s\n' "$f"; return 0; }
  done
  return 0
}

# --- Wi-Fi -------------------------------------------------------------------------------------------------

# The lines that save the old computer's networks with their passwords. Windows: one file per network, in
# a folder on the Desktop (`key=clear` writes the password; Windows needs an administrator for it). A Mac
# keeps them in the keychain, which gives each password only after asking, once per network.
movein_wifi_dir=wifi-for-takumi
movein_windows_wifi_line="mkdir \$HOME\\Desktop\\$movein_wifi_dir; netsh wlan export profile key=clear folder=\$HOME\\Desktop\\$movein_wifi_dir"
movein_mac_wifi_line="networksetup -listpreferredwirelessnetworks en0 | tail -n +2 | sed 's/^[[:space:]]*//' | while IFS= read -r n; do printf '%s\\t%s\\n' \"\$n\" \"\$(security find-generic-password -D 'AirPort network password' -a \"\$n\" -w)\"; done > ~/Desktop/$movein_wifi_dir.txt"

# movein_wifi_list <home>: the networks the old computer saved, "name<tab>security<tab>password", security
# being psk, sae, open, wep or enterprise. From the Windows folder (or loose WLANProfile files) and the Mac file.
movein_wifi_list() {
  local d f
  while IFS= read -r d; do
    for f in "$d/$movein_wifi_dir"/*.xml "$d"/Wi-Fi-*.xml "$d"/WLAN-*.xml; do
      [[ -f "$f" ]] && movein_wifi_xml "$f"
    done
    f="$d/$movein_wifi_dir.txt"
    [[ -f "$f" ]] && movein_lines "$f" | awk -F '\t' -v OFS='\t' 'NF && $1 != "" { print $1, ($2 == "" ? "open" : "psk"), $2 }'
  done < <(movein_where_files "$1")
  return 0
}
# movein_wifi_xml <file>: one Windows WLANProfile as a line.
movein_wifi_xml() {
  movein_lines "$1" | tr -d '\n' | awk -v OFS='\t' '
    function tag(t,   s, e) { s = index($0, "<" t ">"); if (!s) return ""; e = index(substr($0, s), "</" t ">"); return substr($0, s + length(t) + 2, e - length(t) - 3) }
    function plain(s) { gsub(/&lt;/, "<", s); gsub(/&gt;/, ">", s); gsub(/&quot;/, "\"", s); gsub(/&apos;/, "\047", s); gsub(/&amp;/, "\\&", s); return s }
    {
      if (index($0, "<WLANProfile") == 0) next
      name = plain(tag("name")); auth = tolower(tag("authentication")); key = plain(tag("keyMaterial"))
      if (tolower(tag("protected")) == "true") key = ""
      sec = "psk"
      if (auth == "open" && tolower(tag("encryption")) == "none") sec = "open"
      else if (auth == "open" || auth == "shared") sec = "wep"
      else if (auth ~ /sae/) sec = "sae"
      else if (auth ~ /psk/) sec = "psk"
      else sec = "enterprise"
      if (name != "") print name, sec, key
    }'
}
