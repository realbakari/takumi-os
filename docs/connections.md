# Connections

Where this computer is talking to right now, on a map, program by program; what on it is listening; and what
has opened and closed since you started looking. Every mark in the window is a socket that is open. Nothing
is asked of anyone to draw it.

## What it does

```
takumi connections            a sentence, a line a connection, then what is listening
takumi connections --json     the same as one object: what the window reads
takumi connections open       the window (hidden: its way in is the Palette row "Connections")
```

**The sentence.** "14 connections · 5 programs · 6 countries", or "Nothing is connected right now". It is
counted from the sockets, in the window's bar beside its name and on the command's first line.
In a narrow window the bar shows only the connection count, leaving room for the time and Hold.

**The map.** The world across the page's column, inset like everything else, with a line arching from here to each
country a connection goes to: thicker with more connections, the country's name and its count tied to the
far end by a short line. Each line is the shortest way over the globe, so on the flat map it bends toward
the poles and, across the Pacific, leaves by one edge and comes back by the other. Here is the city this
computer's time zone is named for, ringed in the accent. Night lies over the map where it is night now.
The map draws again only when a place or a count changes. Pressing a program turns its lines to the accent and dims the rest.
In a window with no room for it (large text on a small screen) there is no map, and the programs have its place.

**The counts.** The world, this network, this computer, listening: four numbers under the map, and beside
them how the number of connections has gone over the last five minutes, with the most it reached. The line
stands on zero, a faint wash under it, the newest reading a dot at its right end.

**Programs.** The busiest first, each a row: its name and, under it, where it reaches; a short bar, the
same length in every row, for its part of the busiest program's count; and the count, right-aligned.
Pressing one lists its connections: where, the
address and port, and what the port is for in words ("the web, sealed", "fetching mail"). Up and Down move
the pick. Ctrl+F filters program names, ignoring case. The map and counts still describe the whole
computer. Enter leaves the field and picks the first match if nothing is chosen. Escape clears the
filter, then the choice, then closes the window. In a narrow window, scroll past the program list for
listeners and recent changes.

**Listening.** What on this computer waits to be reached, a line a port: whether the network can reach it or
only this computer, and which program holds it.

**Since you opened this.** What opened and what closed, newest first, with the second it was seen. The first
reading logs nothing: those were already open when you looked. The log is gone when the window closes.

**Hold.** Space, or the Hold button at the right of the window's bar, keeps the picture still; the time it was
read turns to the waiting colour. Pending results are ignored while held. Go on reads again.

## What it shows, and from where

| What | From |
|---|---|
| the sockets, and the program for those that are yours | `ss -H -tun -p` and `ss -H -tuln -p` ([ss](https://man7.org/linux/man-pages/man8/ss.8.html), iproute2) |
| which country an address is in | `geoiplookup` and `geoiplookup6`, reading the table the `geoip-database` package puts on this disk |
| where a country is drawn | `default/connections/countries.tsv`: a point near its middle |
| where here is | tzdata's `zone.tab`, for the time zone this computer keeps |
| the land | `shell/Look/Land.js` (Natural Earth), shared with the Clock |
| where it is night | `shell/Look/Sun.js`, shared with the Clock, redrawn every five minutes |

It is read every three seconds while the window is open and not held, and never otherwise: there is no
service and no timer.

## What it is honest about

- **A country, not a city.** The table says which country an address is registered in. That is where the
  line ends: at a point near the country's middle, not at a building. A company's servers are often not in
  the country its addresses are registered in.
- **No names.** An address is not turned into a name: asking would tell a name server what you are looking
  at. The window shows the address and what the port is for.
- **Only your programs are named.** `ss` names the program for sockets that belong to you. The rest are
  listed together as "Programs that are not yours", with everything else about them.
- **Someone coming in** (a far port picked at random against a near port that means something, such as 22)
  is read by the near port and marked "from".
- **Without the country table** the counts, programs, listeners and log are all there; the map has no lines
  and a line under it says the table is not installed.
- **A time zone with no city** (UTC) gives places and no lines, and the window says so.
- **A reading is a moment.** A connection that opens and closes between two readings is not seen.

## Where things are kept

Nothing is kept. See [where-things-live.md](where-things-live.md#connections).

## What it leaves out

- Stopping a connection or closing a port: that is the firewall's work ([firewall.md](firewall.md)).
- How much is sent: `ss` does not say it for every socket, and a guess would be a made-up number.
- History across days.

## Tests

`test/connections` runs the commands against fake `ss`, `geoiplookup` and `timedatectl`: each kind of
address, someone coming in, the country and its place, here from `zone.tab`, listeners, the sentence, no
country table, no `ss`, that nothing is asked of anyone, and the window's own rules.
