# Intent

Intent is Takumi's assistant. You type a sentence into the Core and it does
the work with Takumi's own commands, the ones the Palette and `takumi` run.
It has no shell, no files and no web. Anything above risk tier 0 waits until
you say yes, once, with every line it would run named.

Intent needs a model: Claude through Claude Code and your Claude account,
Claude through an Anthropic API key, OpenAI's GPT through an OpenAI API key,
or a model on this computer, where nothing you ask leaves it. Nothing is sent
anywhere until you choose one.

## What you see

A sentence with a space in it adds a row at the bottom of the Palette: the
sentence itself, "Ask the assistant". Preview is off by default. If you enable it,
after three words and a pause a "Will run"
line above the field shows the exact lines Intent would run first
(`takumi intent --plan`). Each preview sends the search to the model, any
search of three words or more and not only one meant for Intent, so the
Palette row "Assistant preview while you type" (`takumi intent preview
off`) turns it off; it writes `intent_preview = false` in
`~/.config/takumi/shell.toml`, which the shell watches.

The Palette skips typed Intent requests when saving ranking history.
Enter on it asks it as a
conversation in the Core:

1. The row says what is happening: "Thinking…", then each command as it
   starts, "takumi switch bluetooth…". Each step it leaves behind joins a
   thread above the row, the last five, joined by a line that runs down into
   the row. Close the Core and it carries on: the Core at rest shows a
   turning ring and the step it is on, and a press brings the thread back.
2. Risk 0 commands run at once, and the model reads what they print. One
   that asks something asks you right there, as it would from the Palette:
   "Keep this?" after the screen changes, or a Wi-Fi password, which the
   model never sees.
3. When the model is done and wants something riskier, one question names
   every line: "Run takumi install docker, then takumi power restart?"
   Enter runs them in that order; Esc runs none. When one of the lines is
   risk 2 the question has no default: Shift+Enter runs them, Enter alone
   does nothing. A command that talks, like
   `takumi install`, talks in the same place: its questions in the field, its
   password through the approval ([approvals.md](approvals.md)). One that
   needs a terminal opens in one.
4. The answer stays in the Core, whole, until Esc, with "Open in Ask" (Enter) under it. With the Core closed, a
   notice carries it and a press opens the conversation in Ask: "Bluetooth is off. Installed Docker; it works for
   you after you log out and back in."

What it proposes comes with its reason, in the assistant's own words, above the cards and in the transcript (`why`).

**Stop.** Esc or Stop ends the step that is running, with everything it started, within about a second; what had
already run stays, and is written down as interrupted with its way back. Closing Ask's window stops it too, unless
a change you approved is running: that one is finished without the window, and a notice says how it ended.

**Which commands it is shown.** Claude searches all of them. OpenAI, and a model on this computer, get those the
request is about (45 and 30 at most, `intent_choose`) and one tool that finds more (`find_commands`).

When something goes wrong the row says it in words: the assistant is not set
up, the key was refused, there is no internet, the model declined.

## Ask, the window

The same conversation has a window of its own, **Ask** (`takumi ask open`,
[routines.md](routines.md)): each step Intent proposes is a card with the
command in plain words, its exact line and its risk; a step above risk 0
waits there for **Approve** or **Skip**, one card at a time instead of one
question for all of them; what each step printed comes in under it, and the
conversations are the transcript's, including those asked in the Core. What
worked can be kept as a routine, to run again on demand or on a schedule.
With no engine set up, Ask offers "Use Claude for the assistant" instead of failing.

The window runs `takumi intent ask` as a conversation with
`TAKUMI_INTENT_STEPS=1`: the run then also says `run <id>` and `step <json>`
lines, and asks about each risky line on its own, in order (a skipped one
leaves the rest to their own answers; the first that fails stops the rest).
The transcript then has one `{asked: [line], approved}` per line. Without the
variable, nothing changes.

**Sources.** In the window, each result that ran goes back to the model as
"Step 2. …", and the model is told to end a sentence that rests on it with
`[2]`. The answer (`shell/apps/Ask/Answer.qml`) takes the numbers out of the
words and puts a small chip under the paragraph instead: the command's name
and how long ago it ran, "Wi-Fi networks · 12 s ago". A press shows its exact
line and what it printed; a command that only reads
(risk 0) has **Run again**, which runs the same line and shows its answer
fresh, with when it ran and whether it worked. A sentence that rests on a step
that failed keeps its chip, in red words, "Wi-Fi networks · did not work", and
the chip opens on how it ended: "Exited 3 · printed nothing". A number that names no step that ran is dropped. The transcript keeps
each step's number (`{ran, status, step}`), so a conversation read back shows
its sources too. Copy copies the words without the numbers. In the Core,
where there are no steps, the model is not told to cite.

**A finished conversation** reads as its words. What it did only to look
(risk 0 steps that worked, were not approved and declare no way back) folds
behind one quiet line, "Worked for 4 s", with the names of what it looked at
beside it; a press opens the receipts (`WorkFold.qml`). A change you approved,
a failure, a skipped step or one that waits never folds. A step that worked says nothing more than its name: no
"Done". What was asked sits in a grey bubble; its time, and Copy, **Edit
request** and **Keep as a routine**, show under the pointer or with the keys.
While it runs, the line beside the ring counts the seconds.

**Readings.** A conversation that ran `takumi health [area…]` draws what it
read under the answer (`Reading.qml`): Ask reads `takumi health --json` for
those areas again as it shows, and draws each as the Computer Health window
does, its name and word, its sentence, its figures in tabular numbers with the
unit dimmer than the value, marked "now", and what can be done ("Stop charging
at 80%"), which runs in Ask on a press. Only a status that waits on you
(amber) or failed (red) takes a colour. A conversation that ran `takumi system` or
`takumi system service <name>` draws the kernel or that service the same way,
with Restart, Stop and Start, each run through `takumi intent run --pressed`
([system.md](system.md#in-ask)).

**Changes.** Under a conversation that changed something: "Changed 2 things",
with **Undo** while any of it can be put back (`takumi intent undo --json
<id>`, below), "put back" once it is, and what cannot be taken back said so.
Under it, before you press Undo: what will not come back, what is yours to do
and what is gone, each once ([undo.md](undo.md)).
Undo says what it put back by the step's name, as the card does ("Put back:
Bluetooth"), and a change that could not be put back says which and why, in
words.

**Approving a change.** The card that waits says, before you answer, whether
the change can be put back, from its command's `undo:` line for the words it
would run: "Can be put back", "Goes back in part · Its data stays", "Undo
cannot put it back · Set the printer up again", "Cannot be taken back · The
message is sent" ([undo.md](undo.md)). Only a command that declares
`sudo: yes` adds "Asks for your password". A wait is amber once: the card's
rail and "Waits for you"; the card's rim and the field stay neutral, and the
field says the keys. After you approve, the answer is what the approved command
said (its last line) when the model's words were only the proposal; "Done."
only when nothing it ran said anything.

**Not set up.** A request that ends with exit 3 (no engine, no key, Claude
Code or the model missing) turns the page into the setup panel, and the reason
is said in the window's own words, pointing at its buttons ("There is no
OpenAI key yet. Choose Use an OpenAI key below") rather than the Palette's.
The history beside the conversation lists each one by a short title ("How
much space is free") over the first lines of its answer.

**The instant command.** While you type, the one Takumi command your words
already name shows under the field, found on this computer without the
assistant (`shell/apps/Ask/Instant.js`): "night light" is `takumi switch
nightlight`, "glass off" is `takumi switch glass off`, "battery" is `takumi
health battery`. It is offered only for a command of risk 0 that needs no
more than a choice its usage lists (`[on|off]`), shown as chips to press or
typed after it,
and only when no word is left over and no other command says it as well;
anything longer is the assistant's. **Tab** (or a press) runs it in Ask
through `takumi intent run`, which checks it again and writes it down as a
conversation of its own, so it is in the history and **Undo** puts it back;
Enter still asks the assistant.

## Talking

Hold `Super+Space`, or press "Talk to Takumi", and say it
([voice.md](voice.md)). What you said is written down on this computer by
dictation's speech model, and only the words go to Intent: the same request a
typed sentence makes, `takumi intent ask <words>`, sent to the service you
chose in the same way, with the same tools and the same questions before
anything risky. The sound of your voice is never sent: it stays in memory on
this computer and is deleted once written down. The answer comes back as
words, which the Core shows and, with spoken replies on, reads aloud with a
voice made on this computer.

## Setting it up

Type "assistant" in the Palette. Each row is a conversation in the Core, and
the one in use says "In use". In the first week, the empty Palette's "Set up
the assistant" row searches for them.

| Row | Runs |
|---|---|
| Use Claude for the assistant | `takumi intent setup claude` |
| Use an Anthropic API key for the assistant | `takumi intent setup anthropic` |
| Use OpenAI for the assistant | `takumi intent setup openai` |
| Use a model on this computer for the assistant | `takumi intent setup local` |

**Claude** uses Claude Code signed in with your Claude account, so a Claude
subscription works without a key. When Claude Code is missing it asks
"Install it from Anthropic?" and runs Anthropic's own installer
([setup](https://code.claude.com/docs/en/setup)), which puts `claude` in
`~/.local/bin` and needs no password. Claude Code installed another way
(`takumi install agents`) is found in PATH. When it is not signed in, one
question offers the sign-in: a terminal opens `claude auth login` and your
browser does the rest.

**An Anthropic API key** is asked for as a secret, checked by listing the
models it can use (a request that costs nothing), and kept. The model is
`claude-opus-5-5`.

**OpenAI** does the same with an OpenAI key, and picks the newest general GPT
model the key can use: a `gpt-5.x` first, then `gpt-5`, then `gpt-4.1`, never
a mini or a dated copy.

**A model on this computer** uses one already downloaded when there is one;
otherwise it gets the one Takumi suggests for this computer, as below.

A key that does not work makes the field shake, and it asks again.

Keys live in the keyring (GNOME Keyring, through `secret-tool`) under
`service takumi-intent engine <name>`. With no keyring, a key goes in
`~/.local/state/takumi/intent/keys/<name>`, which only you can read. A key
reaches `secret-tool` and `curl` on stdin: it is never on a command line, in
the transcript or in a log.

`~/.config/takumi/intent.toml` holds what was chosen:

```toml
engine = "openai"          # claude, anthropic, openai or local
model = "gpt-5.2"          # empty: the engine's own (claude-opus-5-5, or Claude Code's choice)
endpoint = "https://api.openai.com/v1"   # optional: any service that speaks OpenAI's API
```

## A model on this computer

The assistant can run on a model on this computer, through Ollama
([ollama.com](https://ollama.com), [its API](https://github.com/ollama/ollama/blob/main/docs/api.md)).
What you ask, and what the commands print back, never leaves the computer,
and no account or key is needed.

**Which model.** Takumi's list is `default/intent/models.tsv`: models that
call tools (Intent acts only through tools), each with what it downloads,
the memory it holds while it runs, and how many parameters it uses for each
word, which is what sets its speed without a graphics card. Each is read
against this computer:

- **on the graphics card**, when the card has that much memory of its own
  (an NVIDIA card through `nvidia-smi`, an AMD card through
  `/sys/class/drm/card*/device/mem_info_vram_total`; a card with less than
  4 GB of its own shares the memory, and counts as none);
- **in memory**, when it holds no more than six tenths of the memory, which
  leaves the rest for the desktop and your apps; slowly, when it uses more
  than 10 billion parameters for each word;
- **too big** otherwise.

Takumi suggests the largest that fits the card; else the largest that is
quick in memory; else the smallest that fits. On 16 GB without a card that is
Qwen3.5 9B, on 32 GB gpt-oss 20B, on 64 GB Gemma 4 26B, and with a 24 GB card
Qwen3.8 27B. When better models come out, the list changes, not the code.

**Getting one** (`takumi model get [model]`, the row, or Get on Ask's Models
page) asks before each thing it does, with its size. When Ollama is missing,
it installs the build Arch makes for this computer's card (`ollama-cuda` for
NVIDIA, `ollama-vulkan` for AMD, else `ollama`), which asks for your
password. Then it downloads the model from ollama.com into
`~/.local/share/takumi/models`, said as it comes ("Downloading gpt-oss 20B ·
7.0 of 14.0 GB"); a download stopped halfway carries on where it stopped.
When the assistant was not set up, already ran on this computer, or the
download was asked for from "Use a model on this computer for the
assistant", the model becomes the assistant's. Until it has arrived, the
assistant stays as it was.

**The runtime** is `takumi-models.service`, a user service of Takumi's own,
started when the assistant or `takumi model` wants it and never at login. It
listens on `127.0.0.1:11439` only, so it is not Ollama's usual port and not
reachable from the network, and lets a model go after five idle minutes
(`OLLAMA_KEEP_ALIVE=5m`), so the memory comes back. It runs in `app.slice`
with your apps: when the memory runs out, systemd-oomd may stop it, never
the desktop, which never goes to swap and comes first for the processor
([tuning.md](tuning.md)).

**Asking it** is the same conversation as with any engine: the same tools,
the same questions before anything risky. The assistant speaks to it through
the OpenAI-compatible API Ollama serves, with no key. A request may take up
to five minutes, because a large model takes a while to load the first time,
and one running without a card answers more slowly than a service; it is not
tried again when it times out. The `model` commands are not among the
assistant's tools: a model never downloads or deletes models.

**Ask's Models page** (Ctrl+3, or `takumi ask open --models`) gives each
model in the list a lane: its name and readings at the left, its buttons at
the right, and between them one scale of gigabytes shared by every lane.
In a narrow window or at larger type sizes, the details wrap and the scale
runs below each model, with ticks showing the computer’s limits. The
scale is logarithmic (1, 10, 100 GB), so a 3 GB computer and a 70 GB model
are both readable. Three lines cross the scale, and only the scale, where
this computer's limits are: the graphics card's own memory, a model's room
(six tenths of the memory), and all the memory. A bar is as long as the
memory the model holds when it runs. It is solid when the model is on this
computer and an outline when it is not, and a download fills it as it
comes; the part past what this computer can give is a faint hairline to a
tick where it would end. The page is grey: the accent marks one model, the
one the assistant uses, or else the one suggested here, and how dim a bar is
says how well it runs. Too big is a fact, not a failure, so only a command
that failed is red. When none fits, the page says so with the smallest
model's size. Over the scale, what is loaded now and how much of it sits on
the card. Each model has Get (with its size), Use, and Delete, which asks
again with the size before deleting.

| Command | Does |
|---|---|
| `takumi model [--json]` | the models in the list, read against this computer: where each would run, which is suggested, which are here, which one the assistant uses; with `--json`, also this computer and what is loaded |
| `takumi model get [model]` | gets it, as above; without a name, the suggested one |
| `takumi model use <model>` | makes a model already here the assistant's |
| `takumi model remove <model>` | deletes it from this computer; when the assistant used it, the assistant is no longer set up |

Exit statuses: `get` 0, 2 not in the list, 3 an answer was needed and none
came, 5 the download failed, 1 anything else (too big, the runtime did not
install or start); `use` and `remove` 0, 1 not on this computer, 2 usage.

## The commands

| Command | Does |
|---|---|
| `takumi intent ask <request>` | the conversation above; `takumi intent <request>` is the same |
| `takumi intent --plan <request>` | prints the lines the model would run first as one JSON array, `["takumi switch bluetooth"]`; runs and writes nothing |
| `takumi intent setup [claude\|anthropic\|openai\|local]` | sets it up; with no word, the engine in use, else Claude |
| `takumi intent model [model\|default]` | shows the model, or chooses another: `takumi intent model gpt-5.2` |
| `takumi intent run [--said <words>] [--pressed] <group> [name] [argument…]` | runs one risk 0 command at once, checked against the manifest as a model's call is, and keeps it in the transcript as a conversation of its own (what was typed, what ran, its inverse, its last words); a command that needs approval is refused with exit 3. Ask's instant command runs through it. `--pressed` is a reading's verb you pressed: the press is the approval, so a command above risk 0 runs too, where it can ask for a password, and is kept as approved |
| `takumi intent undo [number\|conversation] [--json]` | today's conversations that changed something, each change with what puts it back; with a number (or a conversation's id, as Earlier passes) puts that conversation's changes back |
| `takumi mcp serve` | Takumi's commands as MCP tools, on stdin and stdout |

Exit statuses, for scripts. `ask` and `--plan`: 0 done, 2 no request, 3 not
set up, 4 the key or the sign-in was refused, 5 the service could not be
reached, 6 the model declined, 1 anything else; a failed plan prints nothing.
`setup`: 0 set up, 2 not an engine, 3 an answer was needed and none came (or
Claude Code is still missing or signed out), 4 the key did not work, 5 the
service could not be reached, 1 anything else. `model`: 0, 2 not a model
name, 3 not set up. `undo`: 0, 1 nothing to put back by that, 2 usage, 4 a
change could not be put back.

## Undo

Each change Ask makes is written down beside the line that puts it back
(`lib/undo.sh`): the inverse its command declares in its ABOUT block
(`undo: firewall deny {1}`), or the one it says as it runs (`undo: said`:
`takumi switch glass` notes the state it had), `hand` for one only you can put
back, or `never` for one that cannot be taken back (a text sent), and with it
`stays`: what does not come back, what you do, or what is gone
([undo.md](undo.md)). A change is a run that worked and that you approved, or
one that said how it goes back; a command that only looks, or says there is
nothing to put back, is not one.

`takumi intent undo` lists today's conversations that changed something,
newest first, numbered, each change with what puts it back, `put back`, or
`cannot be taken back`, with what stays. `takumi intent undo 1` puts the first one's changes
back, newest first, stopping at the first that fails, says each by its
command's title or summary ("Put back: Bluetooth"; one that fails, "Bluetooth
could not be put back: " and the last line its inverse printed), and writes
`{undone, with, status}` into the conversation it came from, so a change put
back is not offered again. The inverse's words are read back without a shell
(`undo_words`). Earlier shows each such conversation as one moment, "Ask
changed 2 things", with **Undo** while any of it can be put back
([earlier.md](earlier.md)). An agent's calls through `takumi mcp serve` are
put back by `takumi agent undo` ([development.md](development.md)).

## How it works

**Tools.** Every command in `takumi --manifest` is a tool named
`<group>_<name>` (`switch_bluetooth`, `install_main`). Its input is
`{"args": [...]}` and its description is the command's summary, usage, risk
and examples. A call is checked before anything happens: the tool must exist,
`args` must be a list of strings with no control characters, and a command
with no usage takes none. Some commands are never tools: Intent's own, the
MCP server, Ask's window and your routines (`ask`, `routine`: a routine is
yours, and a model never runs, changes or makes one), and the ones whose
ABOUT block says `secret: yes`, which print a password, a key or a code that
only ever goes to you: `wifi share`, `disk recovery`, `vault key`,
`vault generate` and `backup key`.

**Secrets on a card.** `wifi hotspot` and `screen remote` stay tools, and end
on a card with a password. The Core shows you the card. Where a model or the
transcript reads what was printed, the command runs with
`TAKUMI_READER=model`, and `core_card` (`lib/core.sh`) leaves the password out
and says that you see it in the Core: run the command again from the Core to
see it. This covers Takumi's tools; a coding agent with its own shell can run
any command you can.

**Risk.** Every command's ABOUT block declares its tier
([commands.md](commands.md)), and the Palette uses the same tier to decide
whether a row runs on Enter or asks.

| Tier | Meaning | Examples |
|---|---|---|
| 0 | reversible, local, no root | `theme set`, `switch bluetooth`, `audio volume` |
| 1 | installs or changes a service, root | `install docker`, `keys harmony off` |
| 2 | touches rooms, disks, boot | `update`, `rollback`, `room prune` |

A few risk 0 commands count as risk 1 when a model gives them something to
run, checked in `intent_call` for the assistant, Hands, agents and routines
alike: `terminal open` and `app open terminal` with a command, `app terminal`
making an app of one, and `app add`, since an added app can then be opened.
`pulse quit --force` does too: what the program had not saved is lost. So does
`hands confirm countdown`: a model may make Hands always ask, but only you make
it stop asking.
So do `files copy`, `files unpack`, `calendar export` and `health report`
given a hidden file or folder, links followed: startup files live there. An
agent is asked for each such line: a yes never becomes a grant
(`takumi agent ask --once`).

Risk 0 runs at once. In the Core it can ask you what it needs and your answer
goes to it, never to the model; anywhere else nothing answers it (stdin is
empty, two minutes at most). The model reads what it printed, colours
removed, 4 KB at most. Risk 1 and 2 never run while the model works: the call
answers "needs the person's approval: takumi install docker", the line is
queued, and the model goes on. When it finishes, Ask offers each queued
line for approval separately. The Core and terminal ask once for the whole
batch. Approved commands run in order where you can answer them, and the
first that fails stops the rest.

**Rounds.** At most eight. If nothing needs approval, the model's last words
are the answer. When actions need approval, these words appear before the
decision. Intent then reports the commands' results, skips or failure.

**Claude Code** runs as `claude -p` from `~/.local/state/takumi/intent`, the
request on stdin, with these flags from its
[CLI reference](https://code.claude.com/docs/en/cli-reference):

- a plan: `--output-format json --tools "" --system-prompt-file <prompt>
  --json-schema <schema> --no-session-persistence --strict-mcp-config`. No
  tools and no MCP servers; the plan is JSON checked against the schema.
- an answer: `--output-format json --tools "" --system-prompt-file <prompt>
  --mcp-config <file> --strict-mcp-config --allowedTools "mcp__takumi__*"
  --max-turns 8 --no-session-persistence`. The one MCP server is
  `takumi mcp serve`, with an events file in its environment
  (`TAKUMI_MCP_LOG`). It hands each risk 0 command back through that file to
  `takumi intent ask`, which runs it in the Core and answers in a reply file
  the server waits for, and it leaves there what waits for you, which becomes
  the question.
- `--model <model>` when intent.toml names one.

Claude Code's other settings for your account still apply; its tools and MCP
servers are only Takumi's.

**The Anthropic API**: `POST /v1/messages` over curl with
`anthropic-version: 2026-10-21`, `max_tokens` 16000, `tool_choice` auto, and
the effort set (`output_config`: low for a plan, medium for an answer);
thinking is left to the model. The tools go with
[tool search](https://platform.claude.com/docs/en/agents-and-tools/tool-use/tool-search-tool):
every command is sent, marked `defer_loading`, and Claude loads only those it
finds; a turn that pauses while it searches is sent back, five times at most.
The other engines are given every command. The system prompt is cached. With
`fallbacks: "default"` and the `server-side-fallback-2026-07-01` beta, a
request the model declines is answered by Anthropic's fallback model in the
same call. The whole answer, thinking included, goes back each round, and
all of a round's tool results go back in one message. A `refusal` stops with
"Claude declined that request"; a `max_tokens` stop runs none of that round's
tools.

**The OpenAI API**: `POST <endpoint>/chat/completions` with `tools` (function
calling), which services that copy OpenAI's API speak too. Each tool result
goes back as its own `tool` message.

A busy service, or none, is tried three times, two and four seconds apart; a
plan tries once.

## Takumi's tools in other MCP clients

`takumi mcp serve` speaks MCP over stdio, one JSON-RPC 2.0 message per line:
`initialize` (the client's protocol version when it is 2025-11-25,
2025-06-18, 2025-03-26 or 2024-11-05, else 2025-11-25),
`notifications/initialized`, `ping`, `tools/list` and `tools/call`. The tools
are the ones above: risk 0 runs with nothing to answer, and what it printed is
the result. Risk 1 and 2 are asked as one card in the Core: after a yes the
command runs and its output is the result; after a no, or five minutes with no
answer, nothing runs and the client is told. With no shell to ask, the answer
is "needs the person's approval: <the exact takumi line>" and nothing runs.
Each tool's description says the same. `TAKUMI_MCP_ALLOW_RISK=1` in the
server's environment runs them without asking, for a client that asks you itself.
Outside `takumi intent ask`, what the server ran or was asked for goes in the
transcript.

For a client that reads this form (Claude Code's `--mcp-config` does):

```json
{"mcpServers": {"takumi": {"command": "takumi", "args": ["mcp", "serve"]}}}
```

## Claude Code as a coding agent

Choosing Claude for the assistant also links Takumi's two skills
(`default/coding-agents/takumi/SKILL.md`, this computer, and `takumi-kata`, its
small language ([kata.md](kata.md#the-skill)), installed in
`/usr/share/takumi/coding-agents/`) into `~/.claude/skills/`, where
Claude Code looks for a person's own skills
([Claude Code: skills](https://code.claude.com/docs/en/skills)). A Claude Code
session you open yourself then knows to change this computer through `takumi`
commands, to ask before a risk 1 or 2 one, to leave sudo and system files
alone, and where the rooms and rollback are. A folder of your own by either name
is left as it is.

## What is written down

`~/.local/state/takumi/intent/transcript.jsonl` gets one JSON line per event,
each with the time and the run's id: the request with the engine and model,
each command that ran with its exit status (and `undo`, what puts it back, and `stays`, what does not come back),
what you were asked and your answer, each change put back (`undone`), the last words, or why it stopped. Ask records steps skipped after a
failure as `skipped`. The `outcome` flag distinguishes final results from
older entries that could include a proposal. The final answer can include a
command's closing message. Keys and full command output stay out of the log.
A plan writes nothing. `install.log` beside it keeps what
Anthropic's installer said.

After confirmation in Ask, `takumi ask delete <conversation>` removes that
run's events by exact id. `takumi ask delete --all` clears the entire local
history, including older runs outside the window's list, Core requests and
routine runs. These hidden commands also remove the corresponding Earlier
entries and Undo records. They leave changes in place, keep saved routines
and do not contact the provider. Standalone agent calls, Focus drafts and
unreadable lines are preserved.

Writers and deletion share `.transcript.lock` beside the transcript. Deletion
streams the retained bytes to a private file in the same directory and
renames it over the transcript. An active request or routine keeps an
`.active-<id>` marker through its last event. Undo registers before choosing
its run. Deletion returns 3 if the target is busy or Undo is running, 2 for
invalid arguments, 1 for a storage failure and 0 on success, including when
the history was already gone.

The model sees the request, the tools, and what the risk 0 commands it ran
printed: never your files, clipboard or shell history unless one of those
commands returns them. A spoken request is its written-down words and
nothing more: the transcript notes them as the request, as it does a typed
one.

## Not done

- No memory: every request starts fresh.
- A model on this computer is not shared with your other computers.
- At a terminal, or for an MCP client other than Intent, a risk 0 command
  that asks something gets no answer: a changed screen goes back.
- With Claude Code, the question about risky lines waits until Claude Code
  has finished.
- The notes say which command runs, not what the model is thinking.

## How it is tested

`test/intent` puts fake `claude`, `curl`, `secret-tool` and `foot` first in
PATH, in a small world of fake commands: risk 0, 1 and 2, one that asks
"Keep this?", one that talks, one that needs a terminal, two that print a
secret. It checks the plan's exact output on every engine; the agent on every
engine running risk 0 at once and asking once before anything risky; "Keep
this?" reaching you in the Core, through Claude Code too; what goes back to
the model each round; the request's model, effort, fallbacks and headers;
setup's conversations (a wrong key asked for again, the newest GPT model, no
keyring, Claude Code installed and signed in); the MCP server over a pipe; the
Palette's rows; and that no key appears in any argument, request, transcript
or log. Nothing reaches a network.

`test/models` runs the model commands and the local engine against a fake
Ollama on the loopback, a fake `/proc/meminfo` and a fake `nvidia-smi`: which
models fit and which is suggested on 16 GB, 64 GB, with an NVIDIA card, an
AMD card and a card that shares the memory; the download asked about with
its size and said as progress; a failed download; use and delete; and the
assistant asking the model on this computer, acting through a tool call and
answering, with no key sent and no model commands among its tools.

A real key and a real Claude Code sign-in are checked by hand: setting up
each engine, a plan, and an answer that runs a risk 0 command and asks before
a risky one.
