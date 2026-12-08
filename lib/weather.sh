#!/usr/bin/env bash
# The weather, from Open-Meteo (https://open-meteo.com: no account, no key). Sourced by commands/weather/*,
# commands/clock/* and the Palette's time rows, after lib/clock.sh, which knows the city the clock is in.
# Runs on bash 3.2 (the tests use a fake curl on macOS). See docs/time.md.
#
# Two addresses are asked, both over HTTPS: Open-Meteo's place search (a name to where it is on the map, and
# its time zone) and its forecast (where to the weather now and over the next six hours). What comes back is
# kept in ~/.cache/takumi/weather.json for half an hour, so a place is looked up at most twice an hour, and
# only while something wants the weather: Today, the Palette or a command.

weather_config="$HOME/.config/takumi/weather.toml"
weather_cache="$HOME/.cache/takumi/weather.json"
weather_search_url="https://geocoding-api.open-meteo.com/v1/search"
weather_forecast_url="https://api.open-meteo.com/v1/forecast"
weather_fresh=1800    # seconds a forecast is kept before it is asked again
weather_stale=10800   # older than this it is not shown at all

# weather_setting <key>: a value from weather.toml without its quotes, or nothing.
weather_setting() {
  local line
  [[ -f "$weather_config" ]] || return 0
  line=$(grep -m 1 -E "^$1[[:space:]]*=" "$weather_config" 2>/dev/null) || return 0
  line=${line#*=}; line=${line%%#*}
  line=$(printf '%s' "$line" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
  line=${line#\"}; line=${line%\"}
  printf '%s' "$line"
}
# weather_save <show true|false> <place> <units>: weather.toml, written whole.
weather_save() {
  local place
  place=$(printf '%s' "$2" | tr -d '"\\#' | tr '\t' ' ')
  mkdir -p "${weather_config%/*}"
  {
    printf '# The weather in Today, as set from the Core. See docs/time.md.\n\n'
    printf 'show = %s   # true: Today shows the weather, asking Open-Meteo at most every 30 minutes\n' "$1"
    printf 'place = "%s"   # a place; empty: the city the clock is set to\n' "$place"
    printf 'units = "%s"   # celsius or fahrenheit; empty: as your language measures\n' "$3"
  } > "$weather_config.tmp"
  mv "$weather_config.tmp" "$weather_config"
}
weather_shown() { [[ "$(weather_setting show)" == true ]]; }
# weather_units: celsius, or fahrenheit where the language says so (the United States and a few others).
weather_units() {
  local u l
  u=$(weather_setting units)
  case "$u" in celsius|fahrenheit) echo "$u"; return 0 ;; esac
  l=${LC_ALL:-${LC_MEASUREMENT:-${LANG:-}}}; l=${l%%.*}
  case "$l" in *_US|*_BS|*_BZ|*_KY|*_PW|*_LR) echo fahrenheit ;; *) echo celsius ;; esac
}

# weather_get <url>: the answer, over HTTPS only, in ten seconds or not at all.
weather_get() { curl -fsS --max-time 10 --proto '=https' "$1" 2>/dev/null; }
weather_uri() { jq -rn --arg s "$1" '$s | @uri'; }

# weather_find <place> [zone]: "name<TAB>country<TAB>latitude<TAB>longitude<TAB>time zone" for a place's
# name, from Open-Meteo's search. "Paris, Texas" prefers the one whose country or region starts so; given a
# time zone, the one in it (the clock's city "Paris" is the one in Europe/Paris). False when none is found.
weather_find() {
  local name=$1 hint="" zone=${2:-} json
  if [[ "$name" == *,* ]]; then hint=$(clock_fold "${name#*,}"); name=${name%%,*}; fi
  name=$(printf '%s' "$name" | sed 's/^ *//; s/ *$//')
  [[ -n "$name" ]] || return 1
  json=$(weather_get "$weather_search_url?name=$(weather_uri "$name")&count=10&language=en&format=json") || return 1
  HINT=$hint ZONE=$zone jq -re '
    [.results // [] | .[] | select(.latitude != null and .longitude != null)] as $all
    | ([$all[] | select(env.ZONE != "" and .timezone == env.ZONE)]
       + [$all[] | select(env.HINT != "" and ([.country, .admin1, .country_code] | map(. // "" | ascii_downcase) | any(startswith(env.HINT))))]
       + $all) | first | select(. != null)
    | [.name, (.country // ""), (.latitude | tostring), (.longitude | tostring), (.timezone // "")] | @tsv' <<< "$json" 2>/dev/null
}

# weather_words <code>: what the sky is doing, from the forecast's WMO weather code.
weather_words() {
  case "$1" in
    0) echo clear ;; 1) echo "mostly clear" ;; 2) echo "partly cloudy" ;; 3) echo cloudy ;;
    45) echo fog ;; 48) echo "freezing fog" ;;
    51) echo "light drizzle" ;; 53) echo drizzle ;; 55) echo "heavy drizzle" ;; 56) echo "light freezing drizzle" ;; 57) echo "freezing drizzle" ;;
    61) echo "light rain" ;; 63) echo rain ;; 65) echo "heavy rain" ;; 66) echo "light freezing rain" ;; 67) echo "freezing rain" ;;
    71) echo "light snow" ;; 73) echo snow ;; 75) echo "heavy snow" ;; 77) echo "snow grains" ;;
    80) echo "light showers" ;; 81) echo showers ;; 82) echo "heavy showers" ;; 85) echo "snow showers" ;; 86) echo "heavy snow showers" ;;
    95) echo thunderstorm ;; 96) echo "thunderstorm with hail" ;; 99) echo "thunderstorm with heavy hail" ;;
    *) echo "" ;;
  esac
}

# weather_asked [place]: what a forecast is kept under: the place and units, or the clock's zone and units
# when no place is named, so moving the clock or choosing another place asks again.
weather_asked() {
  local p=${1:-}
  [[ -n "$p" ]] || p=$(weather_setting place)
  if [[ -n "$p" ]]; then echo "place:$(clock_fold "$p")|$(weather_units)"; else echo "zone:$(clock_zone)|$(weather_units)"; fi
}

# weather_cached [place] [seconds]: the kept forecast when it is for that place and younger than that.
weather_cached() {
  local asked max=${2:-$weather_fresh}
  [[ -s "$weather_cache" ]] || return 1
  asked=$(weather_asked "${1:-}")
  A=$asked jq -ce --argjson now "$(clock_now)" --argjson max "$max" 'select(.asked == env.A and ($now - (.fetched // 0)) < $max)' "$weather_cache" 2>/dev/null
}

# weather_fetch [place] [keep]: ask Open-Meteo and print the answer as one JSON object: {asked, place, country,
# lat, lon, units, fetched, temp, code, words, later, line}. keep=yes (the default) keeps it as Today's; a
# one-off look at another place passes no. A place found before is not searched again. False when the
# internet or Open-Meteo does not answer.
weather_fetch() {
  local want=${1:-} keep=${2:-yes} asked units zone="" name="" country="" lat="" lon="" found json words out
  asked=$(weather_asked "$want"); units=$(weather_units)
  [[ -n "$want" ]] || want=$(weather_setting place)
  if [[ -s "$weather_cache" ]] && out=$(A=$asked jq -re 'select(.asked == env.A) | [.place, .country, (.lat | tostring), (.lon | tostring)] | @tsv' "$weather_cache" 2>/dev/null); then
    IFS=$'\t' read -r name country lat lon <<< "$out"
  else
    if [[ -z "$want" ]]; then zone=$(clock_zone); want=$(clock_city "$zone"); fi
    found=$(weather_find "$want" "$zone") || return 1
    IFS=$'\t' read -r name country lat lon _ <<< "$found"
  fi
  [[ -n "$lat" && -n "$lon" ]] || return 1
  json=$(weather_get "$weather_forecast_url?latitude=$lat&longitude=$lon&current=temperature_2m,weather_code,is_day&hourly=temperature_2m,precipitation_probability&forecast_hours=7&timezone=auto$([[ $units == fahrenheit ]] && printf '&temperature_unit=fahrenheit')") || return 1
  words=$(weather_words "$(jq -r '.current.weather_code // empty' <<< "$json" 2>/dev/null)")
  # Later: rain on the way when it is dry now (60% or more within six hours), else the warmest or coolest of
  # the next six hours when it is 2 or 3 degrees away from now.
  out=$(A=$asked P=$name C=$country U=$units W=$words jq -c --argjson now "$(clock_now)" --argjson lat "$lat" --argjson lon "$lon" '
    (.current.temperature_2m // null) as $t | select($t != null)
    | (.current.weather_code // -1) as $code | ($t | round) as $temp
    | ((.hourly.temperature_2m // [])[1:7] | map(select(. != null))) as $temps
    | ((.hourly.precipitation_probability // [])[1:7] | map(. // 0)) as $rain
    | ([51,53,55,56,57,61,63,65,66,67,71,73,75,77,80,81,82,85,86,95,96,99] | index($code)) as $wet
    | (if $wet == null and (($rain | max) // 0) >= 60 then (if (($temps | min) // 5) <= 0 then "snow later" else "rain later" end)
       elif ($temps | length) > 0 and (($temps | max | round) - $temp) >= 2 then "\($temps | max | round)° later"
       elif ($temps | length) > 0 and ($temp - ($temps | min | round)) >= 3 then "\($temps | min | round)° later"
       else "" end) as $later
    | {asked: env.A, place: env.P, country: env.C, lat: $lat, lon: $lon, units: env.U, fetched: $now,
       temp: $temp, code: $code, day: ((.current.is_day // 1) == 1), words: env.W, later: $later,
       line: ([env.P + " " + ($temp | tostring) + "°", env.W, $later] | map(select(. != "")) | join(" · "))}' <<< "$json" 2>/dev/null) || return 1
  [[ -n "$out" ]] || return 1
  if [[ $keep == yes ]]; then
    mkdir -p "${weather_cache%/*}"
    printf '%s\n' "$out" > "$weather_cache.$$" && mv "$weather_cache.$$" "$weather_cache"
  fi
  printf '%s\n' "$out"
}

# weather_glyph <json>: the row's icon: a drop when it is wet, the moon at night, else the sun.
weather_glyph() {
  jq -r 'if ([51,53,55,56,57,61,63,65,66,67,80,81,82,95,96,99] | index(.code)) != null then "drop" elif .day == false then "moon" else "sun" end' <<< "$1" 2>/dev/null || echo sun
}

# ---- The days ahead, for Clock's Weather page

weather_days_dir="$HOME/.cache/takumi/forecast"   # one kept answer a place, each for half an hour

# weather_code_words: every WMO code weather_words knows, as one JSON object, so jq can name a whole week.
weather_code_words() {
  local c
  for c in 0 1 2 3 45 48 51 53 55 56 57 61 63 65 66 67 71 73 75 77 80 81 82 85 86 95 96 99; do
    printf '%s\t%s\n' "$c" "$(weather_words "$c")"
  done | jq -Rn '[inputs | split("\t") | {key: .[0], value: .[1]}] | from_entries'
}

# weather_days [place]: now, the next 24 hours and the next 10 days for a place (Today's place when none is
# named), as one JSON object (the fields are listed where it is built, below). Every sentence in it is worked out
# here from the numbers, so whoever shows it only lays it out. One question to Open-Meteo, kept half an hour a
# place. False when it does not answer or knows no such place.
weather_days() {
  local want=${1:-} units zone="" found name country lat lon json kept key imperial=""
  units=$(weather_units)
  [[ -n "$want" ]] || want=$(weather_setting place)
  if [[ -z "$want" ]]; then zone=$(clock_zone); want=$(clock_city "$zone"); fi
  key=$(clock_fold "$want" | tr -c 'a-z0-9\n' '-')
  kept="$weather_days_dir/$key.$units.json"
  if [[ -s "$kept" ]] && jq -ce --argjson now "$(clock_now)" --argjson max "$weather_fresh" 'select(.version == 2 and ($now - (.fetched // 0)) < $max)' "$kept" 2>/dev/null; then return 0; fi
  if [[ -s "$kept" ]] && found=$(jq -re '[.place, .country, (.lat | tostring), (.lon | tostring)] | @tsv' "$kept" 2>/dev/null); then :
  else
    found=$(weather_find "$want" "$zone") || return 1
  fi
  IFS=$'\t' read -r name country lat lon _ <<< "$found"
  [[ -n "$lat" && -n "$lon" ]] || return 1
  [[ $units == fahrenheit ]] && imperial='&temperature_unit=fahrenheit&wind_speed_unit=mph&precipitation_unit=inch'
  json=$(weather_get "$weather_forecast_url?latitude=$lat&longitude=$lon&current=temperature_2m,apparent_temperature,weather_code,is_day,wind_speed_10m,wind_direction_10m,wind_gusts_10m,relative_humidity_2m,pressure_msl,cloud_cover&hourly=temperature_2m,precipitation_probability,precipitation,weather_code,is_day,uv_index,visibility,dew_point_2m,pressure_msl&forecast_hours=24&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,precipitation_sum,uv_index_max,wind_gusts_10m_max,sunrise,sunset&forecast_days=10&timezone=auto$imperial") || return 1
  # What is built:
  #   place, country, lat, lon, units, fetched, version
  #   unit: {wind, rain, far}                   km/h mm km, or mph in mi
  #   now: {temp, feels, feels_why, words, glyph, high, low, cloud}
  #   summary                                   one or two sentences: what changes in the next day, and when
  #   wind: {speed, gusts, from (degrees), compass, words}
  #   sun: {rise, set ("07:41"), rise_min, set_min, now_min (minutes into the place's day), light ("9 h 33 min")}
  #   uv: {now, max, words}     rain: {today, tomorrow, chance}      air: {humidity, dew, words}
  #   far: {reach, words}       pressure: {now, trend (rising|falling|steady), words}
  #   moon: {phase (0 new, 0.5 full), lit (0 to 1), words}
  #   hours: [{hour, temp, rain (chance), wet (amount), glyph, day}]     24 of them, the place's own time
  #   days: [{date, weekday (0 Sunday), high, low, words, rain, wet, uv, gusts, glyph}]
  json=$(P=$name C=$country U=$units F=$(clock_format) jq -c --argjson now "$(clock_now)" --argjson lat "$lat" --argjson lon "$lon" --argjson words "$(weather_code_words)" '
    def wet($c): ([51,53,55,56,57,61,63,65,66,67,80,81,82,95,96,99] | index($c)) != null;
    def snowy($c): ([71,73,75,77,85,86] | index($c)) != null;
    def glyph($c; $day):
      if $c >= 95 then "storm" elif wet($c) then "rain" elif snowy($c) then "snow" elif $c == 45 or $c == 48 then "fog"
      elif $c == 3 then "cloud" elif $c == 2 then (if $day then "cloudsun" else "cloud" end)
      elif $day then "sun" else "moon" end;
    def minutes: (.[11:13] | tonumber) * 60 + (.[14:16] | tonumber);
    def weekday: (strptime("%Y-%m-%d") | mktime | strftime("%w") | tonumber);
    def hour($h): if env.F == "12h" then "\((($h + 11) % 12) + 1) \(if $h < 12 then "am" else "pm" end)" else "\(if $h < 10 then "0" else "" end)\($h):00" end;
    def r1: (. * 10 | round) / 10;
    def cap: (.[0:1] | ascii_upcase) + .[1:];
    (env.U == "fahrenheit") as $imp
    | select(.current.temperature_2m != null)
    | (.current.weather_code // -1) as $code | ((.current.is_day // 1) == 1) as $day
    | (.current.temperature_2m | round) as $temp | ((.current.apparent_temperature // .current.temperature_2m) | round) as $feels
    | ((.current.wind_speed_10m // 0) | round) as $wind | ((.current.wind_gusts_10m // 0) | round) as $gusts
    | ((.current.relative_humidity_2m // 0) | round) as $humid
    | [range(0; (.hourly.time // []) | length) as $i | select(.hourly.temperature_2m[$i] != null)
       | {hour: (.hourly.time[$i][11:13] | tonumber), temp: (.hourly.temperature_2m[$i] | round), rain: ((.hourly.precipitation_probability // [])[$i] // 0),
          wet: (((.hourly.precipitation // [])[$i] // 0) | r1), code: ((.hourly.weather_code // [])[$i] // -1), day: (((.hourly.is_day // [])[$i] // 1) == 1)}] as $hours
    | ($words[$code | tostring] // "") as $sky
    # What changes: rain stopping or starting, else the sky opening or closing, else nothing to say but the sky.
    | (first($hours[1:][] | select((wet(.code) or snowy(.code)) | not)) // null) as $dry
    | (first($hours[1:][] | select(wet(.code) or snowy(.code) or .rain >= 60)) // null) as $rainy
    | (first($hours[1:][] | select(.code <= 1)) // null) as $clear
    | (first($hours[1:][] | select(.code == 3 or .code == 45 or .code == 48)) // null) as $grey
    | (if wet($code) or snowy($code) then (if $dry then "\($sky | cap) until about \(hour($dry.hour))." else "\($sky | cap) through the next day." end)
       elif $rainy then "\(if snowy($rainy.code) then "Snow" else "Rain" end) likely from about \(hour($rainy.hour))."
       elif $code >= 2 and $clear then "Clearing at about \(hour($clear.hour))."
       elif $code <= 1 and $grey then "Clouding over at about \(hour($grey.hour))."
       else "\($sky | cap), and staying so through the next day." end) as $change
    | (([$hours[].temp] | max) - ([$hours[].temp] | min)) as $swing
    | ((.daily.wind_gusts_10m_max // [])[0] // $gusts | round) as $gustmax
    | (if $gustmax >= (if $imp then 25 else 40 end) then " Gusts up to \($gustmax) \(if $imp then "mph" else "km/h" end)." else "" end) as $blow
    | ((.current.wind_direction_10m // 0) | round) as $from
    | (["N","NNE","NE","ENE","E","ESE","SE","SSE","S","SSW","SW","WSW","W","WNW","NW","NNW"][(($from / 22.5) | round) % 16]) as $compass
    | (if $imp then [1, 8, 19, 31, 47] else [2, 12, 30, 50, 75] end) as $beaufort
    | (if $wind < $beaufort[0] then "calm" elif $wind < $beaufort[1] then "light air" elif $wind < $beaufort[2] then "a breeze"
       elif $wind < $beaufort[3] then "fresh wind" elif $wind < $beaufort[4] then "strong wind" else "a gale" end) as $windwords
    | ((.daily.sunrise // [])[0] // "") as $rise | ((.daily.sunset // [])[0] // "") as $set
    | (if $rise != "" and $set != "" then ($set | minutes) - ($rise | minutes) else 0 end) as $light
    | ((.hourly.uv_index // [])[0] // 0 | round) as $uv | ((.daily.uv_index_max // [])[0] // 0 | round) as $uvmax
    | def uvword($u): if $u <= 2 then "low" elif $u <= 5 then "moderate" elif $u <= 7 then "high" elif $u <= 10 then "very high" else "extreme" end;
      ((.hourly.dew_point_2m // [])[0] // 0 | round) as $dew
    | (((.hourly.visibility // [])[0] // 0) / (if $imp then 1609.34 else 1000 end)) as $reach
    | ((.current.pressure_msl // (.hourly.pressure_msl // [])[0] // 0) | round) as $press
    | (((.hourly.pressure_msl // [])[3] // $press) - ((.hourly.pressure_msl // [])[0] // $press)) as $drift
    | (if $drift >= 1 then "rising" elif $drift <= -1 then "falling" else "steady" end) as $trend
    | ((($now - 947182440) / 2551442.8) | . - floor) as $moon
    | {version: 2, place: env.P, country: env.C, lat: $lat, lon: $lon, units: env.U, fetched: $now,
       unit: (if $imp then {wind: "mph", rain: "in", far: "mi"} else {wind: "km/h", rain: "mm", far: "km"} end),
       now: {temp: $temp, feels: $feels,
             feels_why: (if $temp - $feels >= 2 and $wind >= $beaufort[1] then "The wind makes it feel cooler" elif $temp - $feels >= 2 then "It feels cooler than it is"
                         elif $feels - $temp >= 2 and $humid >= 60 then "The damp air makes it feel warmer" elif $feels - $temp >= 2 then "It feels warmer than it is" else "Much as the thermometer says" end),
             words: $sky, glyph: glyph($code; $day), high: ((.daily.temperature_2m_max // [])[0] // $temp | round), low: ((.daily.temperature_2m_min // [])[0] // $temp | round),
             cloud: ((.current.cloud_cover // 0) | round)},
       summary: ($change + $blow),
       wind: {speed: $wind, gusts: $gusts, from: $from, compass: $compass, words: $windwords},
       sun: {rise: $rise[11:16], set: $set[11:16], rise_min: (if $rise != "" then ($rise | minutes) else 0 end), set_min: (if $set != "" then ($set | minutes) else 0 end),
             now_min: ((.current.time // "") | if . != "" then minutes else 0 end), light: "\(($light / 60) | floor) h \($light % 60) min"},
       uv: {now: $uv, max: $uvmax, words: uvword($uv), top: uvword($uvmax)},
       rain: {today: ((.daily.precipitation_sum // [])[0] // 0 | r1), tomorrow: ((.daily.precipitation_sum // [])[1] // 0 | r1), chance: ((.daily.precipitation_probability_max // [])[0] // 0)},
       air: {humidity: $humid, dew: $dew, words: (if $dew >= 21 then "muggy" elif $dew >= 16 then "humid" elif $dew >= 10 then "comfortable" elif $humid >= 75 then "cool and damp" else "dry" end)},
       far: {reach: (if $reach >= 10 then ($reach | round) else ($reach | r1) end),
             words: (if $reach >= (if $imp then 12 else 20 end) then "clear to the horizon" elif $reach >= (if $imp then 3 else 5 end) then "good" elif $reach >= (if $imp then 0.6 else 1 end) then "hazy" else "fog" end)},
       pressure: {now: $press, trend: $trend, words: (if $trend == "rising" then "rising: settling weather" elif $trend == "falling" then "falling: a change is coming" else "steady" end)},
       moon: {phase: (($moon * 1000 | round) / 1000), lit: (((1 - (($moon * 6.283185307) | cos)) / 2 * 100 | round) / 100),
              words: (["new moon","waxing crescent","first quarter","waxing gibbous","full moon","waning gibbous","last quarter","waning crescent"][(($moon * 8) | round) % 8])},
       hours: [$hours[] | {hour, temp, rain, wet, glyph: glyph(.code; .day), day}],
       days: [range(0; (.daily.time // []) | length) as $i | select(.daily.temperature_2m_max[$i] != null)
              | {date: .daily.time[$i], weekday: (.daily.time[$i] | weekday), high: (.daily.temperature_2m_max[$i] | round), low: (.daily.temperature_2m_min[$i] | round),
                 words: ($words[(.daily.weather_code[$i] // -1) | tostring] // ""), rain: ((.daily.precipitation_probability_max // [])[$i] // 0),
                 wet: ((.daily.precipitation_sum // [])[$i] // 0 | r1), uv: ((.daily.uv_index_max // [])[$i] // 0 | round),
                 gusts: ((.daily.wind_gusts_10m_max // [])[$i] // 0 | round), glyph: glyph(.daily.weather_code[$i] // -1; true)}]}' <<< "$json" 2>/dev/null) || return 1
  [[ -n "$json" ]] || return 1
  mkdir -p "$weather_days_dir"
  printf '%s\n' "$json" > "$kept.$$" && mv "$kept.$$" "$kept"
  printf '%s\n' "$json"
}
