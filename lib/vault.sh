# shellcheck shell=bash
# Vault: logins and sign-in codes (the six digits a second step asks for). What is not secret (a login's name,
# who you are there, its address, a note; a code's site and account) is one JSON file only you read. Every
# password and every code's seed is in the login keyring through secret-tool (libsecret), as the backup key
# and the assistant's keys are; with no keyring, in files only you read. A secret never reaches a command's
# arguments, where any program could read it: it goes in and out on standard input and output. jq does the
# JSON; python3 does the one sum bash cannot keep private (HMAC, for the codes). See docs/vault.md.
# Overrides, for the tests: TAKUMI_NOW (the moment, in seconds).
# shellcheck disable=SC2034  # read by the commands that source this
vault_dir="$HOME/.config/takumi/vault"     # yours, with your other settings; never inside Takumi's own files
vault_index="$vault_dir/vault.json"        # {"logins": [{id, name, username, url, notes, code}], "codes": [{id, issuer, account}]}
vault_files="$vault_dir/secrets"           # without a keyring: <id>.password, <id>.seed
vault_old="$HOME/.local/share/takumi/vault.json"   # where the first Vault wrote, inside Takumi's checkout, which an update replaces
vault_clear_after=30                       # seconds a copied secret stays on the clipboard

vault_now() { printf '%s' "${TAKUMI_NOW:-$(date +%s)}"; }
vault_id() { od -An -N4 -tx1 /dev/urandom | tr -d ' \n'; }
vault_id_ok() { [[ "$1" =~ ^[0-9a-f-]{8,36}$ ]]; }

# ---- The secrets: <id> <password|seed>

vault_secret_store() {  # the secret on stdin; prints where it went, keyring or file
  local s f="$vault_files/$1.$2"
  IFS= read -r s || [[ -n "$s" ]] || return 1
  if command -v secret-tool >/dev/null && printf '%s' "$s" | secret-tool store --label="Takumi Vault ($2)" service takumi-vault id "$1" kind "$2" 2>/dev/null; then
    rm -f "$f"; echo keyring; return 0
  fi
  ( umask 077; mkdir -p "$vault_files" && printf '%s\n' "$s" > "$f.new" && mv "$f.new" "$f" ) || return 1
  echo file
}
vault_secret() {  # prints it; fails when there is none
  local s="" f="$vault_files/$1.$2"
  if command -v secret-tool >/dev/null; then s=$(secret-tool lookup service takumi-vault id "$1" kind "$2" 2>/dev/null || true); fi
  if [[ -z "$s" && -r "$f" ]]; then s=$(cat "$f"); fi
  [[ -n "$s" ]] || return 1
  printf '%s' "$s"
}
vault_secret_forget() {
  command -v secret-tool >/dev/null && secret-tool clear service takumi-vault id "$1" kind "$2" >/dev/null 2>&1 || true
  rm -f "$vault_files/$1.$2"
}
# Where the secrets are: files when any is in one (no keyring took it), else the keyring.
vault_store_kind() {
  if command -v secret-tool >/dev/null && [[ -z "$(ls -A "$vault_files" 2>/dev/null)" ]]; then echo keyring; else echo file; fi
}

# ---- The list

# vault_read: the list as JSON. A file that is there and does not read as the list fails (status 1) and is
# never written over: it may be all someone has of their logins.
vault_read() {
  [[ -e "$vault_index" ]] || { echo '{"logins":[],"codes":[]}'; return 0; }
  jq -ce 'select(type == "object") | {logins: (.logins // []), codes: (.codes // [])}' "$vault_index" 2>/dev/null
}
vault_write() {  # the list on stdin: written beside the file and moved into place, only you reading it
  local new
  new=$(jq -e 'select(type == "object" and (.logins | type) == "array" and (.codes | type) == "array")') || return 1
  ( umask 077; mkdir -p "$vault_dir" && printf '%s\n' "$new" > "$vault_index.new" && mv "$vault_index.new" "$vault_index" )
}

# vault_migrate: the first Vault kept everything, passwords and seeds too, in one file inside Takumi's own
# checkout ({"totp": [{secret}], "logins": [{password, totpSecret}]}). Each secret is stored where secrets go,
# the list is written in its place without them, and only then is the old file removed; if a secret cannot be
# stored, nothing is removed. Quiet when there is nothing to move.
vault_migrate() {
  local from="" id kind value
  local old='type == "object" and (has("totp") or any(.logins[]?; has("password") or has("totpSecret")))'
  if [[ -e "$vault_old" && ! -e "$vault_index" ]]; then from=$vault_old
  elif [[ -e "$vault_index" ]] && jq -e "$old" "$vault_index" >/dev/null 2>&1; then from=$vault_index; fi
  [[ -n "$from" ]] || return 0
  jq -e 'type == "object"' "$from" >/dev/null 2>&1 || return 1
  while IFS=$'\t' read -r id kind value; do
    [[ -n "$id" && -n "$value" ]] || continue
    value=$(printf '%s' "$value" | base64 -d) || return 1     # as base64, so a backslash or a tab survives
    printf '%s' "$value" | vault_secret_store "$id" "$kind" >/dev/null || return 1
  done < <(jq -r '(.logins[]? | [.id, "password", (.password // "")], [.id, "seed", (.totpSecret // "")]),
                  (.totp[]? | [.id, "seed", (.secret // "")]) | select(.[0] != null and .[2] != "") | .[2] |= @base64 | @tsv' "$from")
  jq -c '{logins: [.logins[]? | {id, name: (.name // ""), username: (.username // ""), url: (.url // ""), notes: (.notes // ""),
                                 code: ((.totpSecret // "") != "" or (.code // false)),
                                 period: (.period // 30), digits: (.digits // 6), algorithm: (.algorithm // "SHA1")}],
          codes: ((.codes // []) + [.totp[]? | {id, issuer: (.issuer // ""), account: (.account // ""),
                                               period: (.period // 30), digits: 6, algorithm: "SHA1"}])}' "$from" | vault_write || return 1
  [[ "$from" == "$vault_index" ]] || rm -f "$from"
}

# ---- Sign-in codes (TOTP, RFC 6238 over RFC 4226's HOTP)

# vault_seed_clean: a seed as people paste it (spaces, dashes, lower case) to plain Base32 on stdout; fails
# when under 16 characters are left, the shortest a site gives (80 bits).
vault_seed_clean() {
  local s
  IFS= read -r s || [[ -n "$s" ]] || return 1
  s=$(printf '%s' "$s" | tr -d ' \t=-' | tr '[:lower:]' '[:upper:]')
  [[ "$s" =~ ^[A-Z2-7]{16,}$ ]] || return 1
  printf '%s' "$s"
}

# vault_code <period> <digits> <algorithm>: the seed on stdin; prints "<code> <seconds left> <the code after it>".
vault_code() {
  NOW=$(vault_now) python3 -I -c '
import base64, hashlib, hmac, os, struct, sys
period, digits, algo = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3].lower()
seed = sys.stdin.readline().strip().upper()
key = base64.b32decode(seed + "=" * (-len(seed) % 8))
now = int(os.environ["NOW"])
def code(step):
    mac = hmac.new(key, struct.pack(">Q", step), getattr(hashlib, algo)).digest()
    at = mac[-1] & 15
    return str((struct.unpack(">I", mac[at:at + 4])[0] & 0x7fffffff) % 10 ** digits).zfill(digits)
print(code(now // period), period - now % period, code(now // period + 1))
' "$1" "$2" "$3"
}

# vault_otpauth: what a site's QR code holds (otpauth://totp/Site:you?secret=…&issuer=…&period=…&digits=…
# &algorithm=…, https://github.com/google/google-authenticator/wiki/Key-Uri-Format) on stdin, as JSON:
# {seed, issuer, account, period, digits, algorithm}. Fails for anything that is not a time-based code.
vault_otpauth() {
  python3 -I -c '
import json, sys, urllib.parse
u = urllib.parse.urlparse(sys.stdin.readline().strip())
if u.scheme.lower() != "otpauth" or u.netloc.lower() != "totp": sys.exit(1)
q = {k.lower(): v[0] for k, v in urllib.parse.parse_qs(u.query).items()}
label = urllib.parse.unquote(u.path.lstrip("/"))
issuer, _, account = label.partition(":") if ":" in label else ("", "", label)
algo = q.get("algorithm", "SHA1").upper()
period, digits = int(q.get("period", 30)), int(q.get("digits", 6))
if algo not in ("SHA1", "SHA256", "SHA512") or not 6 <= digits <= 8 or not 10 <= period <= 300: sys.exit(1)
print(json.dumps({"seed": q.get("secret", ""), "issuer": q.get("issuer", issuer).strip(), "account": account.strip(),
                  "period": period, "digits": digits, "algorithm": algo}))
'
}

# ---- A new password

# vault_generate <length> <symbols: yes|no>: prints one, every character drawn evenly from the kernel's
# random bytes (tr keeps the bytes that are in the set and drops the rest, so none is likelier than another).
vault_alphabet() { if [[ "$1" == yes ]]; then printf '%s' 'A-Za-z0-9!@#$%^&*_=+-'; else printf '%s' 'A-Za-z0-9'; fi; }
vault_generate() {
  local n=$1 out="" i
  (( n >= 8 && n <= 64 )) || return 1
  # A few kilobytes at a time, never an endless stream: where SIGPIPE is ignored (CI runners), tr reading
  # /dev/urandom into a closed pipe never stops. 4 KB keeps about 1,100 characters, far more than 64.
  for i in 1 2 3 4; do
    out+=$(head -c 4096 /dev/urandom | LC_ALL=C tr -dc "$(vault_alphabet "$2")")
    (( ${#out} < n )) || break
  done
  printf '%s' "${out:0:n}"
}
# vault_bits <length> <symbols>: how many guesses that is, as a power of two (62 or 74 characters to choose from).
vault_bits() { awk -v n="$1" -v k="$([[ "$2" == yes ]] && echo 74 || echo 62)" 'BEGIN { printf "%d", n * log(k) / log(2) }'; }

# ---- The clipboard

# vault_copy: what is on stdin goes to the clipboard marked sensitive, which Takumi's clipboard history does
# not keep (commands/clipboard/keep), and comes off after vault_clear_after seconds if it is still what is
# there. The wait runs apart from the caller and holds the secret in a variable, never in its arguments.
vault_copy() {
  local s
  IFS= read -r s || [[ -n "$s" ]] || return 1
  command -v wl-copy >/dev/null || return 1
  printf '%s' "$s" | wl-copy --sensitive 2>/dev/null || printf '%s' "$s" | wl-copy || return 1
  ( sleep "$vault_clear_after"
    [[ "$(wl-paste --no-newline 2>/dev/null || true)" == "$s" ]] && wl-copy --clear 2>/dev/null
    true ) </dev/null >/dev/null 2>&1 &
  disown 2>/dev/null || true
}

# ---- A copy to carry: one file, sealed with age (https://github.com/FiloSottile/age)
# The copy holds everything, passwords and seeds too, sealed to a key made here. age's keys are post-quantum
# (ML-KEM-768 with X25519, as FIPS 203 has it), so a copy taken today is not opened by a machine of later years.
# The key is one line; it stays in the keyring, and a person writes it down to open the copy elsewhere.

vault_key() { vault_secret backup key; }                 # the secret line; fails when there is none
vault_key_make() {  # a new key, kept; fails when age is missing or it cannot be kept
  local k
  k=$(age-keygen 2>/dev/null | grep '^AGE-SECRET-KEY-') || return 1
  printf '%s' "$k" | vault_secret_store backup key >/dev/null
}
vault_key_ok() { [[ "$1" =~ ^AGE-SECRET-KEY-(PQ-)?1[A-Z0-9]{40,}$ ]]; }

# vault_everything: the list with each password and seed put back in, as JSON on stdout. Never to a file.
vault_everything() {
  local list id kind
  list=$(vault_read) || return 1
  jq -c --slurpfile s <(
    while IFS=$'\t' read -r id kind; do
      vault_secret "$id" "$kind" | I=$id K=$kind jq -Rsc '{id: env.I, kind: env.K, value: .}' || true
    done < <(jq -r '(.logins[] | [.id, "password"], (select(.code) | [.id, "seed"])), (.codes[] | [.id, "seed"]) | @tsv' <<< "$list")
  ) '($s | map(select(.value != ""))) as $s
     | def with($k): . as $e | (first($s[] | select(.id == $e.id and .kind == $k) | .value) // "");
     {takumi_vault: 1, logins: [.logins[] | . + {password: with("password"), seed: with("seed")}],
      codes: [.codes[] | . + {seed: with("seed")}]}' <<< "$list"
}

# vault_take_in: a copy's JSON on stdin, joined to what is here. An entry with an id Vault has replaces it;
# the rest are added. Each secret is kept first, the list written last. Prints how many came in.
vault_take_in() {
  local in list id kind value n
  in=$(cat); jq -e '.takumi_vault == 1 and (.logins | type) == "array" and (.codes | type) == "array"' <<< "$in" >/dev/null 2>&1 || return 2
  list=$(vault_read) || return 1
  # Each value as base64, so a backslash or a tab in a password comes back as it was (@tsv would escape them).
  while IFS=$'\t' read -r id kind value; do
    vault_id_ok "$id" && [[ -n "$value" ]] || continue
    value=$(printf '%s' "$value" | base64 -d) || return 1
    printf '%s' "$value" | vault_secret_store "$id" "$kind" >/dev/null || return 1
  done < <(jq -r '(.logins[] | [.id, "password", (.password // "")], [.id, "seed", (.seed // "")]),
                  (.codes[] | [.id, "seed", (.seed // "")]) | select(.[2] != "") | .[2] |= @base64 | @tsv' <<< "$in")
  jq -c --slurpfile in <(jq -c '{logins: [.logins[] | del(.password, .seed)], codes: [.codes[] | del(.seed)]}' <<< "$in") '
    def join($new): ($new | map(.id)) as $ids | map(select(.id as $i | $ids | index($i) | not)) + $new;
    {logins: (.logins | join($in[0].logins)), codes: (.codes | join($in[0].codes))}' <<< "$list" | vault_write || return 1
  n=$(jq '(.logins | length) + (.codes | length)' <<< "$in"); printf '%s' "$n"
}
