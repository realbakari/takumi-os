# Kata

Open Kata and describe what you want to build. Try “Keep a list of books,
let me tick the ones I finish and give me an Undo button.” The name is optional.
Return starts a new line. **Build** or Ctrl+Enter sends your description and
optional name to the assistant you configured in Takumi. A remote provider
receives this text if you chose one. **Stop** cancels a request. A failed request
leaves the description ready to edit.

While it builds, Kata shows how long it has taken and what the assistant is
doing. With Claude Code the files appear as they are written: choose one to
read it, choose it again to follow the newest. They are text to look at, and
nothing is saved until the whole answer is there and has passed its checks. The
other assistants answer in one piece, so there Kata shows only the time. A large
project can take ten minutes or more. Kata says when nothing new has come for a
minute, and gives up on Claude Code after ten minutes of silence, never while it
is still writing. Time the computer slept does not count.

Thought of something meanwhile? Type it under the files and press Enter. Kata
makes that change as soon as this version is saved, and only to this one: leave
it before then and the text comes back to edit. So do both texts if the build
fails or you stop it.

Kata chooses between a plan, a simple app, and a custom project. Simple
apps can arrange controls in rows, grids and named sections. Select
**Multi-file project** for custom drawing, separate views or JavaScript.
**Add files…** selects local data, such as an offline book or a collection of
images. This also selects project mode. Building gives the assistant no tools
and never launches the result.

On a project's page, say what should be different and choose **Make this
change**, as many times as you like. Each change is a new copy, so an earlier one
is there to go back to. **Refine** does the same with room to add files, takes along
what you typed, and works for simple drafts too. A simple draft shares its `.kata` file.
A project shares **all its QML and JavaScript source** with your configured
assistant, including comments. Keep secrets out of source. For local assets
the assistant receives names, byte counts and sometimes a JSON structure
hint with common field names and types. The values and file contents stay
local. Describe unusual fields yourself. Selecting a file of the same name
replaces a top-level asset in the new copy.

Kata saves a separate revision. It keeps untouched source and packaged assets,
including any large local files. Settings and private notes stored in INI
files stay with the original. Open a file in the review to read its source
and see which files changed. Reload after editing. If code or packaged data
has changed since review, Kata asks you to review it again before launch.

**Start from a template** works without an assistant. Choose a plan or app
for the Kata language, or a project for a custom window.

## The installed Bible reader

**Folio KJV** opens from the Palette or with `takumi kata bible`. It includes
the full King James text offline. Make an editable copy with
`takumi kata project new "My reader" --bible` and refine it in Kata.
Resizing the reading column keeps the current verse in view. Scrolling
takes priority over the second layout pass that positions a verse.
See [Folio KJV](examples/folio/README.md) for navigation, bookmarks and data sources.

## Custom projects

`takumi kata project new "Daily steps"` creates a folder under
`~/.config/takumi/kata/projects/`. Edit the view in `Main.qml`, change the goal
and arithmetic in `Logic.js`, or add your own components. The starter keeps
its count in `progress.ini`. The `Takumi` link provides the desktop controls,
window frame and theme. The app gets its title from `TAKUMI_PROJECT_NAME`.

Review the source before pressing **Run**. A project is a separate Quickshell
program with your account's permissions. It can access files and run commands.
Kata checks the syntax of generated QML and JavaScript with Qt's formatter and checks
relative imports. This cannot
establish what code will do, that all its dependencies exist or that the app
will work. The permission and Undo rules for the small language below apply
only to `.kata` files. Run only projects you trust.

In project review, **Ctrl+P** searches source and asset names. Use the arrow
keys or Tab to move, Enter to inspect a file and Escape to return. Searching
changes the selected file only when you choose a result.

Projects can add the same control by importing `"Takumi/Kata"`. Put
`ActionSearch` last in the window, fill its parent and bind the underlying
page's `enabled` to `!finder.opened`. Supply unique string keys and labels,
with optional `detail` and `enabled`. The default shortcut is **Ctrl+K**.

```qml
ActionSearch {
    id: finder
    anchors.fill: parent
    actions: [{key: "next", label: "Next chapter", enabled: win.hasNext}]
    onChosen: key => { if (key === "next") win.nextChapter() }
}
```

Use `takumi kata project show daily-steps --json` to inspect the folder,
`takumi kata project pin daily-steps` to put its review page in the Palette,
and `takumi kata project unpin daily-steps` to remove that shortcut.
`takumi kata open project:daily-steps` opens the review page.
`takumi kata project run daily-steps` asks before launch. A coding agent
cannot confirm it on your behalf.

### Using a separate coding agent

Use `--request` to prepare a multi-file build for an agent you already use.
This writes JSON to stdout without contacting a provider. It includes the
description, the source being revised and asset names, sizes and shapes.
Review it before sharing. Keep the local `seen` value and give the agent
the `system` instructions and `request` data. Save its single project JSON
object as `reply.json`.

```sh
takumi kata build Reader --asset bible.json --request < brief.txt > packet.json
takumi kata build Reader --asset bible.json --reply reply.json \
  --seen "$(jq -r .seen packet.json)" < brief.txt
```

For a revision, use a new name and add `--from "$entry"` to both commands.
Use identical input for both calls. A changed description, prompt, source or
asset invalidates the token (exit 6). Start again with a fresh request.
The token checks freshness, not authorship. Review the new copy before running it.

### Using the configured assistant

To build from a terminal, pipe a description into `takumi kata build --auto`.
Without flags it requests a simple app or plan. Use `--project` for a QML app
or `--from <file>` to draft a revision. For example, with a local JSON file
containing an array of books with names and chapters of verse strings, run

```sh
entry=$(printf '%s' 'Make a reader with chapter navigation and phrase search.' |
  takumi kata build Reader --project --asset "$HOME/Downloads/bible.json")
printf '%s' 'Add bookmarks and a collapsible index. Keep search.' |
  takumi kata build --from "$entry"
```

Each build prints the entry path. Open it with `takumi kata open`.
With `--progress`, JSON lines come before it: `phase` (`thinking`, `writing`,
`checking`), and `file` with `add`, the next piece of that file (Claude Code only).
Repeat `--asset` for more files. Each attachment needs a distinct filename,
even if the files come from different folders. Kata supports JSON, CSV, plain text, Markdown,
PNG, JPEG and WebP. Attach new data explicitly. Older projects without an
asset list can also carry existing files named literally in `Qt.resolvedUrl`.
Store mutable settings separately in INI files.

The assistant returns a JSON object with a title and a `files` map of relative
paths to complete text files. A revision can return just the changed files
and optionally `remove` obsolete QML or JS files. It cannot replace packaged
data or delete `Main.qml`. Kata also accepts a single QML entry for compatibility.
Kata checks the whole copy before publishing it. The limits are 96 files,
200,000 bytes per generated file, 512 KiB of source and 32 MiB of data.
Provider context and response limits can be smaller. A failed or incomplete
response leaves the original alone.

## The Kata language

A plain .kata file becomes one of two things:

- a **plan**: steps that run in order and go back in one go;
- an **app**: a window with readings, sliders, switches and buttons, and a memory
  of its own: a counter, a tracker, a list.

```
# My corner for the evening
app "Evening corner"
  may change display, focus
  never files, wifi

  text "Wind down."
  show battery
  slider brightness
  switch night light
  button "Read"
    dim to 30
    quiet 60 minutes
  button "Put it back"
    undo

to dim to {level}
  brightness {level}
  night light on
```

A kata can do only what its first lines say it may. That is checked before
anything runs, through every word you made and every branch that would not run
today, and a file that breaks its own promise does not run at all.

`takumi kata open` (or **Kata** in the Palette) opens the window. It draws the
file as you save it: write in any editor, and see the app change beside it.

## A plan

```
plan "Get ready for a flight"
  may change display, wifi, bluetooth, power, apps
  never files

  power saver on
  if battery below 40
    brightness 20
  otherwise
    brightness 35
  open music
  wifi off
  bluetooth off

  if a step fails, undo all
```

- **`may change`** says what it may touch: `display`, `power`, `wifi`,
  `bluetooth`, `sound`, `focus`, `theme`, `apps`, `files`. A step outside it is
  a mistake. **`never`** is a promise on top, kept even when somebody widens the
  first line later.
- **`if … otherwise`** asks about the computer: `battery below 40`, `battery
  above 80`, `plugged in`, `on battery`, `wifi is on`, `night light is off`,
  `time is after 18:00`. Questions are answered once, as the plan starts, so a
  plan that turns Wi-Fi off does not change its own mind halfway. A question
  that cannot be answered (no battery) runs neither half. There is no `and`: a
  second `if` goes under the first.
- **`if a step fails, undo all`** puts back what was done when a step fails or
  you press Stop, the last step first. Without it the plan stops where it is and
  `takumi kata undo` puts it back when you say.

A step that cannot be taken back (`empty trash`) must be the last, or it would
stand in the way of undoing the ones after it, and needs a yes of its own.

## Your own words

`to` at the edge of the file teaches Kata a word, and `{level}` is a blank in it:

```
to dim to {level}
  brightness {level}
  night light on
```

Then `dim to 30` is a step anywhere in that file. A word can use other words. It
cannot use itself, and there are no loops, so every kata ends: written out in
full, the longest has 200 lines. The source limit is 200,000 bytes, with at
most 300 non-comment instructions and 400 characters per line. A file over the
limit fails as a whole.

## The words it knows

`takumi kata words` prints them, with what each touches.

| Line | Does |
|---|---|
| `brightness 40` | the screen, 1 to 100 |
| `night light on` | on or off |
| `volume 20` | 0 to 100 |
| `do not disturb on` | on or off |
| `quiet 90 minutes` | messages wait, until then |
| `wifi off`, `bluetooth on` | the radios |
| `power saver on` | on or off |
| `theme washi` | any theme you have |
| `open music`, `close browser` | an app you chose for the kind; closing asks it, as its own close button does |
| `open notes`, `open workshop` | a built-in app from `takumi app launch --list`, under `may change apps`. The window stays open after Undo. For music, terminal and files, `open` follows your default. Use `takumi app launch files` to request Takumi Files by name. |
| `empty trash` | for good |
| `takumi font size 15` | any other Takumi command that says what it touches |

Capital letters and `%` do not matter, and `#` starts a remark. Kata runs
Takumi's own commands and nothing else: there is no line that runs a program or a
piece of shell.

## An app

| Line | Draws |
|---|---|
| `text "…"` | a line of words |
| `metric "{pages} pages"` | a prominent value with the same substitutions as `text` |
| `metric "{time}" as "Local time"` | a value with a fixed caption above it, read together by a screen reader |
| `show battery` | a reading, kept up to date: battery, brightness, volume, wifi, bluetooth, night light, do not disturb, power saver, theme, time |
| `slider brightness` | a level: brightness, volume. It is set as you let go |
| `switch wifi` | on and off: wifi, bluetooth, night light, do not disturb, power saver |
| `choice "Binding" into binding` | a menu of two to eight options, saved as text |
| `button "…"` | your words; under it, its steps |
| `undo` | alone in a button: puts back what this app changed last, a slider let go of included; pressed again, the press before |

### Arranging controls

```
app "Reading log"
  remember pages as 0
  section "Today's goal"
    metric "{pages} of 30 pages"
    progress pages of 30
  row
    button "One more page"
      add 1 to pages
    button "Undo"
      undo
```

Run `takumi kata open daybook` for a working example with a clock, task list and session counter.

Use `row` for exactly two controls side by side. For a longer set, `grid 2` or
`grid 3` fills two or three columns in order, then starts another row. A
`section "Title"` stacks controls under a heading. Grids and sections each
need at least one control. Narrow windows can stack controls vertically.

Put each group directly under `app`, alongside any `remember`, `may change`
and `never` lines. Indent its controls two spaces further and a button's steps
another two spaces. Groups cannot contain other groups.

`takumi kata show reading-log --json` keeps the controls in source order.
A grouped control has a `layout` object with the group's `line`, `kind`,
`columns` and `title`. Its own `line` still identifies the control for
`takumi kata run reading-log --item 7`. Grouping leaves permissions and
Undo unchanged.

### What an app remembers

```
app "To do"
  remember tasks as a list

  text "{tasks} left"
  field "What needs doing?" into tasks
  list tasks
  button "Clear what is ticked"
    clear ticked tasks
  button "Undo"
    undo
```

`remember` goes under the app's name and says what kind of thing it is, by what
it starts as:

| Line | Holds | Drawn by | Changed by |
|---|---|---|---|
| `remember glasses as 0` | a number, 0 to 999999 | `show glasses`, `progress glasses of 8` | `add 1 to glasses`, `take 1 from glasses`, `set glasses to 0` |
| `remember name as "Ada"` | words, up to 500 letters | `show name` | `set name to "Bo"`, `clear name` |
| `remember tasks as a list` | up to 500 lines, each ticked or not | `list tasks` | `add "Milk" to tasks`, `clear tasks`, `clear ticked tasks` |

- `field "…" into tasks` is a line to type in: it adds to a list, and sets a
  number or words. Enter keeps it.
- A list with eight or more entries has a search field. **Ctrl+F** opens it
  for shorter lists too. Enter moves focus to the first match. Clear the
  search to see all entries again. The count,
  progress and `clear ticked` action still apply to the whole list.
- `text "{glasses} of 8 glasses"` says it among words. A list is said as how many
  are not ticked. `{battery}`, `{brightness}`, `{volume}`, `{theme}` and `{time}`
  work too.
- `if glasses is 8`, `is above 7`, `is below 8` and `if tasks is empty` ask about
  it in a button, beside the other questions.
- **`undo` works on it like on everything else**: a line taken out by mistake
  comes back with its tick, and a button that changed the screen and a number puts
  both back.
- It needs no `may change`, which is for the computer. The window then says
  "Changes nothing but what it remembers".

It is kept in `~/.local/share/takumi/kata/<name>.json`, in plain JSON, readable by
you alone. The file also holds the last 40 changes, so something you took out is
still in it for a while. Your copy of an example goes on where the example was.
Taking a line out of the kata forgets nothing until something else is kept by the
same name. A terminal changes it too, and `takumi undo` puts that back:

```
takumi kata keep to-do tasks add "Buy milk"
```

### Choices and calculations

```
app "Print order"
  remember binding as "Paperback"
  remember pages as 40
  remember copies as 12
  remember total as 0
  choice "Binding" into binding
    option "Paperback"
    option "Hard cover"
  row
    field "Pages per copy" into pages
    field "Copies" into copies
  metric "{total}" as "Pages to print"
  row
    button "Calculate"
      set total to pages * copies
      if binding is "Hard cover"
        set total to total + copies
    button "Undo"
      undo
```

Each hard cover adds one printed page per copy in this example. The menu
saves the exact option text, including case. Enter chooses the highlighted
option and Escape closes the menu without changing the value. Use two to
eight different nonblank options. A choice needs a text value to remember.

Use `set total to pages` to copy a number. Add one operator per step to
calculate with two remembered numbers or whole numbers from 0 to 999999.
Space the operator on both sides. Use `+` to add, `-` to subtract, `*` to
multiply and `/` to divide. Division drops the remainder. Division by zero
and results outside the allowed range fail.

Steps can use the result of an earlier assignment. All questions, including
`if pages is above limit`, `if pages is below limit` and `if pages is limit`,
use the values at the start of the press. To check a newly calculated result,
put that check in a separate button.

### In the Palette

`takumi kata pin evening` puts an app in the Palette beside your others, and
`takumi kata unpin evening` takes it out.

When a write fails, Kata leaves the original intact. Unsent and refused fields
remain separate while the window stays open. Edit, retry or remove the oldest
refused entry before moving to the next. A damaged data file shows a warning.
Before the next successful change, Kata copies the damaged file beside it
with a `.broken` suffix, adding a unique extension for later copies.

## Mistakes

Every mistake is said with its line, why, and what to do about it. When there is
one way to write the line right, it is given whole:

```
$ takumi kata check flight
Line 4: Kata does not know “brigthness 40”. Did you mean “brightness”?
    brigthness 40
  → brightness 40
    [unknown-word]
```

A promise wider than it needs to be is no mistake, and `check` says so: "It may
change more than it uses: Files".

`takumi kata check flight --editor` prints one diagnostic per line with its
path, line, column and stable error code. With `--json`, each error includes
`line`, `column`, `endColumn`, `source`, `code`, `message`, `fix` and `put`.
Columns count Unicode characters starting at one. The end is exclusive.
The range covers the instruction, excluding indentation and trailing
comments. Review `put` before replacing that range. It is null when the
checker has no single suggestion.

`kata 1` as the first line says which Kata a file was written for. A file that
asks for a newer one is not guessed at.

## Commands

| Command | Does |
|---|---|
| `takumi kata new "Movie night"` | starts one; `--app`, or `--from evening` for a copy |
| `takumi kata check <kata>` | its mistakes, without running it |
| `takumi kata show <kata>` | its steps, what it may touch and what goes back; `--commands` adds the line each runs |
| `takumi kata run <kata>` | shows it, asks, runs it |
| `takumi kata undo` | puts back the newest run, or the run you name |
| `takumi kata keep <kata> <what> <change>` | changes what an app remembers |
| `takumi kata list`, `words`, `open`, `pin`, `unpin` | as they say |

A kata is a name (`flight`) or a file (`./flight.kata`).

## Running and going back

`takumi kata show <file> --json` gives a plan or each button a `preview`
of selected commands, affected areas and source lines grouped by Undo support.
The window passes the corresponding opaque `seen` mark with the press.
If the file changes or another branch becomes active, the command exits
with status 6. Review the refreshed steps and press again. Unrelated readings
and guards on other buttons leave the selected button valid. Interactive runs
print their captured steps and check conditions again after confirmation.
One kata runs at a time. Each step has two minutes and nobody to answer it.

After each step the way back is written down
([undo.md](undo.md)), so what was done can go back even when the computer
stopped halfway. The whole run is one line in Earlier, and `takumi undo` takes it
back like any other change. What somebody changed since is left alone, and said;
so is what cannot go back:

```
$ takumi kata undo
Get ready for a flight: what could go back is back; this stays:
  Open Music · The app it opened stays open
```

The last 40 runs are kept, and beside them the last 40 presses that changed only
what an app remembers, so a day of ticks does not push out the way back of a plan.

## Agents

A coding agent can write a kata, check it and show it: a file of plain lines with
its limits on top is easier to read than a script. It cannot run one on its own
word. `takumi kata run` from an agent puts the plan on a card in the Core with
every step on it, each time, whatever flags it was given
([approvals.md](approvals.md)); a plan of more than 12 steps is too long for a
card and is yours to run. An agent can undo only what it ran, and `intent` and
the MCP server are never offered `kata run` or `kata undo`. `plan "Tidy" from
agent` makes the window say who wrote it. That is a courtesy, not a proof.

### The skill

`default/coding-agents/takumi-kata/` teaches Kata to a coding agent: how to
write one, what not to write, the words, every error and three examples. Claude
Code gets it beside Takumi's own skill when Claude is the assistant
([intent.md](intent.md#claude-code-as-a-coding-agent)). Its words and errors are
written from the language by `./test/kata --write`, and the suite fails when the
two differ, when an example does not check, or when a kata printed on this page
would not.

## What the limits are, and are not

`may change` is held by Takumi before a step runs, against what each command says
it touches in its own ABOUT block. It is not a sandbox:

- It is only as good as those labels. The suite checks each against the Takumi
  commands it calls, not against every program underneath.
- The file states its own limits. In a kata from somebody else, read those lines
  first: `may change files` is theirs to write and yours to refuse.
- An app that is opened does what that app does.
- Undo puts back settings. It does not bring back an app's unsaved work, a
  download that Wi-Fi off cut short, or the time.

## What it learned from

[Blood](https://github.com/anomalyco/blood) is a programming language whose files
say what they may do. Reading its source, guide and tests shaped these choices,
written here anew for a desktop. No code or text of it is here:

- limits are worked out from what a file really reaches, not from what it calls
  directly, and the refusal names the step;
- every error carries what to do about it, and a test fails when one does not;
- a spelling is suggested only when it is close for its length;
- undoing runs the newest first. Blood refuses a clean-up that could fail; a
  desktop cannot promise that, so Kata goes on past one that does and says what
  stays;
- a skill is generated from the tool's own tables and tested against it, so it
  cannot teach what no longer works;
- say what a boundary is not, next to what it is (above);
- an app is what it holds, how that is drawn, and what each press changes. In
  Blood's `ui` you write all three and the way back yourself; Kata draws from the
  lines and undoes every press;
- a check is itself checked: with the limits taken out of Kata, its tests must fail.

## Limits of the .kata language

- **Start by itself.** Nothing runs on a schedule or when something happens;
  [routines](routines.md) do.
- **Numbers.** Use a project for fractions, negative numbers or calculations
  that need values beyond 999999.
- **Custom drawing.** Use a project for a canvas,
  overlapping elements or controls that appear only under certain conditions.
- **Run anywhere but Takumi.** The same file on a phone or another system would
  need something there to draw it.
- **Reach the internet**, or read your files.
- **More than one window** at a time.
- The words of the language are English in every language of Takumi. What is said
  about them, the steps and the mistakes, is in yours.

A command joins the language by saying what it touches in its ABOUT block:
`touches: display` ([commands.md](commands.md)). `test/kata` then holds it to
having a way back, and to touching no less than the commands it calls.

## Files

```
lib/kata.sh                              the language: read, check, say, put back
default/coding-agents/takumi-kata/       the skill a coding agent reads
commands/kata/                           the commands above, and read (hidden), what an app shows now
shell/apps/kata.qml, shell/apps/Kata/    the window
default/kata/                            the examples: daybook, evening, flight, morning, to-do, water
default/kata/folio/                      Folio KJV, its offline text and source
~/.config/takumi/kata/<name>.kata        yours
~/.local/share/takumi/kata/<name>.json   what an app remembers, and its last 40 changes
~/.local/state/takumi/kata/<run>.json    a run: its steps and how each goes back
$XDG_RUNTIME_DIR/takumi-kata.lock        held while one runs
default/applications/takumi-kata.desktop, default/app-faces/takumi-kata.svg   the app and its icon
```
