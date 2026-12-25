# Files

Your folders, in a window of Takumi's own. It opens on the folder itself at its most useful scale, is worked
from the keys first, and every mark on it is a reading of something true: how big, how old, how full.

Files handles folders (`inode/directory`) and local browser downloads. A home migration
repairs missing and old folder defaults, keeping explicit alternatives. A visible custom
Nautilus launcher is preserved. The hidden compatibility entry lives at
`~/.local/share/applications/org.gnome.Nautilus.desktop`.

Opening a ZIP, tar archive, 7z or RAR file uses Peek in Files unless another
handler was chosen. This lists the contents without extracting them. “Take out
here” is a separate action. A browser reveal selects the archive without opening
the preview.

## Browser downloads

When the compositor starts directly in a VM or after a graphics driver failure,
`takumi session start` sets the desktop name to `takumi` and the session type
to Wayland. The login script imports them before starting apps. This selects
`takumi-portals.conf`, which keeps the same Files and Core handlers as
`niri-portals.conf`. Other requests such as Settings use GTK in these sessions
because the GNOME backend requires an active `graphical-session.target`.

The session starts `takumi-files.service` after importing the display environment. It handles
[FileManager1](https://wiki.freedesktop.org/Specifications/file-manager-interface/) on the session bus.
“Show in folder” selects local files together in their parent folder, including hidden items.
“Properties” opens Peek. A single request must refer to one folder. Remote URLs are rejected.
If a different file manager is selected, the folder opens through the system default.

The [file chooser portal](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.impl.portal.FileChooser.html)
starts `takumi-chooser.service` on demand. Single downloads, opening one file or several, and
ordinary folder selection use a separate Files window. Double-click a folder to enter it, use Alt+Up to go
up, Ctrl+H for hidden items and Escape to cancel. Save asks before returning an existing
filename. Choosing a folder, the button names what it gives: "Choose “b”" for the folder under the keys,
or the open one when none is. The portal returns the local file address to the app, which writes the download.
Each request has its own private response directory in the session runtime folder.

The chooser uses the Files sidebar. In narrow windows, Home and Downloads shortcuts
sit beside the current path. The chooser floats over the app that asked, whatever language
the desktop speaks: niri knows it by its title, which is not translated.

For uploads, Files shows the app’s requested file type and keeps folders visible. The type is a
button like the others, with a chevron. Click the type or press Alt+Down to choose another. Use the arrow keys and Enter to
apply a type or Escape to keep the original. Changing types clears a selection that
no longer matches. The folder reader checks case-sensitive filename patterns and
MIME types inferred from the filename without opening file contents.

Takumi's own commands and windows open the same window with `takumi files choose`
(`files_pick` in `lib/files.sh`): Drop and Phone to offer files, a VPN file, a
picture for a theme or a photo, a PDF to sign, a video to trim, where a sketch is
saved. In the Core, the Core steps aside for the chooser.

When an app or Drop or Phone asks for several files: Ctrl+click or Space adds one,
Shift+click or Shift+arrow a run, Ctrl+A every file shown (never a folder), and the
button counts them ("Open 3 files"). Enter opens what is chosen.

For apps, choosing several folders, batch saves, filtered folder requests, unsupported or oversized
filter lists and application-specific option controls go to the GTK portal.
Firefox defaults to the portal. Applications using their own dialogs
or a user portal override can still display a different chooser.

## What it does

```
takumi files [folder or file]          the window, on a folder, or on a file's folder with the file chosen
takumi files --reveal <path…>          select items in their containing folder
takumi files --properties <path…>      select items and open Peek on the first
takumi files --folders <folder>        open a folder using the configured manager
takumi files list <folder>             what a folder holds, as JSON: name, kind, size, modified, hidden
takumi files find [--json] [--hidden] [--most <n>] <folder> <words…>   names below a folder holding every word
takumi files open [--with <app>] <file…>   open files in the apps chosen for them, or in another app
takumi files unpack <archive…>         take out what an archive holds, beside it (zip, 7z, rar, tar, images)
takumi files zip <file…>               put things in one zip beside them
takumi files empty --yes               empty the Trash for good
takumi files trash <file…>             put things in the Trash, from where they can be put back
takumi files restore <name>            put something back from the Trash where it was
takumi files trashed                   hidden: where each thing in the Trash came from, and when, as JSON
takumi files rename <file> <name>      rename in its own folder, never over another
takumi files folder <in> [name]        a new folder, "New folder" or the name given, numbered when taken
takumi files copy [--json] <file…> <folder>    copy in, never over what is there, saying how far it has got
takumi files move [--json] [--as <name>] <file…> <folder>   move in; to another disk the original goes once
                                       the copy is whole; --as: one file, arriving under that name
takumi files paste [--json] <folder>   the files on the clipboard into a folder: copied, or moved if they
                                       were cut in Files (exit 6: none there)
takumi files keep [--remove] <folder>  keep a folder down the side, or let it go
takumi files clip [--cut] <file…> | --held | --forget   the clipboard: files put on it, or cut; what is
                                       still cut; letting a cut go (hidden)
takumi files choose [--save <name> | --folder | --several] [--title <words>] [--in <folder>] [--type <name> <ext,…>]
                                       Takumi's file chooser for a script: prints each path chosen (hidden)
takumi files what [--json] <file…>      what each really is, from its contents, and whether its name says so
takumi files watch | places | peek | with   what the window reads (hidden)
```

In `find`, options come first: from the folder on (or after `--`), everything is the folder and the words, so
"--hidden" can be looked for. Copy, move and paste never stop a batch for one item: a file that is no longer
there, one that cannot be read, or an original that cannot be removed after a move to another disk is that
item's `failed` line (with a `reason`: `gone`, `copy`, `move` or `kept`, the last also saying where the copy
is), and the rest go on to the `done` line.

Trash, restore, rename, move and paste carry risk 1: each changes where something is, and each can be taken
back.
Emptying the Trash is risk 2 and the only act in Files that deletes: the command does nothing without
`--yes`, and the window asks for a held press.

## The window

**The surface.** Files sits on the theme's plain background, as every Takumi window does: the
window you are in is the one niri's edge marks, so the page needs no light of its own. The sidebar
marks the closest place containing the current folder, so Documents stays highlighted
inside a project. The storage gauge shows how much of the disk is in use. A change
of folder or lens lifts the contents into place once. Reduced motion removes the lift.

**The sentence.** Beside the folder's name in the window's bar, one computed line: "12 items · 2.3 GB in
files · 8 changed today · 1 hidden", and "read only" when the folder is not yours to change. With several
chosen it reads those instead: "3 chosen · 41 MB · 1 folder not counted".

**Two lenses of the same folder.** The list (Ctrl+2) is a ledger: each row its kind's mark, its name, a bar
on one size scale from bytes to a terabyte (marked KB, MB, GB, TB, so a 2 GB disk image and a 20-byte note
sit where they truly are; a folder that holds only folders shows no scale), the size or how many items a folder
holds, and when it changed ("now", "12 min ago", "14:02", "Yesterday 14:02", "Mon 14:02", "12 Mar"). A file in a
programming language wears that language's dot in the colour GitHub's
[Linguist](https://github.com/github-linguist/linguist) gives it. The headings set
the order: Name, Size, Changed, folders always first. The grid (Ctrl+1) shows pictures as themselves, folders with a
visible sheet when their count is positive (a folder's front stands at 3.2:1 against the page in every theme, the
least ink that does, worked out from the theme's own colours), and every other file as a sheet with its kind's glyph and its ending; code as a sheet with its language's short
name ("py", "rs", "qml") and its dot. Switching lens keeps what is chosen and
the item under the keys. Opening Peek and resizing the window bring that
item into view as columns change. Back and Forward remember the cursor's
filename for each visit and restore it when the file still exists. Sorting, filtering and rereading the folder keep
the cursor and Shift anchor on the same visible filenames. A file that
disappears or becomes hidden leaves the selection. Clicking empty space
clears the selection and makes a right-click act on the folder. A folder that
cannot be read says so in the middle of the page, with **Go back** (or **Go
home**, when there is nowhere back) under it. Holding
Delete, Enter or a paste shortcut performs the action once per press.

On a touchscreen a finger scrolls the folder, and held still on something it opens its menu; carrying files is the
mouse's and the touchpad's. The search button opens the field under the bar and stays washed while it is open.

Navigation, view and sort each share a rounded control group. At narrow
widths the view labels collapse together and one button cycles the order.
The grid reserves two lines for names and a separate line for sizes or
counts, using the current font metrics. The sidebar stacks each place's
icon over its name when the two no longer fit side by side.
List and grid share a theme-coloured folder shape. In the grid, a standard
place such as Downloads carries its sidebar symbol. Files matches the
exact path reported by `takumi files places`, including localised paths.

**Names come first.** Where the list is narrow (a small window, Peek open) its readings give way, not the
names: the size scale narrows and then is left out, then when it changed, then the size, so a name keeps at
least room for itself. The figures' columns are as wide as their widest reading in the language and type size
in use. A name too long for its room gives way at the end of what comes before its ending, and the ending
stays ("a-very-long-na….txt"); a short name is drawn whole. Nothing in the list draws outside it. The side is
narrower in a window under 960 points wide. In the bar, the path's middle folders give way to one "…" step
(to the deepest of them) before the first step or the folder you are in does; at a place's root (Home, the
Trash, /) the path is not shown, since the window's bar already names it. Where the bar is short the
three orders are one step that says the order and moves to the next. Below 400 scaled pixels
of toolbar space, the view and sort controls move below the path.
When even the first and last steps cannot fit, the current folder stays visible.

**Languages.** Where a folder holds code, the news line carries its languages the way Linguist shows a
repository: one bar of their shares by bytes, each in its colour, and the three largest named ("Python
62.1%"), the rest as Other. Narrow windows keep just the bar. Programming and markup count. Data (JSON, YAML) and prose (Markdown) are named
on their files but left out of the bar. Languages are known by ending and by whole name (`Makefile`,
`Dockerfile`, `PKGBUILD`), from a table of Linguist's names and colours in `lib/files.sh`. Their colour is
drawn only in their own marks.

**When things changed.** Along the foot, one scale from now back five years, marked at an hour, a day, a
week, a month and a year: a tick for every item, taller and in the accent for those chosen. The item under
the keys has a dot on the scale with its name above. A folder's busy days show as a darker band; pressing the scale chooses the
item nearest. A span's name is said only where it clears the one before it and "older" at the end; one
without room keeps its tick.

**The side.** Home, Documents, Downloads and Pictures; folders you kept (Ctrl+D, or the menu); drives, each
with a gauge of how full it is and an eject button, or its state in words when it is not open
([drives.md](drives.md)); the Trash with its count; and at the foot this computer's disk, free of its size,
which steps aside in a window too short to leave the places about four rows.
A gauge turns amber past nine tenths. Files let go on any place go there. A right-click on a kept folder lets it go
at once, and Ctrl+Z keeps it again.

**Peek** (Space). A panel at the right: a picture drawn whole, a PDF's first page, a video's frame, a text's
first lines, a folder's first names, what an archive holds (its first 200 names with their sizes, "and 40
more" past them, read by `bsdtar -tv` without taking anything out), and under it what it is: kind, size to
the byte, when it changed to the second, pages, length, lines, pixels or what an archive holds ("12 files ·
3 folders · 41 MB once taken out"), where. Each reading is said in full: in two columns where Peek is wide,
in one where it is narrow, a long value wrapping. The arrows walk on with it open. What cannot be drawn says
why ("No page can be drawn without pdftoppm", "Its contents are not a picture that can be drawn", "Its
contents cannot be read as an archive"); a file that cannot be read at all, or went as it was read, says so
rather than reading for ever, and makes up no size for it.

**What a file really is.** A name is a claim; the contents are what is there. Files reads the first 8 KB (and, for
a ZIP, the end) and compares (`lib/files/what.py`, also `takumi files what`, which the assistant can use). "Not PDF.
Its contents: Web page" stands above the preview, with "Rename to report.html" beside it. A file with no ending is
listed, drawn and previewed as what it is. A file under another format's name opens in the app for its contents.
A program behind an innocent name (`invoice.pdf` that is a Windows program, `bill.pdf.exe`) is not opened, and Files
says why; Open with still opens it in the app you choose.

It would rather say nothing than be wrong. Only formats that state themselves in their first bytes may contradict a
name, and only names that promise one of those are judged; `.raw`, `.key`, `.iso`, `.go` and the like never are. Over
some 54,000 files under `/usr` whose names could be judged it called 9 wrong, each truly gzip under a PDF, JPEG or
text name. In a folder, only files whose name says nothing are read, at most 300, once each, and none on another
computer. Nothing leaves this computer. It is no virus scanner, and a file made to be two formats at once is called
the one its start says.

For text whose name says nothing, [Magika](https://securityresearch.google/magika/) names the language where it is
installed; Takumi does not install it. It is asked about one file at a time (a preview, or `files what`), believed
only from a score of 0.9, and never used to say that a name is wrong: its [paper](https://arxiv.org/abs/2409.13768)
finds it level with signatures on PDF, PNG, JPEG and programs, and far ahead on text and code.

**Quick preview for other apps.** Nautilus, and GNOME apps that preview a file with Space, ask whoever owns
`org.gnome.NautilusPreviewer`; GNOME's own answer is sushi, which Takumi no longer installs.
`default/files/previewer.py` owns that name (its activator is in `/usr/local/share/dbus-1/services`, read
before sushi's on a system that still has it) and opens the same Peek alone in a window of its own
(`shell/apps/peek.qml`, titled with the file's name, no hairline at its side). As the app's selection
moves it asks again, and the open window follows; the arrows in the window send the app `SelectionEvent`
to move it. Space or Esc closes it, as does the app asking about the same file again or calling `Close`.
Only files on this computer are shown; renaming and trashing from the preview are not offered. The
previewer goes a minute after its last window closes. The interface is sushi's,
`org.gnome.NautilusPreviewer2` and the first version's `ShowFile` for older callers.

**Cut and paste.** Ctrl+X (or Cut in the menu) puts what is chosen on the clipboard as cut (`takumi files clip
--cut`, which keeps the list in `$XDG_RUNTIME_DIR/takumi-files/cut`); nothing moves yet, and what is cut is
drawn faint. Ctrl+V in another folder (`takumi files paste`) moves it there through the same move as a drag:
never over another, to another disk copied whole before the original goes, and Ctrl+Z takes it back; then the
clipboard is cleared, as it no longer says where anything is. Meanwhile the menu's paste says "Move here", and
in the folder it was cut from the menu offers no paste at all. The clipboard is the one truth: copying
anything since, here (Ctrl+C) or in another app, lets the cut go, and a paste copies that instead; the window
asks every second and a half while something is cut (`--held`), and the paste itself asks again. Escape lets
the cut go too (`--forget`). Something cut and then renamed or trashed is said not to be there; the rest still
move. The cut is let go once the paste is done, not before. A folder that is not yours can be copied from,
not cut from.

**Finding below this folder** (Ctrl+F, or the menu). A field in place of the path: the names in this folder
and every folder under it that hold every word typed, in any case and any order, listed as they are found,
each with the folder it is in and, where there is room, its size and when it changed. Hidden things are
left out unless hidden items are shown (Ctrl+H, which looks again). Any space between words is one, the
ideographic space a Japanese input types included. It stops at 500 and says so ("The first
500 found: add a word to find fewer"). The arrows walk the list; Enter opens one (a folder in this window, a
file in its app); Shift+Enter, or the folder button on the one the keys are on, shows it in its folder,
chosen; Escape comes back to the folder. Typing in the folder itself still finds by name among what is
there, as before.

**The news line.** A copy or move under way, with a line for how far it has got; afterwards the last act, its
time, and "Ctrl+Z takes it back". When a destination name is taken, Files keeps both
items and shows the new name, or the number of names changed in a batch.
The status wraps to three lines when needed and the undo hint moves below it.
Changing folders or waiting twelve seconds clears the message. The undo
history stays available after the message disappears.
A transfer selects its last destination in the current folder even if the
folder already refreshed before the command finished. Trashing, renaming, new folders, moves and copies can all be taken back; a
move numbered on the way ("photo 2.jpg") goes back under the name it had (`move --as`), numbered only if
that name has been taken since. What did not go is said with the rest, and why ("notes.txt is no longer
there"). If the transfer stops before the command returns its summary,
Files reports the interruption. Ctrl+Z can still undo the copies or moves
the command confirmed individually. An unfinished item is never added to
that undo action.

**The menu** (the right button, the Menu key or Shift+F10) grows from where it was opened and says each
act's key, so it teaches the keys; opened from the keys it is simply there. Besides opening, renaming,
cutting, copying, pasting, finding below the folder and the Trash it has:

- **Open with…**: the apps that say they open the file, the one it opens in now first and marked "now".
- **Take out here** for an archive: one thing at its top comes out as itself, more in a folder named after
  the archive. **Put in a zip** makes one beside what is chosen. Both can be taken back.
- **Add to your apps** for one tarball (tar.gz, tar.xz, tar.zst, tar.bz2, tgz) or AppImage: `takumi app add
  --json` makes the program in it an app with its own icon, and the line under the window says "Added
  Obsidian: type Obsidian in the Core", or why it could not ([apps.md](apps.md#apps-from-a-download)).
- **Offer to a phone with Drop** ([drop.md](drop.md)), and, where they are set up, **Send to…**, **Send to
  phone**, **Make smaller to send** and **Write to a USB stick** ([sharing.md](sharing.md),
  [drives.md](drives.md)).

In a folder that is not yours it says what is left out and why.

**In the Trash** each row says where it came from and when it went, after its name: "from ~/work/b ·
trashed 09:23" (`takumi files trashed`, from the Trash's own records).

**Emptying the Trash.** In the Trash, "Hold to empty the Trash" fills in the danger colour while it is held,
for a second and a fifth; let go before it is full and nothing happens. Shift+Delete held does the same.

## Carrying files

Drag files onto the Core at rest and let go: it carries them while you go to
another window or workspace, and shows how many. Drag them off it to drop them
anywhere; press it for the list, to copy them all, let one go or let them all go.
`takumi files carry <file…>` does the same, and `--off` lets go.

- Only where each file is gets written down, in
  `$XDG_RUNTIME_DIR/takumi/carried.json`: nothing is copied or moved, and logging
  out forgets it. A file deleted meanwhile leaves the list by itself.
- niri does not tell the app a drag came from whether the window under it took
  the files. So the Core lets them go once they are dropped, says so, and offers
  **Keep carrying**. Dropped back on the Core they stay.
- A window that fills the whole screen hides the Core, so there is nothing to
  drop on until you leave it.

## Earlier versions

Choose a file in your home and press Ctrl+E or the history button at the
right of the window's bar. The age scale becomes a list of indexed backup dates.
Left moves to an older copy, Right to a newer one, and Escape closes the list.
Enter or Restore a copy calls `takumi earlier restore --json`. The original
stays in place. Ctrl+Z moves the restored copy to the Trash. The search
button opens the same field as Ctrl+F. With backups off (`takumi earlier
versions` exits 3) the list says "Backups are off, so there are no earlier
copies of <name>", with **Set up backups** beside it (`takumi earlier backups`
opens the Palette on backups, as Earlier's empty day does).

## Keys

```
arrows, Home, End, PageUp/Down   walk (Shift chooses a range)      Enter, Ctrl+Down   open
Backspace, Alt+Up, Ctrl+Up       up a folder                       Alt+Left/Right     back, on
typing                           find by name, held for a second   Ctrl+L             type a path (Tab completes)
Space                            peek                              Escape             close peek, stop finding, choose nothing, let a cut go
F2                               rename in place                   Delete, Ctrl+Backspace   to the Trash
Shift+Delete, held, in the Trash   empty it for good
Ctrl+C, Ctrl+V (Super+C, +V)     copy, paste here                  Ctrl+Shift+N       new folder
Ctrl+X                           cut: the next paste elsewhere moves it   Ctrl+F      find below this folder
Ctrl+A                           choose all                        Ctrl+Z             take back
Ctrl+H                           hidden items                      Ctrl+D             keep this folder in the side
Ctrl+1, Ctrl+2                   grid, list                        Ctrl+R, F5         read again
Ctrl+O                           open                              Ctrl+W, Ctrl+Q     close
```

In the Trash, Enter puts back. While finding below: the arrows and PageUp/Down walk what is found, Enter
opens it, Shift+Enter shows it in its folder, Escape comes back.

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
  once the copy is whole; if the original cannot be removed then, the copy stays and that item is said to
  have been copied, not moved.
- Your home folder and the Trash itself are never trashed.
- Taking out an archive works in a hidden folder beside it and is moved into place only when whole; one
  that cannot be read leaves nothing behind.

## Not yet

Tabs.

## How it works

The window runs `takumi` commands. Most file operations use `lib/files.sh`. Earlier supplies version history. `takumi files watch` reads the folder with
python3 (`python3 -I`) and says it again as one line of JSON each time it changes, checking every second,
and stops when the window is gone. `peek` uses `pdfinfo` and `pdftoppm` for a PDF, and `ffprobe` and
`ffmpeg` for a video, writing pictures to `$XDG_RUNTIME_DIR/takumi-files/peek`. Copies and moves are `cp -R
-p` and `mv`, said as lines of JSON: `start`, `progress`, `item`, `failed`, `done`. Archives are `bsdtar`'s
(libarchive, which pacman itself needs); Peek lists one with `bsdtar -tvf`. `find` hands the longest word
to [fd](https://github.com/sharkdp/fd) (installed with Takumi, `install/packages/base.txt`) or, where fd is
missing, to `find -H` (so a folder reached through a link is looked in); either stays on the folder's disk and ignores `.gitignore`, and python3 checks every word
and the hidden ones, and says each name as a line of JSON (`found`, then `done` with `count` and `more`).
Closing the window during a copy or a move leaves it running until it is done, and a notice says so. A copy
arrives under a hidden name (`.takumi-copy.…`) and takes its own only when whole; stopping one removes that part.
Open With reads the file's type with `xdg-mime` and the apps that
declare it from their entries (lib/apps.sh), and opens with `gio launch`.
For a blank file reported as `inode/x-empty` or `application/x-empty`,
Files offers text editors too. It opens the file in its associated app
when installed, otherwise in the chosen text editor.
Kept folders are GTK's bookmarks,
so other apps' file choosers see them too.

## Where it lives

```
shell/apps/files.qml, shell/apps/Files/      the window: FilesModel (where it is, what it heard), FilesPage,
                                             Places, Ledger, Tiles, Ages, Peek, Menu, Kind, Gauge, Grip,
                                             Rename, Head, Sizes, FileName (a name that keeps its
                                             ending), Found (what Ctrl+F finds)
commands/files/                              the commands
lib/files.sh                                 everything they do
lib/files/what.py                            what a file really is, from its contents
shell/apps/peek.qml, default/files/previewer.py   quick preview for other apps, in place of sushi
default/applications/takumi-files.desktop    its app entry, the inode/directory default
default/app-faces/takumi-files.svg           its icon
~/.local/share/Trash/                        the Trash
~/.config/gtk-3.0/bookmarks                  the folders kept down the side
migrations/20261208121500-files-is-the-file-manager.sh   homes still on GNOME Files move to Files
migrations/20261208123000-gnome-files-out-of-sight.sh    GNOME Files' app entry hidden
```

`test/files` checks it all on a folder of its own ([testing.md](testing.md)).

## Profile picture

`takumi settings avatar` opens Files in Pictures (Home if missing) with
a circular preview. An open window handles the request over its profile
IPC method. The context menu on a single picture also opens the chooser.
Use picture or Ctrl+Enter sends the selected path as one argument. Escape closes the chooser. The command corrects
orientation, crops a 256 px square and writes a PNG without source metadata
to `~/.config/takumi/avatar`. The account-specific login copy under
`/var/lib/takumi/greeter` is readable before login. Clear removes the
Takumi copies and preserves independently managed `~/.face` files.
