# The assistant

This page is about Intent, Takumi's assistant: what it is, how to set it
up with Claude, OpenAI or a model on your own computer, how to type or talk to it, what it can and cannot
do, what it asks before doing anything, and exactly what leaves your
computer and when.

## What it is

You type a sentence in the Palette, such as "turn off bluetooth and dim the
screen to 30", and Intent does it with Takumi's own commands, the same ones
the Palette's rows run. It has no terminal of its own, cannot open your
files and cannot browse the web.

Intent needs a model to understand you. It can be a service you sign in to
or pay for: Claude, from Anthropic, or GPT, from OpenAI. Or it can be a
model on your own computer, where nothing you ask ever leaves it. Nothing is
sent anywhere until you choose one.

| | Mac | Windows | Takumi |
|---|---|---|---|
| Ask the computer to do something | Siri | Copilot | a sentence in the Palette, then Enter on "Ask the assistant"; or hold `Super+Space` and say it |
| Choose who answers | Apple | Microsoft | you: Claude, OpenAI, a model on this computer, or none |

## Delete a conversation

Open **Ask** and choose **Earlier** or press `Ctrl+B`. Use the bin beside
a conversation, or focus its row and press Delete. Check the title before
choosing **Delete**. Escape cancels. **Clear history** includes older
conversations outside the list and any hidden by search, including requests
from the Core and routine runs.

Deletion removes the local conversation and its Undo records permanently.
It leaves your changes, saved routines and any records held by your model
provider in place.

## Set it up

Type `assistant` in the Palette. Four rows offer a choice; the one in use
says "In use". In the first week, the empty Palette also has a "Set up the
assistant" row.

- **Use Claude for the assistant** uses your Claude account through Claude
  Code, so a Claude subscription works without a key. When Claude Code is
  missing, it asks "Install it from Anthropic?" and runs Anthropic's own
  installer, in your home folder, with no password. When Claude Code is not
  signed in, it offers to sign in, and your browser does the rest.
- **Use an Anthropic API key for the assistant** asks for a key from your
  Anthropic account. Claude is then paid for by that key.
- **Use OpenAI for the assistant** asks for an OpenAI API key and picks the
  newest general GPT model the key can use.
- **Use a model on this computer for the assistant** picks the model that
  suits your computer's memory and graphics card. It asks before it installs
  Ollama, which runs it (that asks for your password), and before it
  downloads the model, saying how big it is: a few gigabytes to tens. Then
  nothing you ask leaves your computer. Ask's Models page (Ctrl+3) shows
  every model against your computer's memory, so you can see which fit, get
  another, switch, or delete one to get the space back.

A key is checked by asking the service which models it can use, which costs
nothing. A key that does not work makes the field shake, and Intent asks
again.

Second route: `takumi intent setup claude`, `anthropic`, `openai` or `local`;
`takumi model` lists the models that fit this computer.
`takumi intent model` shows the model in use, and `takumi intent model
<name>` chooses another.

## Ask it something

Type a sentence with a space in it. A row with your sentence and "Ask
Intent" appears at the bottom of the Palette when nothing else matches
what you typed, or when a Will run line is showing (below). Press Enter on
it to ask.

Preview is off by default. If enabled, a **Will run** line shows the
commands Intent would run first after three words and a short pause.

While it works, the row says what is happening: "Thinking…", then each
command as it starts. The steps join a short thread above the row. You can
close the Palette and it carries on: the capsule shows a turning ring and
the step it is on, and a press brings the thread back. When it is done, the
capsule says what happened in a sentence or two.

When something goes wrong, the row says so in words: the assistant is not
set up, the key was refused, there is no internet, or the model declined.

## Talk to it

Hold `Super+Space`, say what you want, and let go. A tap still opens the
Palette; held, the capsule listens: the 匠 at its left opens into a little
wave that moves with your voice. When you let go it writes down what you
said, shows your words, and Intent does it, asking first before anything
big, just as when you type. "Talk to Takumi" in the Palette listens the same
way and stops when you stop speaking.

The first time, the Core offers to set up dictation, which downloads the
speech model that writes down what you say on your own computer.

To hear the answers as well as read them, type `spoken replies` in the
Palette. The first time, it asks to install a voice that runs on your
computer (about 6 MB), and asks for your password. The same row turns them
off.

There is no "Hey Takumi" yet: no free wake-word listener that works only on
your computer is available for Takumi's software sources, so you hold the
key instead.

## Work on screen with Hands

To get help inside an app, type `hands` in the Palette. Choose **Use Claude
Code for Hands** or **Use Codex for Hands** to use an existing sign-in. You
can also use an Anthropic or OpenAI API key. To install a client or sign in,
type `hands claude` or `hands codex` and open the client first. Choosing an
account for Hands leaves your Ask settings alone.

While Hands works, it sends screen images, window details, your instructions
and the results of actions to that provider. Close private windows before
you start, or let it see only the window in front (`takumi hands sees window`). If Ask uses a model on this computer, Hands still needs a
separate account or API key.

1. Select **Lend a hand** or press `Super+Alt+Space`, and type what you want or
   hold `Super+Space` and say it.
2. Watch the line. It goes from your words to the button or the text they mean,
   and fills. When it is full, Hands does it. Until then, touch the mouse or
   say "wait" and nothing happens.
3. When the line turns amber it waits for you, for as long as you like: before
   anything is sent, paid or deleted for good. Press the button yourself, say
   yes, or choose **Not yet**.
4. You can take the computer at any moment, just by using it. **Go on** gives it
   back.
5. If Hands is on and you cannot see it, `Super+Alt+Space` brings it back. If it
   ever stops by itself, a notice says so and why.
6. When it is done, press **Undo** beside anything you want back, or find it
   later in Earlier.

To learn instead, ask "show me how to make this bold". Hands marks the place,
says why and goes on once you have done it. **Do it for me** hands the step
back.

**Stop** is always the last button in its row; `Esc` twice does the same. To
choose how much of your screen its provider sees, click your words in the Core
once it is done: the screen, the window in front, or only the names of buttons
and fields, with no picture. `takumi hands always "Write in British English"`
tells it something for every time, and `takumi hands speed slow` gives you
longer to look.

## Ask: the assistant in a window

Open **Ask** from the Palette (type `ask`) to talk to Intent in a window of
its own. Type in the field at the bottom, or hold the microphone beside it,
speak, and let go: the window shows what it heard and asks that.

Each step Intent wants to take appears as a card before it runs: what it
does in plain words, the exact `takumi` line under it, and whether it ran at
once or asks first. A step that changes the system waits for you, with an
amber line at its side and two buttons, **Approve** and **Skip**. Enter
approves and Esc skips; a big change, such as an update, is approved only
with a press or `Shift+Enter`. What each step printed comes in under it, and
if one fails it says why in red.

The window keeps your earlier conversations, including the ones you had in
the Core. With no assistant set up yet, it offers **Set up the assistant**
instead.

### Routines

When Ask has done something useful, press **Keep as a routine** under it.
Give it a name, leave out any step you do not want, and choose when it runs:

- when you choose (Run now),
- every day, or every week, at a time,
- at login,
- when you plug in the charger (within two minutes),
- when you connect a USB drive or memory card.

Small steps run by themselves. You can make any of them ask first, every
time. Steps that change the system always ask, and a routine never keeps
your yes for them: on a schedule, it stops at such a step and leaves a
notice, "Evening waits for you at step 2"; **Go on** in Routines continues.

Every run leaves a notice saying what happened. If a step fails, the routine
stops there and says why; the steps after it do not run.

The **Routines** page (type `routine` or `every morning` in the Palette)
lists them with their last and next run: **Run now**, **Pause**, **Edit**
(when it runs, which steps ask) and **Delete**, which asks first. Each
routine is a small text file in `~/.config/takumi/routines/`.

| | Mac | Windows | Takumi |
|---|---|---|---|
| Run a few steps again, by hand or on a schedule | Shortcuts, automations | Power Automate | Routines, kept from what Ask did |

## What it does without asking

Commands that are small, local and easy to undo run at once: switching
Bluetooth off, the volume, the brightness, a theme. If one of them needs an
answer, it asks you right there, as the Palette would. "Keep this?" after
the screen changes is one; a Wi-Fi password is another. Your answer goes to
the command, never to the model.

## What it asks before doing

Anything bigger waits: installing an app, changing a system service,
updates, going back to an older system, anything that touches disks or how
the computer starts. These never run while the model is working. When it is
done, one question names every line it wants to run, in order: "Run takumi
install docker, then takumi power restart?"

- Enter runs them, in that order. The first one that fails stops the rest.
- Esc runs none of them.
- When one of them is a big change, such as an update, there is no default
  answer: `Shift+Enter` runs them, and Enter alone does nothing.

A command that needs your password asks for it in the capsule, as it always
does. The model never sees it.

## What it cannot do

- It cannot use anything but Takumi's commands: no terminal, no files, no
  web.
- It never sees a command that shows a secret: sharing a Wi-Fi network's
  password and showing the disk's recovery code are not open to it.
- It remembers nothing: every request starts fresh.
- It works for eight rounds at most on one request.
- It needs the internet and the service you chose. Nothing runs on this
  computer alone.

## What leaves your computer, and when

Before you set it up: nothing.

Once it is set up, these go to the service you chose (Anthropic for both
Claude choices, OpenAI for OpenAI):

- **While you type, if preview is on.** When a Palette search has three words or more and you
  pause, that text is sent to the model to fill the Will run line. This
  happens for any search of three words, not only ones meant for Intent. To
  change this setting, type `preview` in the Palette and press Enter on **Assistant
  preview while you type**. Press Enter again to confirm.
- **When you ask.** Your sentence, the list of Takumi's commands with a line
  about each, and what each small command it ran printed back, up to 4 KB
  each. Nothing else: not your files, your clipboard or your history, unless
  one of those commands prints them.
- **When you talk.** Only the words, once they are written down: the same
  sentence a typed request sends, and nothing more. The sound of your voice
  never leaves your computer: it is written down there and deleted at once.
  A spoken answer is made on your computer too.
- **When you set it up.** One request to check the key, or Anthropic's
  installer and sign-in for Claude Code.

With Claude Code, your other Claude Code settings still apply, but its tools
are only Takumi's.

## Keys stay in the keyring

An Anthropic or OpenAI key is kept in your keyring, the computer's own
store for passwords. With no keyring, it is kept in a file in
your home folder that only you can read. A key is never written on a
command line, in a log or in Intent's notes.

## What Intent writes down

On your own computer, Intent keeps notes of each request in
`~/.local/state/takumi/intent/transcript.jsonl`: what you asked, which
service and model, each command it ran and how it ended, what you were
asked and your answer, and its last words. Never a key, and never what a
command printed. A Will run preview writes nothing.

## Make your own with Kata

Kata is Takumi's own small language: plain lines in a file. Type `kata` in the
Palette, press **Make it yours** on an example, and change a line in the editor
that opens. The window beside it follows each time you save.

```
app "Evening corner"
  may change display

  slider brightness
  button "Read"
    brightness 30
    night light on
  button "Put it back"
    undo
```

- The line `may change` is a promise. A kata that would touch anything else is
  not run, and the window says which line and why.
- A **plan** runs its steps in order; an **app** is a window you keep using.
- **Undo** puts back everything the last run changed. What cannot be taken back
  says so before you press.
- An app can **remember**: open **To do** or **Water** in Kata's list for a list to
  tick and a count to add to. What you type stays on this computer, and Undo works
  on it too.
- An agent can write one for you, and you see every step before it runs.

Everything Kata can say is in [docs/kata.md](../docs/kata.md).
