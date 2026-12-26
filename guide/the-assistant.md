# Ask Takumi to do something

Type or say what you want, such as "turn off Bluetooth and dim the screen to 30", and the assistant does it. You choose
who answers: Claude, OpenAI, or a model on your own computer.

<!-- words: ai assistant intent ask claude openai chatgpt gpt ollama local model siri copilot voice privacy api key -->

The assistant works only through Takumi's own commands: settings, apps, updates, your tables and so on. It cannot
browse the web or open your other files.

## Set up the assistant

Nothing is sent anywhere until you choose who answers:

1. In the Palette, the search that opens with `Super+Space`, type `assistant`. `Super` is the Windows key, or Command on
   a Mac keyboard.
   <!-- try: assistant | Set up the assistant -->
2. Choose one of the rows in the table, and press Enter.
3. Follow the questions. They ask before anything is installed or downloaded.

| Choose | You need |
|---|---|
| **Use Claude for the assistant** | a Claude account, no key |
| **Use an Anthropic API key for the assistant** | a key you pay for by use |
| **Use OpenAI for the assistant** | an OpenAI API key |
| **Use a model on this computer for the assistant** | a few gigabytes of disk space or more |

Takumi suggests a model that fits your computer. To compare, change or delete models later, open **Ask** and press
`Ctrl+3`.

## Ask for something

You can ask from the Palette, wherever you are:

1. In the Palette, type what you want as a sentence.
2. Choose the row that says **Ask the assistant** and press Enter.
3. Read the answer. If the assistant wants to change something important, it asks you first.

You can close the Palette while it works. The Core, the bar at the bottom of the screen, shows the step it is on. To
stop it, press `Esc`.

## Say it instead

Hold `Super+Space`, say what you want, and let go. The first time, Takumi offers to set up dictation, which turns your
voice into words on your computer.

To hear the answers too, type `spoken replies` in the Palette and press Enter. The same row turns them off.
<!-- try: spoken replies | Turn on spoken replies -->

## Approve a change

Small things you can undo, such as the volume or the theme, happen at once. Anything bigger waits for you, such
as installing an app or updating. The question shows exactly what will run:

- To allow it, press Enter.
- To refuse it, press `Esc`.
- For a big change, such as an update, press `Shift+Enter`. Enter alone does nothing.

If a change needs your password, Takumi asks for it. The assistant never sees it.

## Keep a conversation in a window

Open **Ask** to see every step and your earlier requests, including the ones from the Palette:

1. In the Palette, type `ask` and open **Ask**.
   <!-- try: ask | Open Ask -->
2. Type in the field at the bottom, or hold the microphone beside it and speak.
3. When a step waits for you, choose **Approve** or **Skip**.

To put back what a request changed, choose **Undo** under it. Some changes cannot be undone, and the step says so before
you approve it.

## Delete a conversation

Deleting removes a conversation and the way to undo its changes from this computer. The changes themselves stay:

1. In **Ask**, choose **Earlier** or press `Ctrl+B`.
2. Choose the bin beside the conversation. To delete all of them, choose **Clear history**.
3. Confirm with **Delete**, or with **Delete all**.

Anthropic or OpenAI may still have its own record of what you sent.

## What leaves your computer

With a model on this computer, nothing you ask leaves it. With Claude or OpenAI, these things go to the service you
chose:

- **When you ask:** your sentence, a list of Takumi's commands, and what each command it ran printed. Your files, your
  clipboard and your earlier requests are not sent, unless a command prints them.
- **When you speak:** only the words, once your computer has written them down. The sound of your voice never leaves
  your computer.
- **When you set it up:** one request to check your key, or the sign-in for Claude.

Your key stays in the computer's own password store. Your requests are also written down on this computer, so that Ask
can show them.

An extra setting shows what the assistant would do while you type. It is off at first. When it is on, every search of
three words or more goes to the service. To check it, type `preview` in the Palette and look for **Assistant preview
while you type**.
<!-- try: assistant preview | See the preview setting -->

## Learn more

- [Routines](routines.md): keep something the assistant did and run it again.
- [Let Hands use the computer](hands.md): get help inside an app, with the pointer and the keyboard.
- [Passwords, locking and privacy](privacy-and-security.md): choose what apps can see.
