# Pulse

What this computer is doing right now, program by program: who is taking the processor, who holds the
memory, and whether anything is standing waiting. It is what you open when the computer feels slow or a
program is stuck. Every mark in the window is a reading from `/proc`, taken while the window is open and
never kept. Nothing is asked of anyone.

## What it does

```
takumi pulse                    a sentence, then a line for each program doing something or holding a lot
takumi pulse --json             one reading, as the window reads them
takumi pulse quit <id>          ask a program to quit, every process of it
takumi pulse quit <id> --force  end it now; what it had not saved is lost
takumi pulse quit <id> --only   that process and what it started, though it is part of a larger program
takumi pulse open               the window (hidden: its way in is the Palette row "Pulse")
takumi pulse watch              a reading every two seconds, a line of JSON each (hidden)
```

**The sentence.** "Firefox is doing the most: 13% of the processor · memory is 63% full · nothing is
waiting", or "The computer is resting · …". It is in the window's bar, beside its name, and is the
command's first line. A narrow window shows the busiest program and its share, or the resting message.

**The last two minutes.** The processor as ribbons laid one on another, the newest reading at the right.
The four programs that took the most of those two minutes each have a ribbon, the busiest at the foot and
the strongest in ink; everything else is one faint ribbon on top; the line along the top is how busy the
processor was. Each ribbon is named where it ends, with what it takes now. The height is a share of the
whole processor, every core together, and the full height is the smallest of 1, 2, 5, 10, 25, 50 and 100%
that holds the busiest moment kept, so a resting computer still fills its band; the full height and half of
it are written on their lines at the left. The window's own opening is not drawn.

**Programs.** The busiest first, then by what they hold, as many as fit: a name, whose it is when it is not
yours (the desktop, the system, the kernel), how many processes it is, its share of the processor and its
memory. A short bar before the figure, the same length in every row, is its share now on the band's scale;
a dot before the name, in its ribbon's ink, is there for the programs the band names. What does not fit is counted in one
line at the foot. Pressing a program chooses it: its ribbon, its row and its part of memory turn to the
accent. The Processor and Memory headings sort the reported programs, up to sixty, by the selected
figure, largest first. P and M switch the order. Up and Down move the choice in that order. Escape lets
go. **Find a program**, beside the headings (Ctrl+F or /), keeps only the reported programs whose name
holds what you type; the heading counts them ("3 of 214"), Enter chooses the first, Down moves into the
list, and Escape clears it. The list never holds fewer than five programs, whatever the size of the text or
of the window: with less room the whole page moves, and the list inside it.

**Chosen.** With no program chosen, one line says how to choose one; the one doing the most is already in
the sentence in the window's bar. Chosen: its name, and under it whose it is when it is not yours; how many
processes, when it started, what it takes, and its own two minutes on the band's scale. A program of yours
has two buttons: **Ask it to quit**, which lets it save and close, and **Hold to end it now**, which must be
kept pressed until it fills. Under them is what the last one said ("Asked firefox to quit (3 processes)"), or,
in red, why it could not. A program asked to quit that is still there five seconds later is said in amber, since
the next step is yours: "firefox has not quit. Hold to end it now ends it; what it had not saved is lost." The
desktop, the system and the kernel have neither button, and say why under their name.

**Memory.** A bar as full as memory is, with the four largest holders marked in it, and their names under
it. What the swap holds is said when there is any ("807 MB more is set aside to make room").

**Rest apps you are not using.** The switch for `takumi pulse lean`, and under it who rests now and how much less
they hold ("Resting: Firefox, Notes · 346 MB less"). How it works is in
[tuning.md](tuning.md#apps-that-rest).

**Waiting.** For the processor, memory and the disk: the share of the last ten seconds in which some program
stood waiting for it, as the kernel measures it
([pressure stall information](https://docs.kernel.org/accounting/psi.html)). This is the reading that says
*why* a computer feels slow: a busy processor with nothing waiting is fine; a quiet one with programs
waiting for memory is not. Only what waited is drawn, under "Share of the last ten seconds"; when nothing
did, it says so.

**Since you opened Pulse.** Which programs of yours started and which quit since the window opened, by
name, four at most and then "and 3 more", or "No program of yours started or quit". `takumi pulse --json`
lists every program of yours as `mine` (`[id, startTicks, name]`, beyond the sixty drawn), so one that is
merely quiet is never taken for one that quit.

**Passing through.** What the disks read and wrote and what the network took in and sent, a second: only
the ones where something is passing, and a sentence when nothing is.

**Nothing is drawn that reads nothing.** A quiet program has no processor figure, a wait that did not happen
has no bar, and a flow of nothing has no number. An empty part of the window means there is nothing there.

A window too narrow for two columns puts the programs above and the rest under them, one page that moves as a
whole, and leaves the names off the band.

## How it reads

`pulse_look` (lib/pulse.sh) takes one look at `/proc`
([proc(5)](https://man7.org/linux/man-pages/man5/proc.5.html)): every process's `stat` and owner,
`/proc/stat`, `meminfo`, `pressure/*`, `diskstats` and `net/dev`. `pulse_read` sets two looks side by side:
what a process took of the processor is the ticks it gained between them, over all the ticks there were.

**Programs, not processes.** A process belongs to the program that started it. It is followed up through
its parents until the next one up is the desktop itself (the session, the compositor, the shell), the
computer's first process, or a command line's shell. So a browser's helpers are the browser, a shell
belongs to its terminal, and what you run in a terminal is itself. The kernel's threads are one line,
"Linux" in command output and "System" in the window. The window labels the compositor
"Window manager" and Takumi's main shell "Desktop shell". A program is named by the desktop entry whose command it is, a window of Takumi's own by the title
in the file it runs, and otherwise by what `/proc` calls it. `/proc` keeps 15 letters of a name, so a name
that long is read whole from the program's own first word ("gnome-control-center", not "gnome-control-c"),
when that word goes on from the 15 letters.

**Memory** is what a program's processes hold in memory now, added up. What programs share is counted for
each of them, so the programs add up to more than is in use; the bar's own length comes from `meminfo`
(all of it, less what is there to use).

**Quitting.** Changing the selection or leaving a held button cancels the press. A program disappearing
or its id being reused clears the selection. The window sends `--start-ticks=N` from the reading's
`startTicks` so that a replacement program with the same id is rejected. Each member's start time is
checked again just before signalling it. `takumi pulse quit` finds the program's processes again at the moment it is run and sends each
SIGTERM, or SIGKILL with `--force`. It touches only your own processes, never the kernel or another
person's, and refuses the session, the compositor, the shell and the sound server: ending those ends your
session.

The id of a program is the process that leads it; it stays the same while the program runs.

## Where it lives

```
shell/apps/pulse.qml, shell/apps/Pulse/       the window: PulseModel (the readings), PulsePage, Band, Trail, Sizes
commands/pulse/main, watch, quit, open        the reading, the reader, quitting, the way in
lib/pulse.sh                                  pulse_look, pulse_gather, pulse_read, pulse_members, pulse_said
default/applications/takumi-pulse.desktop     its app entry
default/app-faces/takumi-pulse.svg            its icon
test/pulse                                    its checks, against a fake /proc
```

## What it leaves out

The graphics processor, a program's own disk and network use, and temperatures (those are in
[Computer Health](health.md)). It does not change a program's priority.
