#!/usr/bin/env bash
# Wi-Fi through NetworkManager, for commands/wifi/* and the Palette's Wi-Fi rows. Sourced, not run.
# See docs/wifi.md. nmcli prints with --escape no and a network's name is always the last field, so a
# colon, a backslash or a trailing space in a name is kept exactly. Runs on bash 3.2 (the tests use a
# fake nmcli on macOS).

declare -F words >/dev/null || . "$(dirname "${BASH_SOURCE[0]}")/words.sh"

# True when a Wi-Fi device is here and NetworkManager manages it.
wifi_present() {
  local t s
  while IFS=: read -r t s; do
    [[ "$t" == wifi && "$s" != unmanaged ]] && return 0
  done < <(LC_ALL=C nmcli -t -f TYPE,STATE device 2>/dev/null)
  return 1
}

# True when the Wi-Fi radio is on.
wifi_on() { [[ "$(LC_ALL=C nmcli radio wifi 2>/dev/null)" == enabled ]]; }

# full, portal (a sign-in page is in the way), limited, none or unknown.
# With two networks connected (a cable that leads nowhere beside a hotel's Wi-Fi) NetworkManager gives one answer for
# both, "limited", so the one your traffic goes out by is asked by itself.
wifi_connectivity() {
  local c dev
  c=$(LC_ALL=C nmcli -t -f CONNECTIVITY general 2>/dev/null || echo unknown)
  if [[ "$c" == limited || "$c" == none ]]; then
    dev=$({ ip -o -4 route show default; ip -o -6 route show default; } 2>/dev/null | sed -n 's/.* dev \([^ ]*\).*/\1/p' | head -n 1 || true)
    if [[ -n "$dev" ]] && LC_ALL=C nmcli -t -f DEVICE,IP4-CONNECTIVITY,IP6-CONNECTIVITY device 2>/dev/null |
      awk -F: -v d="$dev" '$1 == d && ($2 == "portal" || $3 == "portal") { f = 1 } END { exit !f }'; then c=portal; fi
  fi
  printf '%s\n' "$c"
}

# Nearby networks, one line each: in-use (1 or 0) <tab> signal 0-100 <tab> kind <tab> name.
# The one in use comes first, then the strongest; one line per name. kind is open, owe, psk, sae, wep
# or enterprise. Networks without a name (hidden ones) are left out. $1: rescan yes, no or auto.
wifi_scan() {
  local line use sig sec kind
  while IFS= read -r line; do
    [[ "$line" == *:*:*:* ]] || continue
    use=${line%%:*}; line=${line#*:}
    sig=${line%%:*}; line=${line#*:}
    sec=${line%%:*}; line=${line#*:}
    [[ -n "$line" ]] || continue
    case "$sec" in
      *802.1X*)     kind=enterprise ;;
      *WPA1*|*WPA2*) kind=psk ;;          # WPA2 and WPA3 together: the password works either way
      *WPA3*)       kind=sae ;;
      *OWE*)        kind=owe ;;
      *WEP*)        kind=wep ;;
      *)            kind=open ;;
    esac
    [[ "$use" == '*' ]] && use=1 || use=0
    printf '%s\t%s\t%s\t%s\n' "$use" "${sig:-0}" "$kind" "$line"
  done < <(LC_ALL=C nmcli -t -e no -f IN-USE,SIGNAL,SECURITY,SSID device wifi list --rescan "${1:-no}" 2>/dev/null) |
    sort -t "$(printf '\t')" -k1,1nr -k2,2nr | awk -F '\t' '!seen[$4]++'
}

# Saved networks, most recently used first: uuid <tab> name. Profiles for an access point this
# computer makes (a hotspot) are not networks to join and are left out. Two nmcli calls in all.
wifi_saved() {
  local uuid type ts args=()
  while IFS=: read -r uuid type ts; do
    [[ "$type" == 802-11-wireless ]] && args+=(uuid "$uuid")
  done < <(LC_ALL=C nmcli -t -f UUID,TYPE,TIMESTAMP connection show 2>/dev/null | sort -t: -k3,3nr)
  [[ ${#args[@]} -gt 0 ]] || return 0
  LC_ALL=C nmcli -e no -g connection.uuid,802-11-wireless.ssid,802-11-wireless.mode connection show "${args[@]}" 2>/dev/null |
    awk 'BEGIN { RS = ""; FS = "\n" } $3 == "" || $3 == "infrastructure" { print $1 "\t" $2 }'
}

# The saved profiles for one network name, one uuid per line.
wifi_saved_uuids() { wifi_saved | N="$1" awk -F '\t' '$2 == ENVIRON["N"] { print $1 }'; }

# The name of the network in use, or nothing.
wifi_current() { wifi_scan no | awk -F '\t' '$1 == 1 { sub(/^[^\t]*\t[^\t]*\t[^\t]*\t/, ""); print; exit }'; }

# wifi_bands <name>: the bands that network is heard on, a line each, "1 5" for the one in use, "0 2.4" for another.
wifi_bands() {
  LC_ALL=C nmcli -t -e no -f IN-USE,FREQ,SSID device wifi list --rescan no 2>/dev/null | N="$1" awk '
    { i = index($0, ":"); use = substr($0, 1, i - 1); rest = substr($0, i + 1); i = index(rest, ":"); mhz = rest + 0
      if (substr(rest, i + 1) != ENVIRON["N"]) next
      b = mhz < 3000 ? "2.4" : mhz < 5925 ? "5" : "6"
      if (!(b in on)) order[++n] = b
      if (use == "*") on[b] = 1; else on[b] += 0 }
    END { for (i = 1; i <= n; i++) print on[order[i]], order[i] }' | sort -k2,2n
}

# Store a password in a saved profile without putting it on a command line, where any user could read
# it in the process list: nmcli's editor reads it from stdin. nmcli drops spaces at either end.
wifi_store_secret() {  # uuid property secret
  local out
  out=$(printf 'set %s %s\nsave persistent\nquit\n' "$2" "$3" | LC_ALL=C nmcli connection edit uuid "$1" 2>&1) || true
  [[ "$out" == *"successfully updated"* ]]
}

# The secret property for a kind of network.
wifi_secret_key() {
  case "$1" in wep) echo 802-11-wireless-security.wep-key0 ;; enterprise) echo 802-1x.password ;; *) echo 802-11-wireless-security.psk ;; esac
}

# A work or school network (WPA2 or WPA3-Enterprise, eduroam) is checked before it gets a password: its server's
# certificate must come from an authority this computer trusts (the system's list) and belong to the domain your IT
# department names, so a look-alike network cannot collect it.
wifi_ca_bundle=${TAKUMI_CA_BUNDLE:-/etc/ssl/certs/ca-certificates.crt}

# wifi_domain_clean <text>: a domain as typed, made plain: lowercase, no spaces, no "*." in front, no dot behind.
wifi_domain_clean() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]' | sed 's/^\*\.//; s/\.$//'; }
# True for what can be a domain: two or more names joined by dots.
wifi_domain_ok() { local re='^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$'; [[ "$1" =~ $re ]]; }
# wifi_realm <username>: the domain in "name@school.edu", which is often the server's own; nothing otherwise.
wifi_realm() {
  local r
  [[ "$1" == *@* ]] || return 0
  r=$(wifi_domain_clean "${1##*@}")
  if wifi_domain_ok "$r"; then printf '%s\n' "$r"; fi
  return 0
}

# wifi_cert_problem <since, epoch seconds>: why a work or school network turned us away, when wpa_supplicant wrote
# down a certificate error since then: "domain" (the certificate is for another domain) or "trust" (no authority this
# computer trusts signed it). Nothing otherwise, and nothing for an account that may not read the system's journal.
wifi_cert_problem() {
  local log
  log=$(journalctl --quiet --no-pager -o cat -t wpa_supplicant --since "@$1" 2>/dev/null || true)
  if grep -qiE 'EAP-TLS-CERT-ERROR.*domain' <<< "$log"; then echo domain
  elif grep -q 'EAP-TLS-CERT-ERROR' <<< "$log"; then echo trust; fi
  return 0
}

# A name or password inside the WIFI: text a phone camera reads, with \ ; , : " escaped. sed through a
# pipe rather than ${s//...}: bash 3.2 and bash 5 disagree about backslashes in a replacement.
wifi_qr_escape() { printf '%s' "$1" | sed 's/[\;,:"]/\\&/g'; }

# ---- The country Wi-Fi follows
# Which channels and how much power a Wi-Fi card may use depends on the country. Until it is told, Linux keeps the
# "world" rules (country 00), the narrowest, which can leave 5 and 6 GHz networks out of sight or slow. A country a
# person sets in /etc/conf.d/wireless-regdom (wireless-regdb's file; the package applies it when the Wi-Fi driver
# loads) always wins, and Takumi never edits that file. Otherwise Takumi gives the time zone's country to the card
# with iw reg set and keeps it in /var/lib/takumi/wifi-country (takumi wifi country, takumi-wifi-country.service).
# See docs/wifi.md.
# https://wireless.docs.kernel.org/en/latest/en/developers/regulatory.html
wifi_root=${TAKUMI_WIFI_ROOT:-}
wifi_zoneinfo=${TAKUMI_ZONEINFO:-/usr/share/zoneinfo}
wifi_regdom_file="$wifi_root/etc/conf.d/wireless-regdom"
wifi_country_file="$wifi_root/var/lib/takumi/wifi-country"
# The first line older Takumi versions wrote into wireless-regdb's file; wifi_regdom_restore takes it out again.
wifi_regdom_mark="# Takumi: the country Wi-Fi follows, from the time zone (takumi wifi country, docs/wifi.md)."

# wifi_zone: the computer's time zone (Europe/Lisbon), from /etc/localtime; nothing when it has none.
wifi_zone() { readlink "$wifi_root/etc/localtime" 2>/dev/null | sed -n 's|.*/zoneinfo/||p' || true; }

# wifi_country_of_zone <zone>: its two-letter country (PT), or nothing when a zone belongs to no one country (UTC,
# Etc/GMT+3). zone.tab names the country of every current zone; the old names some lists still offer (Japan,
# Canada/Eastern, US/Pacific, EST5EDT) are older spellings of one country's zone, listed here.
wifi_country_of_zone() {
  local z=$1 c=""
  [[ -n "$z" ]] || return 0
  [[ -r "$wifi_zoneinfo/zone.tab" ]] && c=$(awk -F'\t' -v z="$z" '$3 == z { print $1; exit }' "$wifi_zoneinfo/zone.tab")
  if [[ -z "$c" ]]; then
    case "$z" in
      US/* | Navajo | EST5EDT | CST6CDT | MST7MDT | PST8PDT | EST | MST | HST) c=US ;;
      Canada/*) c=CA ;; Mexico/*) c=MX ;; Brazil/*) c=BR ;; Chile/*) c=CL ;; Australia/*) c=AU ;;
      GB | GB-Eire | Europe/Belfast) c=GB ;; Eire) c=IE ;; Japan) c=JP ;; Poland) c=PL ;; Portugal) c=PT ;;
      Egypt) c=EG ;; Hongkong) c=HK ;; Iceland) c=IS ;; Iran) c=IR ;; Israel) c=IL ;; Jamaica) c=JM ;; Libya) c=LY ;;
      NZ | NZ-CHAT) c=NZ ;; PRC) c=CN ;; ROC) c=TW ;; ROK) c=KR ;; Singapore) c=SG ;; Turkey | Asia/Istanbul) c=TR ;;
      Cuba) c=CU ;; Kwajalein) c=MH ;; W-SU) c=RU ;; Asia/Calcutta) c=IN ;; Asia/Saigon) c=VN ;; Asia/Katmandu) c=NP ;;
      Asia/Rangoon) c=MM ;; Asia/Dacca) c=BD ;; Europe/Kiev) c=UA ;; America/Buenos_Aires) c=AR ;;
    esac
  fi
  [[ "$c" =~ ^[A-Z][A-Z]$ ]] && printf '%s\n' "$c"
  return 0
}

# wifi_regdom_set: the country in /etc/conf.d/wireless-regdom (PT), or nothing when none is set.
wifi_regdom_set() { sed -n 's/^[[:space:]]*WIRELESS_REGDOM="\{0,1\}\([A-Z0-9][A-Z0-9]\)"\{0,1\}.*/\1/p' "$wifi_regdom_file" 2>/dev/null | tail -n 1; }

# wifi_regdom_by_hand: true when a person set the country in that file themselves. A file still carrying the line
# an older Takumi wrote is not theirs.
wifi_regdom_by_hand() { [[ -n "$(wifi_regdom_set)" ]] && ! wifi_regdom_takumis; }
wifi_regdom_takumis() { grep -qxF "$wifi_regdom_mark" "$wifi_regdom_file" 2>/dev/null; }

# wifi_regdom_restore: as root, wireless-regdb's own /etc/conf.d/wireless-regdom put back where an older Takumi
# wrote it (its mark line is there), so the package owns its file again and pacman finds it unchanged. The copy
# comes from the installed version's package in pacman's cache. When that is gone (the cache was cleaned), the
# file keeps its place with Takumi's lines turned into comments: it then sets no country, as the package's does,
# and the package's next update replaces it. Says what it did; nothing when there was nothing to do.
wifi_regdom_restore() {
  local ver dir pkg tmp="$wifi_regdom_file.takumi"
  wifi_regdom_takumis || return 0
  ver=$(pacman -Q wireless-regdb 2>/dev/null | awk '{ print $2 }') || true
  if [[ -n "$ver" ]]; then
    for dir in $(pacman-conf CacheDir 2>/dev/null || echo /var/cache/pacman/pkg/); do
      for pkg in "$wifi_root${dir%/}/wireless-regdb-$ver-"*.pkg.tar.*; do
        [[ -f "$pkg" && "$pkg" != *.sig ]] || continue
        if bsdtar -xOf "$pkg" etc/conf.d/wireless-regdom > "$tmp" 2>/dev/null && [[ -s "$tmp" ]] && mv "$tmp" "$wifi_regdom_file"; then
          echo "$wifi_regdom_file is wireless-regdb's own again"
          return 0
        fi
        rm -f "$tmp"
      done
    done
  fi
  if { grep -vxF "$wifi_regdom_mark" "$wifi_regdom_file" || true; } | sed 's/^\([[:space:]]*WIRELESS_REGDOM=\)/#\1/' > "$tmp" && mv "$tmp" "$wifi_regdom_file"; then
    echo "$wifi_regdom_file no longer sets a country; wireless-regdb's next update replaces it"
  else
    rm -f "$tmp"; return 1
  fi
}

# wifi_country_kept: the country Takumi last gave the card (PT), from /var/lib/takumi/wifi-country; nothing if none.
wifi_country_kept() { sed -n '1{/^[A-Z][A-Z]$/p;}' "$wifi_country_file" 2>/dev/null || true; }
