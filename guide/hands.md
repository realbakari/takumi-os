# Let Hands use the computer

Give Hands a task in any app, and it moves the pointer and types for you while you watch. You can correct it, stop it,
or ask it to show you how to do something yourself.

<!-- words: hands agent computer use control mouse pointer automate teach show me how lend a hand -->

## Before you begin

Hands needs Claude Code or Codex with an account, or an API key from Anthropic or OpenAI. A model on your own computer
does not work for Hands.

The first time you start Hands, close and reopen your apps, so that Hands can find their buttons.

> [!WARNING]
> While Hands works, pictures of your screen go to the service you choose. Close private windows first, or choose what
> it sees, as described below.

## Set up Hands

Choose the account Hands uses. This does not change the one the assistant uses:

1. In the Palette, the search that opens with `Super+Space`, type `hands`. `Super` is the Windows key, or Command on a
   Mac keyboard.
   <!-- try: hands | Set up Hands -->
2. Choose **Use Claude Code for Hands** or **Use Codex for Hands**, and press Enter. To pay with a key instead, choose
   one of the **API key** rows.

If Takumi says that you are not signed in, type `hands claude` or `hands codex` and choose **Claude Code** or **Codex**.
Sign in there, then choose the account again.

## Give Hands a task

You can type the task or say it:

1. Press `Super+Alt+Space`. A field opens in the Core, the bar at the bottom of the screen.
   <!-- try: lend a hand | Start Hands -->
2. Type what you want and press Enter, or hold `Super+Space` and say it.
3. Watch the line that points at the next button or word. When the line is full, Hands acts.
4. When the task is done, choose **Undo** beside anything you want back.

To correct Hands while it works, press your words in the Core, type something else and press Enter.

## Take over or stop

You are always first. Use any of these while Hands works:

| To | Do this |
|---|---|
| Pause | Move the mouse or press a key |
| Let it continue | Choose **Go on** |
| Stop at once | Press `Esc` twice, or choose **Stop** |

Hands also stops when the screen locks, and after ten minutes with nothing to do.

## Approve a final step

Before Hands sends, pays, posts or deletes something for good, the line turns amber and waits for as long as you need:

- To go ahead, press the button on the screen yourself, or say "yes".
- To refuse, choose **Not yet**.

Hands also asks before a big change to the system. It never types passwords, card numbers or codes: it waits while you
type them, and does not look at the screen until you say that you are done. It cannot lock, restart or shut down the
computer.

## Learn how to do something

Ask Hands to show you instead of doing it:

1. Start Hands and ask, for example, "show me how to make this bold".
2. Do the step it marks. Hands sees that you did it and marks the next one.
3. Optional: choose **Do it for me** to have Hands do a step, or **Next** to skip it.

## Choose what Hands sees

You decide how much of the screen goes to the service. While Hands is on and has finished a task, press your words in
the Core. Then choose **the screen**, **only the window in front** or **names only**.

You can also choose before you start, with one of these commands in the Terminal:

| Command | Hands sees |
|---|---|
| `takumi hands sees screen` | the whole screen |
| `takumi hands sees window` | the window in front |
| `takumi hands sees names` | names of windows, buttons and fields, and their text, but no picture |

## Change how Hands works

These commands go in the Terminal:

| Command | What it does |
|---|---|
| `takumi hands speed slow` | shows each step for longer before it acts |
| `takumi hands always "Write in British English"` | keeps an instruction for every task |
| `takumi hands listen free` | listens without a key while Hands is on |

To go back, use `takumi hands speed normal` and `takumi hands listen held`. To remove an instruction, add `--remove`
before its words.

## Learn more

- [Ask Takumi to do something](the-assistant.md): change settings and apps with a sentence.
- [Go back to an earlier moment](earlier.md): see everything Hands did, and undo it later.
- [Watch coding agents](coding-agents.md): stop Hands and every other agent with one key.
