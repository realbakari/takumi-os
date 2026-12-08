#!/usr/bin/env bash
# Models on this computer, for the assistant (docs/intent.md, "A model on this computer"): which of the models
# in default/intent/models.tsv fit this computer's memory and graphics card, getting one, and the runtime that
# serves it, Ollama (https://ollama.com, its API: https://github.com/ollama/ollama/blob/main/docs/api.md), run
# as a user service of Takumi's own (takumi-models.service) on the loopback, with its models in your home.
# Sourced by commands/model/* and lib/intent.sh. jq does every piece of JSON.

models_url=${TAKUMI_MODELS_URL:-http://127.0.0.1:11439}   # takumi-models.service listens here, and nowhere else
models_dir="${XDG_DATA_HOME:-$HOME/.local/share}/takumi/models"
models_meminfo=${TAKUMI_MEMINFO:-/proc/meminfo}
models_drm=${TAKUMI_DRM:-/sys/class/drm}
models_share=0.6    # of the memory, the most a model may hold when it runs without a graphics card
models_quick=10     # billions of active parameters: at or under this, a model is quick enough without a card

models_table() {
  local f
  for f in "${TAKUMI_MODELS_TABLE:-}" "$(dirname "${BASH_SOURCE[0]}")/../default/intent/models.tsv" /usr/share/takumi/default/intent/models.tsv; do
    [[ -n "$f" && -f "$f" ]] && { printf '%s' "$f"; return 0; }
  done
  return 1
}

# This computer, as JSON: {memory_gb, card: "nvidia"|"amd"|"", card_gb}. A card counts when it has 4 GB of its
# own; less is a card that shares the memory, and a model there runs as it would without one.
models_computer() {
  local kb mem card="" vram=0 f v best=0
  kb=$(awk '$1 == "MemTotal:" { print $2; exit }' "$models_meminfo" 2>/dev/null || true)
  [[ "$kb" =~ ^[0-9]+$ ]] || kb=0
  mem=$(( kb / 1024 ))   # MiB
  if command -v nvidia-smi >/dev/null 2>&1; then
    v=$(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits 2>/dev/null | head -n 1 | tr -dc '0-9' || true)
    [[ -n "$v" ]] && (( v >= 4096 )) && { card=nvidia; vram=$v; }
  fi
  if [[ -z "$card" ]]; then
    for f in "$models_drm"/card*/device/mem_info_vram_total; do
      [[ -f "$f" ]] || continue
      [[ "$(cat "${f%/*}/vendor" 2>/dev/null)" == 0x1002 ]] || continue
      v=$(( $(cat "$f" 2>/dev/null || echo 0) / 1048576 ))
      (( v > best )) && best=$v
    done
    (( best >= 4096 )) && { card=amd; vram=$best; }
  fi
  jq -cn --argjson m "$mem" --arg c "$card" --argjson v "$vram" \
    '{memory_gb: ($m / 1024 * 10 | round / 10), card: $c, card_gb: ($v / 1024 * 10 | round / 10)}'
}

# The runtime Arch builds for this computer's card: CUDA for NVIDIA, Vulkan for AMD, else the plain one.
models_package() {
  case "$(models_computer | jq -r .card)" in nvidia) echo ollama-cuda ;; amd) echo ollama-vulkan ;; *) echo ollama ;; esac
}

models_has_runtime() { [[ -n "${TAKUMI_MODELS_URL:-}" ]] || command -v ollama >/dev/null 2>&1; }

# Installed: what the runtime has kept in models_dir. Read from its files, so the list needs no server.
models_installed() {
  local d="$models_dir/manifests/registry.ollama.ai/library" f
  if [[ -n "${TAKUMI_MODELS_URL:-}" ]]; then
    curl -fsS --max-time 5 "$models_url/api/tags" 2>/dev/null | jq -r '.models[]?.name' 2>/dev/null || true
    return 0
  fi
  [[ -d "$d" ]] || return 0
  for f in "$d"/*/*; do [[ -f "$f" ]] && printf '%s:%s\n' "$(basename "$(dirname "$f")")" "$(basename "$f")"; done
}

# Every model in the table, as one JSON array, each with where it would run and how:
#   fits: "card" (on the graphics card), "memory" (in the memory, without the card), "no" (too big here)
#   quick: true when it answers at a comfortable pace where it fits
#   installed, best (the one Takumi suggests), using (the assistant's model now)
models_list() {
  local table using
  table=$(models_table) || { echo '[]'; return 0; }
  using=""
  [[ "$(intent_get engine 2>/dev/null)" == local ]] && using=$(intent_get model 2>/dev/null)
  jq -Rsc --argjson pc "$(models_computer)" --arg have "$(models_installed)" --arg using "$using" \
    --argjson share "$models_share" --argjson quick "$models_quick" '
    ($have | split("\n") | map(select(. != ""))) as $have
    | split("\n") | map(select(length > 0 and (startswith("#") | not)) | split("\t") | select(length >= 7)
        | {name: .[0], title: .[1], download_gb: (.[2] | tonumber), memory_gb: (.[3] | tonumber),
           active_b: (.[4] | tonumber), context_k: (.[5] | tonumber), words: .[6]})
    | map(. + {fits: (if $pc.card != "" and .memory_gb <= $pc.card_gb then "card"
                      elif .memory_gb <= $pc.memory_gb * $share then "memory" else "no" end)})
    | map(. + {quick: (.fits == "card" or (.fits == "memory" and .active_b <= $quick)),
               installed: (.name as $n | $have | index($n) != null), using: (.name == $using)})
    # The suggestion: the largest that fits the card; else the largest that is quick in the memory; else the
    # smallest that fits at all.
    | ((map(select(.fits == "card")) | max_by(.memory_gb) | .name?)
       // (map(select(.fits == "memory" and .quick)) | max_by(.memory_gb) | .name?)
       // (map(select(.fits != "no")) | min_by(.memory_gb) | .name?)) as $best
    | map(. + {best: (.name == $best)})' < "$table"
}

models_best() { models_list | jq -r 'map(select(.best)) | first | .name // empty'; }
models_known() { models_list | jq -e --arg n "$1" 'any(.name == $n)' >/dev/null; }   # <name>: in the table
models_one() { models_list | jq -c --arg n "$1" 'map(select(.name == $n)) | first // empty'; }

# --- The runtime: takumi-models.service, started when it is wanted; it lets a model go after five idle minutes ---

models_up() { curl -fsS --max-time 2 "$models_url/api/version" >/dev/null 2>&1; }

models_start() {  # true once the runtime answers; started first when it is not running
  models_up && return 0
  [[ -z "${TAKUMI_MODELS_URL:-}" ]] || return 1
  systemctl --user start takumi-models.service >/dev/null 2>&1 || return 1
  local i
  for i in $(seq 40); do models_up && return 0; sleep 0.25; done
  return 1
}

# models_pull <name>: downloads it. Each line of progress is printed as "<done MB> <of MB>"; the last line is
# "ok", or "error <words>" (status 1).
models_pull() {
  jq -cn --arg m "$1" '{model: $m, stream: true}' |
    curl -sS -N --max-time 86400 -X POST --data-binary @- -H 'content-type: application/json' "$models_url/api/pull" 2>/dev/null |
    jq -r --unbuffered '
      if .error then "error " + (.error | tostring)
      elif .status == "success" then "ok"
      elif (.total // 0) > 0 then "\((.completed // 0) / 1048576 | floor) \(.total / 1048576 | floor)"
      else empty end' 2>/dev/null |
    while IFS= read -r line; do
      printf '%s\n' "$line"
      case "$line" in ok) exit 0 ;; error*) exit 1 ;; esac
    done
}

models_remove() {  # <name>: deletes it from this computer; 1 when it was not there
  local code
  code=$(jq -cn --arg m "$1" '{model: $m}' |
    curl -sS --max-time 30 -o /dev/null -w '%{http_code}' -X DELETE --data-binary @- -H 'content-type: application/json' "$models_url/api/delete" 2>/dev/null || true)
  [[ "$code" == 200 ]]
}

# What is loaded now, as JSON: [{name, gb, on_card_gb}]. Nothing when the runtime is not running.
models_loaded() {
  curl -fsS --max-time 2 "$models_url/api/ps" 2>/dev/null |
    jq -c '[.models[]? | {name, gb: ((.size // 0) / 1073741824 * 10 | round / 10), on_card_gb: ((.size_vram // 0) / 1073741824 * 10 | round / 10)}]' 2>/dev/null || echo '[]'
}
