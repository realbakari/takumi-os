# Development

A computer for writing code is a few rows in the Core, each a conversation:
a language, containers, Git and GitHub, and a coding agent. Nothing here
asks for a terminal, and everything works from one too.

## Languages

"Set up a language for coding" asks which: Node.js, Python, Ruby, Go, Rust,
Java or PHP. `takumi dev node` (or `python`, `ruby`, `go`, `rust`, `java`,
`php`) skips the question. The Core then says "Node.js 24.11.1 is ready. Open
a new terminal to use it."

Languages come through [mise](https://mise.jdx.dev), which keeps every
version in your home folder: no password, nothing in the system's `/usr`,
nothing an update or a rollback touches, and a project's own versions
(`.mise.toml`, `.tool-versions`, `.nvmrc`) used inside it. When mise is not
there yet, the Core asks once and gets it from its makers
(`https://mise.run`, into `~/.local/bin`).

| Word | Through mise |
|---|---|
| node | `node@lts` |
| python | `python@latest` |
| ruby | `ruby@latest`, built on the computer, which takes a few minutes; Arch's `libyaml` first, with your password |
| go | `go@latest` |
| rust | `rust@stable` |
| java | `java@temurin-25`, the current long-term Java |

PHP comes from Arch's packages instead (`php` and `composer`, with your
password), because mise builds PHP from source, which needs a dozen
libraries and a long wait.

Terminals find the versions through mise's hook, added once to your shell's
settings (`~/.bashrc`, `~/.zshrc`, or fish's `conf.d`), which switches
versions as you enter a project. Apps started from the Core, an editor for
one, find them through mise's shims, from your next login
(`~/.config/environment.d/60-takumi-mise.conf`).

## Containers

"Set up containers" (`takumi dev containers`, and `takumi install docker`)
gives you Podman, rootless: containers run as you. `docker` and
`docker compose` work through it (`podman-docker`, unless Docker's own
command is already installed, and `docker-compose`), and Podman's socket
answers for every tool that speaks to Docker (`DOCKER_HOST`, from your next
login). Takumi does not add you to the docker group, because anyone in it
can become root without a password.

The password is asked once, for the packages, and once more only if you have
no range of user IDs of your own (`/etc/subuid`, `/etc/subgid`), which
rootless containers need.

## Databases

`takumi dev database postgres` (or `mysql`, `mariadb`, `redis`, `mongo`) runs
that database in a Podman container of its project's own image from Docker
Hub, named `takumi-<database>`, its data in a volume of the same name so a new
container finds it again. It answers on this computer only (`127.0.0.1`, at
the database's usual port) and asks no password: it is for building things,
never for other computers. The last line is the address to give your app
(`postgresql://postgres@127.0.0.1:5432/postgres`). It starts again after a
restart (`podman-restart.service`, as you). `stop` and `start` do what they
say; `remove` takes the container away and keeps the data (`podman volume rm
takumi-<database>` deletes it). Without a word it lists yours and whether
they run. Containers come first: `takumi dev containers`.

## Git and GitHub

"Set up Git and GitHub" asks your name, offering the one on your account,
and your email, asking again when it cannot be one. Both go in
`~/.gitconfig`, with `main` as a new repository's first branch unless you
chose another.

Then "Sign in to GitHub too?" GitHub's own tool (`gh`, installed with your
password when it is missing) signs you in through the browser. In the Core
the one-time code is a card: the code in large type, and a square a phone
can scan to do it there. The browser opens on GitHub's page for the code,
`gh` waits in the background, and a notice says "Signed in to GitHub · as
octocat: git uses it to push" (`gh auth setup-git`). At a terminal, `gh`
signs you in right there. On an encrypted disk `gh` keeps the sign-in in its
own file in your home (`--insecure-storage`, `~/.config/gh/hosts.yml`), for
the reason the SSH key below has no passphrase: the disk opens only with your
password, and the login keyring can still be locked after a start (a recovery
code opened the disk, [security.md](security.md#the-login-keyring)), where `gh` would
wait on a password request nothing shows and save nothing. Elsewhere it uses
the keyring. A sign-in still waiting after fifteen minutes says it did not
finish.

"Set up an SSH key" (`takumi dev ssh`) makes one key for this computer,
`~/.ssh/id_ed25519` ([ssh-keygen](https://man.archlinux.org/man/ssh-keygen.1)),
the kind every server and GitHub take, named after the computer. It has no
passphrase: it never leaves your home, and the disk it is on opens only with
your password. A key already there is kept, never replaced. Signed in to
GitHub, the key goes on your account once, named after the computer
([`gh ssh-key add`](https://cli.github.com/manual/gh_ssh-key_add)); otherwise
its public half is copied, and the Core says where to paste it: GitHub's
keys page, or a server's `authorized_keys`. `takumi dev ssh --show` prints
the public half.

## Coding agents

"Open Claude Code", "Open Codex" and "Open OpenCode" open the agent in a
terminal window (yours: `takumi app default terminal`), in `~/Work`, so what
it makes lands in one folder. The first time, the Core asks before
installing it:

| Agent | Installed from |
|---|---|
| Claude Code | Anthropic's installer ([setup](https://code.claude.com/docs/en/setup)), into `~/.local/bin`, no password |
| Codex | Arch's `openai-codex` package, with your password |
| OpenCode | Arch's `opencode` package, with your password |

Each agent signs you in the first time it runs, in its own window. Typed at
a terminal, `takumi agent open claude` runs the agent right there, in
`~/Work`. `takumi install agents` installs all three at once. **Ask and
agents**, from Quick settings, lists the three, each "Open" or "Install" by whether it is here
(`takumi agent open --list`), and a press runs `takumi agent open` in the
Core. How much of an agent's plan is left is not shown: no agent says so
in a form the computer can read.

## Agents report back

An agent opened here runs through `takumi agent run`, which notes the
session in `$XDG_RUNTIME_DIR/takumi/agents/` and hands the agent hooks that
call `takumi agent hook` as it works. None of the agent's own settings
are changed, and nothing leaves the computer. Agents you start yourself, what
each one changes and what it leaves behind are in the
[Workshop](workshop.md).

| Agent | How it reports | States |
|---|---|---|
| Claude Code | `--settings` with [hooks](https://code.claude.com/docs/en/hooks): a prompt sent, a notification that asks you something, a tool that ran, a stop | working, waiting, idle, and its steps |
| Codex | `-c notify=…`, its [notify program](https://github.com/openai/codex/blob/main/docs/config.md) | idle after each turn |
| OpenCode | no hooks yet | working while it runs |

The Core at rest shows one ring for each running agent: a quiet grey ring
while it works, a faint one when it has finished its turn, and a filled ring
in the colour of what waits on you when it asked you something. An agent you
let run a command without asking (**Grants**, below) holds a wedge of full ink
inside its ring: whole for the rest of its turn, and for "Until tonight" only
the time left, from the top and clockwise, so it drains like a timer; it goes
when the grant ends. Its word names the agent, what it is doing, the folder,
for how long and what it may run ("may run takumi wifi off without asking
until 20:30, 3 h left"); a press goes to its window. When an agent asks you something, or finishes a turn of a
minute or more (`TAKUMI_AGENT_LONG`, in seconds), and its window is not the
one you are in, a notice says so once, and pressing it brings that window
forward. `takumi agent list` says the same at a terminal.

Claude Code's `Notification` hook takes only the kinds that ask something: it
also sends one a minute after it finished, which is no question. A tool that
ran after one means you answered, so the session is at work again.

A session also carries what `Super+O` shows beside its workspace
([the-strip.md](the-strip.md#your-work)), only while it runs and only in
`agents.json`: `plan`, its own list of steps (its
[task tools](https://code.claude.com/docs/en/agent-sdk/todo-tracking), asked for
with `CLAUDE_CODE_ENABLE_TODO_TOOLS=1` unless you set it), twelve at most;
`did`, the last four commands and files of this turn; `files`, how many files
its last finished turn changed. Hooks that run at once take turns
(`agents_locked`). Codex and OpenCode give no steps. A session whose
process has ended is dropped the next time anything is written.

## Agents, watched

What an agent does here is asked, recorded and can be undone, and an agent
can be shut in with its folder. All of it stays in your home; nothing leaves
the computer.

**The card.** When an agent asks Takumi's MCP server for a command that
changes something (risk 1 or 2), the Core asks you with one card above
everything (`takumi agent ask`, [approvals.md](approvals.md)): "Claude Code
wants to change something", what for in words, and the exact `takumi` line.
**Allow once** (Enter) runs it and gives the agent its output; **No** (Esc)
tells the agent you said no; nothing in five minutes is a no. **For this
task** (until the agent's turn ends) and **Until tonight** (until the Sky's
night on the clock in `phase.toml`; once night has come, **Until morning**,
the next dawn) are offered for risk 1 only: a command that can lose work or
money is asked every time, and so is a line that runs something the agent
gives it (`takumi terminal open -- …`, [intent.md](intent.md)). Nothing is allowed for ever. With no shell to ask, the agent gets the line to
give you, as before.

**Undo.** Each Takumi command an agent runs goes into the ledger with the line
that puts it back, and what does not come back, as the command says (`undo:` in
its ABOUT block, [undo.md](undo.md)): `takumi firewall allow LocalSend` is put
back by `takumi firewall deny LocalSend`, and spoken replies turned on by
turning them back to what they were. `takumi agent undo` lists today's,
newest first; `takumi agent undo 1` runs the first through the router (its
quoted words read back by `undo_words`, never by a shell) and records it as
undone, so it is not offered again. What you let the agent do without asking
since that change ends too. One that cannot be taken back, such as a
text sent from the phone, or only by you, such as a forgotten Wi-Fi network,
says so in `takumi agent ledger`. A coding agent's files are put back by
`takumi agent back`, above.

**Grants.** Either adds the agent, the command and its end to
`~/.config/takumi/agent-grants` (`turn:<session>`, or a time in seconds),
with when you said so; until then that agent runs that command without a card.
`agents.json` carries each session's live grants, `{command, until, from}`
(`until` is `task` or a time), for the ring above. A turn's end
(`takumi agent report idle`) takes that turn's grants and every grant whose
time has passed; a line with no end, from before grants ended, allows
nothing. `takumi agent grants` lists the live ones with their end, and
`remove <agent> [command]` and `clear` take them back.

**The ledger.** `~/.local/state/takumi/agents/ledger.tsv`, one line an event:
time, agent, folder, kind, what, outcome. The hooks of Claude Code, Codex,
Gemini CLI and OpenCode add each shell command they run and each file they
write or edit (what they only read is left out), with secrets blanked first;
the MCP server adds each Takumi command an agent asked for and your answer;
each snapshot and each turning back is there too. An agent Takumi is not
connected to (`takumi agent connect`) records nothing here, but shows as at
work now while it runs.

`takumi agent ledger` (`lib/workshop/ledger.py`) reads that file together with
Ask's and the routines' transcript and Hands' records, so it covers every
agent on the computer, and says first who is at work now. At a terminal each
stretch of work is a block: who, where and when, what it comes to, its last
six lines and every line that went wrong. `--full` shows all of it and how each
change is put back; `--time` one line a thing, in order; `--agent`, `--in`,
`--find` and `--only commands|files|takumi|asked|problems|undo` narrow it;
`--follow` goes on as it happens. Into a pipe it is one plain line a thing;
`--json` for programs.

**Turns.** As a session starts, and as each turn starts and ends, the folder
the agent works in is snapshotted into a store of Takumi's own under
`~/.local/state/takumi/agents/turns/`: a private git store whose work tree is
the folder, so your repository, its index and its branches are never touched,
and a folder that is no repository is kept too. Every file git would see is
kept; your `.gitignore` is honoured and `.git` never is. A snapshot the same
as the last is not made; home itself, and a folder of more than 20,000 files,
are not snapshotted. `takumi agent turns` lists them; `takumi agent back`
turns the folder back to before the agent's last turn, `takumi agent back 3`
to any one listed. What is there first is kept as a snapshot, so turning
back can be turned back.

**The Pen.** `takumi agent open claude --pen` (or `takumi agent run --pen`)
runs the agent inside [bubblewrap](https://github.com/containers/bubblewrap),
installed on first use: the system read-only, an empty home with only the
folder it works in to write, its own settings and sign-in, and Takumi's
record of it; git's name and mise's languages to read. Your keys (`~/.ssh`,
`~/.gnupg`, the keyring), browsers, documents and other projects are not
there, nor the session's sockets (the screen, the clipboard, the SSH agent).
No new privileges, so `sudo` cannot work in it. The network stays: the agent
talks to its model over it, and pushing needs credentials it does not have.
Takumi's own tools are left out, since they act on a desktop it cannot see.
From inside, the agent writes its own ledger lines and snapshots, and its
notices do not reach the Core; its ring still shows. It needs a project
folder: never your whole home.

**Worktrees.** `takumi agent tree login-fix` (in a repository, or with
`--repo`) gives an agent its own copy on its own branch through git's own
[worktrees](https://git-scm.com/docs/git-worktree): `<repository>.trees/login-fix`
beside the repository, on `agent/login-fix` from where you are, and opens the
agent there (`claude` unless you name another; `--pen` shuts it in). Several
agents then work at once without meeting. `takumi agent tree` lists each
copy, its branch, how far ahead it is and what is changed; `--done` takes the
copy away and keeps the branch for you to merge. A copy with changes not
committed stays.

## Stopping every agent

`Super+Alt+.`, the stop mark beside the agents' rings in the Core, "Stop every
agent" in the Palette, or `takumi agent stop`. All of them stop at once with
whatever they started, Hands too, and nothing of theirs runs until you say so.
It works at the lock screen. The key only stops: pressed again it never lets
them go on.

| Then | Does |
|---|---|
| `takumi agent go`, or the mark again | they go on from where they were; Hands stays off |
| `takumi agent end` | asks, then ends them as they stand |

**The kernel holds them.** Each agent runs in a scope in one slice of yours,
`app-agents.slice`, with everything it starts. Stopping writes to the slice's
`cgroup.freeze`, ending to its `cgroup.kill`
([cgroup v2](https://docs.kernel.org/admin-guide/cgroup-v2.html)), so neither
asks the agent, its model or the network. The slice is inside `app.slice`, so
the memory limits of your apps still hold ([tuning.md](tuning.md)).

**Ones you started yourself** (`claude` typed at a terminal) are found by name,
`claude`, `codex`, `opencode` and `gemini`, and moved into the slice as you stop. What
Claude Code or Codex started and let go, such as a server left running, is found
by what they put in the environment of each command they run, and moved too. One
that systemd will not move is stopped by a signal instead.

**Your apps go on.** An app with a window that an agent opened for you, such as
the browser a link started, is neither stopped nor ended, nor is a Flatpak. A
terminal an agent opened is: what runs in it may be the agent's work.

**While they are stopped** the Core says "Agents stopped" beside the mark, in
the colour of what waits on you.

**What ends with the stop.** A question an agent was asking you is answered no,
and what you let it do without asking ends. `takumi agent run` starts no agent
until you let them go on.

**Yours alone.** `go` and `end` are never offered to a model, and an agent that
runs them is refused. An agent may run `stop`: it only stops itself too.

What it does not do:

- Call back what was already sent.
- Hold an agent that means to get away. Outside the Pen it runs as you, so it
  could start a program outside the slice through systemd. The Pen closes that.
- Know every agent: one by another name, which Takumi did not open, is not found,
  nor is what OpenCode started and let go when you started it yourself.
- Know an app before its window is there. A browser an agent has just started
  is stopped with the rest, goes on with them, and ends if you end them. So is
  one opened by an agent when you stop them from outside the desktop, over SSH,
  where Takumi cannot see the windows.
- End gently. `end` can cut an install halfway, and its question says so. A
  stopped connection may also have timed out by the time you go on.

## Takumi's tools in every agent

Claude Code and Codex opened here also get Takumi's own MCP server,
`takumi mcp serve` ([intent.md](intent.md)), beside any of their own:
Claude Code through `--mcp-config`, Codex through `-c mcp_servers.takumi…`
([Codex's config](https://github.com/openai/codex/blob/main/docs/config.md)).
They can then read this computer (the battery, the network, the theme)
and act on it through Takumi's commands and their rule: a command that
only reads runs, and one that changes something answers with the exact
`takumi` line, for you to run or approve. `TAKUMI_AGENT_TOOLS=off` leaves
the server out.

## Commands

```
takumi dev [node|python|ruby|go|rust|java|php]
takumi dev containers
takumi dev database [postgres|mysql|mariadb|redis|mongo] [stop|start|remove]
takumi dev git
takumi dev ssh [--show]                     an SSH key, on GitHub when signed in
takumi agent open <claude|codex|opencode>
takumi agent open --list                    each agent and whether it is here
takumi agent claude | codex | opencode      the same, as rows of their own
takumi agent open <agent> [--pen] [--in <folder>]
takumi agent list [--json]                  the agents running now
takumi agent stop | go | end                every agent at once: stopped, let go on, ended
takumi agent ledger [now|today|yesterday|week|all|<YYYY-MM-DD>] [--agent <name>] [--in <folder>]
                    [--find <words>] [--only <kind>] [--full] [--time] [--follow] [--json]
takumi agent turns [folder]                 each snapshot, newest first
takumi agent back [number] [folder]         the folder before the last turn, or as snapshot n
takumi agent grants [remove <agent> [command] | clear]
takumi agent tree [<name> [agent] [--pen] | <name> --done | --list] [--repo <folder>]
takumi install agents
takumi install docker                       takumi dev containers
```

Each is a conversation (`lib/core.sh`): in the Core it asks in the field, at
a terminal it prompts, fed by a pipe it reads answers a line at a time. The
last line says what happened in words; the exit status says it for scripts:
0 done · 2 not a language or not an agent · 3 an answer was needed and none
came, or no · 1 anything else.

## Not yet

- Each language's version chosen in the Core; mise's own commands choose
  them today (`mise use node@22`).
- OpenCode is not given Takumi's MCP server or hooks: it reads neither
  from its command line.
- The Pen's ledger and snapshots are written from inside it, where the
  agent could change them.

## Testing

`test/dev` runs on any machine with fake `mise`, `git`, `gh`, `pacman`,
`podman` and terminals, and only basic tools besides: each language and
what it asks, the hook written once, PHP from Arch, containers that never
touch the docker group, a name and an email asked again when wrong, the
one-time code as a card and the notice when you are signed in, and each
agent installed its own way and opened in `~/Work` through `takumi agent
run`; the session written, each state reported, a notice only when it is
worth one and never in the agent's own window, ended sessions dropped, and
the list.

The code: `commands/dev/*`, `commands/agent/*`, `lib/agents.sh`, the
agents' part of `lib/apps.sh`, and the rings in `shell/Core/Rest.qml`.
