# Talking to Takumi

Hold `Super+Space`, say what you want done, and let go. The Core writes down
what you said on this computer and gives those words to Intent, as if you had
typed them into the Palette. Intent asks before anything risky, exactly as it
does when you type ([intent.md](intent.md)).

The Core is the one who listens. Its emblem, the 匠 tile at the left of the
capsule, is a face: still at rest, it opens into a wave that follows your
voice when you call it; it answers in words, and aloud when spoken replies
are on. There is no window, bubble or orb beside it
([design-language.md](design-language.md), "One object").

## What you see

1. **Hold `Super+Space`.** A tap opens the Palette, as it always has. Held,
   the capsule becomes the listener: the tile widens into five bars that rise
   and fall with your voice, and beside it "Let go to send". The microphone
   is open only while you hold the key.
2. **Let go.** "Writing it down…", the bars rippling on their own.
3. **Your words**, in quotes, with the step under them: "Thinking…", then
   each command as Intent starts it. A light runs along the capsule's edge
   while Intent thinks.
4. **The answer.** The capsule says what happened, "The night light is on.",
   and the bars move with its voice when spoken replies are on. Then it rests.

Small moods, played once on the face: a little bounce when it worked, a droop
when it did not, a tilt when it heard nothing it could write down. They stay
calm enough to work beside, take their colours from the theme, and draw the
same with and without a GPU (rectangles and one glyph, no shaders). With
reduced motion nothing moves by itself: no moods, a still edge
light; the bars still follow a voice.

When Intent needs an answer ("Keep this?", a password, "Run takumi install
docker?"), the Core opens into the Palette and asks there, as it does for a
typed request. Esc while it listens or writes down puts it away and nothing
is sent. You can press Esc before releasing the talk shortcut. Your
notifications stay in place. A new press of `Super+Space` while it speaks
stops the voice.

"Talk to Takumi" in the Palette, or `takumi voice talk`, listens the same
way without a key held: it stops by itself after you speak and fall quiet for
a second, or after eight seconds with nothing said.

The first time, dictation's speech model must be on the computer: the Core
opens on "Set up dictation" ([dictation.md](dictation.md)). Intent must be set
up too; until it is, the answer says so.

## Spoken replies

Off until you turn them on: type `spoken replies` in the Palette, or
`takumi voice replies on`. When the voice is not on the computer yet, one
question says what and how big: "Spoken replies need RHVoice, a voice that
runs on this computer: about 6 MB to download, 14 MB on disk. Install it?"
Enter installs it from Arch's repositories (`rhvoice` and its English voice
`rhvoice-voice-slt`), asking for the password in the Core. The same row turns
them off again; the voice stays installed.

The voice is RHVoice's, made on this computer. Piper, a newer local voice, is
in the AUR only, not in Arch's repositories, so Takumi does not use it.

`~/.config/takumi/voice.toml` holds the switch beside dictation's settings:

```toml
replies = "on"     # off until you turn them on
speaker = "slt"    # the RHVoice voice; its package is rhvoice-voice-<speaker>
```

## Nothing you say leaves the computer

The microphone is recorded into memory (`$XDG_RUNTIME_DIR`), written down by
dictation's model on this computer, and deleted as soon as it has been
written down. Only the words go further: to Intent, which sends them to the
service you chose for it, exactly as a typed request ([intent.md](intent.md),
"Talking"). A spoken reply is made by RHVoice on this computer and played on
your speakers.

## Hey Takumi: not yet

A wake word would need an engine that listens all the time, on this computer,
for one phrase. Arch's repositories carry none that is free: openWakeWord,
Porcupine and Mycroft Precise are not packaged (Porcupine also needs an
account key), and vosk, which is packaged, is a general recogniser whose
vocabulary does not hold "Takumi". Running dictation's whole speech model on
every sound the room makes would cost the battery and still be a guess, so
Takumi has no wake word: you hold the key, or press the row.

## Commands

```
takumi voice talk                     the Core listens until you stop speaking; your words go to Intent
takumi voice say [--levels] [--reply] <words>   say something aloud in Takumi's voice
takumi voice replies [on|off]         spoken replies, installing the voice the first time (asked in the Core)
takumi voice listen [--until-quiet]   the Core's ear (hidden): what it heard, as lines
```

| Command | Exit |
|---|---|
| `voice talk` | 0 the Core listens · 1 no desktop or terminal · 2 usage; at a terminal, Intent's own |
| `voice say` | 0 said · 1 it could not be said or played · 2 usage · 3 no voice installed · 5 a reply while spoken replies are off |
| `voice replies` | 0 done · 1 the voice could not be installed · 2 usage · 3 an answer was needed and none came, or it was no |
| `voice listen` | 0 heard · 1 it could not listen or write it down · 2 usage · 3 dictation is not set up · 4 nothing heard |

## How it works

**Panel shortcuts.** The Core also accepts lines like `1735000000000:quick`
in the same file for navigation. The timestamp is followed by a fixed panel
name. Quick settings, keyboard shortcuts, workspaces and emoji use this
path to avoid starting a new IPC client for each press. Holding a panel key
opens its panel once and cancels a pending voice-key toggle. These lines never
count as a repeat of the voice key.

**The key.** niri runs a key's action when it goes down, never when it comes
up, and repeats it while it is held: the first time after the repeat delay
(280 ms in Takumi's `defaults.kdl`), then every 25 ms. niri 26.04 has no
release binds. So `Super+Space` runs
`spawn-sh "date +%s%3N >> $XDG_RUNTIME_DIR/takumi-core-key"`, adding the time
of the press in milliseconds as a line, and the shell watches that file (a `qs ipc` call costs
about 150 ms of processor each, too much 40 times a second). Each press is
judged by the one before it, in order, by the times written, not by when the
shell noticed (`shell/Look/Hold.js`): opening the Palette keeps a computer
drawing without a GPU busy for a moment, just when the repeats come: the first opens the Palette at once; two more
close together while no key was seen let go are the key repeating, so it is
held and the Core listens; a single later press closes the Palette. A busy
computer runs niri's repeats late too, so presses up to 700 ms apart still
count as repeats. The shell empties the file after five quiet seconds. While it listens the Core holds the keyboard; when the
last press is 600 ms old, judged by its own time after reading the file
again, the key was let go and what you said is sent.

**Listening.** `takumi voice listen` records the microphone in use with
`pw-record` at 16 kHz, one channel, named "Talking to Takumi" for the sound
rows. It checks for mute and binds to the selected input. A recorder that
delivers no samples within two seconds fails. If it exits while listening
or stops delivering samples for ten consecutive checks, Takumi discards
the partial request. A disconnected headset can leave the recorder running.
Only new samples count toward speech or silence. Ten times a second it prints
`level <0-100>` from the last tenth of a
second (-55 dB of full scale is empty, -10 dB full), which the bars follow. A
line on its stdin stops it, except `until-quiet` which keeps the same
recording open and switches to automatic stop. A second press can still
stop the recording. Like `--until-quiet`, automatic stop waits for two
tenths of speech and a second of quiet. Under half a second, or never louder
than about -46 dB, is nothing heard. Otherwise `whisper-cli` writes it down
with dictation's model (`lib/voice.sh`, as dictation does) and it prints
`heard <words>`.

**Asking.** The shell (`shell/Sources/Companion.qml`) hands the words to the
Palette on the screen in use as an Intent conversation without opening it
(`takumi intent ask <words>`, run by `shell/Core/Open.qml` as any converse row
is). Its notes become the line under your words; a question opens the Core. While Hands is on
([hands.md](hands.md)), the words go to it instead, `takumi hands tell
<words>`, the capsule says "Let go to tell Hands" while you hold the key and
"Told Hands" under your words, and Hands answers on the screen.

**Answering.** The conversation's last words come back to the companion,
which shows them and runs `takumi voice say --reply --levels <words>`:
RHVoice (`RHVoice-test -p slt`) reads them from stdin into a WAV in memory,
`pw-play` plays it, and twenty times a second a level from the WAV's own
envelope moves the bars. Without spoken replies the words stay long enough to
read.

**Drawing.** `shell/Parts/Face.qml` is the face (the tile, the glyph, five
bars, the moods); `shell/Core/Voice.qml` the capsule while it talks;
`shell/Parts/Shimmer.qml` the light along the edge, which also runs for a
typed request while Intent thinks.

## Not yet

- A wake word (above).
- Answering Intent's questions by voice: they are answered with the keyboard.
- Words appearing while you speak: they come when you let go.
- A voice for other languages: RHVoice's English voice reads every answer,
  whatever language you spoke.
- Holding the key in a VM on a Mac: the VM's key is Alt, so `Alt+Space` is
  held there.

## Testing

`test/companion` runs on any machine with fake tools: the recorder, the
model, RHVoice, the player, the shell, pacman and sudo. It checks how a held
key is told from a tap (under node, the same `Hold.js` the shell runs), the
ear's lines, its stop on a line and on quiet, a quiet room and a model with no
words heard as nothing, a cancelled ear writing nothing, the recording gone,
nothing reaching a network; Talk to Takumi asking the Core; the voice reading
the words from stdin and printing levels; replies off saying nothing; turning
replies on asking first with the size and installing with the password asked
in the Core; the bind and the migration.

In a VM (`test/vm`, aarch64), the real stack was used end to end: QEMU held
`Alt+Space` for four seconds while a PipeWire null sink, remapped as the
default microphone, played a sentence spoken by RHVoice; pw-record recorded
it, whisper-cli (built from source: Arch Linux ARM does not package
whisper-cpp) wrote down "Turn on the night light.", Intent ran
`takumi switch nightlight` and the night light came on, and the answer was
said aloud. Intent's model was a stand-in on the VM's loopback, since no key
was at hand; a real Claude or OpenAI account is checked by hand, as are a real
microphone, real speakers and the feel of holding the key on real hardware.

The code: `lib/voice.sh`, `commands/voice/listen`, `talk`, `say`, `replies`,
`shell/Look/Hold.js`, `shell/Sources/Companion.qml`, `shell/Core/Voice.qml`,
`shell/Parts/Face.qml`, `shell/Parts/Shimmer.qml`.

With reduced motion or software drawing, the listening bars use fixed proportions and follow the actual microphone level. The light along the Core stays still while Intent works.
