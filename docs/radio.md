# Radio

Live stations from everywhere, found in the open directory [Radio Browser](https://api.radio-browser.info/)
keeps and played by [mpv](https://mpv.io/manual/stable/). A station plays on its own, so it keeps playing
with the window closed, and its volume is in the Audio Deck as "Radio" ([deck.md](deck.md)). Radio and
[Music](music.md) take turns: one starting stops the other.

## What it does

```
takumi radio                          what is playing, and what the station says is on
takumi radio <words…>                 find stations by name or genre and play the most listened to
takumi radio find <words…> [--json]   the stations a name or a genre finds
takumi radio near [--json]            the most listened to in the country this computer's time zone is in
takumi radio play <id>                play a station
takumi radio pause                    pause, or play again
takumi radio stop                     stop
takumi radio keep <id> [--forget]     keep a station, or let it go
takumi radio open                     the window (hidden: its way in is the Palette row "Radio")
takumi radio now                      what the window reads every two seconds, as JSON (hidden)
takumi radio world [--json]           the most listened to stations everywhere that give their place (hidden)
```

## The window

Submitting a new search while the directory is still answering replaces the pending query.
Only the latest search publishes results. Clearing the field or pressing Escape returns to
nearby stations and ignores outstanding search results. If a station has not started after
15 seconds the pending marker clears and the heading offers a retry by selecting it again.

One sentence in the window's bar, beside its name: "FIP from France · 16,563 km from here, day there".

**On air.** The station's name, large; where it is, how far that is from here, and whether it is day, dusk
or night there now, from where the sun stands. What the station says is playing, when its stream says.
Under it the sound as it comes out, the last twelve seconds: its envelope mirrored about a middle line on
the decibel scale, the last second in the accent, a dotted line where the loudest moment reached; while
nothing can be heard it takes no room. Then four readings, each figure in full ink and its unit dimmer: the
stream as it arrives (kbit/s), its format (the codec: AAC, MP3), how loud the last two seconds came out (dB),
and how many times the station was played in the last day, written out in full here and in the lists
("4,210"). Pause, Stop and Keep (**Stop keeping** once it is kept). Beside it, the world: a line
from here to the country of every station listed, thicker with more of them, the playing one in the accent,
and night lying where it is night now. Off air there is no large name: a line says how to choose a
station, and the one you last heard (or else the first you kept) is one press away. A station counts as
heard only once it plays: `takumi radio now` records it the first time mpv decodes its sound, so one that
never started is never offered. One asked for that does not start (its player ended, or 15 seconds passed)
is said in red in this column, by its name, "FIP did not start", with **Try again**, and in red in the bar.
When a station plays but nothing can be heard, a line in amber says so, with **Open the Audio Deck**: this
computer has no speakers or headphones to play on (mpv found no PipeWire output and played into another), or
Radio is muted or at nothing in the Audio Deck. `takumi radio now` gives it as `quiet`: `nowhere`, `muted`, or
empty.

**The tuner.** Across the window, Radio's dial. Every station listed is a mark on one scale of distance from
here, from 10 km to the far side of the world, ten times as far for each step of the scale. A mark is as
tall as the station is played; a kept station's mark has a small round cap; the station playing has the
needle, the one accent, and its name over it. Stations at the same distance are one mark with their count
over it, never spread into distances they are not at; stations that give no place of their own stand at
their country's middle, fainter, because their distance is a guess. Pointing at a mark names it (for a
crowd, how many and the most played), pressing plays it (the most played of a crowd).
Until a station is placed on it, the tuner is not drawn.

**The lists.** Yours, on the left: kept stations, then the last few heard. The directory's, on the right: the
most listened to near here, or what a search found, with the line to type a name, a genre or a place on.
Each row gives its distance. Daily plays come from the current directory results.
Saved stations without a match omit the count. Pressing the station playing pauses it. When
the directory cannot be reached (neither the name nor the genre question was answered), its list says
"Could not reach the station directory", with **Try again**, and the bar says it in red; `takumi radio
find` and `takumi radio <words>` say the same and exit 1, never "no station is called that". A search that
was answered and found nothing says so in words: "No station for “zzzz”". With nothing kept or heard yet,
your list says what gathers there and offers to play the station most listened to near here.

A narrow window drops the world and puts the two lists together. During playback in a short,
narrow window, the tuner and stream statistics make room for station rows.

Down from the search field enters the results. Use Up and Down to move through stations and Enter
to play or pause the highlighted station. The selection follows the station when the list changes.
Tab reaches the separate list of kept and recent stations in a wide window.

Keys: Ctrl+F goes to the search line, Escape clears it, Space pauses, Ctrl+W closes the window (the radio
keeps playing).

## Where a station is

A station that gives its own place in the directory is put there. One that does not is put at the middle of
its country, from the table Connections uses (`default/connections/countries.tsv`), and said to be so ("its
country's middle"). "Here" is the city this computer's time zone is named for, and "near here" is the
country that time zone is in (`/usr/share/zoneinfo/zone.tab`). Nothing asks where you are.

## What is sent, and to whom

- **To the directory**: the words you search for, the country your time zone is in (for "near here"), and
  the station you play. Playing a station tells the directory it was played, as its documentation asks: that
  is how stations become known. Requests carry the name `Takumi-Radio/1` and nothing about you. The
  directory's servers are found under `all.api.radio-browser.info`; the one that answered last is asked
  first.
- **To the station**: mpv opens its stream, as any player would. The station sees this computer's address.
- **Nothing else.** The lists are kept an hour in `~/.cache/takumi/radio`, so opening the window again asks
  nobody.

## Files

```
~/.config/takumi/radio/kept.jsonl        kept stations, a station a line, the newest last
~/.local/state/takumi/radio/heard.jsonl  the last fifty stations heard, the newest last
~/.cache/takumi/radio/                   the directory's lists, kept an hour; the server that answered last
$XDG_RUNTIME_DIR/takumi/radio/           mpv's socket and pid, and the station playing, while one plays
```

mpv is installed with the desktop (`install/packages/desktop.txt`) and kept off the app grid: Radio plays in
it, it is not opened on its own.

## Tests

`test/radio` runs every command against a fake directory on the loopback and a fake mpv that answers on its
socket: see [testing.md](testing.md).
