# Audio Deck

Sound on this computer as it travels, left to right: the apps that play, the output as it sounds now, and
where it goes. Every mark in the window is a reading from PipeWire or from the players; nothing moves that is
not sound.

## What it does

```
takumi audio open     the window (hidden: its way in is the Palette row "Audio Deck")
takumi audio deck     what the window draws, as one line of JSON (hidden)
takumi audio level    the output's level, a line twenty times a second: "<peak> <level>", 0 to 1 (hidden);
                      --mic hears the microphone in use instead, for five seconds, then ends
```

**The sentence.** "Firefox and a player are playing to Speakers at 62% · a call hears the microphone", or
"Nothing is playing · Line out is at 40% · nothing hears the microphone", in the window's bar beside its name.
It is made from the same reading as the rest of the window. When that reading fails, or takes longer than
eight seconds and is stopped, the sentence says so in red, in Takumi's words ("The sound server could not be
read"), never the command's own; the trace and its figures go, and the window keeps asking every two
seconds. Space with no player says in the sentence, for a moment, why nothing happened.

**Playing.** One strip for each app that plays: its name, what it plays, its own fader and a mute. A strip
is dimmer while its app is paused. A line runs from the strip into the trace while the app goes to the
output in use, bright while it sounds; an app sent to another output has no line and says where it goes,
by the output's short name, cut short rather than over the app's name. A muted app's glyph is struck in dim
ink, like the rest.

**Out now.** The output's last twelve seconds, a line for each twentieth of a second, drawn on the decibel
scale from silence at the middle out to full scale at the edges, with −6, −12 and −24 marked. The lower half
mirrors the upper, so only the upper is named, in a margin left of the trace, each name on its line (−12 is too near
−6 to have one). What passes
−6 is drawn in the waiting colour: it is close to clipping. Under it, the peak (held half a second, so it
can be read) and the loudest of the twelve seconds in decibels, and the output's own fader with **Test**
(`takumi audio test`: a short sound on the left, then the right, said as it plays) and its mute. Twelve seconds
of silence are said once, as "Level: Silent", not drawn as a flat line of noise. The trace sits on the page
itself, with no box round it. With no output there is nothing to hear: no scale, no figures, the level is
not read, and the well says "Nothing can be heard: this computer has no output" in amber, since it waits
on you to plug one in.

Changing the active output clears the trace and starts listening to the new output,
including when a Bluetooth headset connects or disconnects.

**Goes to.** Every output a person can pick, the one in use lit in the accent and tied to the trace. Pressing
another moves what plays to it.

**Under them.** The microphones, with the one in use, a mute and Test; what the media keys control, with
back, play or pause, and next; and each app that hears the microphone, by name, with the microphone it takes.
Test listens to the microphone in use for five seconds and shows, on a bar on the trace's decibel scale, how
loud it hears you; the microphone mark lights while it does, as for any recording, and it lets go by itself.

A section with nothing in it says in one quiet line what would appear there and how: an output plugged in or
connected over Bluetooth, a microphone, an app that plays music or video, an app that uses a microphone.

A fader sets its level when it is let go, so a drag is one change and one notice. Space plays or pauses, M
mutes the output. Left and right adjust a focused fader by five points, or one with Shift.
Home and End set zero or 100. The displayed percentage follows the drag and
repeated key presses immediately. The fader moves below the figures if there
is too little space beside them, and stays there through silence. Tab goes to everything a press does: each fader, mute and Test, every output
and microphone (Enter uses it) and the media keys' buttons. An app or a device keeps its row while the graph
is read again, so the keys stay on the fader they were on. While dragging, graph refreshes wait to replace the rows.
App and device actions carry the serial from the displayed graph so a reused PipeWire ID
cannot silently select a replacement in the command’s next reading.

A window too narrow for three columns puts the trace on top, the apps and the outputs side by side under
it, and who listens under the microphones; the foot grows to hold them, and the apps above end at its rule.
A very short trace does not name its lines. The minimum window is 480 by 420. The page scrolls to accommodate larger text,
all microphones and every app listening.

## How it reads

`audio_deck` (lib/audio.sh) reads one `pw-dump`: the outputs and inputs as `takumi audio state` names them,
each stream with the device its links reach (`to` for an app that plays, `from` for one that listens; null
when it goes through a filter), and the players from `playerctl`. A stream that only watches an output (a
screen recording's sound, the Deck's own reader) is not listening to anyone and is left out.

`audio_levels` listens to the output in use after its volume with `pw-record` and `stream.capture.sink`,
the way [pw-cat(1)](https://docs.pipewire.org/page_man_pw-cat_1.html) documents watching a sink, at 8000
samples a second in one channel. It hears no microphone, and it does not light the microphone mark. The
reader runs only while the window is open and there is an output to hear, and stops with it. With `mic`
(`takumi audio level --mic`, the Test) it records the microphone in use the same way, named Audio Deck, and
the command stops it after five seconds.

Every change the window makes is a `takumi audio` command ([sound.md](sound.md)): `app`, `volume`, `output`,
`input`, `mic`, `media`. The window runs nothing else and keeps no file.

## Where it lives

```
shell/apps/deck.qml, shell/apps/Deck/        the window: DeckModel (the reading), DeckPage, Fader, SoundTrace, Sizes
commands/audio/open, deck, level             the way in and the two readings
lib/audio.sh                                 audio_deck, audio_deck_players, audio_levels
default/applications/takumi-deck.desktop     its app entry
default/app-faces/takumi-deck.svg            its icon
test/deck                                    its checks
```
