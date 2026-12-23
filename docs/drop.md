# Drop

Files handed to a phone, or taken from one, over the network you are both on. Nothing is installed on the
phone and nobody signs in anywhere: this computer opens one small page for ten minutes, a code on the screen
is its address, and the phone's camera opens it in its browser.

It is the quick way for one file and a phone that is in the room. For a phone that is yours and stays
paired, and for computers nearby, see [sharing.md](sharing.md).

## What it does

```
takumi drop [--minutes <n>] [file…]   open the page, print its address as a code, say what happens; Ctrl+C closes it
takumi drop stop                      close the Drop that is open
takumi drop open [file…]              the window (hidden: its way in is the Palette row "Drop", or Open With on a file)
takumi drop serve …                   the same page, said as lines of JSON for the window (hidden)
takumi drop add <file…>               offer more files through the Drop that is open (hidden)
```

**The code.** The page's address as a code a phone's camera reads, drawn as Takumi's own: its modules run
together where they touch, its three corners are rounded rings, and Takumi's mark, the emblem, stands in its
middle. The code is made with the most correction a code carries (level H, which still reads with three
tenths of it gone), and the mark covers about a twentieth, so cameras read it as well as a plain one. It is
always dark on light, whichever theme is on, with four modules of clear ground round it, because that is
what cameras read, and it is as large as the window lets it be.

Round the code runs the time the page has left, a line in the accent that shortens as it goes and turns
amber in the last minute. Under it: the minutes and seconds, the address in letters for typing when a
camera will not do, and what the page is doing: "Waiting for a phone to scan it", or who has it open. The
window goes no smaller than 360 by 480, where the code and the words under it show whole; the rest scrolls.
When the firewall keeps phones out, the code is grey and says so, with **Let phones in** in its middle.

**Offered.** Each file with its size. A device that takes one is tied to it: "going to iPhone at
192.168.1.20" with a line for how far it has gone, then "taken by …". Files let go anywhere on the window
are offered at once, under the same code, and so are files picked with "Choose files…" under the list (in
Takumi's own file chooser, where Ctrl+click, Shift+click and Ctrl+A choose several). With nothing offered, the list says what Drop does in one sentence instead: files
chosen or let go are taken by a phone that scans the code, and what a phone sends goes to Downloads.

**Arrived.** Each entry shows the file name, size, sender and destination folder.
Select a completed transfer to open its folder in Files with the received file selected.

**Long lists.** Scroll through the offers and arrivals with the wheel, the
arrow keys or Page Up and Page Down. Home returns to the code and End reaches
the last arrival. The address stands beside the time left, and under it when its number would not fit there
whole: it is typed by hand, so it breaks only after a slash. Reopening clears the previous offer while the new page is starting.

**The sentence.** "2 files are offered to this network · 1 taken · 1 arrived", in the window's bar beside its
name. Before the page is open
it says "Opening a page on this network", and the code takes no room yet. A page that has not given its
address in twenty seconds is stopped, and the sentence says so, with "Open again" where the code would be.

On the phone the page lists what is offered, each a press to keep it, and has one control to choose files to
send back. It is a page of Takumi's own, with nothing fetched from anywhere else.

One Drop is open at a time: opening another closes the one before. It closes when its time is up (a file
still going is let finish), when the window is closed, and when whoever opened it is gone.

## What keeps it yours, and what does not

- **The address holds a key** made new each time, 72 random bits. Nothing is answered without it: not the
  page, not a file, not a place to send to.
- **Only what you offered is given**, by its number in the list. A visitor never names a path.
- **What arrives goes to your Downloads**, under its own name made safe: no folders in it, no leading dot,
  never over a file that is there (a second "note.txt" is "note 2.txt"). A file larger than 8 GB, or than
  the room on the disk, is refused before it starts.
- **It is not sealed.** The page is plain HTTP, because a phone will not trust a certificate this computer
  made for itself without a warning that teaches the wrong habit. Someone else on the same network who can
  watch its traffic can read what passes, and anyone there who sees the code can open the page. On a network
  you do not trust, use something sealed instead ([sharing.md](sharing.md), [vpn.md](vpn.md)).
- **It is on your network only.** It listens on this computer's own address there, on port 53319, and
  nowhere else.

With the firewall on, phones cannot reach it until Drop is let in: `takumi drop` and its window ask once
(`takumi firewall allow Drop`, [firewall.md](firewall.md)). In the Core or at a terminal, `takumi drop open`
asks there. Opened any other way (its app entry, the Palette row, Files' "Offer to a phone", Open With), the
window asks beside the page as it opens: pressing Open is the yes, and the allow runs as the Core runs it
(`TAKUMI_CORE=1`, `sudo -A` through `takumi approve askpass`), so the password is asked on the Core's card and
never passed as an argument. Told no, the page opens anyway, shut: its code dims, its line turns amber, and
"Let phones in" (`takumi drop let-in`) asks again. A network that keeps its devices apart (a guest or hotel
Wi-Fi's "client isolation") keeps the phone out whatever the firewall says.

## How it works

`drop_serve` (lib/drop.sh) starts python3's own
[http.server](https://docs.python.org/3/library/http.server.html) on the address the default route leaves
by, and says what happens as lines of JSON: `open`, `offer`, `visit`, `taking`, `taken`, `arriving`,
`arrived`, `left`, `closed`. The offer is a file of paths in `$XDG_RUNTIME_DIR/takumi/drop/`, read again
whenever it changes, which is how `takumi drop add` reaches a page that is open. The code is `qrencode`'s,
as rows of 1 and 0; without it the address is typed.

## Where it lives

```
shell/apps/drop.qml, shell/apps/Drop/        the window: DropModel (what the page said), DropPage, Code, Sizes
commands/drop/main, stop, open, serve, add,  the commands
  let-in
lib/drop.sh                                  the page and its server
etc/ufw/applications.d/takumi                the firewall's name for it: [Drop], 53319/tcp
default/applications/takumi-drop.desktop     its app entry
default/app-faces/takumi-drop.svg            its icon
test/drop                                    its checks, with the page really opened on the loopback
```

## What it leaves out

Folders (offer the files in them, or an archive), a list of devices nearby (the code is the way in), and
anything beyond your own network.
