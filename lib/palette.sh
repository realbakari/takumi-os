#!/usr/bin/env bash
# What every Palette provider shares (commands/palette/*). Sourced, not run; bash 3.2.

# Rows on stdin, the query in $1: keeps a row when every word of the query, hyphens ignored, is in its
# title, subtitle or keywords. "wifi off" finds "Turn Wi-Fi off". An empty query keeps every row.
palette_filter() {
  if [[ -z "${1:-}" ]]; then cat; return; fi
  # When no row holds them all, the small words that only say how it is asked for go ("make text bigger"): the same
  # list as shell/Look/Rank.js's, which test/logic compares.
  jq -c -n --arg q "$1" '
    ("a an the my this that to i we me please how do can could you want need would like make set turn open change go put get show give let up down" | split(" ")) as $small
    | ($q | ascii_downcase | gsub("-"; "") | split(" ") | map(select(length > 0))) as $words
    | ($words | map(select(IN($small[]) | not))) as $less
    | def held($ws): select((.title + " " + (.subtitle // "") + " " + (.keywords // "")) | ascii_downcase | gsub("-"; "") as $t
             | all($ws[]; . as $w | $t | contains($w)));
    [inputs] | (map(held($words))) as $all
    | if ($all | length) > 0 or ($less | length) == 0 then $all[] else .[] | held($less) end'
}

# palette_short <query>: true for a query too short to search settings by (under three letters), so a
# provider can stay quiet while someone types an app's first letters.
palette_short() { local q; q=$(printf '%s' "${1:-}" | tr -d '[:space:]'); (( ${#q} < 3 )); }
