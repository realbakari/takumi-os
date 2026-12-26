# Writing the guide

The guide is `guide/*.md`. The Guide app ([where-things-live.md](where-things-live.md)) shows it, the Palette and the
assistant search it (`takumi guide find`), and GitHub renders the same files. This page says how a page of it is
written. The way of working is Google's: its
[technical writing courses](https://developers.google.com/tech-writing) and
[developer documentation style guide](https://developers.google.com/style/highlights). `test/guide` checks every rule
here that a program can check.

## 1. Know the reader

Write for one person: they used a Mac or a Windows PC last week. They know what a file, an app, Wi-Fi and a browser
are. They do not know Linux, a terminal, or any word Takumi made up.

- Explain a Takumi word the first time a page uses it: the **Core** (the bar at the bottom of the screen), the
  **Palette** (the search that opens with `Super+Space`), the **Strip** (your windows, side by side). `Super` is the
  Windows key, or Command on a Mac keyboard.
- Leave out why Takumi is built a certain way. That belongs in `docs/`.
- Say "you". Use the present tense and the active voice. Do not use idioms, jokes, "simply", "just", "easy" or
  "please".

## 2. Decide the page

One page answers one kind of need. Before writing, finish this sentence: "After this page, you can…". If it needs
"and" twice, it is two pages.

| Kind | Title | Holds |
|---|---|---|
| Task | starts with a verb: "Join a Wi-Fi network" | procedures, each under a heading of its own |
| Concept | a noun: "Windows and the Strip" | what a thing is, a short example, then the tasks |
| Reference | a noun: "Keyboard shortcuts" | tables to look things up in, no story |
| Problem | what the person sees: "There is no sound" | the likeliest fix first |

A page is at most about 900 words, except for reference and problem pages.

## 3. Outline, then draft

Every page has this shape:

1. `# Title`, in sentence case.
2. One paragraph of one to three sentences: what the page helps you do. Not "This page is about".
3. `## Before you begin`, only when something is needed first.
4. The sections, the most wanted first. Each heading is a task ("Connect headphones") or, for a concept, a noun. No
   heading starts with an -ing word, and no two headings on a page are the same.
5. `## Learn more`: two to four links to what a reader wants next, each with a few words saying what is there.

After a heading comes at least one sentence before a list, a table or steps, and it ends with a colon when the list
comes straight after it.

## 4. Write steps a person can follow

- Number the steps. Start each with a verb, and put one action in each.
- Say where before what: "In the Palette, type `wifi`." Say the goal before the action: "To see every network,
  choose **All networks**."
- Say what happens after an action in the same step: "Press Enter. The Core shows the network's name."
- Start a step that can be skipped with "Optional:".
- Give one way, the shortest that works for everybody. Name a second one only when it is for the keyboard, a
  touchscreen or a screen reader.
- More than eight steps are two procedures.
- One step is a sentence, not a list.

## 5. Mark the words

| What | How | Example |
|---|---|---|
| Something on the screen: a button, a row, a setting | bold, exactly as it is written there | **Fix what's safe** |
| A key or keys pressed together | code | `Super+Space`, `Esc` |
| Words to type, a file, a command | code | `night light` |
| Another page | a link whose words say what is there, never "here" | [back up your files](backups.md) |

Use a numbered list for steps, bullets for things in no order, and a table for things with two or more facts each. Keep
a table's cells under about twelve words.

Notes are GitHub's alerts, at most two on a page:

```
> [!WARNING]
> Erasing cannot be undone.
```

`NOTE` is for something that helps, `TIP` for a quicker way, `WARNING` for something that can lose work or money.

## 6. Let the page do it

A line of its own after a step or a paragraph puts a button there in the Guide app. GitHub shows nothing.

```
<!-- try: night light | Open night light -->
```

The button opens the Palette with the words before the bar already typed. It never runs anything by itself: the
person sees the row and presses Enter. Use it where a procedure starts, at most once a section. In a list it is
indented like the step it belongs to.

A second kind of line gives words people may search by that the page does not use. Every page has one under its title,
and a section may have its own under its heading:

```
<!-- words: internet wireless router -->
```

`guide/README.md` is the contents: each `##` is a group, and each line of it a page with what it helps you do. A page
that is not there is not in the guide.

## 7. Check it against Takumi

Every name, key and step is checked in the code before it is written, and again before it is merged:

- a key: `config/niri/takumi/defaults.kdl`, or the app's own window in `shell/apps/`
- the words on a button or a row: `shell/`, `commands/` (`title:`, `summary:`) and `lib/`
- a command: `commands/<group>/<name>`

What cannot be found is left out. When Takumi changes, the page changes in the same commit.

## 8. Edit

Read the draft aloud, as the reader. Then:

- cut every sentence that does not help them do the thing;
- split sentences over 26 words, and paragraphs over five sentences;
- replace each word they would not say ("utilise", "daemon", "compositor") with one they would;
- check that the page does what its first paragraph promised, and nothing more;
- run `./test/run guide`.
