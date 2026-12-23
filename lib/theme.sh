#!/usr/bin/env bash
# Themes: finding them, merging a phase, checking that text stays readable, making a theme from a picture,
# folder icons, and the browsers in the theme's colours. Sourced by commands/theme/* and
# commands/font/*; runs on bash 3.2 with any awk. See docs/phase-themes.md and docs/look.md.

theme_lib_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
. "$theme_lib_dir/greeter.sh"
declare -F words >/dev/null || . "$theme_lib_dir/words.sh"
theme_user_dir="$HOME/.config/takumi/themes"
theme_look="$HOME/.local/state/takumi/look"
theme_keys="accent background surface foreground muted red yellow green cyan blue magenta"

# theme_dirs: where themes live, the first that has a name wins: yours, Takumi's, then a checkout's.
theme_dirs() { printf '%s\n' "$theme_user_dir" /usr/share/takumi/themes "$theme_lib_dir/../themes"; }

# theme_find <name>: the theme's folder, or nothing. A name is a folder's name, never a path.
theme_find() {
  local d re='^[A-Za-z0-9][A-Za-z0-9._-]*$'
  [[ "$1" =~ $re ]] || return 1
  while IFS= read -r d; do
    [[ -f "$d/$1/theme.toml" ]] && { (cd "$d/$1" && pwd); return 0; }
  done < <(theme_dirs)
  return 1
}

# theme_current: the theme you chose.
theme_current() { local n; n=$(cat "$HOME/.config/takumi/theme" 2>/dev/null || true); printf '%s' "${n:-ion}"; }

# --- The sky's picture ---
# A theme's skies/ folder holds its pictures: default.*, one per phase (dawn.*, day.* ...), and any others. Yours
# for a theme go in ~/.config/takumi/skies/<theme>/. takumi theme sky steps through them all and the painted sky;
# what you chose is kept for each theme in sky-choice (theme <TAB> file name, or "painted").
theme_sky_choice="$HOME/.config/takumi/sky-choice"
theme_sky_user="$HOME/.config/takumi/skies"

# theme_is_picture <file>: true for a file the Sky shows (PNG, JPEG, WebP, BMP).
theme_is_picture() {
  [[ -f "$1" ]] || return 1
  case "$1" in *.[Pp][Nn][Gg]|*.[Jj][Pp][Gg]|*.[Jj][Pp][Ee][Gg]|*.[Ww][Ee][Bb][Pp]|*.[Bb][Mm][Pp]) return 0 ;; esac
  return 1
}

# theme_skies <name> <folder>: every picture the theme can show, its own then yours, each list by name.
theme_skies() {
  local f
  for f in "$2/skies"/* "$theme_sky_user/$1"/*; do theme_is_picture "$f" && printf '%s\n' "$f"; done
  return 0
}

# theme_sky_chosen <name>: the file name you chose for the theme, "painted", or nothing.
theme_sky_chosen() {
  [[ -f "$theme_sky_choice" ]] || return 0
  awk -F '\t' -v n="$1" '$1 == n { c = $2 } END { if (c != "") print c }' "$theme_sky_choice"
}

# theme_sky <name> <folder> <phase>: the picture the Sky shows, or nothing for the painted sky. Your choice
# first, then skies/<phase>.*, then skies/default.*. A chosen picture that has gone counts as no choice.
theme_sky() {
  local chosen f
  chosen=$(theme_sky_chosen "$1")
  [[ "$chosen" == painted ]] && return 0
  if [[ -n "$chosen" ]]; then
    while IFS= read -r f; do [[ "${f##*/}" == "$chosen" ]] && { printf '%s' "$f"; return 0; }; done < <(theme_skies "$1" "$2")
  fi
  for f in "$2/skies/$3".* "$2/skies/default".*; do theme_is_picture "$f" && { printf '%s' "$f"; return 0; }; done
  return 0
}

# theme_sky_choose <name> <file name|painted|"">: keeps the choice for the theme; empty forgets it.
theme_sky_choose() {
  mkdir -p "${theme_sky_choice%/*}"
  { [[ -f "$theme_sky_choice" ]] && awk -F '\t' -v n="$1" '$1 != n' "$theme_sky_choice"
    [[ -n "$2" ]] && printf '%s\t%s\n' "$1" "$2"; } > "$theme_sky_choice.tmp" || true
  mv -f "$theme_sky_choice.tmp" "$theme_sky_choice"
}

# theme_meta <theme.toml> <key>: a [meta] value, quoted or bare.
theme_meta() {
  awk -v want="$2" '
    /^\[/ { sect = $0; gsub(/[][ ]/, "", sect); next }
    sect == "meta" && /^[a-z_]+[ \t]*=/ {
      k = $1; sub(/=.*$/, "", k); if (k != want) next
      v = $0; sub(/^[^=]*=[ \t]*/, "", v)
      if (v ~ /^"/) { sub(/^"/, "", v); sub(/".*$/, "", v) } else { sub(/[ \t]*#.*$/, "", v); sub(/[ \t]+$/, "", v) }
      print v; exit
    }' "$1"
}

# theme_merged <theme.toml> <phase>: key=value lines, the [palette] keys with [phase.<phase>] over them,
# then mode, name, title (its [meta] title, else its name), phase, glass (true only when [meta] says glass = true) and,
# when [meta] says so, contrast (high: Kuro and Shiro, read by theme_roles) and horizon (where its picture has one, a
# share of the picture's height).
theme_merged() {
  awk -v phase="$2" '
    /^\[/ { sect = $0; gsub(/[][ ]/, "", sect); next }
    /^[a-z_]+[ \t]*=/ {
      key = $1; sub(/=.*$/, "", key); val = $0; sub(/^[^=]*=[ \t]*/, "", val)
      if (val ~ /^"/) { sub(/^"/, "", val); sub(/".*$/, "", val) } else { sub(/[ \t]*#.*$/, "", val); sub(/[ \t]+$/, "", val) }
      if (sect == "palette") pal[key] = val
      else if (sect == "phase." phase) ph[key] = val
      else if (sect == "meta") meta[key] = val
    }
    END {
      for (k in pal) printf "%s=%s\n", k, (k in ph ? ph[k] : pal[k])
      printf "mode=%s\nname=%s\ntitle=%s\nphase=%s\nglass=%s\n", meta["mode"], meta["name"], (meta["title"] != "" ? meta["title"] : meta["name"]), phase, (meta["glass"] == "true" ? "true" : "false")
      if (meta["contrast"] == "high") printf "contrast=high\n"
      if (meta["horizon"] ~ /^0?\.[0-9]+$/) printf "horizon=%s\n", meta["horizon"]
    }' "$1"
}

# Colour arithmetic for awk, prepended to the programs below: sRGB in, WCAG 2 contrast out.
#   rgb(h) sets R G B (0..1)   lum(h) relative luminance   ratio(a, b) contrast, 1 to 21
#   tohsl(h) sets H (degrees) S L   hsl(h, s, l) back to #rrggbb
#   fit(h, s, l, ref, target, dir): the colour of hue h and saturation s whose lightness, moved from l
#     lighter (dir 1) or darker (dir -1), first reaches the target contrast against ref.
#   oklab(h) sets OL OA OB   apart(a, b) how far apart two colours look: OKLab, lightness counted at half
#   oklch(h) sets OC (chroma) OH (hue, degrees)   clash(a, b) the two pass for one colour (theme_face_colours)
theme_awk='
function hexd(c) { return index("0123456789abcdef", tolower(c)) - 1 }
function hex2(s, i) { return hexd(substr(s, i, 1)) * 16 + hexd(substr(s, i + 1, 1)) }
function rgb(h) { sub(/^#/, "", h); R = hex2(h, 1) / 255; G = hex2(h, 3) / 255; B = hex2(h, 5) / 255 }
function lin(c) { return c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ^ 2.4 }
function lum(h) { rgb(h); return 0.2126 * lin(R) + 0.7152 * lin(G) + 0.0722 * lin(B) }
function ratio(a, b,   x, y, t) { x = lum(a); y = lum(b); if (x < y) { t = x; x = y; y = t }; return (x + 0.05) / (y + 0.05) }
function cl(v) { return v < 0 ? 0 : (v > 1 ? 1 : v) }
function hex(r, g, b) { return sprintf("#%02x%02x%02x", int(cl(r) * 255 + 0.5), int(cl(g) * 255 + 0.5), int(cl(b) * 255 + 0.5)) }
function min(a, b) { return a < b ? a : b }
function max(a, b) { return a > b ? a : b }
function clamp(v, a, b) { return v < a ? a : (v > b ? b : v) }
function abs(v) { return v < 0 ? -v : v }
function tohsl(h,   mx, mn, d) {
  rgb(h); mx = max(R, max(G, B)); mn = min(R, min(G, B)); L = (mx + mn) / 2; d = mx - mn
  if (d == 0) { H = 0; S = 0; return }
  S = L > 0.5 ? d / (2 - mx - mn) : d / (mx + mn)
  if (mx == R) H = (G - B) / d + (G < B ? 6 : 0); else if (mx == G) H = (B - R) / d + 2; else H = (R - G) / d + 4
  H = H * 60
}
function hue2(p, q, t) { if (t < 0) t += 1; if (t > 1) t -= 1; if (t < 1 / 6) return p + (q - p) * 6 * t; if (t < 1 / 2) return q; if (t < 2 / 3) return p + (q - p) * (2 / 3 - t) * 6; return p }
function hsl(h, s, l,   q, p) {
  while (h < 0) h += 360; while (h >= 360) h -= 360; h = h / 360; s = cl(s); l = cl(l)
  if (s == 0) return hex(l, l, l)
  q = l < 0.5 ? l * (1 + s) : l + s - l * s; p = 2 * l - q
  return hex(hue2(p, q, h + 1 / 3), hue2(p, q, h), hue2(p, q, h - 1 / 3))
}
function fit(h, s, l, ref, target, dir,   c, i) {
  for (i = 0; i < 500; i++) { c = hsl(h, s, l); if (ratio(c, ref) >= target) return c; l = cl(l + dir * 0.002) }
  return c
}
function refit(c, ref, target, dir) { tohsl(c); return ratio(c, ref) >= target ? c : fit(H, S, L, ref, target, dir) }
function hdist(a, b,   d) { d = abs(a - b); while (d >= 360) d -= 360; return d > 180 ? 360 - d : d }
function hmix(a, b, t,   d) { d = b - a; while (d > 180) d -= 360; while (d < -180) d += 360; a += d * t; while (a < 0) a += 360; while (a >= 360) a -= 360; return a }
function mixhex(a, b, t,   r1, g1, b1) { rgb(a); r1 = R; g1 = G; b1 = B; rgb(b); return hex(r1 * t + R * (1 - t), g1 * t + G * (1 - t), b1 * t + B * (1 - t)) }
function oklab(h,   r, g, b, l, m, s) {   # https://bottosson.github.io/posts/oklab/
  rgb(h); r = lin(R); g = lin(G); b = lin(B)
  l = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ^ (1 / 3)
  m = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ^ (1 / 3)
  s = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ^ (1 / 3)
  OL = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
  OA = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
  OB = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
}
function apart(x, y,   l, a, b) { oklab(x); l = OL; a = OA; b = OB; oklab(y); return sqrt(((l - OL) / 2) ^ 2 + (a - OA) ^ 2 + (b - OB) ^ 2) }
function oklch(h) { oklab(h); OC = sqrt(OA ^ 2 + OB ^ 2); OH = atan2(OB, OA) * 57.29577951; if (OH < 0) OH += 360 }
function clash(x, y,   c, h) {
  if (apart(x, y) < 0.05) return 1
  oklch(x); c = OC; h = OH; oklch(y)
  return c >= 0.09 && OC >= 0.09 && hdist(h, OH) < 6
}
'

# theme_roles: what the shell and the templates make from a flattened palette (theme_merged on stdin), one
# key=value a line:
#   on_accent, on_danger  text on an accent or red fill, as readable as body text (4.5:1): the ground or the
#                         text, whichever reads better, moved lighter or darker in its own hue until it does
#   hairline              the text at 14% over the background, for lines
#   text_faint            the least alpha, from 0.59, at which the text over the background and over the
#                         surface still reads at 4.5:1: hints, counts, placeholders are words too
#   text_dim              the least alpha, from 0.78, that reads at 4.5:1 and halfway (in contrast) between
#                         the text and faint, so the three levels stay evenly apart in every theme and phase
#   key_edge              the least alpha, from 0.30, at which a line of the text over a field (its 5% wash on
#                         the background or the surface) reads at 3:1, fitted to 3.1 so the field's glass keeps
#                         it at 3: the outline of a key that must be seen, as the Palette's Esc, and no stronger
#   line_hair             the alpha of the shell's own hairlines: 0.11
# A theme whose [meta] says contrast = "high" asks more of all of them: every word at 7:1 (faint ones too), a key's
# outline at 4.5:1, and the hairlines round fields, buttons and cards at 3:1, so they are seen and not only sensed.
theme_roles() {
  awk "$theme_awk"'
    function onfill(f,   b, on, d, x) {
      b = ratio(bg, f) >= ratio(fg, f) ? bg : fg
      on = b
      if (ratio(b, f) < least) { d = lum(b) > lum(f) ? 1 : -1; on = refit(b, f, least, d); if (ratio(on, f) < least) { x = refit(b, f, least, -d); on = ratio(x, f) > ratio(b, f) ? x : b } }
      return on
    }
    # A colour used as text (a link in the accent, a red "Remove", an amber "Battery · 18%"): the colour, moved toward the foreground
    # only as far as it takes to read at 4.5:1 on both the background and the surface.
    function astext(col,   t, x) {
      for (t = 0; t <= 1; t += 0.02) { x = mixhex(fg, col, t); if (min(ratio(x, bg), ratio(x, sf)) >= least) return x }
      return fg
    }
    function reads(a) { return min(ratio(mixhex(fg, bg, a), bg), ratio(mixhex(fg, sf, a), sf)) }
    # A line on a field (its 5% wash of the text over the background or the surface), as it reads there.
    function edges(a,   x, y) { x = mixhex(fg, bg, 0.05); y = mixhex(fg, sf, 0.05); return min(ratio(mixhex(fg, x, a), x), ratio(mixhex(fg, y, a), y)) }
    { split($0, kv, "="); c[kv[1]] = kv[2] }
    END {
      bg = c["background"]; sf = c["surface"]; fg = c["foreground"]
      high = c["contrast"] == "high"; least = high ? 7 : 4.5
      for (faint = 0.59; faint < 1 && reads(faint) < least; faint += 0.01) ;
      want = sqrt(reads(1) * reads(faint)); if (want < least) want = least
      for (dim = max(0.78, faint); dim < 1 && reads(dim) < want; dim += 0.01) ;
      for (edge = 0.3; edge < 1 && edges(edge) < (high ? 4.5 : 3.1); edge += 0.01) ;   # 3:1 with room for the glass between
      line = 0.11; if (high) for (; line < 1 && reads(line) < 3; line += 0.01) ;
      printf "on_accent=%s\non_danger=%s\nhairline=%s\ntext_dim=%.2f\ntext_faint=%.2f\nkey_edge=%.2f\nline_hair=%.2f\ntext_accent=%s\ntext_danger=%s\ntext_waiting=%s\n", onfill(c["accent"]), onfill(c["red"]), mixhex(fg, bg, high ? line : 0.14), min(dim, 1), min(faint, 1), min(edge, 1), line, astext(c["accent"]), astext(c["red"]), astext(c["yellow"])
    }'
}

# theme_contrast <colour> <colour>: the contrast between two #rrggbb colours, as "4.52".
theme_contrast() { awk -v a="$1" -v b="$2" "$theme_awk"'BEGIN { printf "%.2f\n", ratio(a, b) }'; }

# The rules every theme Takumi ships or makes keeps, in every phase: body text at 4.5:1 or better against the
# background (and the surface); the accent, and red (a failure's mark), at 3:1 or better against both.
theme_rule_text=4.5
theme_rule_accent=3

# theme_check <theme.toml>: one line per phase, "phase text accent quiet red ok|low": the contrast of the
# text on the background (the lower of background and surface), the accent on the surface (the lower of
# surface and background), quiet text on the background, red on the lower of the two. Returns 1 when a
# phase breaks a rule.
theme_check() {
  local p merged status=0 line
  for p in dawn day dusk night; do
    merged=$(theme_merged "$1" "$p")
    line=$(awk -v text="$theme_rule_text" -v acc="$theme_rule_accent" -v phase="$p" "$theme_awk"'
      { split($0, kv, "="); c[kv[1]] = kv[2] }
      END {
        t = min(ratio(c["foreground"], c["background"]), ratio(c["foreground"], c["surface"]))
        a = min(ratio(c["accent"], c["surface"]), ratio(c["accent"], c["background"]))
        q = ratio(c["muted"], c["background"])
        r = min(ratio(c["red"], c["surface"]), ratio(c["red"], c["background"]))
        printf "%s %.2f %.2f %.2f %.2f %s\n", phase, t, a, q, r, (t >= text && a >= acc && r >= acc ? "ok" : "low")
      }' <<< "$merged")
    printf '%s\n' "$line"
    [[ "$line" == *" ok" ]] || status=1
  done
  return $status
}

# theme_histogram <picture>: the picture's eight main colours, "count #rrggbb" per line, most first, from
# ImageMagick's quantiser at 64 by 64 pixels. jpeg:size lets a large photo be read at a fraction of its size.
theme_histogram() {
  local out
  out=$(magick -define jpeg:size=256x256 "$1[0]" -alpha off -resize 64x64 -colors 8 -depth 8 -format %c histogram:info:- 2>/dev/null) || return 1
  awk '{
    n = $1; sub(/:$/, "", n)
    if (match($0, /#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]/) && n + 0 > 0)
      printf "%d %s\n", n, tolower(substr($0, RSTART, 7))
  }' <<< "$out" | sort -rn
}

# theme_derive [dark|light|auto]: a whole palette and its phases from "count #rrggbb" lines on stdin.
# Prints mode=<dark|light> and <palette|dawn|dusk|night>.<key>=#rrggbb lines.
#
# Light or dark follows how light the picture is overall. The background takes the hue of the picture's
# largest area on that side (dark areas for a dark theme), calmed and pushed very dark or very light; the
# surface is a step from it. The accent is the picture's most vivid colour (a quiet steel blue when the
# picture has none). The six named colours keep their meaning, each pulled halfway to a picture colour
# near it. Every colour is then moved, lighter or darker only, until it reads: text at 7:1, quiet text at
# 3:1, the accent at 3:1 against the surface, named colours at 4.5:1. Dawn warms the accent and the
# background, dusk warms the accent further, night sinks the background, softens the text and quiets
# the accent, blues most; each is held to the same contrast.
theme_derive() {
  awk -v want="${1:-auto}" "$theme_awk"'
    NF >= 2 && $2 ~ /^#/ { k++; cnt[k] = $1; col[k] = $2; total += $1 }
    END {
      if (k == 0 || total <= 0) { print "error=no colours"; exit 1 }
      for (i = 1; i <= k; i++) {
        w[i] = cnt[i] / total; y = lum(col[i])
        ls = y > 0.008856 ? 116 * y ^ (1 / 3) - 16 : 903.3 * y
        light += w[i] * ls
        tohsl(col[i]); h[i] = H; s[i] = S; l[i] = L
      }
      mode = (want == "dark" || want == "light") ? want : (light > 58 ? "light" : "dark")
      dir = mode == "dark" ? 1 : -1
      dark = mode == "dark"

      # The background: the largest area on the side of the mode.
      best = -1
      for (i = 1; i <= k; i++) { sc = w[i] * (dark ? 1.15 - l[i] : l[i] + 0.15); if (sc > best) { best = sc; bi = i } }
      bh = h[bi]; bs = s[bi]
      sbg = bs < 0.08 ? bs : (dark ? min(0.28, bs * 0.5) : min(0.22, bs * 0.4))
      lbg = dark ? clamp(0.055 + l[bi] * 0.06, 0.055, 0.11) : clamp(0.93 + l[bi] * 0.04, 0.93, 0.97)
      lsf = dark ? lbg + 0.045 : lbg - 0.05
      bg = hsl(bh, sbg, lbg); sf = hsl(bh, sbg, lsf)
      fg = fit(bh, min(0.12, sbg), dark ? 0.88 : 0.14, bg, 7, dir); fg = refit(fg, sf, 7, dir)
      muted = refit(mixhex(fg, bg, 0.45), bg, 3.2, dir)

      # The accent: the most vivid colour, away from the background hue when it can be.
      ai = 0; best = -1
      for (i = 1; i <= k; i++) {
        if (s[i] < 0.22 || l[i] < 0.12 || l[i] > 0.92) continue
        sc = s[i] * (1 - 0.8 * abs(l[i] - 0.55)) * (0.4 + sqrt(w[i])) * (bs >= 0.08 && hdist(h[i], bh) < 25 ? 0.75 : 1)
        if (sc > best) { best = sc; ai = i }
      }
      if (ai) { ah = h[ai]; as = clamp(s[ai], 0.45, 0.9); al = dark ? clamp(l[ai], 0.6, 0.75) : clamp(l[ai], 0.32, 0.45) }
      else { ah = 210; as = 0.28; al = dark ? 0.66 : 0.4 }
      acc = fit(ah, as, al, sf, 3.1, dir)

      split("red yellow green cyan blue magenta", nn, " "); split("355 45 125 185 220 295", nh, " ")
      for (j = 1; j <= 6; j++) {
        hh = nh[j]; bd = 26; fi = 0
        for (i = 1; i <= k; i++) if (s[i] >= 0.3 && l[i] > 0.15 && l[i] < 0.9 && hdist(h[i], nh[j]) < bd) { bd = hdist(h[i], nh[j]); fi = i }
        if (fi) hh = hmix(hh, h[fi], 0.5)
        named[nn[j]] = fit(hh, dark ? 0.7 : 0.65, dark ? 0.68 : 0.42, bg, 4.5, dir)
      }
      print "mode=" mode
      printf "palette.accent=%s\npalette.background=%s\npalette.surface=%s\npalette.foreground=%s\npalette.muted=%s\n", acc, bg, sf, fg, muted
      for (j = 1; j <= 6; j++) printf "palette.%s=%s\n", nn[j], named[nn[j]]

      # Dawn and dusk warm the accent from the picture'"'"'s own warm colour (red to yellow) when it has one,
      # else from peach and coral; a hue is never swung from blue to orange, which would pass through green.
      wi = 0; best = -1
      for (i = 1; i <= k; i++) if (s[i] >= 0.25 && l[i] > 0.15 && l[i] < 0.9 && (h[i] <= 60 || h[i] >= 330)) { sc = s[i] * (0.3 + sqrt(w[i])); if (sc > best) { best = sc; wi = i } }
      dawnh = wi ? hmix(h[wi], 30, 0.3) : 28; duskh = wi ? hmix(h[wi], 10, 0.3) : 12; ws = clamp(max(as, 0.6), 0.6, 0.9)

      # Dawn: the background a touch warmer and softer, a quarter of the way to a warm colour as light as it.
      dl = dark ? lbg + 0.012 : lbg - 0.01; dsl = dark ? lsf + 0.012 : lsf - 0.01
      dbg = mixhex(hsl(30, 0.45, dl), hsl(bh, sbg, dl), 0.25); dsf = mixhex(hsl(30, 0.45, dsl), hsl(bh, sbg, dsl), 0.25)
      dfg = refit(refit(fg, dbg, 7, dir), dsf, 7, dir)
      printf "dawn.accent=%s\ndawn.background=%s\ndawn.surface=%s\n", fit(dawnh, ws, al, dsf, 3.1, dir), dbg, dsf
      if (dfg != fg) printf "dawn.foreground=%s\n", dfg
      m = refit(muted, dbg, 3.2, dir); if (m != muted) printf "dawn.muted=%s\n", m

      # Dusk: the accent warmer still.
      printf "dusk.accent=%s\n", fit(duskh, ws, al, sf, 3.1, dir)

      # Night: the background sinks, the text softens, the accent quiets and the blues drop.
      nl = dark ? max(0.03, lbg * 0.65) : lbg - 0.045
      nbg = hsl(bh, sbg, nl); nsf = hsl(bh, sbg, dark ? nl + 0.04 : nl - 0.05)
      tohsl(fg); nfg = refit(refit(hsl(H, S, dark ? L - 0.08 : L + 0.05), nbg, 7, dir), nsf, 7, dir)
      nah = (ah >= 170 && ah <= 260) ? hmix(ah, 175, 0.25) : ah
      printf "night.accent=%s\nnight.background=%s\nnight.surface=%s\nnight.foreground=%s\n", fit(nah, as * 0.8, dark ? al - 0.06 : al + 0.04, nsf, 3.1, dir), nbg, nsf, nfg
      m = refit(muted, nbg, 3.2, dir); if (m != muted) printf "night.muted=%s\n", m
      for (j = 1; j <= 6; j++) { c = refit(named[nn[j]], nbg, 4.5, dir); if (c != named[nn[j]]) printf "night.%s=%s\n", nn[j], c }
    }'
}

# theme_toml <name> <title> <about> <glass true|false>: a theme.toml from theme_derive's lines on stdin.
theme_toml() {
  awk -v name="$1" -v title="$2" -v about="$3" -v glass="$4" -v keys="$theme_keys" '
    /^mode=/ { mode = substr($0, 6); next }
    /^[a-z]+\.[a-z]+=#/ { i = index($0, "="); val[substr($0, 1, i - 1)] = substr($0, i + 1) }
    END {
      n = split(keys, key, " ")
      printf "[meta]\nname = \"%s\"\nmode = \"%s\"\ntitle = \"%s\"\nabout = \"%s\"\n", name, mode, title, about
      printf "glass = %s          # true: the terminal and GTK apps let the sky show through a little\n", glass
      printf "\n[palette]\n"; for (i = 1; i <= n; i++) printf "%-10s = \"%s\"\n", key[i], val["palette." key[i]]
      split("dawn dusk night", ph, " ")
      for (p = 1; p <= 3; p++) {
        printf "\n[phase.%s]\n", ph[p]
        for (i = 1; i <= n; i++) if ((ph[p] "." key[i]) in val) printf "%-10s = \"%s\"\n", key[i], val[ph[p] "." key[i]]
      }
    }'
}

# theme_slug <text>: a theme name: lowercase letters, digits and hyphens.
theme_slug() {
  local s
  s=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9][^a-z0-9]*/-/g; s/^-*//; s/-*$//' | cut -c1-40)
  s=${s%-}; printf '%s' "${s:-picture}"
}

# theme_title_of <text>: words for a person, from a file name: "beach_at-dusk" -> "Beach at dusk".
theme_title_of() {
  local t first
  t=$(printf '%s' "$1" | tr '_' ' ' | tr -d '"\\' | sed 's/--*/ /g; s/  */ /g; s/^ //; s/ $//')
  [[ -n "$t" ]] || t="Picture"
  first=$(printf '%s' "${t:0:1}" | tr '[:lower:]' '[:upper:]')
  printf '%s%s' "$first" "${t:1}"
}

# theme_foot_sequences <look>: OSC for existing foot windows. Use only six
# hex digits from the rendered files. An explicit selection foreground in
# an app-colours override takes precedence over the ordinary text colour.
theme_foot_sequences() {
  local look=$1 accent
  [[ -r "$look/foot-theme.ini" ]] || return 0
  accent=$(sed -n 's/^accent = "#\([0-9a-fA-F]\{6\}\)"/\1/p' "$look/palette.toml" 2>/dev/null | head -n 1 || true)
  awk -F= -v accent="$accent" '
    function colour(key, value) { printf "\033]%s;#%s\033\\", key, value }
    BEGIN { if (accent != "") colour(12, accent) }
    NF == 2 && length($2) == 6 && $2 ~ /^[0-9a-fA-F]+$/ {
      if ($1 == "foreground") { fg = $2; colour(10, fg) }
      else if ($1 == "background") colour(11, $2)
      else if ($1 == "selection-background") colour(17, $2)
      else if ($1 == "selection-foreground") sel = $2
      else if ($1 ~ /^regular[0-7]$/) colour("4;" substr($1, 8), $2)
      else if ($1 ~ /^bright[0-7]$/) colour("4;" (substr($1, 7) + 8), $2)
    }
    END { if (sel != "" || fg != "") colour(19, sel != "" ? sel : fg) }
  ' "$look/foot-theme.ini"
}

# Folder icons in the theme's colour. Papirus ships its folders in two dozen colours (folder-blue.svg,
# folder-blue-documents.svg, user-blue-home.svg, ...); Takumi points a small icon theme of its own,
# ~/.local/share/icons/Takumi, at its grey (the nearest installed to it) and inherits the rest of Papirus. Papirus's
# own files are never touched, so this needs no password.
theme_icons_root="${TAKUMI_ICONS:-/usr/share/icons}"
theme_icon_dir="$HOME/.local/share/icons/Takumi"
# Papirus's folder colours, by the colour of the folder's front.
theme_papirus_colours="blue:#5294e2 bluegrey:#607d8b brown:#ae8e6c carmine:#a30002 cyan:#00bcd4 darkcyan:#45abb7
deeporange:#eb6637 green:#87b158 grey:#8e8e8e indigo:#5c6bc0 magenta:#ca71df nordic:#81a1c1 orange:#ee923a
palebrown:#d1bfae paleorange:#eeca8f pink:#f06292 red:#e25252 teal:#16a085 violet:#7e57c2 yellow:#f9bd30
black:#4f4f4f white:#e4e4e4"

# theme_folder_colour <accent>: the Papirus folder colour nearest the accent, among those installed.
theme_folder_colour() {
  local have="" c
  for c in $theme_papirus_colours; do
    [[ -e "$theme_icons_root/Papirus/48x48/places/folder-${c%%:*}.svg" ]] && have+="$c "
  done
  [[ -n "$have" ]] || return 1
  awk -v a="$1" -v list="$have" "$theme_awk"'BEGIN {
    rgb(a); ar = R * 255; ag = G * 255; ab = B * 255; n = split(list, c, " "); best = 1e9
    for (i = 1; i <= n; i++) {
      split(c[i], p, ":"); rgb(p[2]); r = R * 255; g = G * 255; b = B * 255; m = (ar + r) / 2
      d = (2 + m / 256) * (ar - r) ^ 2 + 4 * (ag - g) ^ 2 + (2 + (255 - m) / 256) * (ab - b) ^ 2
      if (d < best) { best = d; name = p[1] }
    }
    print name
  }'
}

# theme_sed_tokens: a sed program from key=value lines on stdin, the way every template is rendered
# (commands/theme/render): {{key}} is the value as written, {{key:bare}} a colour without its #.
theme_sed_tokens() {
  local k v expr=""
  while IFS='=' read -r k v; do
    [[ -n "$k" ]] || continue
    case "$v" in *[\\\&\|]*) v=$(printf '%s' "$v" | sed 's/[\\&|]/\\&/g') ;; esac
    expr+="s|{{$k}}|$v|g;s|{{$k:bare}}|${v#\#}|g;"
  done
  printf '%s' "$expr"
}

# Takumi's app icons (docs/look.md, "Takumi's app icons"): one crafted icon for each app Takumi makes itself, on
# the emblem's tile, in the theme's colours. Every other app keeps its maker's icon, which the shell sets on
# Takumi's plate (shell/Parts/AppIcon.qml); nothing here draws over another maker's brand.
# default/app-faces holds them as data: <icon-name>.svg is an icon's layers on the 64 grid, tile.svg the tile
# they sit on, apps.tsv every app Takumi ships or offers and what it wears. Yours in ~/.config/takumi/app-faces
# win, an icon or the tile at a time.
theme_face_dirs() { printf '%s\n' "$HOME/.config/takumi/app-faces" "$theme_lib_dir/../default/app-faces" /usr/share/takumi/app-faces; }
# The colours a tile can take: the theme's own, two neutrals, paper (its text colour) and slate (its quiet one), and
# indigo, the hue halfway from the theme's blue to its magenta, for an icon that must not share blue's tile.
theme_face_roles="accent yellow green cyan blue magenta red paper slate indigo"

# theme_face_colours: from key=value palette lines on stdin, every colour an icon is drawn in, as key=value
# lines. ink is the ground (the background, as 匠 is drawn on the emblem). For each role (theme_face_roles):
#   <role>.tile      the tile: the role's hue and saturation, its lightness moved until it stands from the ink
#                    as far as the accent does (5:1 to 9:1), so every tile weighs the same: a set of glazes
#   <role>.tile-hi   a step lighter, where the light falls (the top left)
#   <role>.tile-lo   a step deeper, away from the light (both steps keep four fifths of the tile's contrast)
#   <role>.tile-deep the tile's hue in shadow, for shadows and edges
#   <role>.tile-mid  halfway between the tile and the ink, for a layer behind the subject
#   <role>.vivid     the step further from the ink, for a spark of this colour drawn on an object in ink
#   <role>.ink-hi, <role>.ink-md, <role>.ink-lo
#                    an object in ink where the light falls on it, between, and away from it: the ink
#                    lifted toward the tile (by 18% and 8%) on the lit side (lighter on a dark theme,
#                    darker on a light one), so the side turned from the light is always the deeper one
#   <role>.wears     the role whose tile an icon asking for <role> stands on: itself, unless its tile would
#                    pass for the accent's (clash). Ask alone wears the accent, as 匠 does. Two tiles pass
#                    for one colour when they are within 0.05 in OKLab with lightness counted at half (tiles
#                    are fitted to one lightness, so hue and chroma tell them apart), or when both are vivid
#                    (chroma 0.09 or more) and within 6 degrees of hue, a light and a deep shade of one
#                    colour (kuro's lemon accent and mustard yellow). Such a role wears slate; when slate
#                    passes for the accent too (a grey-blue accent), the roles that clash are spread over
#                    the theme's colours that do not (red aside), the one furthest in hue from the accent first, so the
#                    set keeps its colour. Its spark keeps its own colour. The figures are measured: across
#                    every theme the pairs inside them read as one colour beside each other, the pairs
#                    outside as two.
# The tile and both its steps read at 3:1 or better against the ink, the background and the surface.
theme_face_colours() {
  awk -v roles="$theme_face_roles" "$theme_awk"'
    { i = index($0, "="); if (i) c[substr($0, 1, i - 1)] = substr($0, i + 1) }
    function away(col, want,   n) {   # col, moved away from the ground until it reads at want on background and surface
      for (n = 0; n < 3; n++) { col = refit(col, c["background"], want, dir); col = refit(col, c["surface"], want, dir) }
      return col
    }
    END {
      dark = c["mode"] != "light"; dir = dark ? 1 : -1; ink = c["background"]
      t = ratio(c["accent"], ink); t = t < 5 ? 5 : (t > 9 ? 9 : t); step = t * 0.8
      print "ink=" ink
      n = split(roles, r, " ")
      for (k = 1; k <= n; k++) {
        role = r[k]
        src = role == "paper" ? c["foreground"] : role == "slate" ? c["muted"] : c[role]
        if (src == "") src = c["accent"]
        tohsl(src); h = H; s = S
        if (role == "indigo") {   # halfway round the colour wheel from the theme blue to the theme magenta
          tohsl(c["blue"] != "" ? c["blue"] : c["accent"]); hb = H; sb = S
          tohsl(c["magenta"] != "" ? c["magenta"] : c["accent"]); hm = H
          if (hm - hb > 180) hm -= 360; else if (hb - hm > 180) hm += 360
          h = (hb + hm) / 2; if (h < 0) h += 360; s = sb
        }
        if (role == "accent") tile = away(src, 5)
        else if (role == "paper") tile = away(fit(h, s, L, ink, t, dir), 5)
        else {
          if (role != "slate") s = s < 0.3 ? 0.3 : (s > 0.72 ? 0.72 : s)
          tile = away(fit(h, s, dark ? 0.12 : 0.92, ink, role == "slate" ? (t * 0.6 < 5 ? 5 : t * 0.6) : t, dir), 5)
        }
        T[role] = tile
        tohsl(tile); h = H; s = S; l = L
        # The two other steps of a tile keep four fifths of what the tile itself was asked to read at: slate is
        # asked for less than the rest, so held to their step its deeper end came out lighter than its middle.
        rstep = role == "slate" ? (t * 0.6 < 5 ? 5 : t * 0.6) * 0.8 : step
        hi = away(hsl(h, s, l + 0.05), rstep); lo = away(hsl(h, s > 0.95 ? 1 : s * 1.05, l - 0.06), rstep)
        deep = hsl(h, s * 0.9, dark ? l * 0.32 : l * 0.45)
        printf "%s.tile=%s\n%s.tile-hi=%s\n%s.tile-lo=%s\n%s.tile-deep=%s\n", role, tile, role, hi, role, lo, role, deep
        printf "%s.tile-mid=%s\n%s.vivid=%s\n", role, mixhex(tile, ink, 0.5), role, dark ? hi : lo
        printf "%s.ink-md=%s\n%s.ink-hi=%s\n%s.ink-lo=%s\n", role, mixhex(tile, ink, 0.08), role, dark ? mixhex(tile, ink, 0.18) : ink, role, dark ? ink : mixhex(tile, ink, 0.18)
      }
      # Slate, or paper when slate passes for the accent too; failing both, whichever role stands furthest from it.
      for (k = 1; k <= n; k++) X[r[k]] = r[k] != "accent" && clash(T[r[k]], T["accent"])
      # Where they go: slate; else the colours free of the accent, furthest in hue from it first (never red, which
      # says recording or danger: a red dot on a red tile says nothing); else paper.
      nf = 0
      if (!X["slate"]) F[++nf] = "slate"
      else {
        oklch(T["accent"]); ah = OH
        for (k = 1; k <= n; k++) if (r[k] != "accent" && r[k] != "paper" && r[k] != "slate" && r[k] != "red" && !X[r[k]]) { oklch(T[r[k]]); F[++nf] = r[k]; D[nf] = hdist(OH, ah) }
        for (i = 1; i <= nf; i++) for (j = i + 1; j <= nf; j++) if (D[j] > D[i]) { x = D[i]; D[i] = D[j]; D[j] = x; x = F[i]; F[i] = F[j]; F[j] = x }
        if (!nf && !X["paper"]) F[++nf] = "paper"
        if (!nf) { far = -1; for (k = 1; k <= n; k++) if (r[k] != "accent" && apart(T[r[k]], T["accent"]) > far) { far = apart(T[r[k]], T["accent"]); F[1] = r[k]; nf = 1 } }
      }
      j = 0
      for (k = 1; k <= n; k++) printf "%s.wears=%s\n", r[k], (X[r[k]] ? F[(j++ % nf) + 1] : r[k])
    }'
}

# theme_faces <folder> <palette>: every icon, on its tile, in the palette's colours (key=value lines, as
# theme_merged prints them), written into the folder as <icon-name>.svg. The first folder with a name wins.
# An icon's first line names its tile's colour and its one spark of another (data-tile="blue"
# data-spark="red", roles from theme_face_roles); {{tile...}}, {{ink-...}} and {{spark...}} in it and in the
# tile are those roles' colours, its tile's as the role wears it (<role>.wears: only Ask stands on the accent;
# its spark keeps its own). A face of the old kind (a stroke glyph on the 24 grid) is drawn in ink, larger.
# One pass for all of them: awk wraps each in the tile and names its roles, the same sed program as every
# other template fills in the colours (as a file: BSD sed refuses a program this long on its command line),
# and awk splits them into files.
theme_faces() {
  local out=$1 palette=$2 d f tile="" list="" expr colours wears
  while IFS= read -r d; do [[ -z "$tile" && -f "$d/tile.svg" ]] && tile="$d/tile.svg"; done < <(theme_face_dirs)
  [[ -n "$tile" ]] || return 1
  while IFS= read -r d; do
    for f in "$d"/*.svg; do
      [[ -f "$f" && "${f##*/}" != tile.svg ]] || continue
      [[ $'\n'"$list" == *"/${f##*/}"$'\n'* ]] || list+="$f"$'\n'
    done
  done < <(theme_face_dirs)
  colours=$(theme_face_colours <<< "$palette")
  expr=$(printf '%s\n%s\n' "$palette" "$colours" | theme_sed_tokens)
  # The tile each role is worn on (<role>.wears): only Ask stands on the accent.
  wears=$(sed -n 's/^\([a-z]*\)\.wears=\([a-z]*\)$/\1:\2/p' <<< "$colours" | tr '\n' ' ')
  mkdir -p "$out"
  printf '%s' "$list" | awk -v tile="$tile" -v roles=" $theme_face_roles " -v wears="$wears" '
    function rep(s, from, to,   i, o) { o = ""; while ((i = index(s, from)) > 0) { o = o substr(s, 1, i - 1) to; s = substr(s, i + length(from)) } return o s }
    function attr(s, name,   v) { if (!match(s, name "=\"[a-z]+\"")) return ""; v = substr(s, RSTART + length(name) + 2, RLENGTH - length(name) - 3); return index(roles, " " v " ") ? v : "" }
    function named(s) {
      s = rep(s, "{{spark-hi}}", "{{" sp ".tile-hi}}"); s = rep(s, "{{spark-lo}}", "{{" sp ".tile-lo}}"); s = rep(s, "{{spark}}", "{{" sp ".vivid}}")
      s = rep(s, "{{ink-", "{{" tl ".ink-"); return rep(s, "{{tile", "{{" tl ".tile")
    }
    BEGIN { while ((getline l < tile) > 0) t[++nt] = l; nw = split(wears, wl, " "); for (i = 1; i <= nw; i++) { split(wl[i], p, ":"); on[p[1]] = p[2] } }
    { f = $0; name = f; sub(/^.*\//, "", name); print "@@face " name
      inside = 0; n = 0; tl = "accent"; sp = "accent"; old = 0
      while ((getline l < f) > 0) {
        if (!inside) {
          if (l ~ /<svg[ >]/) {
            inside = 1; old = l ~ /viewBox="0 0 24 24"/
            if (attr(l, "data-tile") != "") tl = attr(l, "data-tile")
            if (attr(l, "data-spark") != "") sp = attr(l, "data-spark")
            if (tl in on) tl = on[tl]
            if (old) g[++n] = "  <g transform=\"translate(14 14) scale(1.5)\" fill=\"none\" stroke=\"{{ink}}\" stroke-width=\"1.6\" stroke-linecap=\"round\" stroke-linejoin=\"round\">"
          }
          continue
        }
        if (l ~ /<\/svg>/) break
        g[++n] = l
      }
      close(f)
      if (old) g[++n] = "  </g>"
      for (i = 1; i <= nt; i++) {
        if (t[i] ~ /^[ \t]*\{\{glyph\}\}[ \t]*$/) { for (j = 1; j <= n; j++) print named(g[j]) } else print named(t[i])
      }
    }' | sed -f <(printf '%s\n' "$expr" | tr ';' '\n') | awk -v out="$out" '
    /^@@face / { if (file != "") close(file); file = out "/" substr($0, 8); next }
    { print > file }'
}

# theme_face_links <folder>: the other names an app's entry may give (apps.tsv: from, names, face, icons,
# why), each linked to its icon in the folder.
theme_face_links() {
  local out=$1 d f n names also=()
  while IFS= read -r d; do
    [[ -f "$d/apps.tsv" ]] || continue
    while IFS=$'\t' read -r _ _ f names _; do
      [[ -f "$out/$f.svg" && -n "$names" ]] || continue
      IFS=, read -ra also <<< "$names"
      for n in "${also[@]}"; do [[ -e "$out/$n.svg" ]] || ln -s "$f.svg" "$out/$n.svg"; done
    done < <(grep -v '^#' "$d/apps.tsv")
  done < <(theme_face_dirs)
}

# theme_faces_print: what the icons are made from, for the icon theme's stamp: each icon's name and lines.
theme_faces_print() {
  local d
  while IFS= read -r d; do
    [[ -d "$d" ]] || continue
    printf '%s\n' "$d"/*.svg; cat "$d"/*.svg "$d"/apps.tsv 2>/dev/null || true
  done < <(theme_face_dirs)
}

# An interrupted install or a removed file can leave the stamp intact.
theme_icons_present() {
  local d f
  [[ -s "$theme_icon_dir/index.theme" && -e "$theme_icon_dir/48x48/places/folder.svg" ]] || return 1
  while IFS= read -r d; do
    for f in "$d"/*.svg; do
      [[ -f "$f" && "${f##*/}" != tile.svg ]] || continue
      [[ -s "$theme_icon_dir/scalable/apps/${f##*/}" ]] || return 1
    done
  done < <(theme_face_dirs)
  return 0
}

# theme_folders <accent> <dark|light> [surface] [background] [foreground] [palette]: build the Takumi icon
# theme: Papirus folders in its neutral grey (a folder is a place; the accent is kept for what is chosen, as
# in Files), Takumi's own app icons (theme_faces, in the palette's
# key=value lines, or the four colours given) and the icons inside apps. Nothing is rewritten when the stamp
# matches. Returns 1 without Papirus.
theme_folders() {
  local colour inherit stamp new d size f base found dirs="" sections="" made places=() sizes=() have=()
  local accent=$1 mode=$2 sf=${3:-} bg=${4:-} fg=${5:-} palette=${6:-} light=0
  [[ "$mode" == light ]] && light=1
  [[ -n "$sf" ]] || sf=$([[ "$light" == 1 ]] && echo "#ebe4da" || echo "#151c26")
  [[ -n "$bg" ]] || bg=$([[ "$light" == 1 ]] && echo "#f6f1ea" || echo "#0b0f14")
  [[ -n "$fg" ]] || fg=$([[ "$light" == 1 ]] && echo "#26201c" || echo "#d9e2ec")
  palette=$(printf '%s\naccent=%s\nsurface=%s\nbackground=%s\nforeground=%s\nmode=%s\n' "$palette" "$accent" "$sf" "$bg" "$fg" "$mode")
  colour=$(theme_folder_colour "#8e8e8e") || return 1
  inherit=Papirus-Dark; [[ "$mode" == light ]] && inherit=Papirus-Light
  stamp="$colour $inherit $accent $sf $bg $fg v7 $({ printf '%s\n' "$palette"; theme_faces_print; } | cksum | tr ' ' -)"
  if [[ "$(cat "$theme_icon_dir/.takumi" 2>/dev/null)" == "$stamp" ]] && theme_icons_present; then printf '%s\n' "$colour"; return 0; fi
  mkdir -p "$(dirname "$theme_icon_dir")"
  new="$theme_icon_dir.new"; rm -rf "$new"; mkdir -p "$new"
  # The folders are the same grey in every theme: hundreds of links, one process each, which was most of the time a
  # theme change took on a slow laptop. So the last build's are copied whole while Papirus has the same files.
  for d in "$theme_icons_root/Papirus"/*x*/places; do
    size=${d%/places}; size=${size##*/}
    [[ "$size" =~ ^[0-9]+x[0-9]+$ ]] || continue
    found=no
    for f in "$d/folder-$colour.svg" "$d/folder-$colour-"*.svg "$d/user-$colour-"*.svg; do
      [[ -e "$f" ]] || continue
      places+=("$size $f"); found=yes
    done
    [[ $found == yes ]] || continue
    sizes+=("$size")
    dirs+="${dirs:+,}$size/places"
    sections+=$(printf '\n\n[%s/places]\nContext=Places\nSize=%s\nType=Fixed' "$size" "${size%%x*}")
  done
  [[ -n "$dirs" ]] || { rm -rf "$new"; return 1; }
  made=$(printf '%s\n' "$colour" "${places[@]}" | cksum)
  have=()
  if [[ "$(cat "$theme_icon_dir/.places" 2>/dev/null)" == "$made" ]] && cp -R -P "${sizes[@]/#/$theme_icon_dir/}" "$new/" 2>/dev/null; then
    for f in "$new"/*x*/places/*.svg; do [[ -e "$f" ]] && have+=("$f"); done
  fi
  if (( ${#have[@]} != ${#places[@]} )); then
    for size in "${sizes[@]}"; do rm -rf "${new:?}/$size"; mkdir -p "$new/$size/places"; done
    for f in "${places[@]}"; do
      size=${f%% *}; f=${f#* }; base=${f##*/}
      ln -sfn "$f" "$new/$size/places/${base/-$colour/}"
    done
  fi
  printf '%s\n' "$made" > "$new/.places"
  # Takumi's own app icons. Every other app keeps its maker's icon, which the shell sets on Takumi's plate.
  if theme_faces "$new/scalable/apps" "$palette"; then
    theme_face_links "$new/scalable/apps"
    dirs="scalable/apps,$dirs"
    sections=$(printf '\n\n[scalable/apps]\nContext=Applications\nSize=64\nMinSize=16\nMaxSize=256\nType=Scalable%s' "$sections")
  fi
  # The icons inside apps (home, back, search, trash, the star): Takumi's own under the names every GTK app
  # asks for, the same strokes as the shell's (default/app-icons, Hugeicons shapes). They are drawn as
  # strokes in the classes GTK recolours ("foreground-stroke transparent-fill"); a plain stroke is filled in.
  for d in "$theme_lib_dir/../default/app-icons" /usr/share/takumi/app-icons; do
    [[ -d "$d" ]] || continue
    mkdir -p "$new/symbolic"; ln -sfn "$(cd "$d" && pwd)" "$new/symbolic/actions"
    dirs="symbolic/actions,$dirs"
    sections=$(printf '\n\n[symbolic/actions]\nContext=Actions\nSize=16\nMinSize=8\nMaxSize=512\nType=Scalable%s' "$sections")
    break
  done
  printf '[Icon Theme]\nName=Takumi\nComment=Takumi app icons and themed folders (takumi theme apply)\nInherits=%s,Papirus,hicolor\nDirectories=%s%s\n' \
    "$inherit" "$dirs" "$sections" > "$new/index.theme"
  printf '%s\n' "$stamp" > "$new/.takumi"
  rm -rf "$theme_icon_dir.old"
  # The two change places in one step where mv can (GNU coreutils 9.5): between two steps an app reading its icon
  # would find none, and show none until the next theme.
  if [[ -d "$theme_icon_dir" ]] && mv --exchange -T "$new" "$theme_icon_dir" 2>/dev/null; then mv "$new" "$theme_icon_dir.old"
  elif [[ -d "$theme_icon_dir" ]]; then mv "$theme_icon_dir" "$theme_icon_dir.old"; fi
  if [[ -d "$new" ]] && ! mv "$new" "$theme_icon_dir"; then
    [[ ! -d "$theme_icon_dir.old" ]] || mv "$theme_icon_dir.old" "$theme_icon_dir"
    rm -rf "$new"; return 1
  fi
  rm -rf "$theme_icon_dir.old"
  theme_icons_changed=yes   # takumi theme apply tells running apps when anything was drawn anew
  printf '%s\n' "$colour"
}

# The browsers in the theme's colours (takumi theme browsers). Firefox reads a stylesheet from each
# profile's chrome/ folder once it is allowed to (toolkit.legacyUserProfileCustomizations.stylesheets, set
# in the profile's user.js); the stylesheet imports the rendered look/firefox-userChrome.css. Chromium,
# Chrome and Brave take a colour to build their theme from as a policy, a file only root may write.
theme_browsers_flag="$HOME/.config/takumi/browsers"
theme_browsers_state="$HOME/.local/state/takumi/browsers"
theme_etc="${TAKUMI_ETC:-/etc}"
theme_ff_pref='user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true); // Takumi: the theme colours Firefox (takumi theme browsers)'
theme_ff_import='@import "takumi.css"; /* Takumi: the theme'"'"'s colours (takumi theme browsers) */'

# theme_firefox_profiles: every Firefox profile folder this user has, one per line.
theme_firefox_profiles() {
  local root
  for root in "$HOME/.mozilla/firefox" "$HOME/.config/mozilla/firefox" "$HOME/.var/app/org.mozilla.firefox/.mozilla/firefox"; do
    [[ -f "$root/profiles.ini" ]] || continue
    awk -v root="$root" '
      /^\[/ { if (path != "") print (rel == "0" ? path : root "/" path); path = ""; rel = "1"; next }
      /^Path=/ { path = substr($0, 6) }
      /^IsRelative=/ { rel = substr($0, 12) }
      END { if (path != "") print (rel == "0" ? path : root "/" path) }' "$root/profiles.ini"
  done | while IFS= read -r p; do [[ -d "$p" ]] && printf '%s\n' "$p"; done
  return 0
}

# theme_firefox_wire <profile>: the profile wears the theme from its next start. Your own user.js and
# userChrome.css lines are kept; Takumi's are one line each, marked.
theme_firefox_wire() {
  local p=$1 css rest
  [[ -f "$p/user.js" ]] && grep -qF "$theme_ff_pref" "$p/user.js" || printf '%s\n' "$theme_ff_pref" >> "$p/user.js"
  mkdir -p "$p/chrome"
  ln -sfn "$theme_look/firefox-userChrome.css" "$p/chrome/takumi.css"
  css="$p/chrome/userChrome.css"
  if [[ ! -f "$css" ]]; then printf '%s\n' "$theme_ff_import" > "$css"
  elif ! grep -qF "$theme_ff_import" "$css"; then
    rest=$(cat "$css"); printf '%s\n%s\n' "$theme_ff_import" "$rest" > "$css"   # an @import must come first
  fi
}

# theme_firefox_unwire <profile>: Takumi's lines and link go; yours stay.
theme_firefox_unwire() {
  local p=$1 f rest
  rm -f "$p/chrome/takumi.css"
  for f in "$p/chrome/userChrome.css" "$p/user.js"; do
    [[ -f "$f" ]] || continue
    rest=$(grep -vF -e "$theme_ff_import" -e "$theme_ff_pref" "$f" || true)
    if [[ -n "$rest" ]]; then printf '%s\n' "$rest" > "$f"; else rm -f "$f"; fi
  done
}

# theme_chromium_policies: the policy file for each Chromium-family browser installed, one per line.
theme_chromium_policies() {
  command -v chromium >/dev/null && echo "$theme_etc/chromium/policies/managed/takumi-theme.json"
  command -v google-chrome-stable >/dev/null && echo "$theme_etc/opt/chrome/policies/managed/takumi-theme.json"
  { command -v brave >/dev/null || command -v brave-browser >/dev/null; } && echo "$theme_etc/brave/policies/managed/takumi-theme.json"
  return 0
}

# theme_chromium_colour: the colour the policies hold now, or nothing.
theme_chromium_colour() {
  local f
  f=$(theme_chromium_policies | head -n 1)
  [[ -n "$f" && -f "$f" ]] || return 0
  sed -n 's/.*"BrowserThemeColor" *: *"\(#[0-9a-fA-F]\{6\}\)".*/\1/p' "$f" | head -n 1
}

# theme_chromium_flags <dark|light>: Chromium's dark mode follows the theme. The flag lives in
# ~/.config/chromium-flags.conf, which Arch's chromium reads at start; Takumi removes only a flag it added.
theme_chromium_flags() {
  local f="$HOME/.config/chromium-flags.conf" added rest
  added=$(cat "$theme_browsers_state" 2>/dev/null || true)
  if [[ "$1" == dark ]]; then
    [[ -f "$f" ]] && grep -qx -- '--force-dark-mode' "$f" && return 0
    mkdir -p "${f%/*}" "${theme_browsers_state%/*}"; printf '%s\n' '--force-dark-mode' >> "$f"; printf 'flag\n' > "$theme_browsers_state"
  elif [[ "$added" == flag && -f "$f" ]]; then
    rest=$(grep -vx -- '--force-dark-mode' "$f" || true)
    if [[ -n "$rest" ]]; then printf '%s\n' "$rest" > "$f"; else rm -f "$f"; fi
    rm -f "$theme_browsers_state"
  fi
}

# The login account must be able to read these copies even under umask 077.
# Only publish completed files. Drop old overrides when the source is gone.
theme_greeter_copy() {
  local src=$1 dst=$2 tmp
  if [[ ! -f "$src" ]]; then rm -f "$dst"; return; fi
  tmp=$(mktemp "$dst.XXXXXX") || return 1
  if ! cp -fL "$src" "$tmp" || ! chmod 0644 "$tmp" || ! mv -f "$tmp" "$dst"; then
    rm -f "$tmp"; return 1
  fi
}

# theme_sync_greeter <name> [look folder]: keep the login screen's copy of the theme (one palette per phase,
# each phase's sky picture and the current sky) current in /var/lib/takumi/greeter (TAKUMI_GREETER_DIR in tests).
theme_sync_greeter() {
  local name=$1 look=${2:-$theme_look} g=${TAKUMI_GREETER_DIR:-/var/lib/takumi/greeter} theme_dir="" p bg made=()
  [[ -d "$g" && -w "$g" ]] || return 0
  theme_dir=$(theme_find "$name" 2>/dev/null || true)
  # Each phase has a folder of its own, so the four are made side by side.
  for p in dawn day dusk night; do
    {
      mkdir -p "$g/$p" 2>/dev/null || true
      chmod 2775 "$g/$p" 2>/dev/null || true
      if TAKUMI_RENDER_OUT="$g/$p" TAKUMI_RENDER_PALETTE_ONLY=1 takumi theme render "$name" "$p" >/dev/null 2>&1; then
        bg=""
        [[ -n "$theme_dir" ]] && bg=$(theme_sky "$name" "$theme_dir" "$p")
        theme_greeter_copy "$bg" "$g/$p/sky" 2>/dev/null || true
        # The theme's own picture has its horizon where its theme.toml says: the login screen keeps off it.
        if [[ -n "$theme_dir" && "$bg" == "$theme_dir/skies/"* ]]; then : > "$g/$p/own"; else rm -f "$g/$p/own"; fi 2>/dev/null || true
      fi
    } &
    made+=($!)
  done
  wait "${made[@]}" || true
  theme_greeter_copy "$look/sky" "$g/sky" 2>/dev/null || true
  theme_greeter_copy "$HOME/.config/takumi/phase.toml" "$g/phase.toml" 2>/dev/null || true
  greeter_reading
}
