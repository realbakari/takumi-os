# Move in

Move in is the app for the first afternoon: it brings a person's files from
the Mac or Windows PC they are leaving, and helps with what is not a file
(bookmarks, saved passwords, Wi-Fi networks, apps). It is a window of its
own, `shell/apps/movein.qml`, opened from the Palette ("move in", "old
computer", "copy from windows", "copy from mac") or the apps grid. The work
is done by `takumi movein` commands; the window shows and asks.

## The three steps

The window's bar names the step you are on (Where, What, Bring) at its
right. Every page has one prominent action, Back on the left, and beside the
action the reason it cannot be pressed yet. Enter is the action, Esc is
Back.

**1. Where is your old computer?**

| Way | What happens |
|---|---|
| On this network | The old computer shares its user folder over SMB (built into Windows and macOS), and Takumi opens it through gvfs. The page shows the three steps for Windows or a Mac, then asks for the computer's name, the user name and the password. Macs that share files announce themselves (Bonjour) and are listed; Windows does not, so its name is typed (Settings › System › About › Device name). |
| On a USB drive or disk | A drive the files were copied to, the old computer's own disk in a USB case, or Windows on this computer's own disk (a Takumi installed beside Windows). It opens through udisks with no password; a BitLocker or LUKS drive asks for its password or recovery key on the page. A Mac's own disk (APFS) cannot be read, and its row says so. |
| In a cloud folder | OneDrive, Google Drive or Dropbox, set up as a folder by `takumi drive cloud` ([drives.md](drives.md)). With none set up, "Set one up" opens the Core on the cloud rows. |

When a move stopped before its end, a fourth row comes first: "Carry on from
mira".

A whole disk can hold several accounts (`Users/<name>`); then "Whose files
are these?" asks which.

**2. What to bring.** Documents, Desktop, Pictures, Music, Videos and
Downloads, each with its size as it is measured, all taken to start with.
Windows keeps some of them in OneDrive (`OneDrive/Documents`); both come into
`~/Documents`. A Mac's Movies go to `~/Videos`. A drive or cloud with files
but none of these folders is brought whole, into `~/Documents/<its name>`.
Beside the action: the space free here, in amber when the choice does not
fit. Under the folders, three pages and a switch:

- **Bookmarks and passwords.** Firefox, which Takumi ships, imports
  bookmarks from an HTML file and passwords from a CSV file, from its own
  windows only (the Library's Import and Backup, and the Passwords page's
  Import from a File). Move in reads Chrome's, Edge's and Brave's own
  bookmarks file straight from the old disk and turns it into that HTML
  (`~/Downloads/Bookmarks from Chrome.html`, the bookmarks bar as Firefox's
  toolbar), finds the exports a person made on the old Desktop, Documents
  or Downloads (any browser's bookmarks HTML; a CSV whose first line names a
  password and a URL), opens Firefox on its Passwords page and says the two
  steps. Passwords are never read from a browser's own files: Chrome and
  Edge lock them to the old computer's sign-in, so the person exports them
  (the page says where, for Chrome, Edge, Safari and Firefox). The passwords
  file is copied to `$XDG_RUNTIME_DIR` only (memory, readable only by its
  owner, gone at the next start), its path put on the clipboard for
  Firefox's file window, and "Delete the passwords file" removes that copy
  and the export on the old drive or share, written over first.
- **Wi-Fi networks.** Neither Windows nor a Mac lets another computer read
  its saved networks. The page shows one line to run on the old computer,
  with Copy: on Windows, in Terminal (Admin),
  `netsh wlan export profile key=clear` into a folder on the Desktop (each
  network a WLANProfile XML; the passwords come only for an administrator);
  on a Mac, a Terminal line that reads each preferred network's password from
  the keychain (`security find-generic-password`, which asks once per
  network) into `wifi-for-takumi.txt` on the Desktop. Move in then adds them
  to NetworkManager, just for you unless you administer the computer, to join
  by themselves when in reach. The password reaches nmcli on its input
  (`wifi_store_secret`, as `takumi wifi join` does), never its arguments. A
  network that came without its password, and a work or school network, are
  said as such: they are joined from Quick settings when you are near them.
- **Apps.** The names come from a list the person makes on the old
  computer (a PowerShell line reading the Uninstall keys on Windows,
  `ls /Applications` on a Mac, both shown with Copy), and from the disk
  itself when it is all here (`Program Files`, `/Applications`). Only real
  apps are named: from a Mac's list, its `.app` entries (never `ls`'s folder
  headers, `Utilities` or `Chrome Apps.localized`); from Program Files, a
  maker's folder with no program of its own is read a level down and named
  with the maker (`Google/Chrome` is "Google Chrome", never "Google"). Each is
  matched in `default/movein/apps.tsv` to what Takumi has: an app on the
  Shelf (Flathub or a web app), one Takumi ships, a Palette row (a cloud
  folder, Steam, remote help), or nothing, with a line why ("Skype closed in
  2025; its accounts moved to Teams"). "You used Photoshop" over "GIMP ·
  Opens Photoshop files, with their layers". Get on a row, or the action for
  all of them, runs `takumi app get` one after another. Apps nothing here
  matches are named at the end; runtimes, drivers and updates Windows lists
  beside apps are left out.
- **Your wallpaper, as a theme** (Windows only): the picture Windows keeps
  as `AppData/Roaming/Microsoft/Windows/Themes/TranscodedWallpaper` is
  copied into Pictures and `takumi theme from` makes a theme from it, which
  the Core then shows for a yes. A Mac keeps its choice in a database of its
  own; any picture brought can become a theme the same way.

**3. Bring it.** One large number, the percentage; under it the files and
bytes, the time left once there is enough to tell, and the last file that
came. Pause stops at once and loses nothing. When the old computer goes away
(asleep, unplugged, off the network) or the space runs out, the page says so
in amber and offers to carry on. When the copy cannot go on (this computer
ran out of space part-way, a folder here cannot be written), the page says
why in words, the bar turns faint (only a copy under way or whole is in the
accent), and Show the log opens `bring.log`; Carry on tries again. At the
end: each folder, how many files came and where, how many were here already,
how many came under a new name, and in red any the old disk could not read,
with Show which. The wallpaper's theme is claimed only when `takumi theme
from` made one. The What and Done pages scroll when the window is short,
keeping the focused row in view. Open Files is the way on.

Each press of Enter or Esc advances or backs up one page. A held key
cannot confirm the next step. Changing the selected drive, network computer
or user clears the password. A rejected password is hidden and cleared, and
the active page returns focus to the field for another attempt. Drive and
network forms scroll to the focused field, leaving Back and the next action
within reach when the window is short.

## Never over a file

`movein_plan` compares the old folder with the one here, file by file, by
size and time (two seconds either way, for the FAT drives Windows writes).
`bring` plans every folder once first, for the totals and the space, then
plans each again just before copying it: two folders of one kind
(`Documents` and `OneDrive/Documents`, both holding `Report.docx`) then
never aim at the same free name, and the second file comes beside the first.
A file the first plan would copy that is the same as one an earlier folder
brought counts as done.

| Line | Meaning | Done |
|---|---|---|
| `copy` | not here yet | copied |
| `same` | here already, the same | left; counted as done (it came before) |
| `clash` | a different file has its name here | copied beside it as `name (from old computer).ext`, then `(from old computer 2)` |

Copying is `rsync -t -8 --partial-dir=.takumi-movein-partial
--files-from=<list>`, one run per folder: `-t` keeps each file's time, which
is how the next run knows what came; a file cut short waits in the partial
folder, never under its own name, and the next run finishes it. So stopping
is safe at any moment, and the same command again carries on. Links are not
followed (Windows' "My Music" inside Documents is a link to Music). Never
brought: `desktop.ini`, `Thumbs.db`, `.DS_Store`, `._*`, Office's `~$` lock
files, the Recycle Bin and the Trash, and a Mac's photo library as a whole:
its originals (`Photos Library.photoslibrary/originals`, or `Masters` on an
older Mac) come into `~/Pictures/Photos Library`, without the database and
thumbnails. With "Optimize Mac Storage" on in iCloud Photos, most originals
are in iCloud, not on the Mac.

## Why SMB over the network

The old computer needs nothing installed: Windows and macOS share a folder
with their own settings, and Takumi already has gvfs-smb. A share is a
folder, so the copy is the same as from a drive: resumable, never over a
file, every file at once. LocalSend ([sharing.md](sharing.md)) needs an app
on the old computer and sends files a person picks one batch at a time,
which suits a few files, not a home folder. The share tried is the user's
own name (Windows names a shared folder after it; a Mac shares each account's
home under its short name), then `Users`, then whatever the computer lists
that holds a home. gio reads the user, the domain (WORKGROUP) and the
password on its input, so the password is never on a command line.

## Commands

```
takumi movein open                                  the window (hidden: the Palette's row is its app entry)
takumi movein find                                  where files can be read from, JSON lines (hidden)
takumi movein reach <device or computer> [user]     open a drive or a shared folder; a password on stdin (hidden)
takumi movein look <folder> [--home]                the homes in it, then what each part holds (hidden)
takumi movein apps <old home>                       the apps it had, each beside what Takumi has (hidden)
takumi movein wifi <old home> [--add]               its saved Wi-Fi networks; --add adds them (hidden)
takumi movein browser <old home> [--prepare|--forget]   bookmarks and passwords for Firefox (hidden)
takumi movein bring <old home> <kind>... [--wallpaper]   copy; the same line again carries on
takumi movein status [--stop]                       the last move; --stop stops the one under way (hidden)
```

The kinds are documents, desktop, pictures, music, videos, downloads and
everything. `bring` speaks one line at a time (`step`, `progress <bytes> <of
bytes> <files> <of files> <name>`, `full <needed> <free>`, `gone <words>`,
`stopped`, `failed <words>`, `done <summary JSON>`) and exits 0 · 1 failed ·
2 usage · 6 the old computer is not reachable · 7 not enough space · 143
stopped. A folder rsync makes on the way (its line ends in `/`) is not
counted as a file. The summary's `theme` is whether a theme was made from
the wallpaper. `reach` exits 0 · 2 · 3
a password was needed and none came · 4 the password was not right · 5 the
computer or drive is not there, or shares nothing for that user · 6 Takumi
cannot read it (APFS) · 1 anything else; its last line is the folder, or why
in words.

## Files

```
shell/apps/movein.qml, shell/apps/MoveIn/      the window and its pages
lib/movein.sh                                  homes, the plan, the apps table, browsers, Wi-Fi, the wallpaper
commands/movein/*                              the commands above
default/movein/apps.tsv                        /usr/share/takumi/movein/: apps people used, and Takumi's answer
default/applications/takumi-movein.desktop     /usr/share/applications/: the app's entry
default/app-faces/takumi-movein.svg            its icon: an open moving box, with what you bring going in
~/.local/state/takumi/movein/bring.json        the last move: where from, what, how far, its summary
~/.local/state/takumi/movein/bring.log         rsync's words
~/.local/state/takumi/movein/not-copied.txt    the files the old disk could not read
$XDG_RUNTIME_DIR/takumi-movein/                a passwords file on its way to Firefox, in memory
~/Downloads/Bookmarks from <browser>.html      bookmarks ready for Firefox
```

## Not yet

- Seen in tests with fakes only: a real Windows share, a Mac's File Sharing,
  BitLocker and a real Firefox import have not been tried on a running
  Takumi yet. The PowerShell and Terminal lines are written from Microsoft's
  and Apple's documented commands and have not been run on a real Windows or
  Mac here.
- Windows PCs are not discovered on the network; their name is typed.
- Safari's own bookmarks file (a binary property list) and Firefox's own
  profile are not read: Safari exports, and Firefox signs in to its sync.
- Mail, calendars and contacts stay with their services (Outlook, Gmail and
  iCloud on the web, or Thunderbird).
- A Mac's wallpaper is not found by itself.
- The Windows apps with nothing like them here are named, not offered: one
  that matters may run in Windows in a box ([apps.md](apps.md)).

## Testing

`test/movein` runs on any machine with jq, against fake rsync, gio,
udisksctl, nmcli, flatpak, avahi-browse and df: the homes on a Windows disk,
a Mac disk, a shared folder and a stick; the plan (a taken name kept and the
old file beside it, numbered, the same file never twice, what is never
brought, a Mac's photo library); bringing (times kept, the summary, the
wallpaper as a theme, a second run copying nothing, not enough space, the old
computer going away and the copy carrying on, a file the old disk cannot
read, Pause through `status --stop`, the same name in Documents and
OneDrive both arriving, the progress never counting a folder as a file,
space running out part-way said as `failed`, a theme that could not be made
not claimed); apps matched from a UTF-16 list and from Program Files, a
Mac's `ls` list without its headers, and the apps inside a maker's folder; Wi-Fi from Windows profiles and a Mac's file into
NetworkManager with the password only on nmcli's input; Chrome's bookmarks
as Firefox's HTML and the passwords file in memory and deleted; finding
drives, a Mac nearby and cloud folders; opening drives (a locked one, a
wrong password, a Mac's disk) and shared folders (a wrong password, a
computer that does not answer, a share found by listing); and that no
password reaches a command line.
