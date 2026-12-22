# Undo: how a change goes back

Every command that changes something (risk 1 or 2) says in its ABOUT block how
it goes back. Ask, Hands and your agents run the same commands you do, and the
record of what they changed keeps that word beside each change, so the card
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

## Who puts it back

| Who ran it | The record | Put back by |
|---|---|---|
| Ask | the transcript, `undo` and `stays` on each step ([intent.md](intent.md#undo)) | `takumi intent undo` |
| Hands | its session's record ([hands.md](hands.md)) | `takumi hands undo <time>` |
| An agent | the ledger, its seventh and eighth fields ([development.md](development.md)) | `takumi agent undo` |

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
bash and by the cards. What it cannot show is a real computer: the stand-ins
are files, and a service, a radio or a printer is not.

So a new command that changes something needs three things: its label, its
sentence in the catalogues, and, when it promises to go back, its proof.
