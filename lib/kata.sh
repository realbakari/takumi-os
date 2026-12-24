#!/usr/bin/env bash
# Kata, Takumi's own small language (docs/kata.md): what you want done, or a small app of your own, in plain lines.
# Sourced by commands/kata/*; bash 3.2 and jq.
#
# A kata never becomes a shell's: every step is turned into one of Takumi's own commands and its arguments, and only a
# command that says in its ABOUT block what it changes (touches:) and how that goes back (undo:) can be a step. So what
# a kata may change is known before it runs, through its own words too, and there are no loops: every kata ends.
#
#   kata_read <file>     reads and checks it: sets kata_json (below) and kata_ok (yes or no)
#   kata_say <step>      a step in plain words, in the person's language
#   kata_shown <file>    the whole of it as JSON for the window and for agents, every sentence said
#
# kata_json: {kind: plan|app, name, from, may, never, all, steps, items, words, errors}
#   a step    {line, at, via, w, v, text, guards, group, name, args, cmd, risk, touches, how, back, stays}
#             line is where it is written, at where it is used (a word of your own), via that word
#   an error  {line, code, with, put}: put is the line written right, when there is one way to
for __l in "${BASH_SOURCE[0]%/*}" /usr/share/takumi/lib; do
  [[ -f "$__l/undo.sh" ]] && { declare -F words >/dev/null || . "$__l/words.sh"; . "$__l/undo.sh"; . "$__l/changes.sh"; break; }
done
. "${BASH_SOURCE[0]%/*}/builtins.sh"
kata_dir="$HOME/.config/takumi/kata"
kata_state="$HOME/.local/state/takumi/kata"      # what each run changed, and how it goes back
kata_runs=40                                     # runs kept
kata_version=1

# The words Kata knows. w: how it is written; v: what follows it; run: the takumi command, {} what followed;
# on and off: when each has a command of its own. What each touches is not here: its command says it.
kata_words='[
  {"w":"power saver","v":"switch","run":["power","profile"],"on":"power-saver","off":"balanced","ex":"power saver on"},
  {"w":"brightness","v":"percent","least":1,"run":["display","brightness"],"ex":"brightness 40"},
  {"w":"night light","v":"switch","run":["display","nightlight"],"ex":"night light on"},
  {"w":"wifi","v":"switch","run":["switch","wifi"],"ex":"wifi off"},
  {"w":"bluetooth","v":"switch","run":["switch","bluetooth"],"ex":"bluetooth off"},
  {"w":"volume","v":"percent","run":["audio","volume"],"ex":"volume 20"},
  {"w":"do not disturb","v":"switch","run":["switch","dnd"],"ex":"do not disturb on"},
  {"w":"quiet","v":"minutes","run":["focus","quiet"],"ex":"quiet 90 minutes"},
  {"w":"theme","v":"theme","run":["theme","set"],"ex":"theme washi"},
  {"w":"open","v":"app","run":["app","open","--focus"],"ex":"open music"},
  {"w":"close","v":"app","run":["app","close"],"ex":"close browser"},
  {"w":"empty trash","v":"","run":["files","empty","--yes"],"ex":"empty trash"},
  {"v":"line","ex":"takumi font size 15","run":[],"w":"takumi"}
]'
kata_areas="display power wifi bluetooth sound focus theme apps files"
kata_apps="browser mail terminal editor pdf images video music table files"

# --- Reading it ---
# What reading a kata and changing what its app remembers (commands/kata/keep) share: a line without its remark, and
# "remember glasses as 0", "remember name as "Ada"", "remember tasks as a list"; null for a line that says neither.
# shellcheck disable=SC2016
kata_jq_line='
def trim: sub("^\\s+"; "") | sub("\\s+$"; "");
def low: ascii_downcase | gsub("wi-fi"; "wifi");
def bare: . as $s | (reduce range(0; length) as $i ({q: false, at: null};
    if .at != null then . elif $s[$i:$i + 1] == "\"" then .q = (.q | not) elif $s[$i:$i + 1] == "#" and (.q | not) then .at = $i else . end)) as $r
  | if $r.at == null then $s else $s[0:$r.at] end;
# A name in quotes after the kind.
def named($kind): capture("^" + $kind + "\\s+\"(?<name>[^\"]+)\"(?<rest>.*)$"; "i") // null;

def heading: (named("plan") | if . then . + {kind: "plan"} else null end)
  // (named("app") | if . then . + {kind: "app"} else null end);
def remembered: (capture("^remember\\s+(?<name>\\S+)\\s+as\\s+(?<what>.+)$"; "i") // null) as $r
  | if $r == null then null else ($r.name | low) as $n | ($r.what | low) as $w
    | if ($n | test("^[a-z][a-z0-9]{0,30}$") | not) then null
      elif $w | test("^[0-9]{1,6}$") then {name: $n, kind: "number", start: ($w | tonumber)}
      elif $w | test("^(a |an empty )?list$") then {name: $n, kind: "list", start: []}
      elif $r.what | test("^\"[^\"]*\"$") then {name: $n, kind: "text", start: $r.what[1:-1]}
      else null end end;'
# shellcheck disable=SC2016
kata_jq_read='
# How far apart two words are: a letter wrong, missing, extra or two swapped is one.
def apart($b): explode as $a | ($b | explode) as $b
  | reduce range(0; $a | length) as $i ({p: [], q: [range(0; ($b | length) + 1)]};
      .q as $r | .p as $pp
      | {p: $r, q: (reduce range(0; $b | length) as $j ([$i + 1];
          . + [[.[$j] + 1, $r[$j + 1] + 1, $r[$j] + (if $a[$i] == $b[$j] then 0 else 1 end),
                (if $i > 0 and $j > 0 and $a[$i] == $b[$j - 1] and $a[$i - 1] == $b[$j] then $pp[$j - 1] + 1 else 99 end)] | min]))})
  | .q[-1];
# The nearest of a list, when it is near for a word that long; null otherwise. A wrong guess is worse than none.
def near($list): (.[0:40]) as $w | ($w | length) as $n | (if $n <= 3 then 1 elif $n <= 7 then 2 else 3 end) as $most
  | [$list[] | . as $c | select((($c | length) - $n) | fabs <= $most) | {c: $c, d: ($w | apart($c))} | select(.d > 0 and .d <= $most)] | min_by(.d) | .c // null;

def tree: if length == 0 then [] else .[0] as $h
  | ([range(1; length) as $i | select(.[$i].ind <= $h.ind) | $i][0] // length) as $e
  | [$h + {kids: (.[1:$e] | tree)}] + (.[$e:] | tree) end;

def isif: low | startswith("if ");
def undoall: low | test("^if a step fails,? undo (all|everything)$");
def question: . as $original | low | sub("^if\\s+"; "")
  | ($original | capture("^if\\s+(?<of>[a-z][a-z0-9]*) is \"(?<value>[^\"]*)\"$"; "i")
      | {if: "memory", of: (.of | low), op: "text", value})
  // (capture("^battery (is )?(?<op>below|above) (?<n>[0-9]{1,3})%?$") | {if: "battery", op, n: (.n | tonumber)})
  // (capture("^(?<p>plugged in|on battery)$") | {if: "plugged", is: (.p == "plugged in")})
  // (capture("^(?<of>wifi|bluetooth|night light|do not disturb|power saver) is (?<is>on|off)$") | {if: "state", of, is})
  // (capture("^(the )?time is (?<op>after|before) (?<at>([01]?[0-9]|2[0-3]):[0-5][0-9])$") | {if: "time", op, at: (if (.at | length) == 4 then "0" + .at else .at end)})
  // (capture("^(?<of>[a-z][a-z0-9]*) is ((?<op>above|below) )?(?<n>[0-9]{1,6})$") | {if: "memory", of, op: (.op // "is"), n: (.n | tonumber)})
  // (capture("^(?<of>[a-z][a-z0-9]*) is empty$") | {if: "memory", of, op: "is", n: 0})
  // (capture("^(?<of>[a-z][a-z0-9]*) is ((?<op>above|below) )?(?<other>[a-z][a-z0-9]*)$") | {if: "memory", of, op: (.op // "is"), other})
  // null;
def valid_question($mem): . as $q
  | . != null and (.if != "memory" or (
      any($mem[]?; .name == $q.of and (if $q.op == "text" then .kind == "text" elif $q.other then .kind == "number" else true end))
      and ($q.other == null or any($mem[]?; .name == $q.other and .kind == "number"))));

# --- Words of your own: to dim to {level} ---
def tokens: [splits("\\s+") | select(. != "")];
def blank: test("^\\{[a-z][a-z0-9]*\\}$");
def match_word($words): tokens as $t
  | first($words[] | . as $w | select(($w.tokens | length) == ($t | length))
      | select(all(range(0; $t | length); . as $i | ($w.tokens[$i] | blank) or ($w.tokens[$i] == ($t[$i] | low))))
      | {word: $w, args: ([range(0; $t | length) as $i | select($w.tokens[$i] | blank) | {key: $w.tokens[$i], value: $t[$i]}] | from_entries)}) // null;
def fill($args): reduce ($args | to_entries[]) as $a (.; split($a.key) | join($a.value));

# What follows a word, as its command takes it; null when it cannot.
def value_ok($d): . as $v
  | [if test("\\{") then $v
    elif $d.v == "switch" then (low | select(. == "on" or . == "off"))
    elif $d.v == "percent" then (capture("^(?<n>[0-9]{1,3})%?$") | .n | tonumber | select(. <= 100 and . >= ($d.least // 0)) | tostring)
    elif $d.v == "minutes" then (low | capture("^(?<n>[0-9]{1,3})( ?(m|min|minutes?))?$") | .n | tonumber | select(. >= 1 and . <= 480) | tostring)
    elif $d.v == "theme" then (low | select(. as $x | $themes | index([$x]) != null))
    elif $d.v == "app" then (low | select(. as $x | ($apps | index([$x]) != null) or ($d.w == "open" and ($builtins | index([$x]) != null))))
    elif $d.v == "line" then select(length > 0)
    else select(. == "") end][0];
def step_of: . as $s | low as $l | first($known[] | . as $d | select($l == $d.w or ($l | startswith($d.w + " "))) | {d: $d, v: ($s | sub("(?i)wi-fi"; "wifi") | .[$d.w | length:] | trim)}) // null;
def command($d; $v): if $d.v == "line" then null
  elif $d.w == "open" and ($apps | index([$v]) == null) then ["app", "launch", $v]
  elif $d.v == "switch" then $d.run + [if $v == "on" then ($d.on // "on") else ($d.off // "off") end]
  elif $d.v == "" then $d.run else $d.run + [$v] end;

# One numeric literal or register, optionally followed by an operator and a second operand.
# Parse once. A calculation is only ever lowered to a checked number for kata keep.
def calculation:
  def operand: if . != null and test("^[0-9]") then tonumber else . end;
  "(?:[a-z][a-z0-9]{0,30}|[0-9]{1,6})" as $term
  | low | (capture("^(?<left>" + $term + ")(?:\\s*(?<op>[-+*/])\\s*(?<right>" + $term + "))?$")
    | .left |= operand | .right |= operand) // null;
# What changes what an app remembers: add 1 to glasses, add "Milk" to shopping, take 1 from glasses, set glasses to 0,
# clear shopping, clear ticked shopping. null when the line is none of these; $mem is null in a plan, which has no memory.
def keeps($mem; $template): . as $s
  | if low | test("^(add|take|set|clear)(\\s|$)") | not then null
    elif $mem == null then {code: "only-in-app", with: {got: (low | split(" ")[0])}}
    else (capture("^(?<op>add)\\s+(?<v>.+)\\s+to\\s+(?<n>\\S+)$"; "i") // capture("^(?<op>take)\\s+(?<v>.+)\\s+from\\s+(?<n>\\S+)$"; "i")
          // capture("^(?<op>set)\\s+(?<n>\\S+)\\s+to\\s+(?<v>.+)$"; "i") // (capture("^clear\\s+(?<t>ticked\\s+)?(?<n>\\S+)$"; "i") | {op: (if .t then "clear-ticked" else "clear" end), n, v: ""}) // null) as $k
      | if $k == null then {code: "bad-keep", with: {got: $s}}
        else ($k.n | low) as $n | ($k.op | low) as $op | ($k.v | trim | if test("^\"[^\"]*\"$") then .[1:-1] else . end) as $v
          | (first($mem[] | select(.name == $n)) // null) as $m
          | (($v | test("^[0-9]{1,6}$")) or ($template and ($v | contains("{")))) as $literal
          | if $m == null then {code: "not-remembered", with: {got: $n, near: ($n | near([$mem[].name]))}}
            elif $m.kind == "number" and $op == "set" and ($literal | not) then
              ($k.v | trim | calculation) as $calc
              | ([$calc.left, $calc.right] | map(strings)) as $refs
              | (first($refs[] | . as $ref | select(all($mem[]; .name != $ref))) // null) as $missing
              | if $missing then {code: "not-remembered", with: {got: $missing, near: ($missing | near([$mem[].name]))}}
                elif $calc == null or ($calc.op == "/" and $calc.right == 0)
                  or any($refs[]; . as $ref | any($mem[]; .name == $ref and .kind != "number"))
                then {code: "wrong-keep", with: {got: $s, kind: "number", example: $n}}
                else {step: {w: "keep set number", v: ($v + "\u001e" + $n), cmd: ["kata", "keep", $file, $n, "set", $v], calc: $calc}} end
            elif ({number: ["add", "take", "set"], text: ["set", "clear"], list: ["add", "clear", "clear-ticked"]}[$m.kind] | index([$op])) == null
              or ($m.kind == "number" and ($literal | not)) then {code: "wrong-keep", with: {got: $s, kind: $m.kind, example: $n}}
            else {step: {w: ("keep " + $op + " " + $m.kind), v: ($v + "\u001e" + $n), cmd: (["kata", "keep", $file, $n, $op] + (if $v == "" and $op != "set" then [] else [$v] end))}} end end end;

def starts: [$known[].w];
def unknown($x; $s; $words; $app): ($s | low) as $l | ($l | tokens) as $t | ($t[0]) as $f
  | def e($c; $w; $put): {err: {line: $x.n, code: $c, with: $w, put: $put}};
    if ["sudo", "rm", "cd", "bash", "sh", "curl", "python", "python3", "pacman", "systemctl", "niri", "echo", "exec", "import"] | index([$f]) != null then e("other-program"; {got: $f}; null)
    elif ["while", "for", "repeat", "loop", "forever", "every"] | index([$f]) != null then e("no-loops"; {}; null)
    elif $f == "else" or $f == "elif" then e("say-otherwise"; {}; "otherwise")
    elif ["may", "never", "plan", "app", "to", "kata"] | index([$f]) != null then e("misplaced"; {got: $s}; null)
    elif ["text", "metric", "show", "slider", "switch", "button", "field", "choice", "option", "list", "progress", "remember", "row", "grid", "section"] | index([$f]) != null then (if $app then e("misplaced"; {got: $s}; null) else e("only-in-app"; {got: $f}; null) end)
    else
      ([range(1; ([($t | length), 3] | min) + 1) as $i | ($t[0:$i] | join(" ")) as $head | ($head | near(starts)) as $g | select($g != null) | {i: $i, g: $g, d: ($head | apart($g))}] | min_by(.d)) as $hit
      | ($l | near([$words[] | .tokens | join(" ")])) as $own
      | if $hit != null then (($hit.g + (if $t[$hit.i:] == [] then "" else " " + ($t[$hit.i:] | join(" ")) end)) as $put
             | ($put | step_of) as $made | e("unknown-word"; {got: $s, near: $hit.g}; (if $made != null and ($made.v | value_ok($made.d)) != null then $put else null end)))
        elif $own != null then e("unknown-word"; {got: $s, near: $own}; $own)
        else e("unknown-word"; {got: $s}; null) end
    end;

# The lines under a plan, a button, an if or a word, as steps and errors. $c: the words, what the blanks hold, the
# questions around, and, inside a word, its name and the line that used it.
def body($nodes; $c):
  range(0; $nodes | length) as $i | $nodes[$i] as $x | ($x.s | fill($c.args)) as $s | ($s | low) as $l
  | def e($code; $w): {err: {line: ($c.at // $x.n), code: $code, with: $w, put: null, via: $c.via}};
    if $x.s | undoall then e("misplaced"; {got: $x.s})
    elif $s | isif then ($s | question) as $k
      | if ($k | valid_question($c.mem) | not) then e("unknown-if"; {got: ($s | sub("^(?i)if\\s+"; ""))})
        elif $x.kids == [] then e("empty-block"; {got: $s})
        else body($x.kids; $c + {guards: ($c.guards + [$k])}) end
    elif $l == "otherwise" then (if $i > 0 then $nodes[$i - 1].s | fill($c.args) else "" end) as $p
      | if ($p | isif | not) then e("otherwise-alone"; {})
        elif $x.kids == [] then e("empty-block"; {got: $s})
        else ($p | question) as $k | if $k == null then empty else body($x.kids; $c + {guards: ($c.guards + [$k + {not: true}])}) end end
    elif $l | test("^(else|elif|while|for|repeat|loop|forever|every)\\b") then unknown($x; $s; $c.words; $c.mem != null)
    elif $x.kids != [] then e("indent"; {got: $s})
    else [($s | match_word($c.words)) as $own | ($s | keeps($c.mem; $c.template)) as $k
      | if $own != null then body($own.word.kids; $c + {args: $own.args, via: ($c.via // $own.word.name), at: ($c.at // $x.n)})
        elif $k != null then
          if $k.code then e($k.code; $k.with) else {step: ({line: $x.n, at: ($c.at // $x.n), via: $c.via, text: $s, guards: $c.guards} + $k.step)} end
        else ($s | step_of) as $m
          | if $m == null then unknown($x; $s; $c.words; $c.mem != null)
            else ($m.v | value_ok($m.d)) as $v
              | if $v == null then
                  ($m.v | low | near(if $m.d.v == "theme" then $themes elif $m.d.w == "open" then ($apps + $builtins | unique) elif $m.d.v == "app" then $apps elif $m.d.v == "switch" then ["on", "off"] else [] end)) as $g
                  | {err: {line: ($c.at // $x.n), code: "bad-value", with: {word: $m.d.w, got: $m.v, kind: $m.d.v, example: $m.d.ex, near: $g}, put: (if $g == null then null else $m.d.w + " " + $g end), via: $c.via}}
                else {step: {line: $x.n, at: ($c.at // $x.n), via: $c.via, w: $m.d.w, v: $v, text: $s, guards: $c.guards, cmd: command($m.d; $v)}} end
            end
        end]
      # No line is ever passed over in silence: one that became neither a step nor an error is an error.
      | if . == [] then e("unknown-word"; {got: $s}) else .[] end
    end;

# Layout is not executable. Flatten one level only, so every control keeps its source
# location, goes through the same checks, and has the same index in preview and run.
def controls:
  def e($code): {err: {line: .n, code: $code, with: {got: .s}, put: null}};
  def group: test("^(row|grid|section)\\b"; "i");
  if .s | group | not then .
  else . as $g | (.s | low) as $l
    | (if $l == "row" then {kind: "row", columns: 2, title: ""}
       elif $l | test("^grid\\s+[23]$") then {kind: "grid", columns: ($l[-1:] | tonumber), title: ""}
       elif $l | test("^section\\b") then (.s | named("section")) as $q
         | if $q != null and $q.rest == "" and ($q.name | test("\\S")) then {kind: "section", columns: 1, title: $q.name} else null end
       else null end) as $layout
    | if $layout == null then
        if $l | test("^section\\b") then {err: {line: .n, code: "no-quotes", with: {got: "section", example: "section \"Today\""}, put: null}}
        else e("unknown-item") end
      elif .kids == [] then e("empty-block")
      elif $l == "row" and (.kids | length) != 2 then e("unknown-item")
      else .kids[]
        | if .ind != $g.ind + 2 or (.s | group) then e("misplaced")
          else . + {layout: ($layout + {line: $g.n})} end
      end
  end;

def calls($words): [.. | objects | select(has("s")) | .s | match_word($words) | select(. != null) | .word.name] | unique;
def lines: [.. | objects | select(has("s"))] | length;

(. | gsub("\r"; "") | gsub("\t"; "  ") | split("\n")) as $src
| [$src | to_entries[] | {n: (.key + 1), t: (.value | bare)} | select(.t | test("\\S")) | {n, ind: (.t | match("^ *").length), s: (.t | trim)}] as $flat
| if $oversize or ($flat | length) > 300 or ($src | any(length > 400)) then {kind: "", name: "", errors: [{line: 1, code: "too-long", with: {}, put: null}], steps: [], items: [], words: [], memory: [], never: [], may: [], all: false} else
($flat | tree) as $tops
| [$tops[] | select(.s | test("^(plan|app)\\b"; "i"))] as $heads
| ($heads[0] // null) as $head
| (if $head then ($head.s | heading) else null end) as $h
| [$tops[] | select(.s | test("^to\\s"; "i")) | . as $x | ($x.s | sub("^(?i)to\\s+"; "") | tokens | map(if test("^\\{") then . else low end)) as $t
    | {line: $x.n, tokens: $t, name: ($t | join(" ")), kids: $x.kids, got: $x.s}] as $all
| [$all[] | select(.tokens | length > 0 and length <= 8 and (.[0] | blank | not) and all(.[]; blank or test("^[\\p{L}0-9-]+$")) and ([.[] | select(blank)] | length == (unique | length)))] as $words
| ([$words[] | {key: .name, value: (.kids | calls($words))}] | from_entries) as $calls
# What each word reaches through the others: one that reaches itself would never end.
| (reduce range(0; $words | length) as $_ ($calls; . as $c | map_values(. + [.[] as $n | $c[$n][]?] | unique))) as $reach
| [$words[] | select(.name as $n | ($reach[$n] // []) | index([$n]) != null)] as $rings
# How many steps each comes to, its own words counted in full, so a short file cannot unfold without end.
| (if $rings != [] then {} else reduce range(0; $words | length) as $_ (([$words[] | {key: .name, value: (.kids | lines)}] | from_entries);
    . as $z | reduce $words[] as $w (.; .[$w.name] = ([1000, ([$w.kids | .. | objects | select(has("s")) | .s | match_word($words) | if . == null then 1 else ($z[.word.name] // 1) end] | add // 0)] | min))) end) as $size
| [$words[] | select(($size[.name] // 0) > 200)] as $huge
| (([$head.kids // [] | .. | objects | select(has("s")) | .s | match_word($words) | if . == null then 1 else ($size[.word.name] // 1) end] | add // 0) > 200) as $long
| ($rings == [] and $huge == [] and ($long | not)) as $sound
| ($head.kids // []) as $kids
| [$kids[] | select(.s | test("^remember\\b"; "i"))] as $keeping
| (if $h.kind == "app" then [$keeping[] | .n as $n | .s | remembered | select(. != null) | . + {line: $n}] else null end) as $mem
| {words: $words, args: {}, guards: [], via: null, at: null, mem: $mem} as $c
| [$kids[] | select(.s | test("^(may change|never)\\b"; "i"))] as $limits
| def area_list: sub("^(?i)(may change|never)\\s*"; "") | low | [splits("\\s*,\\s*|\\s+and\\s+") | trim | select(. != "")];
  [$limits[] | select(.s | test("^may change"; "i")) | .s | area_list[]] as $may
| [$limits[] | select(.s | test("^never"; "i")) | .s | area_list[]] as $never
| [$kids[] | select((.s | undoall) or (.s | test("^(may change|never" + (if $h.kind == "app" then "|remember" else "" end) + ")\\b"; "i")) | not)] as $rest
| (if $h.kind == "app" then
    [$rest[] | controls | . as $x | (($x.s // "") | low) as $l
     | def e($code; $w): {err: {line: $x.n, code: $code, with: $w, put: null}};
       if $x.err then $x
       elif $x.kids != [] and ($l | test("^(button|choice)\\b") | not) then e("indent"; {got: $x.s})
       elif $l | test("^(text|metric)\\b") then ($l | tokens[0]) as $kind | ($x.s | named($kind)) as $q
         | (if $kind == "metric" and $q.rest then ($q.rest | named("\\s+as")) else null end) as $caption
         | if $q == null or ($q.rest != "" and ($caption == null or $caption.rest != "" or ($caption.name | test("\\S") | not))) then e("no-quotes"; {got: $kind, example: ($kind + " \"Wind down\"")})
           else ([$q.name | scan("\\{[^}]*\\}")] | unique) as $b
           | ($b[] | select(.[1:-1] as $o | any($mem[]; .name == $o) or ($shows | index([$o]) != null) | not) | . as $o | e("unknown-blank"; {got: $o, kind: "text"})),
             {item: ({kind: $kind, line: $x.n, text: $q.name, needs: [$b[] | .[1:-1] | select(. as $o | $shows | index([$o]) != null)]}
                     + (if $caption then {caption: $caption.name} else {} end))} end
       elif $l | startswith("show ") then ($l[5:] | trim) as $w | if any($mem[]; .name == $w) then {item: {kind: "show", line: $x.n, of: $w, memory: true}} elif $shows | index([$w]) != null then {item: {kind: "show", line: $x.n, of: $w}} else ($w | near($shows)) as $g | e("unknown-show"; {got: $w, near: $g}) end
       elif $l | test("^(slider|switch) ") then ($l | split(" ")[0]) as $k | ($l | sub("^(slider|switch)\\s+"; "")) as $w
         | (first($known[] | select(.w == $w and .v == (if $k == "slider" then "percent" else "switch" end))) // null) as $d
         | if $d == null then e("unknown-control"; {got: $w, kind: $k, near: ($w | near([$known[] | select(.v == (if $k == "slider" then "percent" else "switch" end)) | .w]))})
           else {item: {kind: $k, line: $x.n, of: $w, steps: [({line: $x.n, at: $x.n, via: null, w: $w, v: (if $k == "slider" then "50" else "on" end), text: $x.s, guards: []} | .cmd = command($d; .v))]}} end
       elif $l | test("^(field|choice)\\b") then ($l | tokens[0]) as $kind | ($x.s | named($kind)) as $q
         | if $q == null or ($kind == "choice" and ($q.name | test("\\S") | not)) then e("no-quotes"; {got: $kind, example: ($kind + " \"Color\" into color")})
           else ($q.rest | low | trim | capture("^into\\s+(?<n>\\S+)$") // null) as $i | (first($mem[] | select(.name == $i.n)) // null) as $m
             | [$x.kids[] | select(.ind == $x.ind + 2 and .kids == []) | .s | named("option")
                | select(.rest == "" and (.name | trim == . and test("\\S") and (test("[\\x00-\\x1f\\x7f]") | not))) | .name] as $opts
             | if $i == null then e("no-into"; {got: $q.name, kind: $kind})
               elif $m == null then e("not-remembered"; {got: $i.n, near: ($i.n | near([$mem[].name]))})
               elif $kind == "choice" and $m.kind != "text" then e("wrong-keep"; {got: $x.s, kind: $m.kind, example: $m.name})
               elif $kind == "choice" and (($opts | length) < 2 or ($opts | length) > 8 or ($opts | unique | length) != ($x.kids | length)) then e("unknown-item"; {got: $q.name, kind: $kind})
               else {item: ({kind: $kind, line: $x.n, text: $q.name, of: $m.name, memory: true, holds: $m.kind,
                      steps: [((if $m.kind == "list" then "add 1 to " + $m.name else "set " + $m.name + " to 1" end) | keeps($mem; false) | .step) + {line: $x.n, at: $x.n, via: null, text: $x.s, guards: []}]}
                      + (if $kind == "choice" then {options: $opts} else {} end))} end end
       elif $l | test("^list\\b") then ($l | sub("^list\\s*"; "")) as $w | (first($mem[] | select(.name == $w)) // null) as $m
         | if $m == null then e("not-remembered"; {got: $w, near: ($w | near([$mem[].name]))}) elif $m.kind != "list" then e("wrong-keep"; {got: $x.s, kind: $m.kind, example: $w})
           else {item: {kind: "list", line: $x.n, of: $w, memory: true, steps: [{line: $x.n, at: $x.n, via: null, text: $x.s, guards: [], w: "keep tick list", v: ("\u001e" + $w), cmd: ["kata", "keep", $file, $w, "tick", "1"]}]}} end
       elif $l | test("^progress\\b") then ($l | capture("^progress\\s+(?<n>\\S+)\\s+of\\s+(?<most>[1-9][0-9]{0,5})$") // null) as $p | (first($mem[] | select(.name == $p.n)) // null) as $m
         | if $p == null then e("bad-progress"; {got: $x.s}) elif $m == null then e("not-remembered"; {got: $p.n, near: ($p.n | near([$mem[].name]))})
           elif $m.kind != "number" then e("wrong-keep"; {got: $x.s, kind: $m.kind, example: $p.n})
           else {item: {kind: "progress", line: $x.n, of: $p.n, memory: true, most: ($p.most | tonumber)}} end
       elif $l | test("^button\\b") then ($x.s | named("button")) as $q
         | if $q == null then e("no-quotes"; {got: "button", example: "button \"Read\""})
           elif $x.kids == [] then e("empty-block"; {got: $x.s})
           elif [$x.kids[].s | low] == ["undo"] then {item: {kind: "button", line: $x.n, text: $q.name, undo: true, steps: []}}
           elif any($x.kids[].s; low == "undo") then e("undo-alone"; {})
           elif $sound | not then empty
           else [body($x.kids; $c)] as $b | {item: {kind: "button", line: $x.n, text: $q.name, steps: [$b[] | .step // empty | . + {owner: $x.n}]}}, ($b[] | select(.err)) end
       elif ($l | test("^(add|take|set|clear)\\s")) or ($x.s | step_of) != null or ($x.s | match_word($words)) != null then e("step-in-app"; {got: $x.s})
       else e("unknown-item"; {got: $x.s}) end
       | if .item and $x.layout then .item.layout = $x.layout else . end]
   elif $sound then [body($rest; $c)] else [] end) as $out
| (if $sound then [$words[] | . as $w | ([$w.tokens[] | select(blank)] | map({key: ., value: .}) | from_entries) as $b
    | body($w.kids; $c + {args: $b, template: true}) | select(.err) | .err | select((.via // null) == null)] else [] end) as $inside
| {version: 1, kind: ($h.kind // ""), name: ($h.name // ""), from: (if ($h.rest // "") | test("\\bfrom agent\\b"; "i") then "agent" else "" end), line: ($head.n // 1),
   may: (if any($limits[]; .s | test("^may change"; "i")) then ($may | unique) else null end), never: ($never | unique),
   memory: ($mem // []), all: any($kids[]; .s | undoall), words: [$words[] | {name, line, uses: any($tops[]; (.kids | calls($words)) | index([$words[0].name]) != null)} | {name, line}],
   steps: (if $h.kind == "plan" then [$out[] | .step // empty] else [] end), items: [$out[] | .item // empty],
   errors: ([
      (if $head == null then {line: 1, code: "no-name", with: {}, put: null} elif $h == null then {line: $head.n, code: "no-name", with: {}, put: null} else empty end),
      ($heads[1:][] | {line: .n, code: "two-names", with: {}, put: null}),
      ($tops[] | select($head != null) | select(.s | test("^(plan|app|to)\\b"; "i") | not) | select(.s | test("^kata\\s+[0-9]+$"; "i") | not) | {line: .n, code: "misplaced", with: {got: .s}, put: null}),
      ($tops[] | select(.s | test("^kata\\s+[0-9]+$"; "i")) | select((.s | tokens[1] | tonumber) > $version) | {line: .n, code: "newer", with: {}, put: null}),
      ($all[] | . as $w | select($words | any(.line == $w.line) | not) | {line, code: "bad-word", with: {got}, put: null}),
      ($words[] | . as $w | select(.name as $n | any($known[].w; . as $k | $k == $n or ($n | startswith($k + " "))) or $n == "undo" or ($n | test("^(if|otherwise|plan|app|to|may|never|text|show|slider|switch|button|field|list|progress|remember|add|take|set|clear)\\b")) or any($words[]; .line < $w.line and (.tokens | map(if blank then "" else . end)) == ($w.tokens | map(if blank then "" else . end))))
        | {line, code: "word-taken", with: {got: .name}, put: null}),
      ($keeping[] | select($mem != null) | select(.s | remembered | . == null) | {line: .n, code: "bad-remember", with: {got: .s}, put: null}),
      ($mem // [] | .[] | . as $m | select(($shows | index([$m.name]) != null) or any($mem[]; .name == $m.name and .line < $m.line)) | {line, code: "word-taken", with: {got: .name}, put: null}),
      ($words[] | select(.kids == []) | {line, code: "empty-block", with: {got}, put: null}),
      ($words[] | . as $w | .kids | .. | objects | select(has("s")) | . as $x | [$x.s | scan("\\{[^}]*\\}")][] | select(. as $b | $w.tokens | index([$b]) == null) | {line: $x.n, code: "unknown-blank", with: {got: .}, put: null}),
      ($rings[] | {line, code: "calls-itself", with: {got: .name}, put: null}),
      (if $long and $huge == [] then {line: $head.n, code: "too-long", with: {}, put: null} else empty end),
      ($huge[] | {line, code: "too-long", with: {}, put: null}),
      ($limits[] | . as $x | .s | area_list as $l | if $l == [] then {line: $x.n, code: "unknown-area", with: {got: ""}, put: null} else $l[] | select(. as $a | $areas | index([$a]) == null) | . as $a | (near($areas)) as $g | {line: $x.n, code: "unknown-area", with: {got: ., near: $g}, put: (if $g == null then null else ($x.s | split($a) | join($g)) end)} end),
      ($out[] | .err // empty), $inside[]
    ] | unique_by([.line, .code, .with]) | sort_by(.line))}
| if .errors == [] and .steps == [] and .items == [] then .errors = [{line: .line, code: "no-steps", with: {}, put: null}] else . end
end'

# --- Judging it: what each step really reaches, from its command's own ABOUT block ---
# shellcheck disable=SC2016
kata_jq_judge='
def q: if test("^[A-Za-z0-9_@%+=:,./-]+$") then . else "\"" + gsub("(?<c>[\"\\\\$`])"; "\\\(.c)") + "\"" end;
def judged: . as $s
  | (if .cmd == null then ($typed[.text] // {why: "gone"}) else (first($manifest[] | select(.group == $s.cmd[0] and .name == $s.cmd[1])) // null) as $m
      | if $m == null then {why: "gone"} else $m + {args: $s.cmd[2:], line: ((["takumi"] + $s.cmd) | map(q) | join(" "))} end end) as $m
  | ($m | if .why then null else undo_says end) as $u
  | . + {group: ($m.group // ""), name: ($m.name // ""), args: ($m.args // []), cmd: ($m.line // .text), risk: ($m.risk // 0), summary: ($m.summary // ""),
         touches: ($m.touches // []), how: ($u.how // ""), stays: (if $m.group == "app" and ($m.name == "open" or $m.name == "launch") then "The app it opened stays open" else $u.stays // "" end),
         bad: (if $m.why and ($m.why == "gone" or $m.unknown) then "unlabelled" elif $m.why or ($s.cmd == null and $m.group == "kata") then "not-allowed" elif ($m.touches // []) == [] or $u.how == "" then "unlabelled"
               elif $m.once == true then "not-allowed" elif $m.converse or $m.interactive or $m.sudo then "asks" else "" end)};
def limits($may; $never): . as $s | def e($c; $w): {line: .at, code: $c, with: ({step: $s.i, got: .text} + $w), put: null};
  if .bad != "" then e(.bad; {})
  else .touches[] | select(. != "itself") | . as $a | if $never | index([$a]) != null then $s | e("never-touch"; {area: $a})
       elif $may == null then $s | e("no-limits"; {area: $a})
       elif $may | index([$a]) == null then $s | e("outside-limits"; {area: $a}) else empty end end;
# What cannot be taken back comes after everything that can.
def last_ok: . as $l | ([range(0; length) as $i | select($l[$i].how != "never" and $l[$i].how != "nothing") | $i] | max // -1) as $e
  | $l | to_entries[] | select(.value.how == "never" and .key < $e) | .value | {line: .at, code: "not-last", with: {step: .i, got: .text}, put: null};
.may as $may | .never as $never
| .steps |= map(judged) | .items |= map(if .steps then .steps |= map(judged) else . end)
| ([.steps[], (.items[].steps[]?)] | to_entries | map(.value + {i: .key})) as $flat
| .every = $flat
| .errors += ([($flat[] | limits($may; $never)), (.steps as $s | ($flat[0:($s | length)] | last_ok)),
      (reduce .items[] as $it ({at: (.steps | length), out: []}; ($it.steps // [] | length) as $n | .out += [$flat[.at:.at + $n] | last_ok] | .at += $n) | .out[])]
    | unique_by([.line, .code, .with]))
| .errors |= sort_by(.line)'

kata_themes() {  # the themes there are, a JSON list
  declare -F theme_dirs >/dev/null || . "${BASH_SOURCE[0]%/*}/theme.sh"
  local d f
  theme_dirs | while IFS= read -r d; do for f in "$d"/*/theme.toml; do [[ -f "$f" ]] && { f=${f%/theme.toml}; printf '%s\n' "${f##*/}"; }; done; done | jq -Rsc 'split("\n") | map(select(. != "")) | unique'
}

# Read one byte past the limit. Preserve final newlines and count bytes even under a multibyte locale.
kata_source() {
  local LC_ALL=C
  kata_src=$(head -c 200001 "$1" | tr '\000' '\001' && printf x) || return 1
  kata_src=${kata_src%x}
  (( ${#kata_src} <= 200000 ))
}

# kata_read <file>: kata_json, kata_ok, and kata_seen, a mark of exactly this text.
kata_from=""
kata_read() {
  local read names m typed='{}' line call src
  kata_from=$1
  local oversize=false
  if kata_source "$1"; then src=$kata_src; else src=""; oversize=true; fi
  printf '%s' "$src" > "${kata_tmp:?}/source" || return 1
  kata_seen=$(cksum <<< "$src"); kata_seen=${kata_seen%% *}
  read=$(jq -Rsc --argjson oversize "$oversize" --argjson known "$kata_words" --argjson version "$kata_version" --argjson themes "$(kata_themes)" \
    --argjson areas "$(jq -cn --arg a "$kata_areas" '$a | split(" ")')" --arg file "$1" --argjson apps "$(jq -cn --arg a "$kata_apps" '$a | split(" ")')" \
    --argjson builtins "$(jq -cn --arg a "$takumi_builtin_apps" '$a | split(" ")')" \
    --argjson shows '["battery","brightness","volume","wifi","bluetooth","night light","do not disturb","power saver","theme","time"]' "$kata_jq_line$kata_jq_read" <<< "$src") || return 1
  # Only the commands it uses are read, not all of them.
  names=$(jq -r '[.steps[], .items[].steps[]?] | map(if .cmd then .cmd[0:2] else (.text | split(" ") | .[1:3], [.[1], "main"]) end | map(. // "main") | join("/")) | unique[]' <<< "$read")
  # shellcheck disable=SC2086  # names of commands, none with a space
  m=$(takumi --manifest $names no/one)
  while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    declare -F routine_call >/dev/null || { . "${BASH_SOURCE[0]%/*}/intent.sh"; . "${BASH_SOURCE[0]%/*}/routine.sh"; }
    call=$(routine_call "$m" "$line")
    typed=$(jq -c --arg l "$line" --argjson c "$call" '.[$l] = $c' <<< "$typed")
  done < <(jq -r '[.steps[], .items[].steps[]?] | map(select(.cmd == null) | .text) | unique[]' <<< "$read")
  kata_json=$(jq -c --argjson manifest "$m" --argjson typed "$typed" "$undo_jq$kata_jq_judge" <<< "$read") || return 1
  kata_ok=yes; [[ "$(jq '.errors | length' <<< "$kata_json")" == 0 ]] || kata_ok=no
}

# --- Saying it ---
kata_area() {  # -v <variable> <area>
  case "$3" in display) words -v "$2" "Display" ;; power) words -v "$2" "Power" ;; wifi) words -v "$2" "Wi-Fi" ;; bluetooth) words -v "$2" "Bluetooth" ;; sound) words -v "$2" "Sound" ;;
    focus) words -v "$2" "Focus" ;; theme) words -v "$2" "Theme" ;; apps) words -v "$2" "Apps" ;; files) words -v "$2" "Files" ;; *) printf -v "$2" '%s' "$3" ;; esac
}
kata_areas_said() {  # <variable> <area…>
  local __k_v=$1 __k_all="" __k_a __k_one; shift
  for __k_a in "$@"; do kata_area -v __k_one "$__k_a"; __k_all+="${__k_all:+, }$__k_one"; done
  printf -v "$__k_v" '%s' "$__k_all"
}
kata_app_said() {  # <variable> <kind>
  case "$2" in browser) words -v "$1" "Browser" ;; mail) words -v "$1" "Mail" ;; terminal) words -v "$1" "Terminal" ;; editor) words -v "$1" "Editor" ;; pdf) words -v "$1" "PDFs" ;;
    images) words -v "$1" "Images" ;; video) words -v "$1" "Video" ;; music) words -v "$1" "Music" ;; table) words -v "$1" "Table" ;; files) words -v "$1" "Files" ;;
    bible) words -v "$1" "Folio KJV" ;; deck) words -v "$1" "Audio Deck" ;; health) words -v "$1" "Computer Health" ;; movein) words -v "$1" "Move in" ;;
    settings) words -v "$1" "Quick settings" ;; studio) words -v "$1" "Capture Studio" ;;
    *) words -v "$1" "$(printf '%s' "${2:0:1}" | tr 'a-z' 'A-Z')${2:1}" ;; esac
}
# kata_say <variable> <word> <value> [the line, and what its command does]: a step in plain words.
kata_say() {
  local __k=$1 __k_x="" __k_y=""
  case "$2:$3" in
    "power saver:on") words -v "$__k" "Turn power saver on" ;;     "power saver:off") words -v "$__k" "Turn power saver off" ;;
    "night light:on") words -v "$__k" "Turn the night light on" ;; "night light:off") words -v "$__k" "Turn the night light off" ;;
    "wifi:on") words -v "$__k" "Turn Wi-Fi on" ;;                  "wifi:off") words -v "$__k" "Turn Wi-Fi off" ;;
    "bluetooth:on") words -v "$__k" "Turn Bluetooth on" ;;         "bluetooth:off") words -v "$__k" "Turn Bluetooth off" ;;
    "do not disturb:on") words -v "$__k" "Turn do not disturb on" ;; "do not disturb:off") words -v "$__k" "Turn do not disturb off" ;;
    brightness:*) words -v "$__k" "Set the brightness to {n}%" n="$3" ;;
    volume:*) words -v "$__k" "Set the volume to {n}%" n="$3" ;;
    quiet:*) words -v "$__k" "Hold messages for {n} minutes" n="$3" ;;
    theme:*) words -v "$__k" "Change the theme to {name}" name="$3" ;;
    open:*) kata_app_said __k_x "$3"; words -v "$__k" "Open {name}" name="$__k_x" ;;
    close:*) kata_app_said __k_x "$3"; words -v "$__k" "Close {name}" name="$__k_x" ;;
    "empty trash:"*) words -v "$__k" "Empty the Trash" ;;
    "keep "*) __k_x=${3%%$'\x1e'*} __k_y=${3#*$'\x1e'}
      case "$2" in
        "keep add number") words -v "$__k" "Add {n} to {name}" n="$__k_x" name="$__k_y" ;;
        "keep add list") words -v "$__k" "Add “{text}” to {name}" text="$__k_x" name="$__k_y" ;;
        "keep take number") words -v "$__k" "Take {n} from {name}" n="$__k_x" name="$__k_y" ;;
        "keep set "*) words -v "$__k" "Set {name} to {value}" name="$__k_y" value="$__k_x" ;;
        "keep clear-ticked list") words -v "$__k" "Take what is ticked out of {name}" name="$__k_y" ;;
        "keep tick list") words -v "$__k" "Tick “{text}”" text="$__k_x" ;;
        "keep untick list") words -v "$__k" "Untick “{text}”" text="$__k_x" ;;
        "keep drop list") words -v "$__k" "Take “{text}” out of {name}" text="$__k_x" name="$__k_y" ;;
        *) words -v "$__k" "Empty {name}" name="$__k_y" ;;
      esac ;;
    *) words_as_is __k_x "${5%%[:;]*}"; __k_y=${4#takumi }; printf -v "$__k" '%s' "${__k_x:+$__k_x · }$__k_y" ;;
  esac
}
# kata_wrong <code> <got> <near> <area> <step> <kind> <example>: sets kata_why, what is wrong, and kata_fix, what to do.
# Every code has both (test/kata).
kata_wrong() {
  local code=$1 got=$2 near=$3 area=$4 step=$5 kind=$6 example=$7 a="" all="" x
  [[ -z "$area" ]] || kata_area -v a "$area"
  case "$code" in
    no-name) words -v kata_why "A kata starts with what it is and its name"; words -v kata_fix "Write it on the first line, such as: {example}" example='plan "Movie night"' ;;
    two-names) words -v kata_why "A file holds one plan or one app"; words -v kata_fix "Put the other one in a file of its own" ;;
    misplaced) words -v kata_why "“{got}” does not belong here" got="$got"; words -v kata_fix "Steps and limits go under the plan or app, two spaces in; words of your own start at the edge" ;;
    newer) words -v kata_why "This was written for a newer Kata"; words -v kata_fix "Update Takumi, then open it again" ;;
    too-long) words -v kata_why "This is longer than a kata can be"; words -v kata_fix "Make two katas of it" ;;
    unknown-area) words -v kata_why "“{got}” is not something a kata can touch" got="$got"
      if [[ -n "$near" ]]; then words -v kata_fix "Did you mean “{near}”?" near="$near"; else words -v kata_fix "Choose from: {list}" list="${kata_areas// /, }"; fi ;;
    no-limits) words -v kata_why "It does not say what it may change"; words -v kata_fix "Add a line under its name: {example}" example="may change $area" ;;
    outside-limits) words -v kata_why "“{step}” changes {area}, which this kata may not" step="$step" area="$a"; words -v kata_fix "Take it out, or add {area} to what it may change" area="$area" ;;
    never-touch) words -v kata_why "“{step}” changes {area}, which this kata promises never to touch" step="$step" area="$a"; words -v kata_fix "Take that line out" ;;
    unknown-word) words -v kata_why "Kata does not know “{got}”" got="$got"
      if [[ -n "$near" ]]; then words -v kata_fix "Did you mean “{near}”?" near="$near"; else words -v kata_fix "takumi kata words lists what it knows. To teach it your own, write “to {got}” at the edge, and its steps under it" got="$got"; fi ;;
    unknown-show | unknown-control) words -v kata_why "An app cannot show “{got}” like that" got="$got"
      if [[ -n "$near" ]]; then words -v kata_fix "Did you mean “{near}”?" near="$near"
      else case "$kind" in slider) all="brightness, volume" ;; switch) all="wifi, bluetooth, night light, do not disturb, power saver" ;; *) all="battery, brightness, volume, wifi, bluetooth, night light, do not disturb, power saver, theme, time" ;; esac
        words -v kata_fix "Choose from: {list}" list="$all"; fi ;;
    bad-value) if [[ -n "$got" ]]; then words -v kata_why "“{word}” cannot take “{got}”" word="$kind" got="$got"; else words -v kata_why "“{word}” needs something after it" word="$kind"; fi
      if [[ -n "$near" ]]; then words -v kata_fix "Did you mean “{near}”?" near="$near"
      else case "$kind" in
        brightness) words -v kata_fix "It takes a number from {least} to 100, such as: {example}" least=1 example="$example" ;;
        volume) words -v kata_fix "It takes a number from {least} to 100, such as: {example}" least=0 example="$example" ;;
        quiet) words -v kata_fix "It takes minutes, such as: {example}" example="$example" ;;
        open | close)
          all=$kata_apps
          if [[ "$kind" == open ]]; then
            local app
            for app in $takumi_builtin_apps; do [[ " $all " == *" $app "* ]] || all+=" $app"; done
          fi
          words -v kata_fix "It takes one of these: {list}" list="${all// /, }" ;;
        theme) words -v kata_fix "It takes a theme you have: takumi theme list" ;;
        wifi | bluetooth | "night light" | "do not disturb" | "power saver") words -v kata_fix "It takes one of these: {list}" list="on, off" ;;
        *) words -v kata_fix "Write it like this: {example}" example="$example" ;; esac; fi ;;
    unknown-if) words -v kata_why "Kata cannot ask “{got}”" got="$got"
      if [[ " $got " == *" and "* || " $got " == *" or "* || " $got " == *" between "* ]]; then words -v kata_fix "Ask one thing on a line, and put a second if under the first"
      else words -v kata_fix "It can ask: {list}" list="battery below 40, plugged in, on battery, wifi is on, time is after 18:00, glasses is 8"; fi ;;
    bad-remember) words -v kata_why "An app remembers a number, words or a list, by a name of one word"; words -v kata_fix "Write it like this: {example}" example='remember water as 0, remember name as "Ada", remember tasks as a list' ;;
    not-remembered) words -v kata_why "This app remembers nothing called “{got}”" got="$got"
      if [[ -n "$near" ]]; then words -v kata_fix "Did you mean “{near}”?" near="$near"; else words -v kata_fix "Add a line under its name: {example}" example="remember ${got:-tasks} as 0"; fi ;;
    bad-keep) words -v kata_why "Kata cannot do “{got}”" got="$got"; words -v kata_fix "Choose from: {list}" list='add 1 to water, take 1 from water, set water to 0, add "Milk" to shopping, clear shopping, clear ticked shopping' ;;
    wrong-keep) words -v kata_why "“{got}” does not go with what {name} holds" got="$got" name="$example"
      case "$kind" in number) all="show $example, progress $example of 8, add 1 to $example, take 1 from $example, set $example to 0" ;; text) all="show $example, set $example to \"Ada\", clear $example" ;; *) all="list $example, show $example, add \"Milk\" to $example, clear $example, clear ticked $example" ;; esac
      words -v kata_fix "Choose from: {list}" list="$all" ;;
    no-into) words -v kata_why "“{got}” does not say where what is typed goes" got="$got"
      if [[ "$kind" == choice ]]; then words -v kata_fix "Write it like this: {example}" example="choice \"$got\" into color"
      else words -v kata_fix "Write it like this: {example}" example="field \"$got\" into tasks"; fi ;;
    bad-progress) words -v kata_why "“{got}” does not say how far there is to go" got="$got"; words -v kata_fix "Write it like this: {example}" example="progress water of 8" ;;
    otherwise-alone) words -v kata_why "“otherwise” needs an “if” right before it"; words -v kata_fix "Put it straight after the lines of that if, as far in as the if" ;;
    indent) words -v kata_why "The lines under “{got}” cannot belong to it" got="$got"; words -v kata_fix "Start them as far in as the line above" ;;
    empty-block) words -v kata_why "Nothing is written under “{got}”" got="$got"; words -v kata_fix "Write its lines below it, two spaces further in" ;;
    calls-itself) words -v kata_why "“{got}” uses itself, so it would never end" got="$got"; words -v kata_fix "Take the line that leads back to it out" ;;
    word-taken) words -v kata_why "“{got}” means something already" got="$got"; words -v kata_fix "Give your word another name" ;;
    bad-word) words -v kata_why "“{got}” cannot be a word" got="$got"; words -v kata_fix "Write it like this: {example}" example='to dim to {level}' ;;
    unknown-blank) words -v kata_why "Nothing fills in “{got}”" got="$got"; if [[ "$kind" == text ]]; then x=${got#\{}; words -v kata_fix "Add a line under its name: {example}" example="remember ${x%\}} as 0"
      else words -v kata_fix "Put it in the word's first line too, or write what you mean"; fi ;;
    not-last) words -v kata_why "“{step}” cannot be taken back, and steps after it can" step="$step"; words -v kata_fix "Move it to the end, so everything before it can still go back" ;;
    unlabelled) words -v kata_why "“{got}” does not say what it changes, so a kata cannot run it" got="$got"; words -v kata_fix "Use one of the words that takumi kata words lists" ;;
    asks) words -v kata_why "“{got}” has something to ask you as it runs" got="$got"; words -v kata_fix "Run it yourself, outside the kata" ;;
    not-allowed) words -v kata_why "A kata may not run “{got}”" got="$got"; words -v kata_fix "Run it yourself, outside the kata" ;;
    other-program) words -v kata_why "“{got}” is a program, and a kata runs only Takumi's own commands" got="$got"; words -v kata_fix "Use one of the words that takumi kata words lists" ;;
    no-loops) words -v kata_why "A kata does not repeat, so that it always ends"; words -v kata_fix "Write the step once for each time you need it" ;;
    say-otherwise) words -v kata_why "Kata says “otherwise” where other languages say “else”"; words -v kata_fix "Write it like this: {example}" example=otherwise ;;
    only-in-app) words -v kata_why "“{got}” is for an app, and this is a plan" got="$got"; words -v kata_fix "Start the file with: {example}" example='app "Evening corner"' ;;
    step-in-app) words -v kata_why "“{got}” needs a button around it" got="$got"; words -v kata_fix "Write a button line, and this under it, two spaces further in" ;;
    unknown-item)
      if [[ "$kind" == choice ]]; then
        words -v kata_why "“{name}” needs 2 to 8 distinct options" name="$got"
        words -v kata_fix "Write it like this: {example}" example='option "Red"'
      else
        words -v kata_why "An app does not know “{got}”" got="$got"
        words -v kata_fix "An app is made of these lines: {list}" list="text, metric, show, slider, switch, button, field, choice, list, progress, remember, row, grid, section"
      fi ;;
    no-quotes) words -v kata_why "The words after “{got}” go in quotes" got="$got"; words -v kata_fix "Write it like this: {example}" example="$example" ;;
    undo-alone) words -v kata_why "“undo” stands alone in its button"; words -v kata_fix "Give undo a button of its own" ;;
    no-steps) words -v kata_why "It does nothing yet"; words -v kata_fix "Add a step under its name, such as: {example}" example="brightness 40" ;;
    *) kata_why=$code kata_fix="" ;;
  esac
}

# --- What is so now ---
kata_now() {  # <reading>: on or off, a number, a name; nothing when it cannot be told
  local v="" l=${BASH_SOURCE[0]%/*}
  case "$1" in
    battery) declare -F power_battery >/dev/null || . "$l/power.sh"; v=$(power_battery); printf '%s' "${v%% *}" ;;
    plugged) declare -F power_source >/dev/null || . "$l/power.sh"; if [[ "$(power_source)" == battery ]]; then printf off; else printf on; fi ;;
    brightness) v=$(takumi display brightness get eDP-1 2>/dev/null) || v=""
      if [[ -z "$v" ]]; then declare -F display_ddc_get >/dev/null || . "$l/display.sh"; v=$(display_ddc_get 2>/dev/null) || v=""; fi; printf '%s' "$v" ;;
    volume) declare -F audio_level >/dev/null || . "$l/audio.sh"; v=$(audio_level sink) || v=""; [[ "$v" == *yes ]] && v=0; printf '%s' "${v%% *}" ;;
    wifi) if [[ "$(nmcli radio wifi 2>/dev/null)" == enabled ]]; then printf on; else printf off; fi ;;
    bluetooth) declare -F bt_on >/dev/null || . "$l/bluetooth.sh"; if bt_on; then printf on; else printf off; fi ;;
    "night light") declare -F display_nightlight_mode >/dev/null || . "$l/display.sh"; if [[ "$(display_nightlight_mode)" == off ]]; then printf off; else printf on; fi ;;
    "do not disturb") if [[ -f "$HOME/.local/state/takumi/dnd" ]]; then printf on; else printf off; fi ;;
    "power saver") declare -F power_profile_now >/dev/null || . "$l/power.sh"; if [[ "$(power_profile_now)" == power-saver ]]; then printf on; else printf off; fi ;;
    theme) cat "$HOME/.config/takumi/theme" 2>/dev/null | tr -d '\n' || true ;;
    time) printf '%s' "${TAKUMI_KATA_TIME:-$(date +%H:%M)}" ;;
  esac
}
# kata_facts <kata JSON>: {"battery": "80", …} for every question it asks, asked once: what you saw is what runs.
kata_facts() {
  local k out='{}'
  while IFS= read -r k; do [[ -z "$k" ]] || out=$(jq -c --arg k "$k" --arg v "$(kata_now "$k")" '.[$k] = $v' <<< "$out"); done \
    < <(jq -r '[.every[].guards[] | select(.if != "memory") | if .if == "state" then .of else .if end] | unique[]' <<< "$1")
  jq -c --slurpfile h "$kata_tmp/held" '. + {memory: ($h[0] | map_values(.n))}' <<< "$out"
}
# --- What an app remembers ---
# One file for each app, ~/.local/share/takumi/kata/<name>.json, yours to read: {v, n: the last number given, values: {<name>:
# a number, words, or [{id, text, done}]}, was: [{id, name, old, new}]}. was is how a change goes back. Your katas and
# Takumi's examples go by their name, so your copy goes on where the example was; one from elsewhere also by its folder.
kata_kept_in() {  # <file>: where what it remembers is
  local n d; n=$(basename "$1" .kata); d=$(cd "$(dirname "$1")" 2>/dev/null && pwd) || d=""
  if [[ "$d" != "$kata_dir" && "$d" != "$(kata_examples || true)" ]]; then d=$(cksum <<< "$d"); n+="-${d%% *}"; fi
  printf '%s' "$HOME/.local/share/takumi/kata/$n.json"
}
# Show and keep must agree on when to start over. Only a successful change may replace unreadable data.
kata_saved() {
  kata_data=/dev/null kata_recovery=""
  [[ -e "$1" ]] || return 0
  if [[ -f "$1" ]] && jq -es '
    def whole: type == "number" and . >= 0 and floor == .;
    def value: whole or type == "string" or
      (type == "array" and all(.[]; (.id | whole) and (.text | type == "string") and (.done | type == "boolean")));
    length == 1 and (.[0] | type == "object" and (.n | whole) and
      (.values | type == "object" and all(.[]; value)) and
      ((.was // []) | type == "array" and all(.[]; (.id | whole) and (.name | type == "string") and has("old") and has("new"))))
    ' "$1" >/dev/null 2>&1; then
    kata_data=$1
  else
    words -v kata_recovery "Saved data could not be read. Showing starting values. Kata will keep a backup before saving changes."
  fi
}
# kata_hold <file> <what it remembers, from kata_json>: write {<name>: {kind, value, n}} to a private file.
# A full list can exceed the system limit for a single argument. n is what a question asks and a
# line says of it: the number, how many of a list are not ticked, how long the words are. A value of another kind than the
# file now says starts again; it stays in its file until something is written over it.
kata_hold() {
  if [[ "$2" == '[]' || "$2" == null ]]; then kata_recovery=""; echo '{}' > "$kata_tmp/held"; return; fi
  kata_saved "$(kata_kept_in "$1")"
  jq -c --slurpfile k "$kata_data" '
    ($k[0].values // {}) as $v | [.[] | ($v[.name] // null) as $now
      | (if $now != null and ($now | type) == ({number: "number", text: "string", list: "array"}[.kind]) then $now else .start end) as $value
      | {key: .name, value: {kind, value: $value, n: (if .kind == "number" then $value elif .kind == "list" then ([$value[] | select(.done | not)] | length) else ($value | length) end)}}] | from_entries' <<< "$2" > "$kata_tmp/held"
}
# jq: whether a step's questions are all answered yes. A question that cannot be told (no battery) is a no both ways.
# shellcheck disable=SC2016
kata_jq_now='def answer($f): (if .if == "battery" then ($f.battery // "") as $b | if $b == "" then null elif .op == "below" then ($b | tonumber) < .n else ($b | tonumber) > .n end
    elif .if == "plugged" then ($f.plugged == "on") == .is
    elif .if == "state" then $f[.of] == .is
    elif .if == "memory" and .op == "text" then $held[0][.of].value == .value
    elif .if == "memory" then ($f.memory[.of] // 0) as $v | (if .other then $f.memory[.other] else .n end) as $n
      | if .op == "above" then $v > $n elif .op == "below" then $v < $n else $v == $n end
    else if .op == "after" then $f.time >= .at else $f.time < .at end end) as $a | if $a == null then false elif .not then ($a | not) else $a end;
  def runs_now($f): all(.guards[]; answer($f));

  # Guards choose branches from the initial snapshot. Within one button, a calculation
  # sees the numeric effects of preceding active steps, never those of another button.
  def solve($m):
    def number: if type == "string" then $m[.] else . end;
    (.calc.left | number) as $a | (.calc.right | number) as $b
    | (if .calc.op == "+" then $a + $b elif .calc.op == "-" then $a - $b
       elif .calc.op == "*" then $a * $b elif .calc.op == "/" then (if $b == 0 then null else ($a / $b | floor) end)
       else $a end) as $result
    | .inputs = [$m[.args[1]], $a, $b]
    | if $result == null or $result < 0 or $result > 999999 then
        .blocked = (if $result == null then "division" else "range" end) | .cmd = "" | .args = []
      else .args[3] = ($result | tostring)
        | .cmd = (["takumi", .group, .name] + (.args | map(@sh)) | join(" "))
        | .say += (" = " + .args[3])
      end;
  def resolve($initial):
    if any(.[]; .calc) then
      reduce .[] as $s ({out: []};
        if .owner != $s.owner then .owner = $s.owner | .values = $initial else . end
        | .values as $m
        | ($s | if .runs and .calc then solve($m) else . end) as $r
        | if $r.owner and $r.runs and $r.numeric and ($r.blocked | not) then
            $r.args as $args | ($args[3] | tonumber) as $x
            | .values[$args[1]] |= (if $args[2] == "add" then [999999, . + $x] | min
                elif $args[2] == "take" then [0, . - $x] | max else $x end)
          else . end
        | .out += [$r]) | .out
    else . end;'
kata_question() {  # <variable> <guard JSON fields: if op n is of at not>
  local __k=$1 __k_x="" __k_s=$5
  case "$2:$3" in
    battery:below) if [[ "$8" == true ]]; then words -v "$__k" "only when the battery is at {n}% or more" n="$4"; else words -v "$__k" "only when the battery is below {n}%" n="$4"; fi ;;
    battery:above) if [[ "$8" == true ]]; then words -v "$__k" "only when the battery is at {n}% or less" n="$4"; else words -v "$__k" "only when the battery is above {n}%" n="$4"; fi ;;
    plugged:*) if [[ "$5$8" == truetrue || "$5$8" == falsefalse ]]; then words -v "$__k" "only on battery"; else words -v "$__k" "only when plugged in"; fi ;;
    time:after) if [[ "$8" == true ]]; then words -v "$__k" "only before {time}" time="$7"; else words -v "$__k" "only from {time}" time="$7"; fi ;;
    time:before) if [[ "$8" == true ]]; then words -v "$__k" "only from {time}" time="$7"; else words -v "$__k" "only before {time}" time="$7"; fi ;;
    memory:above) if [[ "$8" == true ]]; then words -v "$__k" "only when {name} is {n} or less" name="$6" n="$4"; else words -v "$__k" "only when {name} is above {n}" name="$6" n="$4"; fi ;;
    memory:below) if [[ "$8" == true ]]; then words -v "$__k" "only when {name} is {n} or more" name="$6" n="$4"; else words -v "$__k" "only when {name} is below {n}" name="$6" n="$4"; fi ;;
    memory:*) if [[ "$8" == true ]]; then words -v "$__k" "only when {name} is not {n}" name="$6" n="$4"; else words -v "$__k" "only when {name} is {n}" name="$6" n="$4"; fi ;;
    *) kata_control __k_x "$6"; if [[ "$8" == true ]]; then if [[ "$5" == on ]]; then __k_s=off; else __k_s=on; fi; fi
       if [[ "$__k_s" == on ]]; then words -v "$__k" "only while {what} is on" what="$__k_x"; else words -v "$__k" "only while {what} is off" what="$__k_x"; fi ;;
  esac
}
kata_control() {  # <variable> <reading>: its name on a control
  case "$2" in battery) words -v "$1" "Battery" ;; brightness) words -v "$1" "Brightness" ;; volume) words -v "$1" "Volume" ;; wifi) words -v "$1" "Wi-Fi" ;; bluetooth) words -v "$1" "Bluetooth" ;;
    "night light") words -v "$1" "Night light" ;; "do not disturb") words -v "$1" "Do not disturb" ;; "power saver") words -v "$1" "Power saver" ;; theme) words -v "$1" "Theme" ;; time) words -v "$1" "Time" ;; *) printf -v "$1" '%s' "$2" ;; esac
}

# kata_shown: kata_json with every sentence said: {ok, kind, name, from, seen, may: [{id, name}], never, all, steps: [{say, cmd,
# runs, when, via, how, stays, risk}], items, errors: [{line, code, message, fix, put}]}. Reads what is so now for the questions.
kata_shown() {
  local facts i say line said='[]' errs='[]' ctl='{}' when stays g us=$'\x1f' rows areas='{}' a w v cmd sum st ln code got near area step kind ex put
  kata_hold "$kata_from" "$(jq -c .memory <<< "$kata_json")" || return 1
  facts=$(kata_facts "$kata_json")
  rows=$(jq -r --arg u "$us" '.every[] | [.w, .v, .cmd, .summary, .stays, (.guards | map([.if, (.op // ""),
    (if .op == "text" then .value | @base64 else (.other // .n // "" | tostring) end),
    (.is | if . == null then "" else tostring end), (.of // ""), (.at // ""), (.not // false | tostring)] | join("|")) | join(";"))] | join($u)' <<< "$kata_json")
  while IFS=$us read -r w v cmd sum st g; do
    [[ -n "$w" ]] || continue
    kata_say say "$w" "$v" "$cmd" "$sum"; words_as_is stays "$st"; when=""
    while IFS='|' read -r -d ';' i a line ln code got near; do
      [[ -n "$i" ]] || continue
      if [[ "$a" == text ]]; then line=$(jq -Rr '@base64d | @json' <<< "$line"); fi
      kata_question area "$i" "$a" "$line" "$ln" "$code" "$got" "$near"; when+="${when:+ · }$area"
    done <<< "$g;"
    printf '%s%s%s%s%s\n' "$say" "$us" "$stays" "$us" "$when"
  done <<< "$rows" > "${kata_tmp:?}/said"
  said=$(jq -Rsc --arg u "$us" 'split("\n") | map(select(. != "") | split($u) | {say: .[0], stays: .[1], when: .[2]})' < "$kata_tmp/said")
  : > "$kata_tmp/errs"
  while IFS=$us read -r ln code got near area step kind ex put; do
    [[ -n "$ln" ]] || continue
    [[ -z "$step" ]] || step=$(jq -r --argjson i "$step" '.[$i].say' <<< "$said")
    kata_wrong "$code" "$got" "$near" "$area" "$step" "$kind" "$ex"
    printf '%s\n' "$ln$us$code$us$kata_why$us$kata_fix$us$put" >> "$kata_tmp/errs"
  done < <(jq -r --arg u "$us" '.errors[] | [(.line | tostring), .code, (.with.got // ""), (.with.near // ""), (.with.area // ""), (.with.step // "" | tostring), (if .code == "bad-value" then .with.word else .with.kind // "" end), (.with.example // ""), (.put // "")] | join($u)' <<< "$kata_json")
  # Columns are one-based Unicode positions, ending just beyond the instruction. Keep comments outside a replacement.
  errs=$(jq -Rsc --arg u "$us" --rawfile source "$kata_tmp/source" "$kata_jq_line"'
    ($source | split("\n")) as $lines | split("\n") | map(select(. != "") | split($u) | {line: (.[0] | tonumber), code: .[1], message: .[2], fix: .[3], put: (if .[4] == "" then null else .[4] end)}
      | ($lines[.line - 1] // "" | bare) as $raw | ($raw | match("^\\s*").length) as $indent
      | . + {column: ($indent + 1), endColumn: ($indent + ($raw | trim | length) + 1), source: ($raw | trim)})' < "$kata_tmp/errs")
  for a in $kata_areas; do kata_area -v w "$a"; printf '%s\t%s\n' "$a" "$w"; done > "$kata_tmp/areas"
  for a in battery brightness volume wifi bluetooth "night light" "do not disturb" "power saver" theme time; do kata_control w "$a"; printf '%s\t%s\n' "$a" "$w"; done > "$kata_tmp/controls"
  printf '%s' "$errs" > "$kata_tmp/diagnostics"
  printf '%s' "$said" > "$kata_tmp/descriptions"
  jq -c --slurpfile descriptions "$kata_tmp/descriptions" --slurpfile diagnostics "$kata_tmp/diagnostics" --argjson f "$facts" --slurpfile held "$kata_tmp/held" --arg recovery "$kata_recovery" --arg seen "$kata_seen" --rawfile areas "$kata_tmp/areas" --rawfile controls "$kata_tmp/controls" "$kata_jq_now"'
    def table: split("\n") | map(select(. != "") | split("\t") | {key: .[0], value: .[1]}) | from_entries;
    def mark($line): $seen + "@" + ($line | tostring) + ":" + (map(if .inputs then (.inputs | tostring) elif .runs then "1" else "0" end) | join(""));
    def preview:
      map(select(.runs)) as $active
      | {commands: [$active[].cmd], touches: ([$active[].touches[]?] | unique),
         partial: [$active[] | select(.how == "part") | .line], manual: [$active[] | select(.how == "hand") | .line],
         irreversible: [$active[] | select(.how == "never") | .line], undoable: [$active[] | select(.how == "back") | .line]};
    $descriptions[0] as $said | $diagnostics[0] as $errs
    | ($areas | table) as $a | ($controls | table) as $c
    | (.every | map($said[.i] + {cmd, risk, how, via, line, at, touches, runs: runs_now($f), group, name, args, bad, owner, calc,
          numeric: (.w | IN("keep add number", "keep take number", "keep set number"))})
        | resolve($f.memory) | map(del(.owner, .calc, .numeric))) as $e
    | (.button.line // 0) as $origin
    | (.steps | length) as $n
    | {ok: ($errs == []), kind, name, from, seen: ($e | mark($origin)), may: ((.may // []) | map({id: ., name: ($a[.] // .)})), never: (.never | map({id: ., name: ($a[.] // .)})), all, words: [.words[].name], memory: $held[0], recovery: $recovery,
       # Allowed and never used: right, but a promise wider than it needs to be.
       unused: (if $errs == [] then [((.may // []) - [.every[].touches[]?])[] | {id: ., name: ($a[.] // .)}] else [] end),
       steps: $e[0:$n], preview: (if $errs == [] and .kind == "plan" then $e[0:$n] | preview else null end),
       items: (reduce .items[] as $it ({at: $n, out: []}; ($it.steps // [] | length) as $k
          | ($e[.at:.at + $k]) as $slice
          | .out += [($it | del(.steps)) + {seen: ($slice | mark($it.line))} + (if $it.of then {label: ($c[$it.of] // $it.of)} else {} end) + (if $it.kind == "button" then {steps: $slice, preview: (if $errs == [] and ($it.undo | not) then $slice | preview else null end), sure: any($slice[]; .how == "never" and .runs)} else {} end)] | .at += $k) | .out),
       errors: $errs}' <<< "$kata_json"
}

# Print the captured preview for both show and interactive confirmation. Do not reopen the source here.
kata_print() {
  local cmds=${cmds:-no} may never field it line r
  jq -r '.recovery | select(length > 0)' <<< "$shown" >&2
  jq -r '.name' <<< "$shown"
  [[ "$(jq -r .from <<< "$shown")" != agent ]] || words "Written by an agent"
  may=$(jq -r '.may | map(.name) | join(", ")' <<< "$shown"); never=$(jq -r '.never | map(.name) | join(", ")' <<< "$shown")
  [[ -z "$may" ]] || words "May change: {list}" list="$may"
  [[ -z "$never" ]] || words "Never touches: {list}" list="$never"
  echo
  row() {  # one step, from jq
    local mark=$1 say=$2 runs=$3 when=$4 how=$5 stays=$6 cmd=$7 at=$8 sub="" x
    if [[ "$runs" != true ]]; then mark="–"; fi
    printf '%s%2s  %s\n' "$at" "$mark" "$say"
    [[ -z "$when" ]] || sub=$when
    if [[ "$how" == never ]]; then words -v x "Cannot be taken back"; sub+="${sub:+ · }$x"; fi
    [[ -z "$stays" ]] || sub+="${sub:+ · }$stays"
    [[ -z "$sub" ]] || printf '%s    %s\n' "$at" "$sub"
    [[ $cmds == no ]] || printf '%s    %s\n' "$at" "$cmd"
  }
  rows() { local n=0 say runs when how stays cmd; while IFS=$'\x1f' read -r say runs when how stays cmd; do [[ -n "$say" ]] || continue; [[ "$runs" != true ]] || n=$((n + 1)); row "$n" "$say" "$runs" "$when" "$how" "$stays" "$cmd" "$1"; done; }
  field='map([.say, (.runs | tostring), .when, .how, .stays, .cmd] | join("\u001f"))[]'
  if [[ "$(jq -r .kind <<< "$shown")" == app ]]; then
    while IFS= read -r it; do
      case "$(jq -r .kind <<< "$it")" in
        section) jq -r '.text' <<< "$it" ;;
        text | metric) jq -jr 'if .caption then .caption + ": " else "" end' <<< "$it"
          line=$(jq -r --slurpfile h "$kata_tmp/held" '.text as $t | reduce ($h[0] | to_entries[]) as $e ($t; split("{" + $e.key + "}") | join(if $e.value.kind == "text" then $e.value.value else ($e.value.n | tostring) end))' <<< "$it")
          while IFS= read -r r; do [[ -z "$r" ]] || line=${line//"{$r}"/"$(kata_now "$r")"}; done < <(jq -r '.needs[]' <<< "$it"); printf '%s\n' "$line" ;;
        show | progress) if [[ "$(jq -r '.memory // false' <<< "$it")" == true ]]; then jq -r --slurpfile h "$kata_tmp/held" '$h[0][.of] as $m | "\(.label): \(if $m.kind == "text" then $m.value else $m.n end)\(if .most then " / \(.most)" else "" end)"' <<< "$it"
          else printf '%s: %s\n' "$(jq -r .label <<< "$it")" "$(kata_now "$(jq -r .of <<< "$it")")"; fi ;;
        field) jq -r '"[ \(.text) ]"' <<< "$it" ;;
        choice) jq -r --slurpfile h "$kata_tmp/held" '$h[0][.of].value as $v | .text + ": " + (.options | map(if . == $v then "[" + . + "]" else . end) | join(" / "))' <<< "$it" ;;
        list) jq -r --slurpfile h "$kata_tmp/held" '$h[0][.of].value[] | "[\(if .done then "x" else " " end)]  \(.text)"' <<< "$it" ;;
        slider | switch) printf '[%s]  %s\n' "$(jq -r .label <<< "$it")" "$(kata_now "$(jq -r .of <<< "$it")")" ;;
        button) printf '( %s )\n' "$(jq -r .text <<< "$it")"
          if [[ "$(jq -r '.undo // false' <<< "$it")" == true ]]; then printf '    '; words "Puts back what this app changed last"; else rows "  " < <(jq -r ".steps | $field" <<< "$it"); fi ;;
      esac
    done < <(jq -c '.items | range(0; length) as $i | .[$i] as $it
      | (if $it.layout.kind == "section" and ($i == 0 or .[$i-1].layout.line != $it.layout.line)
         then {kind: "section", text: $it.layout.title} else empty end), $it' <<< "$shown")
  else
    rows "" < <(jq -r ".steps | $field" <<< "$shown")
    if [[ "$(jq -r .all <<< "$shown")" == true ]]; then echo; words "If a step does not work, everything goes back"; fi
  fi
}

# --- Files ---
kata_slug() {  # <name>: the file's name for it
  local s; s=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//' | cut -c1-40)
  if [[ -z "$s" ]]; then
    # Non-Latin titles still need a stable desktop entry id.
    jq -en --arg name "$1" '$name | test("[\\p{L}\\p{N}]")' >/dev/null || return 1
    s=$(cksum <<< "$1"); s="kata-${s%% *}"
  fi
  printf '%s' "${s%-}"
}
kata_examples() { local d; for d in "${BASH_SOURCE[0]%/*}/../default/kata" /usr/share/takumi/default/kata; do [[ -d "$d" ]] && { (cd "$d" && pwd); return 0; }; done; return 1; }
# kata_file <name or path>: its file. A path has a slash or ends in .kata; a name is yours, then one of Takumi's examples.
kata_file() {
  local s d
  if [[ "$1" == */* || "$1" == *.kata ]] && [[ -f "$1" ]]; then (cd "$(dirname "$1")" && printf '%s/%s' "$(pwd)" "$(basename "$1")"); return 0; fi
  s=$(kata_slug "${1%.kata}") || return 1
  [[ -f "$kata_dir/$s.kata" ]] && { printf '%s' "$kata_dir/$s.kata"; return 0; }
  d=$(kata_examples) && [[ -f "$d/$s.kata" ]] && { printf '%s' "$d/$s.kata"; return 0; }
  return 1
}
kata_begin() {  # a folder of this run's own; the caller traps kata_end on EXIT
  command -v jq >/dev/null || { echo "Kata needs jq" >&2; exit 1; }
  kata_tmp=$(mktemp -d "${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/takumi-kata.XXXXXX")
}
kata_end() { [[ -z "${kata_tmp:-}" ]] || rm -rf "${kata_tmp:?}"; }
# kata_agent: the coding agent this runs under, or nothing: the one Takumi opened, or one started by hand.
kata_agent() {
  if [[ -n "${TAKUMI_AGENT:-}" ]]; then printf '%s' "$TAKUMI_AGENT"
  elif [[ -n "${CLAUDECODE:-}${CLAUDE_CODE_CHILD_SESSION:-}" ]]; then printf claude
  elif [[ -n "${CODEX_THREAD_ID:-}" ]]; then printf codex
  elif [[ "${TAKUMI_READER:-}" == model ]]; then printf ask; fi
}

# kata_lock <file> <tries, a tenth of a second each>: takes it, or status 1 while another has it; whoever has it removes it.
# bash itself makes the file, and only if there is none (set -C): some systems' mkdir lets two at once believe they made
# the same folder (uutils 0.8, on Ubuntu 26.04). One left by a process that is gone is cleared by one waiter only, the
# one that made <file>.clear, and only if it is still that process's. A file without a number was made a moment ago, and
# is nobody's to clear before a minute is over.
kata_lock() {
  local f=$1 most=$2 i=0 pid
  until __kata_make "$f"; do
    pid=$(cat "$f" 2>/dev/null) || pid=""
    if { if [[ -n "$pid" ]]; then ! kill -0 "$pid" 2>/dev/null; else __kata_old "$f"; fi; }; then
      if __kata_old "$f.clear"; then rm -f "${f:?}.clear"; fi
      if __kata_make "$f.clear"; then
        if [[ -e "$f" && "$(cat "$f" 2>/dev/null)" == "$pid" ]]; then rm -f "${f:?}"; fi
        rm -f "${f:?}.clear"
      fi
    fi
    i=$((i + 1)); (( i < most )) || return 1
    sleep 0.1
  done
}
__kata_make() { ( set -C; echo $$ > "$1" ) 2>/dev/null; }
__kata_old() { [[ -n "$(find "$1" -prune -mmin +1 2>/dev/null)" ]]; }

# --- Running and putting back ---
# A run is one file, $kata_state/<id>.json, written after every step, so that what was done can go back even when the run
# was cut short: {id, t, file, name, who, again, state: running|done|failed|stopped|undone|left, steps: [{say, cmd, undo, stays, after,
# state: done|failed|back|left}]}. undo and after are as in lib/changes.sh.
kata_write() {  # <record file> <jq filter> [jq arguments…]
  local f=$1 how=$2; shift 2
  jq -c "$@" "$how" "$f" > "$f.new" && mv -f "$f.new" "$f"
}
# A press that changed only what an app remembers has an m after its number, and its own $kata_runs: a day of ticks never
# pushes out the way back of a plan.
kata_records() {  # [m]: every run kept, the newest first; with a word, only those that end so ("" for plans)
  local f end=${1-m?}
  for f in "$kata_state"/*.json; do f=${f##*/}; if [[ "$f" =~ ^[0-9]+-[0-9]+${end}[.]json$ ]]; then printf '%s\n' "$f"; fi; done | sort -t - -k 1,1nr -k 2,2nr
}
# kata_next: the id of a run about to start, asked for while it holds the lock: the time, then a number, always after the
# newest one kept, also within one second or after the clock went back. Never a process number: those start over, and
# Undo would then take the run before for the last one.
kata_next() {
  local t n=1 last; t=$(date +%s)
  IFS= read -r last < <(kata_records) || last=""
  last=${last%.json}; last=${last%m}
  if [[ -n "$last" ]] && (( ${last%%-*} >= t )); then t=${last%%-*}; n=$((${last#*-} + 1)); fi
  printf '%s-%s' "$t" "$n"
}
kata_prune() { local f n m; for m in "" m; do n=0; while IFS= read -r f; do n=$((n + 1)); if (( n > kata_runs )); then rm -f "${kata_state:?}/${f:?}"; fi; done < <(kata_records "$m"); done; }
kata_last() {  # [file]: the newest run with something left to put back, its record; nothing when there is none
  local f
  while IFS= read -r f; do
    f=$kata_state/$f
    if jq -e --arg f "${1:-}" 'select($f == "" or .file == $f) | .state != "undone" and any(.steps[]; (.state == "done" or .state == "failed") and (.undo | startswith("takumi ")))' "$f" >/dev/null 2>&1; then printf '%s' "$f"; return 0; fi
  done < <(kata_records)
  return 1
}
# kata_put_back <record file>: every step still standing goes back, the last first. One that cannot does not stop the
# others: kata_left says each that stays, a line each, and kata_back counts those that went.
kata_put_back() {
  local rec=$1 i say undo after stays rc us=$'\x1f'
  kata_left="" kata_back=0
  while IFS=$us read -r i say undo after stays; do
    [[ -n "$i" ]] || continue
    words_as_is stays "$stays"
    if [[ "$undo" != "takumi "* ]]; then [[ "$undo" == nothing && -z "$stays" ]] || kata_left+="$say${stays:+ · $stays}"$'\n'; continue; fi
    rc=0
    # Nobody answers here: what puts a step back is the command's own way back, and it goes only while nobody has
    # changed the thing since (undo_run, lib/undo.sh).
    TAKUMI_CORE="" TAKUMI_UNDO_FILE="" undo_run "$undo" ${after:+"$after"} </dev/null >"$kata_tmp/back" 2>&1 || rc=$?
    case $rc in
      0) kata_back=$((kata_back + 1)); kata_write "$rec" '.steps[$i].state = "back"' --argjson i "$i"; [[ -z "$stays" ]] || kata_left+="$say · $stays"$'\n' ;;
      5) kata_write "$rec" '.steps[$i].state = "left"' --argjson i "$i"; words -v stays "changed again since, so left as it is"; kata_left+="$say · $stays"$'\n' ;;
      *) kata_write "$rec" '.steps[$i].state = "left"' --argjson i "$i"; stays=$(sed '/^[[:space:]]*$/d' "$kata_tmp/back" | tail -n 1 | tr -d '\000-\037'); kata_left+="$say · $stays"$'\n' ;;
    esac
  done < <(jq -r --arg u "$us" '.steps | to_entries | reverse[] | select(.value.state == "done" or .value.state == "failed") | [(.key | tostring), .value.say, .value.undo, .value.after, .value.stays] | join($u)' "$rec")
  kata_write "$rec" '.state = if $l == "" then "undone" else "left" end' --arg l "$kata_left"
  kata_left=${kata_left%$'\n'}
}

# Project discovery reads metadata only. A project is a separate, trusted program.
kata_projects="$kata_dir/projects"
kata_project() {
  local id=$1 dir pinned=false
  if [[ "$id" == "$kata_projects/"*/Main.qml ]]; then id=${id%/Main.qml}; id=${id#"$kata_projects/"}
  else id=${id#project:}; fi
  [[ "$id" =~ ^[a-z0-9-]+$ ]] || return 1
  dir=$kata_projects/$id
  [[ -d "$dir" && ! -L "$dir" && -f "$dir/Main.qml" && ! -L "$dir/Main.qml" && -f "$dir/project.json" && ! -L "$dir/project.json" ]] || return 1
  [[ ! -f "$HOME/.local/share/applications/takumi-project-$id.desktop" ]] || pinned=true
  jq -ces --arg folder "$dir" --arg id "$id" --argjson pinned "$pinned" '
    select(length == 1) | .[0] | select(.name | type == "string" and length > 0 and length <= 80 and (test("[[:cntrl:]]") | not))
    | {id: $id, name, folder: $folder, file: ($folder + "/Main.qml"), kind: "project", generated: (.generated == true), yours: true, pinned: $pinned}' "$dir/project.json"
}
