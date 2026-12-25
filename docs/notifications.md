# Notifications

What apps say comes to the Core, the way Takumi says everything else. There
is no notification centre and no stack of popups: the capsule widens with the
message and settles back.

## What you see

A message widens the Core with the app's icon (a bell when the icon theme
has no icon of that name), the message's title and its first line, for five
seconds, or eight when it carries buttons. The app's own
buttons sit at the right end, up to three. A one-time code such as
“Your verification code is 482913” gets its digits large, in groups, with
**Copy** beside them ([One-time codes](#one-time-codes)).
If only the sender's name is available, a unique case-insensitive match
among installed apps supplies the icon. Ambiguous names keep the bell.
This lookup only chooses artwork. It never changes which app a press opens.
More words than one line holds (about half a small laptop's screen) are not
cut: the title stands over the rest, and the Core grows to hold both. An app's
message shows two lines of each; what Takumi says itself is always said whole.
When space runs short, the buttons wrap below. Resting the pointer on the
notice keeps it open. If the notice changes during a press, releasing the
button leaves the new notice untouched.

What the Core was showing is not lost to a message: at the notice's right end
stay what is being counted (a recording, else a focus session, else a timer),
the song, the time, and last the privacy mark while an app uses the microphone,
the camera or the screen (`Core/Beside.qml`). A press on one does what it does
at rest, and flicking the message away leaves them where they are. On a screen
under 900 scaled pixels the song loses its name and the privacy mark the app's;
under 560 the message has the whole room, the privacy mark aside.

| You see | It means |
|---|---|
| a number on the app's icon | several messages from that app, the newest on show |
| "3 times" after the title | the app said exactly this three times, each within ten minutes of the one before: one notice, not three. Each time it is said its time starts over and its buttons are the newest's, so a press answers the latest; a screen reader says "3 times" with it, and the history keeps all three. Other words are a message of their own; an urgent one said again still shows, as the same one notice |
| "3 more" at the right end | three other apps' messages wait behind this one; a press brings the next |
| the notice stays | it is urgent (a battery nearly empty, a call): it waits until you put it away |
| the mark in red and a red hairline round the Core | something failed: Takumi's own notice with the `warn` mark ("The camera did not give a picture"); it says why in words, never a log path |

Links in a message open in the browser: the words of a link the app sent
(`<a href="…">`, the body markup the
[notification spec](https://specifications.freedesktop.org/notification-spec/latest/markup.html)
allows) or an address written out show in the accent on the notice's line, and
a press on them opens the link and puts the notice away. A link further down
the message than its first line gets an **Open link** button. Only web and
mail links open (`http`, `https`, `mailto`, through `gio open`): a message
never opens a file or runs anything.

A press on the notice runs the app's default action, which usually brings
the app forward at that message. An app that gave its message no default
action has its own window brought forward instead, when one is open: the
window whose app id is the message's desktop entry (or ends as it does, so
`nautilus` finds `org.gnome.Nautilus`), else the one named as the app, the
one used last among several. The right button puts the notice away, and so does a flick: drag it
sideways (a finger, or the pointer held down) or swipe two fingers across a
touchpad, and it follows the hand, fading; let go past a third of its width,
or with a quick throw, and it slides out of the Core the way it went and is
put away. Short of that it settles back. With Reduce Motion it only fades
with the hand and goes or stays at once. The
messages behind it come next, newest first; one that waited a minute behind
others is old news and goes.

Takumi's own notices (the volume, a theme, a screenshot, a command that ran)
show over messages for a moment, and the messages come back after them.
Nothing counts down while the Core is open or the pointer rests on it, so a
message never runs out unseen behind the Palette.

## One-time codes

A message with a code shows for eight seconds. Then the message goes and the
code stays, alone, in the Core at rest beside the time, until a minute after it
came (`Style.codeStay`): long enough to reach the page that asks for it, without
covering the strip's marks. The line under the digits runs down that minute; it
is how long the code stays in sight, not how long it works, which only its
sender knows.

A press on it, there or on the message, copies it: **Copied** stands where you
pressed once the clipboard has it, and then it goes. If it could not be copied
the Core says so and the code stays. The right button, `Super+Escape`, or
putting its message away by hand ends it early. A newer code takes its place.
While you share the screen a code is not drawn at all, and a message with one
leaves the Core the moment sharing starts.

## The keys

| Keys | Does |
|---|---|
| `Super+Shift+Space` | Acts on the notice on show: copies its code if it has one, else does what a press does; with no notice, copies the code waiting at rest |
| `Super+Escape` | Cancels a held voice request during recording or transcription. Otherwise it clears notices, including waiting codes and held messages. |
| `Super+Alt+Page Down` | The next waiting notice comes forward, as a press on "3 more" does; this one waits at the back |
| `Super+Alt+Page Up` | The one before comes back |

On a Mac keyboard Page Up and Page Down are `Fn+Up` and `Fn+Down`.
`Super+Shift+Up` and `Down` stay with moving windows up and down the strip
([the-strip.md](the-strip.md)).

Space is the Core's key (`Super+Space` opens it), so `Shift+Space` answers
what the Core is saying; Escape already means "go away" everywhere in the
Core. Neither key is one of Harmony's ([harmony-keys.md](harmony-keys.md)),
neither was bound in `config/niri/takumi/defaults.kdl`, and neither means
anything on a Mac or in Windows that a hand would reach for by habit.

## Do not disturb

`takumi switch dnd`, its switch in Quick settings, or "do not disturb" in the
Palette. While it is on, messages are counted instead of shown; urgent ones
still show, and so do those from the people and apps a Focus session lets
through ([focus.md](focus.md#do-not-disturb-letting-people-through)). Turning it off says how many came in and from which apps: "3
messages came in · From Slack and Mail · press to see them". A press lists
them in the Palette. Every message, shown or not, is also in Today, in
Everything today and in the Palette's earlier rows
(`~/.local/state/takumi/notices.jsonl`).

## Everything today

Today shows the last three messages; **Everything today** beside them (or
Enter in Today, or **Everything today** among the Palette's `earlier` rows)
grows the Core into every message since midnight, grouped by app, the app
that spoke last first, each app's messages newest first.

A message the app still holds keeps its buttons there, so "Mark as read" or
"Accept" still works an hour later. A chat app that takes an answer typed in
place gets **Reply**: a line opens under the message, Enter sends the answer
to the app, and the app never comes forward. On the notice itself, such an
app's message shows **Reply** first, which opens Everything today on it with
the line open. A one-time code gets **Copy code** for ten minutes; the code is
never drawn in the list (it reads as dots, as in the history file), only
copied. A message that arrives while you type moves the list, not your line or
your words; if the app takes back the message you are answering, the words
stay there to copy. What you did shows under the message: "Replied", "Mark as read",
"Code copied". A press on a message does what a press on its notice did: the
app comes forward at it, or its window when it gave no action; for one the
app no longer holds and with no window open, the app opens. The same words
from the same app, each within ten minutes of the one before, are one message
in the list, "3 times · 14:02" beside it, as on the notice.

| Keys | Does |
|---|---|
| `↑` `↓` | the message before or after; Home and End, the first and last |
| `←` `→`, Tab | its buttons |
| Enter | the button chosen, or what a press on the message does |
| `Ctrl+C` | copies its code |
| Esc | closes the reply line (what you wrote waits for the next Reply), then goes back to Today |

## Over a full-screen window, and while sharing

While the focused window is full screen (a video, a game, a presentation,
`Super+Shift+M`), or while you share the screen (a call, a stream, remote help;
[sharing.md](sharing.md)), messages from apps do not widen the Core, so none
shows to the people watching. They wait, and
come in when the window leaves full screen and nothing is shared, the newest on show and the rest
behind it; one already on show stops counting down. A message its app takes
back in the meantime is gone, and a passing one (a song that started) is not
kept. Urgent messages (a battery at 10%, a call) and Takumi's own notices
(the volume, a screenshot) are not held. Do not disturb is not touched: when
it is on as well, messages are counted as usual. The Core, which slides away
over a full-screen window, comes back up for as long as such a notice shows.

## When an app quits unexpectedly

When one of your apps crashes, the Core says "Files quit unexpectedly" with
two buttons, **See why** and **Copy details**. A press on the notice, or
`Super+Shift+Space`, is See why.

See why opens the Core on "Why an app quit", and Enter shows a card: what
quit and when ("Files quit today at 14:02"), what happened in words ("It
tried to use memory it does not have"), and where it stopped ("It stopped in
g_type_check_instance_cast in libgobject-2.0.so.0, called from
nautilus_files_view_update in nautilus"), with a **Copy details** button
under it (a press, or Enter, copies the report; it says "Copied" without
changing width). Typing "crash" finds the same row any time.

Copy details puts the whole report on the clipboard, ready for a bug report or
for someone helping: what quit, the package it came from, the signal, the
time, Takumi's and Linux's versions, the first sixteen frames of the crashing
thread, and the command that shows the full record.

When the computer ran out of memory and the system closed an app to free
it, that is not a crash, and the Core says so: "Spotify was closed to free
memory · The computer ran out of memory. Closing a few apps or browser tabs
helps." Apps closed together are one notice: "Spotify and Firefox were
closed to free memory", "Spotify and 2 more were closed to free memory".
They get no "quit unexpectedly" notice as well. See why shows the same
words, with the time, and its report names every app and unit closed and
where the journal says more.

The words for each signal:

| Signal | The card says |
|---|---|
| SEGV | It tried to use memory it does not have |
| ABRT | It found a problem it could not get past and stopped itself |
| BUS | It reached for memory that was not there |
| FPE | A calculation went wrong, such as a division by zero |
| ILL | It ran an instruction this processor does not know |
| TRAP | It stopped at a check its makers put in |

## Commands

```
takumi debug crash [pid|latest]    why an app quit: a card in the Core, the whole report at a terminal
takumi debug crash [pid] --copy    the report on the clipboard
takumi debug crash --follow        what takumi-crash.service runs: a notice for each crash of yours,
                                   and one for the apps the memory closed
takumi debug explain [pid|latest] [--agent <claude|codex|opencode>] [--show]
                                   the record handed to your coding agent, after a yes
takumi debug                       a debug report in one file, for whoever is helping
takumi debug share                 the report as a secret gist on your GitHub, after a yes
takumi switch dnd [on|off]         hold messages, or show them again; alone, the other of the two
```

`takumi debug share` ("Share a debug report" in the Palette) makes the report
and, when you say yes, puts it on GitHub as a secret gist under your own
account (`gh`, signed in by `takumi dev git`): only people with the link can
read it, and you can delete it at gist.github.com. The copy that goes has
your user name and the computer's name taken out (whole words only), with
hardware addresses, internet addresses (IPv6, and IPv4 but for a home
network's), the ids of disks and partitions, serial numbers, what you named
your Bluetooth things, the names of your Wi-Fi networks, email addresses and
the names of files in your own folders, on top of the lines with a password,
token or key that every report leaves out. An app can still have written
something private in its own words, so before it asks it names the exact copy
that would go, to read first.
Takumi uses no anonymous paste site, because what goes there cannot be taken
back. Nothing leaves without a yes: in the Core it asks, at a terminal only a
typed yes counts, not Enter alone. The last line is the link, copied. Exit
status: 0 shared · 1 the report or the upload failed · 3 not shared (no, or
not signed in to GitHub).

`takumi debug explain` ("Ask a coding agent why an app quit", and **Ask an
agent** on the notice when one is on this computer) hands that record to Claude
Code, Codex or OpenCode in a terminal, and asks it to find out why and to say
what to do in plain words, changing nothing before you agree. The line that says how the
app was started is left out, because it can hold a file's name or a password,
and your home folder is written `~`. `--show` prints what would go. It asks
before it sends. Exit status: 0 opened or shown · 2 usage · 3 not sent, or no
record for that pid · 4 no coding agent, or no crash records here.

Without a pid, `takumi debug crash` shows the latest of the last crash and the
last time apps were closed to free memory.

`takumi debug crash` exits 0 when it showed a crash or found none to show, 2
for a word that is not a pid, 3 when there is no record for that pid, 4 when
this computer keeps no crash records (no `coredumpctl`), and 1 otherwise.

## A debug report

Type "debug" and press Enter on **Collect a debug report**: `takumi debug`
writes one file, `~/.local/state/takumi/debug-<date>-<time>.txt`, says where
it is, and Enter copies its path. It holds Takumi's version and Linux's, the
computer's model and firmware version (`/sys/class/dmi/id`), the kernel
command line, the room in use, how the last update went (its room's record in
`/var/lib/takumi/state` and the end of the last one that was made,
`update-made.log`), the theme and phase,
the versions of niri, Quickshell, keyd and foot, how long the start took and
what it waited for, free memory and swap, what drawing the desktop has cost
the processor since it started ([shell.md](shell.md), Motion), the last crash
or the last apps closed to free memory (what `takumi debug crash` prints), a
hardware trial run for the report ([hardware.md](hardware.md)), what the kernel
says (below), the doctor's last report with how old it is, the last 200 journal
lines at warning level or worse for this boot (the firewall's are counted, not
listed), and the last 200 of your own journal. Lines that say the same thing
again are one line with how often and when last, so a timer that runs every two
minutes pushes nothing out. A line that holds `password=`, `passphrase=`, `token=`,
`key=`, `secret=` or `psk=` (or the same with a colon, or as JSON),
`Authorization:` or a bearer token is replaced whole by a line saying it was
left out, and a name and password inside an address go from it. Nothing is uploaded: the file stays until you send
it.

Its kernel part answers what a driver question starts with: the kernel's own
marks against itself in words ([tainted
kernels](https://docs.kernel.org/admin-guide/tainted-kernels.html)), the
modules loaded and those that did not come with the kernel, who complains,
counted by driver, what the kernel wrote when something in it broke, this
start and the one before, and any record kept of a crash that stopped the
computer. The report ends with the last 40 lines of the start before and the
kernel's whole log of this one, without the firewall's and the audit trail's
lines; past 1600 lines the middle is left out. It is a record, not a debugger:
a fault the kernel never wrote about is not in it.

## How it works

The shell is the desktop's notification server: Quickshell's
`NotificationServer` in `shell/Sources/Notices.qml`, which takes bodies,
actions and pictures, writes each message to `notices.jsonl` and hands it to
`shell/Sources/CoreState.qml`. CoreState keeps two kinds of notice. A flash is
Takumi's own: the newest replaces the last and it leaves on a timer. Messages
wait in a queue of at most twelve entries, newest first, one entry per app;
an entry's time runs only while it is on show. The app hears how each message
ended: it was put away, or the button you chose; one that ran out on show (or
was only counted while do not disturb was on) stays open, as the
notification spec's persistence allows (`persistenceSupported`), so its
buttons work from Everything today: the newest thirty of today's
(`Style.keptAlive`, `Notices.retain`, which `CoreState.closeMessage` asks
first), and the app hears an older one ran out when it is let go. A passing
message (`transient`) runs out as before. An app that sends a new message in
place of one still open (`replaces_id`) changes it where it is, and Quickshell
says nothing new about it, so `Notices.qml` watches what a kept message says
and brings one that changed back to the Core as a new message. Answers typed
in place are the spec's `inline-reply` action, which Quickshell gives as
`hasInlineReply` and `sendInlineReply` (`inlineReplySupported`). `Core/Notice.qml`
draws whichever is on show, and a screen reader hears each new one (Qt's
accessibility announcements, Qt 6.8 and later).

A code is copied by `wl-copy` reading it from its own environment, which only
you can read, never from a command line. The keys reach the shell as
`qs -c takumi ipc call notices act`, `... notices clear`, `... notices next`
and `... notices previous` (`Sources/Notices.qml` turns the queue round).

The resting Core also marks what you started and is still going
([shell.md](shell.md)): dictation listening (a small wave in the accent,
moving; a press stops it and types what you said), a running timer (what
is left of the next one; a press opens Today) and remote help (a person; amber
while someone is connected; a press opens the Core on stopping it).
`Sources/Poll.qml` reads them every ten seconds from what the commands leave:
`$XDG_RUNTIME_DIR/takumi-voice`, `~/.local/state/takumi/reminders.tsv` and
`$XDG_RUNTIME_DIR/takumi-remote`.

Crash notices come from `takumi-crash.service`, which runs
`takumi debug crash --follow`: it follows systemd-coredump's records in the
journal (`journalctl -f -o json MESSAGE_ID=fc2e22bc6ee647b6b90729ab34a250b1`),
keeps the ones about your own processes, at most one a minute for the same
program, and sends each as a message with `notify-send`, whose buttons it
waits on. The app's name and icon come from its `.desktop` file, found by the
systemd unit it ran in (`app-gnome-org.gnome.Nautilus-4242.scope`) or by its
program in `Exec=`. The card reads `coredumpctl info -1 COREDUMP_UID=<you>`:
the stack is systemd-coredump's own, made with elfutils when the crash
happened, so no debugger is needed. Its sentence skips the C library's own
way of stopping a program (`raise`, `abort`) to name the code that asked for
it.

The same follower reads three more kinds of journal entry, each about one of
your apps ending for want of memory: your service manager's "Failed with
result 'oom-kill'" for a unit (`UNIT_RESULT=oom-kill`), systemd-oomd's
"Killed /…/user@1000.service/app.slice/app-niri-spotify-4242.scope due to
memory pressure…", and the kernel's own killer, which says
`oom-kill:…,task_memcg=…,task=spotify,pid=4242,uid=1000` and then "Out of
memory: Killed process 4242 (spotify)". The first app starts a three-second
wait; every app closed before it ends is in the same notice, each named once
(by its `.desktop` file through its unit or its process name). A crash
notice waits the same three seconds and is dropped for an app closed in the
last minute. What the notice said is kept, with the apps and units, in
`~/.local/state/takumi/memory.tsv` (the last twenty), which `takumi debug
crash` reads. systemd-oomd's place in all this is in [tuning.md](tuning.md).

`CoreState.qml` decides what shows. It holds messages while `holding`, full
screen or sharing: a share is any capture niri reports (`Casts*` events, niri
26.04) except Takumi's own recording, which Poll names by its pid. It reads
full screen from niri's event stream (`Sources/Niri.qml`): the focused window is full screen when niri says
so (`is_fullscreen`, where niri reports it) or when its tile is as large as
its screen, which a maximized column, keeping its gaps, never is. Messages
that come in then wait in `waiting` (the newest fifty) and go through the
usual path, do not disturb included, when it changes back.

## Not yet

- See why shows your latest crash, which is the one the notice was about
  unless another app crashed since.
- Typing an answer in the notice itself: the capsule at rest never takes the
  keyboard from your window, so Reply opens Everything today to type it.
- Everything today shows today: older messages are in the Palette's earlier
  rows, without their buttons.
- A one-time code copied from a notice goes into the clipboard history like
  any other copy.
- An app the Palette started (`run-u42.scope`) that systemd-oomd closed is
  "an app": oomd names only the scope, and the scope is gone by then.

## Testing

`test/notices` runs anywhere: the crash command against fake crash records,
journal, `notify-send` and clipboard (the card's words, the report, the
follower's notices and buttons, every exit code, apps closed to free memory
as one notice with no crash notice beside it, See why after them and after a
newer crash), the debug report against a fake `/sys` and `/proc` (each
section, no secrets, Enter copying its path), the clipboard history's 32 MB
limit, the niri keys in
`config/niri/takumi/defaults.kdl` (each bound once, none of Harmony's, actions
niri 26.04 has, the picture-in-picture title rule) and their migration on a
home from before them, the names the shell uses, and, where node is
installed, the queue itself: CoreState's own functions run against fake
notifications, going back and forth through the queue, messages held over a
full-screen window and let in after it, messages that ran out kept open for
Everything today (a passing one and one put away are not), Reply first on a
message that takes an answer, the same message three times making one
notice that counts (its time starting over, a press acting on the newest,
other words a message of their own, the same urgent message twice one notice
that still shows while do not disturb is on), a message with no action bringing its app's window
forward, and the links found in a message's
body and drawn on its line. `test/logic` checks Everything today's list
(`Look/Messages.js`: today's from the session and the file without
repeats, by app, the same message folded into one with its count, the
sender's window found by desktop entry or name, the keys passing headings
over, a code offered for its ten minutes), and `test/earlier` its row in the Palette. What the queue does is
checked; whether the Core is drawn over a real full-screen window, and
whether an app answers an inline reply, needs a real session.
