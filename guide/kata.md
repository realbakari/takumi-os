# Make your own app with Kata

Build a small app or a list of steps in plain lines of text, such as a set of evening settings or a list to tick. You
can describe it and let the assistant write it, or write it yourself.

<!-- words: programming script automate build app shortcut language todo counter tracker custom -->

A file you make is called a kata. It is one of two things:

- A **plan** runs its steps in order.
- An **app** is a window with buttons, sliders and lists that you keep using.

## Try an example

Kata comes with examples, such as **To do** and **Water**:

1. In the Palette, the search that opens with `Super+Space`, type `kata` and open **Kata**. `Super` is the Windows key,
   or Command on a Mac keyboard.
   <!-- try: kata | Open Kata -->
2. Choose an example to open it.
3. To change it, choose **Make it yours**. Your copy opens in the text editor.
4. Change a line and save. The Kata window shows the result at once.

## Describe an app

The assistant can write a kata for you. [Set it up](the-assistant.md) first. With Claude or OpenAI, your description is
sent to that service:

1. In **Kata**, type what you want under **What do you want to build?**.
2. Choose **Build**, or press `Ctrl+Enter`. A large app can take ten minutes or more.
3. Read what it may change and its steps, then use it.

To improve it, choose **Refine** and describe what should be different. You get a new copy, and the earlier one stays.

For drawings or several views, turn on **Multi-file project** before you build.

> [!WARNING]
> A project is a full program: it can open your files and run commands. Run only projects you trust. The limits on this
> page apply to plans and simple apps only.

## Write an app

This app has a slider and two buttons:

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

- `may change` is a promise. If the app would change anything else, it does not run, and the window says which line is
  wrong.
- The lines under a button are its steps.
- `undo` puts back what the app changed last.

To start a new one, choose **Start from a template** in Kata, type a name, and choose **New app**.

## Write a plan

A plan can check something first, such as the battery:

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

Open the plan in Kata, read its steps, and choose **Run**. To put everything back, choose **Undo**. A step that cannot
be undone says so before you run it.

## Keep a list or a number

An app can remember things. This one keeps a list:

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

What you type stays on this computer. `remember glasses as 0` keeps a number instead, and `add 1 to glasses` under a
button counts up.

## Use the Terminal

These commands do the same from the Terminal. `flight` is the name of a kata:

| Command | What it does |
|---|---|
| `takumi kata words` | lists every line you can write |
| `takumi kata check flight` | finds mistakes, and says how to fix them |
| `takumi kata run flight` | shows the steps, asks, then runs them |
| `takumi kata undo` | puts back what the last run changed |
| `takumi kata pin flight` | puts it in the Palette beside your apps |

A kata does not start by itself. To run something on a schedule, use [a routine](routines.md).

## Learn more

- [Routines](routines.md): run steps every day, at login or when you plug in.
- [Ask Takumi to do something](the-assistant.md): change settings with a sentence.
- [Watch coding agents](coding-agents.md): have an agent write a kata for you to check and run.
