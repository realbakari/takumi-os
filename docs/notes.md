# Notes

Notes is somewhere to write a thing down in two seconds, kept as plain files
that are yours. It is a window of its own (`shell/apps/notes.qml`, opened by
`takumi notes open` or the Palette's **Notes** row), and every part of it is a
command.

## What it does

**Writing.** A wide window shows the list on the left and a blank note on
the right. A narrow window opens to the list if there are saved notes.
Choose **New note** to write, or **All notes** to return to the list.
With no saved notes the editor opens immediately. Opening a specific note
always takes you to that note. The first line is the title.

**The note** is plain text no wider than reads well (about 62 letters), set a
size larger than the shell's own words, from the window's margin as in every
Takumi app. The window's bar over it says **Notes** and, quietly, how many
words the note has and **Keeping…** or **Kept** (with no note open, how many
notes there are), with **New note** at its right. What an action says there
("Pinned") goes after five seconds; a failure stays, in red over the note,
until the next thing is done. Under the note: **Read**, **Pin** (or **Unpin**),
**Show in Files**, and **Take out**, which asks first, in place, and then
moves the file to the Trash.

Undoing an edit during an autosave keeps the latest text when you switch
notes or close the window. Before moving a note to the Trash, including
when you leave it empty, the window passes the last known revision to
`takumi notes remove`. A file edited elsewhere stays in place.

While the window stays open, Notes remembers the caret, selection direction
and scroll offset for up to 32 recently visited files. It keeps coordinates
in memory and restores them only when the file’s version still matches.
If a save or open fails during a switch, the list returns to the note that
is still in the editor.
Closing after a failed save retries the write. If it fails again, the window
stays open with the draft intact.

When the window gets shorter, the editor keeps a visible caret in view. If
you scrolled away from it to read, resizing leaves that position alone.

**Read** (Ctrl+R, and **Write** to come back) shows the same note as its
Markdown draws: headings as headings, lists as lists, `- [ ]` and `- [x]` as
boxes at the writing size, what is marked strong as strong, quotes set in,
code (in backticks or fenced) in the code face, and links in the accent, which
open when pressed. The first line is drawn as the note's heading whether or
not it was marked as one, and every line end is kept as one. Takumi draws it
itself (`shell/apps/Notes/Read.js` and `ReadBlock.qml`), so code is in the
code face whatever fonts are installed; a table is left to Qt's own Markdown.
Pressing a box ticks it, or clears it, in the note: the one letter between its
brackets changes and the note is kept as after any typing; Ctrl+Z in Read
clears the last tick again. Nothing else in the file changes while reading
(`TAKUMI_NOTES_VIEW=read` opens the window that way). In Read, use the arrows, Page Up, Page Down,
Home and End to move through the note. A slim marker on the right shows
where you are in longer notes.

**The list.** **New note** sits beside the name. Below it is a full-width
search field (Ctrl+F), then the notes under small
headings: **Pinned**, then **Today**, **Yesterday**, **This week**, **This
month** and **Earlier**, by when each was last changed. A row is a note: its
title, under it when it was last changed (the time alone under **Today** and
**Yesterday**, which have said the day; else "3 December", with the year when it
is another) and its next line. A small
pin marks the pinned ones. The open note has the accent's rail. While words
are being looked for there are no headings. Arrows move by note and keep
the selected row visible. Return waits for the current search to finish
before opening a result. Changing the search, pressing Escape to clear
it or leaving the field cancels that request.


## What it leaves out

- **Formatting while you write.** While it is being written a note is the
  text it is, in one size and weight (Qt's plain editor has no other); its
  first line, the title, is in the full ink and the rest a little under it.
  **Read** is where its Markdown is drawn. A box ticked in Read is two edits
  in the writing's own undo (Ctrl+Z in Write takes it back in two presses).
- **Folders.** Folders inside the notes folder are not listed and not
  touched. One folder, found through by typing.
- **Sync.** Notes sends nothing anywhere. Point `notes.toml` at a folder that
  something else syncs.
- **Attachments.** A note is text. Pictures and other files in the folder are
  left alone.
- **Dates in other languages.** "Today" and "Yesterday" follow Takumi's
  language; month names are English.
- **Line height.** The writing has the font's own line spacing: the plain
  text editor Qt gives has no setting for it.

## Tests

`test/notes` runs the commands in a home of its own against fake `gio`,
`qs` and `xdg-user-dir`: notes from words and from standard input,
names for awkward titles, the list's order and wording, renaming without loss
and never over another note, a save refused when the file changed, finding
with accents, pins, the Trash through `gio` and by hand, ids that try to
leave the folder, another folder, what is not a note left alone, the
Palette's rows, no text in any argument, and under node the order the window
does things in.
