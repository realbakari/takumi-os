# Files

Your folders, in a window of Takumi's own. It opens on the folder itself at its most useful scale, is worked
from the keys first, and every mark on it is a reading of something true: how big, how old, how full.

It is the file manager, and the only one you meet: folders open in it (`inode/directory`, [apps.md](apps.md)),
"Show in folder" elsewhere in Takumi opens it with the file chosen, and it does what GNOME Files did, archives
and Open With included. GNOME Files (nautilus) is still installed, because xdg-desktop-portal-gnome needs it
to draw every app's open and save dialogs, but it is out of sight: a migration hides its app entry
(`~/.local/share/applications/org.gnome.Nautilus.desktop`, `Hidden=true`; delete the file to see it again).

## What it does

```
takumi files [folder or file]          the window, on a folder, or on a file's folder with the file chosen
takumi files list <folder>             what a folder holds, as JSON: name, kind, size, modified, hidden
takumi files open [--with <app>] <file…>   open files in the apps chosen for them, or in another app
takumi files unpack <archive…>         take out what an archive holds, beside it (zip, 7z, rar, tar, images)
takumi files zip <file…>               put things in one zip beside them
takumi files empty --yes               empty the Trash for good
takumi files trash <file…>             put things in the Trash, from where they can be put back
takumi files restore <name>            put something back from the Trash where it was
takumi files rename <file> <name>      rename in its own folder, never over another
takumi files folder <in> [name]        a new folder, "New folder" or the name given, numbered when taken
takumi files copy [--json] <file…> <folder>    copy in, never over what is there, saying how far it has got
takumi files move [--json] <file…> <folder>    move in; to another disk the original goes once the copy is whole
takumi files paste [--json] <folder>   copy the files on the clipboard into a folder (exit 6: none there)
takumi files keep [--remove] <folder>  keep a folder down the side, or let it go
takumi files watch | places | peek | with | clip   what the window reads, and its clipboard (hidden)
```

Trash, restore, rename and move carry risk 1: each changes where something is, and each can be taken back.
Emptying the Trash is risk 2 and the only act in Files that deletes: the command does nothing without
`--yes`, and the window asks for a held press.

## The window

**The sentence.** Beside the folder's name, one computed line: "12 items · 2.3 GB in files · 8 changed
today · 1 hidden", and "read only" when the folder is not yours to change. With several chosen it reads
those instead: "3 chosen · 41 MB · 1 folder not counted".

**Two lenses of the same folder.** The list (Ctrl+2) is a ledger: each row its kind's mark, its name, a bar
on one size scale from bytes to a terabyte (marked KB, MB, GB, TB, so a 2 GB disk image and a 20-byte note
sit where they truly are), the size or how many items a folder holds, and when it changed. A file in a
programming language wears that language's dot in the colour GitHub's
[Linguist](https://github.com/github-linguist/linguist) gives it. The headings set
the order: Name, Size, Changed, folders always first. The grid (Ctrl+1) shows pictures as themselves and
every other file as a sheet with its kind's glyph and its ending; code as a sheet with its language's short
name ("py", "rs", "qml") and its dot. Switching lens keeps what is chosen and
the item under the keys.

**Languages.** Where a folder holds code, the news line carries its languages the way Linguist shows a
repository: one bar of their shares by bytes, each in its colour, and the three largest named ("Python
62.1%"), the rest as Other. Programming and markup count; data (JSON, YAML) and prose (Markdown) are named
on their files but left out of the bar. Languages are known by ending and by whole name (`Makefile`,
`Dockerfile`, `PKGBUILD`), from a table of Linguist's names and colours in `lib/files.sh`. Their colour is
drawn only in their own marks.

**When things changed.** Along the foot, one scale from now back five years, marked at an hour, a day, a
week, a month and a year: a tick for every item, taller and in the accent for those chosen. The item under
the keys is named on a leader. A folder's busy days show as a darker band; pressing the scale chooses the
item nearest.

**The side.** Home, Documents, Downloads and Pictures; folders you kept (Ctrl+D, or the menu); drives, each
with a gauge of how full it is and an eject button, or its state in words when it is not open
([drives.md](drives.md)); the Trash with its count; and at the foot this computer's disk, free of its size.
A gauge turns amber past nine tenths. Files let go on any place go there.

**Peek** (Space). A panel at the right: a picture drawn whole, a PDF's first page, a video's frame, a text's
first lines, a folder's first names, and under it what it is: kind, size to the byte, when it changed to the
second, pages, length, lines or pixels, where. The arrows walk on with it open. What cannot be drawn says
why ("No page can be drawn without pdftoppm", "Its contents are not a picture that can be drawn").

**The news line.** A copy or move under way, with a line for how far it has got; afterwards the last act, its
time, and "Ctrl+Z takes it back". Trashing, renaming, new folders, moves and copies can all be taken back.

**The menu** (the right button, the Menu key or Shift+F10) grows from where it was opened and says each
act's key, so it teaches the keys. Besides opening, renaming, copying and the Trash it has:

- **Open with…**: the apps that say they open the file, the one it opens in now first and marked "now".
- **Take out here** for an archive: one thing at its top comes out as itself, more in a folder named after
  the archive. **Put in a zip** makes one beside what is chosen. Both can be taken back.
- **Offer to a phone with Drop** ([drop.md](drop.md)), and, where they are set up, **Send to…**, **Send to
  phone**, **Make smaller to send** and **Write to a USB stick** ([sharing.md](sharing.md),
  [drives.md](drives.md)).

In a folder that is not yours it says what is left out and why.

**Emptying the Trash.** In the Trash, "Hold to empty the Trash" fills in the danger colour while it is held,
for a second and a fifth; let go before it is full and nothing happens. Shift+Delete held does the same.

## Keys

```
arrows, Home, End, PageUp/Down   walk (Shift chooses a range)      Enter, Ctrl+Down   open
Backspace, Alt+Up, Ctrl+Up       up a folder                       Alt+Left/Right     back, on
typing                           find by name, held for a second   Ctrl+L             type a path (Tab completes)
Space                            peek                              Escape             close peek, stop finding, choose nothing
F2                               rename in place                   Delete, Ctrl+Backspace   to the Trash
Shift+Delete, held, in the Trash   empty it for good
Ctrl+C, Ctrl+V (Super+C, +V)     copy, paste here                  Ctrl+Shift+N       new folder
Ctrl+A                           choose all                        Ctrl+Z             take back
Ctrl+H                           hidden items                      Ctrl+D             keep this folder in the side
Ctrl+1, Ctrl+2                   grid, list                        Ctrl+R, F5         read again
Ctrl+O                           open                              Ctrl+W, Ctrl+Q     close
```

In the Trash, Enter puts back.

**Dragging.** Out of the window, files go as `text/uri-list` to any app that takes them. Within the window a
drag moves; from another app it copies. A folder, a crumb or a place lights while it would take what is held.

## The Trash, and what is never done

- Trashing follows the [freedesktop.org Trash specification](https://specifications.freedesktop.org/trash-spec/latest/):
  the thing goes to `~/.local/share/Trash/files`, and a record of where it was and when goes to `info/`. The
  record is made first, and only under a name no other record has, so two trashings never share one.
- On another disk, Files asks `gio trash` to use that disk's own Trash; with none there, the file stays
  where it is and Files says so. It is never deleted instead.
- Putting back goes to where it was; if a thing of that name is there now, it comes back numbered
  ("letter 2.txt"); if its folder has gone, the folder is made again.
- Nothing is copied, moved or renamed over something that is there: a second "notes.txt" is "notes 2.txt".
- A folder is not copied into itself. A move to another disk copies first and removes the original only
  once the copy is whole.
- Your home folder and the Trash itself are never trashed.
- Taking out an archive works in a hidden folder beside it and is moved into place only when whole; one
  that cannot be read leaves nothing behind.

## Not yet

Cut and paste (a drag within the window moves), tabs, finding by name below the folder that is open, and
looking inside an archive without taking it out.

## How it works

`lib/files.sh` does everything; the window only runs `takumi`. `takumi files watch` reads the folder with
python3 (`python3 -I`) and says it again as one line of JSON each time it changes, checking every second,
and stops when the window is gone. `peek` uses `pdfinfo` and `pdftoppm` for a PDF, and `ffprobe` and
`ffmpeg` for a video, writing pictures to `$XDG_RUNTIME_DIR/takumi-files/peek`. Copies and moves are `cp -R
-p` and `mv`, said as lines of JSON: `start`, `progress`, `item`, `failed`, `done`. Archives are `bsdtar`'s
(libarchive, which pacman itself needs). Open With reads the file's type with `xdg-mime` and the apps that
declare it from their entries (lib/apps.sh), and opens with `gio launch`. Kept folders are GTK's bookmarks,
so other apps' file choosers see them too.

## Where it lives

```
shell/apps/files.qml, shell/apps/Files/      the window: FilesModel (where it is, what it heard), FilesPage,
                                             Places, Ledger, Tiles, Ages, Peek, Menu, Kind, Gauge, Grip,
                                             Rename, Head, Sizes
commands/files/                              the commands
lib/files.sh                                 everything they do
default/applications/takumi-files.desktop    its app entry, the inode/directory default
default/app-faces/takumi-files.svg           its icon
~/.local/share/Trash/                        the Trash
~/.config/gtk-3.0/bookmarks                  the folders kept down the side
migrations/20261208121500-files-is-the-file-manager.sh   homes still on GNOME Files move to Files
migrations/20261208123000-gnome-files-out-of-sight.sh    GNOME Files' app entry hidden
```

`test/files` checks it all on a folder of its own ([testing.md](testing.md)).
