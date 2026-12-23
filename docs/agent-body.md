# An agent's body

**Status: a proposal.** Unlike the other pages in `docs/`, most of this is not
built. "Today" marks what is in the tree at `b8baab9`; the rest is design.
Written by Claude Code (Claude Opus 5.6) at the maintainer's request, from the
side of an agent that would live here.

If Takumi were my body, I would want good senses, careful hands, an honest
memory, and a stop button that someone else holds. I would not want full
control. I can misread a screen, or be tricked by text in a web page. The
limits have to hold on the day I am wrong.

**The one idea:** an agent proposes, a small separate program checks, a person
decides, and the kernel enforces. No part of that chain is the agent itself.

## What is here today

| Part | Today | Where |
|---|---|---|
| Asking | One card in the Core: once, for this task, until tonight, or no | `commands/agent/ask` |
| Permission that ends | Only for risk 1; nothing is allowed for ever | `lib/agents.sh` |
| Memory | A ledger of commands, files and answers | `takumi agent ledger` |
| Going back | An undo label on every command of risk 1 or 2, folder snapshots, rooms | [undo.md](undo.md), [atomic-rooms.md](atomic-rooms.md) |
| Walls | The Pen: bubblewrap, a read-only system, one folder to write | [development.md](development.md#agents-watched) |
| A yes for one act | Hands checks that what runs is still what was agreed | [hands.md](hands.md) |

This is a strong start. The design below keeps all of it.

## The gap

Outside the Pen, an agent runs as the person's own account. The things meant to
watch it belong to that same account:

- the ledger and the grants are files the account can write;
- the pipe that carries an answer can be opened by the account;
- the agent's name, and the switch that lets risky calls through
  (`TAKUMI_MCP_ALLOW_RISK`), come from environment variables;
- `takumi debug share` takes a typed `yes`, and a pipe can type it.

[approvals.md](approvals.md) says it plainly for `sudo`: "It names; it does not
guard". The Pen does guard, but Takumi's own tools are left out of it, and its
ledger is written from inside, where the agent could change it.

So today a person chooses between an agent that is **useful** and one that is
**contained**. The goal is both at once.

## The body

| Layer | Role | What the agent may do | What holds the line |
|---|---|---|---|
| Firmware, Secure Boot | Skeleton | Read its state | The person, at the computer |
| Kernel | Reflexes | Nothing directly | Namespaces, Landlock, seccomp, cgroups |
| Rooms | Healing | Propose a change, tried in a spare room | The person keeps it or not |
| The Gate | Nerves | Send requests, read answers | A separate account and process |
| `takumi` commands | Hands | Ask for one by name, with checked arguments | Risk, effects and undo labels |
| Doctor, journal | Senses | Read, with private details removed | The Gate's filter |
| The ledger | Memory | Read its own entries | Only the Gate can write |
| The Core | Face and voice | Nothing: it cannot draw or answer a card | The session, outside the Pen |

## The Gate

A small system service, with an account of its own. It is the only way from an
agent to a change. It does five things, and nothing else:

1. **Knows who is asking,** from the kernel (the socket's peer and its cgroup),
   never from a name the caller gives.
2. **Checks the request** against the command's manifest and the rules.
3. **Asks the person** when the rules say so.
4. **Writes the record,** before the act and after it.
5. **Hands the act to a runner,** with only the access that act needs.

It has no model, no network and no shell. It never builds a command line from
text: a request names a command and gives its arguments as a list. If the Gate
is not running, nothing changes and reading still works.

The agent runs in the Pen, with one new opening: the Gate's socket. That gives a
penned agent Takumi's tools without giving it the desktop.

### A request

```json
{
  "command": ["firewall", "allow"],
  "args": ["LocalSend"],
  "why": "Your phone cannot find this computer",
  "expect": {"check": "firewall.app.LocalSend", "is": "allowed"}
}
```

The agent writes `why`, so the card shows it as the agent's words. The title,
the risk and the way back come from Takumi. An agent must not be able to
describe a dangerous act as a harmless one.

### Effects, beside risk

Risk says how bad an act can be. It does not say what kind of act it is. Each
command would also declare its effects, and `test/lint` would ask for them:

| Effect | Means | Rule for an agent |
|---|---|---|
| `reads` | looks at the computer | runs |
| `private` | shows something personal | asks, once for the task |
| `writes` | changes this computer | asks, or a grant that ends |
| `sends` | something leaves this computer | asks each time, showing what |
| `spends` | costs money | asks each time |
| `forever` | cannot be put back | asks each time; password, finger or key |

`sends` matters most. A wrong setting can be undone. A message cannot.

## One act, from start to end

```
sense → propose → plan → ask → record → act → check → keep
                          │                      │
                          no: stop               failed: put back, and say so
```

- **Plan.** `--plan` names the files, services and packages an act would touch,
  and changes nothing. `changes_ask` in `lib/changes.sh` already stops a command
  before its change to learn its undo; this is the same idea, taken further.
- **Ask.** The yes belongs to that exact plan, by its hash, and is used once. If
  the plan changes, the yes is void. Hands already works this way.
- **Record first.** An act that cannot be recorded does not run.
- **Check.** The Gate runs the check, not the agent. "Done" means it was seen.
- **Put back.** By the undo label. If that fails too, everything stops and the
  person is told what state the computer is in.

**Fewer, better questions.** Someone asked forty times stops reading. A task with
several steps gets one card listing them all. Steps that `send`, `spend` or are
`forever` still ask on their own.

**Rehearsal.** A change to the system can be tried first in a copied room, as an
update is. This shows whether it installs and starts. It cannot show the effect
on a real printer, a website or files in the home folder, and the card says so.

## The person holds the stop

**One press stops every agent.** Hands has a stop today; the coding agents have
none in common. Each session would run in its own cgroup, so the kernel can stop
all of it, children included:

1. **Freeze** at once (`cgroup.freeze`). Nothing more runs.
2. **Show** what was under way and what can be put back.
3. The person chooses: go on, or **end** it (`cgroup.kill`).

Pending questions become a no, and grants end. The stop does not go through the
agent, the model or the network. It cannot call back what was already sent.

An agent may never:

- answer its own question, or another agent's;
- widen its own access, or make a permission last longer;
- change, shorten or hide the record;
- change the Gate, its rules or the stop;
- see a password, a recovery code or a key;
- start itself again after being stopped, or keep a copy running elsewhere;
- update the code that limits it. A person approves that, from outside.

These are not settings.

## The record

The Gate alone writes it, one line an event: who, what was asked, the plan's
hash, the person's answer, the result, and the way back. Never a password or the
contents of a file.

Each line carries the hash of the one before, so a changed line shows. A chain
alone does not show that the *end* was cut off, so the newest hash is also kept
apart from the record. The person can read all of it, export it and delete it.
Deleting leaves a line saying that it was deleted.

## What the kernel does

All of this is in the kernel Takumi runs now. None needs a module of our own.

| Need | Kernel part |
|---|---|
| See only its own files and processes | [namespaces](https://man7.org/linux/man-pages/man7/namespaces.7.html), through bubblewrap |
| Touch only the folders it was given | [Landlock](https://docs.kernel.org/userspace-api/landlock.html), a second wall inside the first |
| Fewer ways into the kernel | [seccomp](https://docs.kernel.org/userspace-api/seccomp_filter.html) |
| A limit on memory, processor and processes; freeze and kill | [cgroup v2](https://docs.kernel.org/admin-guide/cgroup-v2.html) |
| Know who is calling | [`SO_PEERCRED`](https://man7.org/linux/man-pages/man7/unix.7.html), and a pidfd so a reused number cannot fool it |

**The network** needs a decision of its own. The Pen leaves it open today, so an
agent could send out whatever it can read. A penned agent should have no network
but a small proxy, which allows its model's service and the sites the person
named for that task.

**Not planned:** a kernel module, a custom kernel, or eBPF rules of our own. Each
is a new thing that can break every start, for little gain here.

## Which languages

Use few. Each one is another toolchain to learn, test and keep safe.

| Work | Language | Why |
|---|---|---|
| The Gate, its runner and the proxy | **Rust** | They face untrusted input. Memory safety, and types that make a wrong state hard to write |
| Everyday commands | **Bash**, as today | Short, readable, already tested |
| The desktop | **QML**, as today | It is the shell |
| The terminal's engine | **C++**, as today | It works; no reason to rewrite it |
| Proof of the design | **TLA+**, as today for rooms | It finds bad orders of events that tests miss |
| The kernel | **C and Rust**, upstream | Send fixes there; carry none here |
| Assembly | None of ours | Compilers and the kernel do it better |

Go would also do for the Gate. Rust is chosen for its stricter types and because
it needs no runtime. One is enough.

Older languages still have something to teach, as ideas and not dependencies:

| From | The idea | Here |
|---|---|---|
| ALGOL, Pascal | Structure you can read; types that say what fits | Arguments with types, checked before anything runs |
| COBOL | Records that outlive their program | A plain, documented ledger format |
| Forth | Small words that make bigger ones | Commands that do one thing and combine |
| APL | One short question over a lot of data | "Which updates came before a crash?" as one query |
| ML | Make the wrong state impossible to write | "Allowed" cannot exist without an answer |
| Scheme | A tiny core, with rules as data | Rules are data the Gate reads, never code it runs |

## When things go wrong

| What happens | What should follow |
|---|---|
| A web page tells the agent to do something | It can only ask; the card shows the real act |
| The agent is confused and repeats itself | Limits on requests and time; then it stops and says so |
| The Gate crashes | Nothing changes until it is back |
| The Core is not there | Risky requests wait or are refused, never allowed |
| Power goes during an act | The record shows it began; the next start checks it |
| Undo fails | Everything stops; the person sees what is known |
| The person says yes too quickly | Undo where there is one; `forever` needs more than Enter |
| The Gate itself has a bug | The Pen's walls still hold; keep the Gate small enough to review |

**What this does not solve:** a person tricked into a real yes, a flaw in the
kernel, someone with the computer in their hands, or an agent run outside the
Pen. The last must be visible: its ring in the Core says **Unguarded**.

## Building it

Small steps. Each is useful alone and can be taken back.

| Step | What | Done when |
|---|---|---|
| 1 | `takumi doctor --json`; a doctor that only looks | An agent can read each check, its evidence and its fix |
| 2 | Effects in every ABOUT block | `test/lint` fails without them |
| 3 | A cgroup for each agent; one stop for all | Every process is frozen within a second, with the model offline |
| 4 | `--plan` for risk 1 and 2, starting with ten commands | A test shows that planning changes nothing |
| 5 | The design in TLA+, `docs/models/Gate.tla` | The properties below hold |
| 6 | The Gate, only watching | Its record matches the old ledger for two weeks |
| 7 | The Gate deciding, for penned agents | An agent in the Pen can use Takumi's tools, and cannot get round it |
| 8 | The network proxy | A test file cannot leave for a site nobody named |
| 9 | Rehearsal in a spare room | A bad package is caught before the person's room changes |

Steps 1 to 4 need no new service. **Start with step 3:** it is small, and a stop
is worth having before more power is given.

### What must always hold

| Property | Says |
|---|---|
| `NoActWithoutYes` | nothing that needs a yes runs without one, or a grant still in force |
| `YesIsForOnePlan` | a yes is used once, for the plan it was given for |
| `OnlyAPersonAnswers` | no agent's process can supply an answer |
| `RecordedFirst` | every act is in the record before it starts |
| `GrantsEnd` | every grant ends, and none grows |
| `StopWins` | after a stop, no new act starts until the person says so |

Then attack it: a test agent that forges a name, edits its record, answers its
own card, changes a file between the yes and the act, and starts a child to
outlive the stop. Each must fail, in CI, on every change.

## How we will know it helps

- Questions a day, and how often the answer is no. Many quick yeses is a warning.
- Acts put back, and why.
- Time from the stop to everything frozen.
- Checks that failed after an agent expected success.

Kept on the computer, for the person. Nothing is sent.

## Still open

1. Can the Core tell a real key press from a made-up one? Hands types through
   the compositor, so a card must not accept Hands' own keys.
2. How does the Gate know it is talking to the real Core? Both the Core and an
   agent outside the Pen run as the same person.
3. What does a tool that needs the open network, such as a package manager, do
   behind the proxy?
4. How much memory does it cost? The aim is under 10 MB at rest, since Takumi
   also runs on computers with 4 GB.
5. Who reviews the Gate? It should be read by someone who did not write it, and
   not only by an agent.

The second is the hardest, and step 7 should not ship until it has an answer.
Until then, the `forever` acts can rely on polkit, with a password, a finger or
a key.
