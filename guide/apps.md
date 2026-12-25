# Apps

This page is about the apps on your computer: getting one, opening it,
choosing which one opens your links and files, and removing it again. There
is no app store window and no uninstaller. You type what you want in the
Palette (`Super+Space`), and the row does the rest.

## Open an app

Type part of its name in the Palette and press Enter. The empty Palette also
shows the four apps you open most, then **Settings** and **All apps**. Typing
`apps` shows every app as a grid of icons, A to Z; the arrow keys move through
it and Enter opens one.

## Get an app

Type the app's name. When you do not have it yet, the row says "Get Spotify"
(or Zoom, Slack, Discord and many more). Enter installs it from Flathub, just
for you, without a password. Its row then leaves the list of apps to get, and
the app opens like any other.

![Getting an app from the Palette](../docs/screens/shelf.jpg)

| | Mac | Windows | Takumi |
|---|---|---|---|
| Get an app | App Store | Microsoft Store | `Super+Space`, its name, Enter on "Get …" |
| Remove an app | drag it to the Trash | Settings, Apps | `Super+Space`, `remove` and its name |
| Force a stuck app to quit | `Cmd+Option+Esc` | Task Manager | `Super+Alt+Escape` |

## An app you downloaded

Some programs come from their makers' sites as a `.tar.gz` (or `.tar.xz`,
`.tgz`) or as an `.AppImage`. A `.tar.gz` is a packed folder, not an
installer. In Files, right-click the download and choose **Add to your apps**.
Takumi finds the program inside and makes it an app with its own icon. Type
its name in the Core to open it. The download stays where it was, so you can
delete it afterwards.

Adding a newer download of the same app replaces the old one. If the folder
holds source code (a `configure` or `Makefile`), it has to be built first, and
Takumi says so: look for the app in the Shelf instead, which keeps it up to
date. If it holds more than one program, Takumi names them; from a terminal,
`takumi app add <file> --run <program>` says which.

Before you download one, try typing the app's name in the Core. An app from
Flathub updates itself, and a download does not.

## Web apps in their own window

Some services work best as a website in a window of its own, with its own
icon. Type one of these:

| Type | You get |
|---|---|
| `office` or `microsoft` | Get Outlook, Get Word, Get Excel, Get PowerPoint, Get Teams |
| `whatsapp` | Get WhatsApp |
| `gmail`, `calendar` | Get Gmail, Get Google Calendar |
| `notion`, `figma` | Get Notion, Get Figma |
| `discord` | Get Discord (web), beside the Discord app |
| `chatgpt`, `claude` | Get ChatGPT, Get Claude |

Enter makes the web app in a second or two. It opens in a browser that has an
app mode (Chromium, Google Chrome, Brave, Microsoft Edge or Vivaldi) and
shares that browser's sign-ins, so signing in to Outlook signs Word in too.
Firefox has no app mode: when it is your only browser, Takumi offers to get
Chromium from Flathub, just for you. From a terminal, `takumi app web` and an
address makes a web app from any other site.

## When browser tabs slow the computer down

Type `rest tabs` and press Enter on **Rest browser tabs you are not using**. In
Chromium, Chrome and Brave, a tab you have not looked at for a while gives its
memory back, and loads again when you return to it. On a computer with less
than 6 GB of memory this happens sooner. It asks for your password. `takumi app
tabs off` leaves it to the browser again. Firefox is not changed.

## Remove an app

Type `remove`, `uninstall` or `delete` with the app's name: "remove spotify".
Enter asks first and says what stays: a web app's sign-ins stay in the
browser, an app from Flathub leaves its settings in your home folder, and an
app you added from a download leaves what it saved in your home folder. The
apps that come with Takumi stay, because every update would bring them back.

## The terminal

`Super+Return` opens Takumi's terminal. Beside each command it shows how long
the command took, or `exit 1` in red when it failed. Point at a command to copy
its output or run it again. `Ctrl+Shift+T` opens a tab, and `Ctrl+Shift+D`
splits the window. `Ctrl+Shift+X` opens a scratch tab in an empty folder that
goes away when the tab closes. `Ctrl+Shift+B` opens a sandbox, where a script
you do not trust yet can read your home but not change it, and cannot reach the
internet. When you paste several lines, or something that runs as the
administrator or straight from the internet, the terminal shows you the text and
why it stopped before anything runs.

## Choose the default apps

Type `default` and the Palette lists each kind of app and the one that opens
it: Browser, Mail, Terminal, Editor, PDFs, Images, Video, Music, Table and Files. A
row reads like "Browser: Firefox", or "Mail: none chosen". Enter on one lists
the apps that can do it, the one in use first. Enter on another app makes it
the default, and the Palette says so.

You can also start from the kind or the app: `browser`, `pdf`, `photos`, or
"make chrome default". `Super+B`, `Super+E` and `Super+Return` open the
browser, files and terminal you chose.

For email links, you can also choose Gmail, Outlook or Fastmail in your
browser. In Files, **Open with** lets you use a different app just once
without changing the default.

## Apps that open when you log in

Type `login` or `startup` to see the apps that open when you log in; Enter on
one stops it. To add one, type `login` and its name: "login Spotify" offers
"Open Spotify at login".

## When an app is stuck

`Super+Alt+Escape` opens the Palette on the apps that have windows. Each has
**Force quit** and **Restart** rows, for example "Force quit Spotify" and
"Restart Spotify". Typing `stuck`, `frozen` or `not responding` finds the same
rows. Enter asks first, because unsaved work in that app is lost.

## Close everything

Type `close all` and choose **Close all windows**. It says how many windows
are open, then asks each one to close, as its own close button would. An app
with unsaved work asks about it in its own window and stays open, and the
Palette names what is still open.

## Windows programs

For programs that only run on Windows, type `windows` and choose **Set up
Windows**. Takumi checks that this computer can run Windows in a window: it
needs a processor that supports virtual machines, 8 GB of memory and 40 GB
free in your home folder. If something is missing, it says which.

It then asks one question, with the memory, cores and disk it will use, and
downloads about 7 GB from Microsoft. Windows installs itself in 20 to 40
minutes; you can close the Palette and it tells you when Windows is ready.

After that, a **Windows** app is in the Palette. Opening it starts Windows,
full screen, with sound and the clipboard. Closing the window shuts Windows
down, so save your work in Windows first. The `Windows` folder in your home
folder is the Shared folder on Windows' desktop. Windows needs a licence of
your own; without one it runs unactivated.

This has not yet been tried on a real computer, only written against the
documented settings. For a single older program, **Get Bottles** may be
enough.

## Games

Type `steam` and choose **Get Steam**. It looks at your graphics chip and asks
once, naming the drivers it adds, game mode and the performance overlay. It
needs your password and brings the system up to date in the same step. Steam
runs on Intel and AMD computers only; on an Arm computer the row says so.

To turn on game mode and the overlay for a game, put this in the game's
Properties in Steam, as its launch options:

```
gamemoderun mangohud %command%
```

Other ways to play, all on the same list when you type `games`:

| Row | For |
|---|---|
| Get Heroic | Epic, GOG and Amazon games |
| Get Lutris | games from every other store |
| Get RetroArch | classic games and consoles |
| Get Moonlight | games streamed from another computer |
| Get GeForce NOW, Get Xbox Cloud Gaming | games streamed from the cloud |
| Get Prism Launcher | Minecraft (type `minecraft`) |

## Tools for programmers

A few rows set up a computer for writing code. Each asks its questions in the
Palette, and none needs a terminal.

- **Set up a language for coding**: Node.js, Python, Ruby, Go, Rust, Java or
  PHP, kept in your home folder.
- **Set up containers**: Podman, with the `docker` command working through
  it.
- **Set up Git and GitHub**: your name and email, then signing in to GitHub
  in the browser.
- **Open Claude Code**, **Open Codex** and **Open OpenCode**: a coding agent
  in a terminal, in the `Work` folder. The first time, Takumi asks before
  installing it.

## Sketch

For a quick note, a diagram to explain something, or your signature. Type
`sketch`, `draw`, `whiteboard` or `note` in the Palette.

The window is a sheet of paper. Draw on it with a pen, a finger or the mouse;
a pen draws thinner when you press lightly, and its other end rubs out. The
row at the top holds the pen, a highlighter, an eraser, shapes and words,
four inks, and undo and redo.

- **Straight lines, boxes and circles**: draw one roughly and hold still for a
  moment at the end. It straightens. A line with a little hook at its end
  becomes an arrow. The Shapes tool straightens everything you draw.
- **Words**: choose Words, press where they go, type, and press Enter.
  Shift+Enter adds a line. Escape cancels the edit.
- **More room**: move the paper with two fingers, or hold Space and drag.
  Pinch, or hold Ctrl and turn the wheel, to bring it closer. Ctrl+0 shows it
  all.
- **Undo**: `Super+Z`, as everywhere.

You never save a sketch: each one keeps itself in Pictures › Sketches as you
draw. **Recent**, at the top left, opens the last ones again, still editable.
**New** starts another.

**Use it**, at the top right, does something with it:

- **Copy as image**, to paste into a message or a document.
- **Save as PNG** or **Save as PDF**, somewhere you choose.
- **Send to phone**, or **Share nearby** with LocalSend.
- **Put into a PDF**: the Core asks which PDF, which page and which corner,
  as signing does, and puts the drawing there in a copy beside the original.
- **Make this my signature**: Sign a PDF uses it from then on. If you already
  have one, Sketch asks before replacing it.

## Grid

For a budget, a list with sums, a trip, a price to work out. Type `grid`,
`table`, `spreadsheet` or `budget` in the Palette. **Start from a budget** shows
how it goes.

- **Name your columns** in the first row, and a formula can say them:
  `=Price * Count` works out this row, `=SUM(Price)` the whole column. Press a
  cell while you type a formula and it is written in for you.
- **Totals**: choose some numbers and their sum, average, least and most stand
  under the table. Press one to keep it there as a formula.
- **No answer?** The cell says so in red, and the line under the table says
  why.
- **Carry on**: pull the small square at the corner of a choice. 1, 2 goes on
  as 3, 4, Monday as Tuesday, and a formula follows its row.
- **Undo**: `Super+Z`, as everywhere. A table you moved to the Trash comes back
  the same way.

Grid saves your work in Documents › Tables as you type. Opening a CSV or
TSV file makes a new table and leaves the original file untouched. Type
`default table` in the Palette to choose another app. The **More** button
(three dots) lets you import a file or share a copy as a CSV or spreadsheet.
Open Excel files in LibreOffice or save them as CSV to use in Grid.

You can also ask: "add up what I spent in Trip", "put Friday's dinner, 38, in
the budget". Ask reads and writes your tables with your yes, what it changed is
marked in the open window, and Undo takes it back.

## Workshop

When a coding agent works for you, such as Claude Code, Codex or OpenCode, type `workshop` or `agents` in the
Palette to see what it does as it does it.

- **Worlds**: each project is a small world. A light goes up where a file changes, and the agent flies from one to
  the next. Amber means one waits for you: **Go to it** brings its window forward.
- **Pages**: the changes themselves, what you asked for, and what it ran.
- **What it leaves**: temporary files go round the world as rocks, apps it started as moons. Press one to see
  whose it is and clear it. Cleared files are kept for a day.
- **Go back**: drag along the time at the foot, then **Put the files back to here**. Undo brings back what was
  there.
- **Stop all** halts every agent until you let them go on.

Workshop automatically shows local Claude Code, Codex, Gemini CLI and OpenCode sessions, even when you
start them in another terminal. **Running** means the program is open. You can see its folder, processor use
and memory. For commands and file changes, choose **Connect** where available. This adds reporting hooks
to the tool’s settings. You can remove them again.
