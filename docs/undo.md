# Undo: how a change goes back

Every command that changes something (risk 1 or 2) says in its ABOUT block how
it goes back. Ask, Hands and your agents run the same commands you do, and the
record of what was changed keeps that word beside each change, so the card
that asks you, the row in Earlier, the flag on the Horizon and the line in the
Cockpit all say the same true thing. `./test/run lint` fails for a command
that changes something and does not say.

## The label

`undo:` in the ABOUT block, one of these:

| Label | Means | A card says |
|---|---|---|
| `undo: firewall deny {1}` | this `takumi` line puts it back, with the call's words (`{1}` to `{9}`, `{*}` for all, quoted) | Can be put back |
| `undo: said` | the command says the line as it runs, because it knows the old value then | Can be put back |
| `undo: part said · Its data stays` | it goes back in part: a line, or `said`, and what does not come back | Goes back in part · Its data stays |
| `undo: hand · Set it again` | you can put it back; Undo cannot | Undo cannot put it back · Set it again |
| `undo: never · The message is sent` | it cannot be taken back | Cannot be taken back · The message is sent |
| `undo: nothing` | there is nothing to put back: it looks, opens a window, or saves a copy | Nothing to put back |

When the answer depends on the arguments, a line is for some of them only, the
word it is for first; `-` is no arguments at all. The first such line that
fits wins, then the plain one:

```
undo: off|remove: never · Its settings and its password are gone
undo: said
```

The words after the ` · ` are a sentence: a capital, no full stop, no name in
it, and the same words as another command's where they mean the same. They are
in every catalogue ([languages.md](languages.md)); `test/words` fails when one
is missing. `hand` says what the person does, `part` says what stays.

## What the run says

As it runs, a command knows better than its block, and what it says is what
the record keeps (`lib/undo.sh`; the file named in `TAKUMI_UNDO_FILE`):

| Call | Says |
|---|---|
| `undo_note voice replies off` | the line that puts it back |
| `undo_part "Its data stays" dev database postgres` | the same, and what stays |
| `undo_hand "Set it again"` | only the person can |
| `undo_never "The key it had before is replaced"` | it is gone |
| `undo_nothing` | it was so already, for a command whose block says hand or never |

Say it before changing, so that a run that stops halfway still leaves its way
back. A `said` command that says nothing changed nothing. A command run by
`sudo` does not see the file: it is said before. The first word said is kept,
so a command that another one runs does not write over it.

A change put back at a terminal or in the Core asks what its command asks. From
Undo in a window nobody can type an answer, so the press is the yes to its one
yes or no; `TAKUMI_UNDOING=1` is set, a line to type or a question that
destroys something is refused (`lib/core.sh`), a password is asked by the Core
on its own card, and what would lose something of yours beyond the change is
left alone, such as signing out of a cloud whose files are not all sent.

## One list for the day

Whoever changed it, it is on one list: `takumi undo`, the Palette under `undo`
(`put back`, `take back`, `revert`), and Earlier under **Changes**. A line is
one thing you did, with what it is now, who did it and what it goes back to
("Can be put back" when that is not one word):

```
 1  10:07  Do not disturb · on
           You · Goes back to off
    09:40  City added to your clocks · Lagos
           You · Put back
```

`takumi undo 1` or `takumi undo last` puts one back. What was put back can be
made again (**Do it again** in Earlier, `takumi undo --again <change>`), and put
back again after that.

| Who ran it | The record | Put back by |
|---|---|---|
| You, or a routine of yours | `~/.local/state/takumi/changes.jsonl` (`lib/changes.sh`) | `takumi undo` |
| Ask | the transcript, `undo` and `stays` on each step ([intent.md](intent.md#undo)) | `takumi intent undo` |
| Hands | its session's record ([hands.md](hands.md)) | `takumi hands undo <time>` |
| An agent | the ledger, its seventh and eighth fields ([development.md](development.md)) | `takumi agent undo` |

A kata is one line in that list however many steps it has, and going back
undoes them all, the last first ([kata.md](kata.md#running-and-going-back)); its
own record is `~/.local/state/takumi/kata/`.

**Yours is written down by the router.** `bin/takumi` runs a command whose
block has an `undo:` label through `changes_run`: the command has the same
terminal, the same pipes and the same exit status as it would alone, and what
it said of its way back is kept after it has ended, in the background. Not
written down: a command that failed or changed nothing, one that another
command ran (it is part of that one), what Takumi does by itself
(`TAKUMI_WHO=takumi`, in its units), and what turns up and down all day: volume,
brightness, the media keys, moving windows. What an app does inside itself is
its own to undo, and is never promised here.

**One line a thing.** A size tried four times is one change, back to how it
began. Something changed and changed back is one that was put back. A second
line is the same thing when what puts it back is how the first left it
(`changes_jq`).

**What is kept is yours alone.** The file is readable by you only, lives 14
days or 800 lines, is on the encrypted disk and never in a backup. For a change
that cannot be put back it holds the command's name and nothing that was typed
to it. **Forget what you changed** (`takumi undo forget`) deletes it. What Ask,
Hands and the agents did is in their own records and stays there.

### Only while it still stands

Before anything goes back, Undo asks what would put it back what it finds now
(`changes_since`). The command answers by naming its own way back, and is
stopped there, before it has changed anything (`changes_ask`):

| It finds | Then |
|---|---|
| the thing as the change left it | it goes back |
| something else | "It was changed again since, so it is left as it is", exit status 5 |
| the thing as it was before | "It stands that way already", and nothing runs |

`takumi intent undo`, `takumi hands undo` and `takumi agent undo` ask the same;
Ask's, with several changes in it, leaves that one, puts the others back and
says how many it left.

Only a command with `says: first` in its block is ever asked, because any other
would really run: Files' commands, for one, say it after they moved something,
and refuse by themselves when the file is no longer there. Where bubblewrap is
installed the asked command also sees the disk read-only, and writes to a copy
of your home folder that is thrown away. For a command
that cannot be asked, Undo relies on the list alone: a later line for the same
thing has to go back first.

When an agent's change goes back, what you let that agent do without asking
since then ends with it, and it asks again.

Undo is offered only for a line that starts with `takumi `. A change in part
says what stays before you press it: a line under **Undo** in Ask and under
the change in the Cockpit; on the Horizon the first press of **Undo in part**
says it, and the second puts it back. The line is read
back into words without a shell (`undo_words`).

`shell/Look/Undo.js` reads a label for the shell exactly as `undo_says` does
in `lib/undo.sh`, and holds the one way each answer is said.

## The proof

A promise is not made because it seems right. For every command whose label
says it goes back, whole or in part, a suite runs it on a computer of
stand-ins, runs what puts it back, and compares every file of that computer
before and after (`goes_back`, `test/goes-back.sh`):

```bash
. test/goes-back.sh
goes_back --settle voice replies on
goes_back --part "Its branch stays" --but "[.]git/" agent tree second codex
```

`--settle` is for a setting never chosen before, which comes back as its usual
value written down. `--part` is what the command must say stays. `--but` is
the paths that may differ after: what a part leaves, or a time of its own;
write why beside it when it is not plain. `test/undo` fails for a promise no
suite proves, a way back that names no command, or a label read differently by
bash and by the cards. When what puts it back has `says: first`, `goes_back` asks it first and
compares every file again: it must answer, and change nothing by answering.
What it cannot show is a real computer: the stand-ins
are files, and a service, a radio or a printer is not.

So a new command that changes something needs three things: its label, its
sentence in the catalogues, and, when it promises to go back, its proof.
