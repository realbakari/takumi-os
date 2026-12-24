# Sound

Sound lives in the Core. Type "sound" (or "volume", "headphones",
"microphone", "media", "speakers"), or click the speaker in the resting
Core, and the Palette lists where sound goes, where it comes from, what is
playing and how it sounds.

The same sound as a window, with each app's fader and the output's level as
it sounds now, is the Audio Deck: [deck.md](deck.md).

## What you see

The rows read from the field upward:

1. The output in use: "Speakers · Sound goes here · 60%". Every other output
   says "Enter to send sound here": headphones, HDMI, a Bluetooth headset.
   A Bluetooth one also says how its sound travels: "AAC, good quality".
2. "Mute" or "Unmute", and "Volume 25%", "50%", "75%", "100%".
3. Each app playing now, with its own volume: "Firefox · 75%", and under it
   what it plays and what Enter does next ("Lo-fi beats · Enter for 50%").
   Enter steps an app down 100, 75, 50, 25, mute, and back to 100.
4. The microphone in use, the others ("Enter to use this microphone"), and
   "Mute the microphone" (or "Unmute the microphone" while it is muted).
5. Whoever is recording: "Zoom is using the microphone", at the top.
6. With two media apps open or more, which one the media keys control:
   "Media keys: Spotify · The media keys control it", and "Enter to control
   it with the media keys" on the others.
7. On a laptop, the speaker tuning: "Speakers tuned for this laptop · Enter
   to hear them as they are", or "Tune the speakers" when it is off.
8. "Sound: Balanced" and "Sound: Studio quality", the one in use saying so.

The rows update themselves every four seconds while they are open. Three
letters of a device or an app find it from anywhere ("hdm" finds HDMI), and
every word counts ("volume 75").

Devices get plain names: Speakers, Headphones, HDMI, Line out, Bluetooth:
and the headset's name, Built-in microphone, Headset microphone. The raw
name from the sound server shows only when nothing plainer fits.

A jack with nothing in it is not listed. When the sound card says a
microphone's or an output's jack is unplugged (its route's `available` is
`no`), that device is left out of the Palette and the Sound deck, unless it
is the one in use, so "Headset microphone" shows only while a headset is in.

The Sound panel opened from Quick settings reads the graph every two
seconds while open. Each app has a separate 60 ms volume timer. Readings
wait for a drag to finish and for the change to settle, so a new stream
cannot take over the slider mid-drag. An unchanged graph leaves the rows
alone.

The panel, Audio Deck and Palette send the serial they saw alongside each PipeWire ID. If the
graph now shows a different serial for that ID, the command refuses the
change with exit 3. Callers that only pass an ID keep the original
behaviour. On servers without object serials, the ID itself is the
fallback and reuse cannot be detected.

## Keys

None of these use Super, so they never meet Harmony's keys.

| Keys | Does |
|---|---|
| Volume up, Volume down | 5% at a time, and the Core shows the level |
| Alt with either | 1% at a time |
| Shift with either | all the way up, or silent |
| Mute | mute or unmute the sound |
| Shift+Mute | the next output; the Core names it: "Sound: AirPods Pro" |
| Microphone, or Alt+Mute | mute or unmute the microphone: "Microphone off" |
| Shift+Microphone | the next microphone |
| Alt+Microphone | the microphone rows: who is listening |
| Play | play or pause the app the media keys control |
| Next, Previous | the next or the previous track |
| Alt+Next, Alt+Previous | ten seconds on, or back |
| Shift+Play, Shift+Next | the media keys move to the next app: "Media keys: Spotify" |
| Shift+Previous | the media keys move to the previous app |
| Alt+Play | pause every app that is playing |

Each press of Mute addresses the current output, even immediately after
switching from speakers to headphones. If the output goes away during
the change, an incomplete reading cannot produce a false zero level.

Muting the sound leaves the microphone alone. When an app is hearing the
microphone right now (a recording stream running, not muted, the microphone
on; a recording of the desktop sound does not count), the Core says so under
"Muted": "Zoom still hears your microphone", or "Zoom and 1 more", so a call
never hears you without your knowing (`audio_hearing` in `lib/audio.sh`).
Alt+Mute turns the microphone off.

Any change of level also unmutes: turning the sound up means you want to
hear it. Speakers set louder on one side (a balance chosen in an
app's sound settings) keep that balance: the loudest side is the volume the
Core shows, and every side goes up or down with it. `wpctl` can only set all
sides to one level, so when they differ `takumi audio volume` sets each one
through pipewire-pulse (`pactl set-sink-volume`). At silence the balance is
kept in `$XDG_RUNTIME_DIR/takumi-balance` for that output, so turning it up
again brings the same balance back, as long as the output still has as many
channels (a headset switched from stereo to mono does not; it is then set
evenly). The file is written or removed only after `pactl` took the new
levels. Alt+Mute is there for keyboards without a microphone key. Where a
laptop links the microphone key's light to the sound chip, the light
follows.

## Switching

Enter on another output makes it the default and moves everything that is
playing to it at once, so the song you were listening to follows you to the
headphones. Recordings stay where they are. The Core says "HDMI 1 · Sound
goes here". Shift+Mute does the same with the next output, in a fixed order
(by the sound server's priority, then by name, breaking ties with the node name and ID), so pressing it again goes
round them all.

## Which app the media keys control

The media keys reach one app at a time. Shift+Play picks the next one, the
Core names it, and the choice is remembered. While that app is closed, the
keys reach another window of the same app (a new Firefox is still Firefox),
then whichever app is open.

## Bluetooth headsets

A paired headset or pair of headphones that is on and in range connects by
itself at login, and BlueZ takes a trusted one back whenever it comes into
range, or after the link drops. When it connects it becomes the output, as
on a phone; a USB headset's microphone becomes the input too. A screen's
HDMI sound never takes over that way: plugging in a monitor leaves the
sound where it was. WirePlumber asks compatible MPRIS players to pause when
headphones disappear. Other streams can resume on the speakers.

BlueZ can report a connection before its output appears. The shell starts
`takumi audio bluetooth` for the paired device and waits for its address in
PipeWire. Two counters in `$XDG_RUNTIME_DIR/takumi-output/requests` track the
latest connection request and which requests have been handled. A delayed headset cannot override a
later successful output choice or a newer connected headset. Changing the
microphone or selecting a missing output leaves pending connections alone.

A headset plays music in high quality (A2DP) and switches to headset mode,
where its microphone works but the sound is call quality, only while an app
records from it. When the call ends it goes back to music quality by itself.

`takumi audio codec` says how the sound travels, in words: "AirPods Pro ·
AAC · good quality". LDAC and aptX HD are "very high quality", aptX and LC3
"high quality", AAC and SBC XQ "good quality", SBC "standard quality", and
headset mode "call quality, while an app uses the microphone".

## Sound quality

"Sound: Balanced" is where every computer starts. "Sound: Studio quality"
plays each song at its own sample rate with a short delay, for hi-res music,
recording and instruments; Balanced mixes everything at one rate with a
longer buffer, which uses less battery and never crackles, for everything
else. The change is at once and stays.

Studio quality lets the sound card follow the music's rate (44.1, 48, 88.2,
96, 176.4 or 192 kHz) instead of converting it, and makes the buffer a
quarter as long (256 samples, about 5 ms). Balanced keeps 48 kHz and 1024
samples, PipeWire's own choice.

## Speaker tuning

Laptop speakers are small, and played flat they sound thin and distort when
turned up. A tuning is an EQ and a limiter that run in front of the built-in
speakers: a little less of the bass they cannot play, more body and clearer
voices, and never a level that distorts. The headphones on the same jack are
left alone: the tuning is on only while the speakers themselves play.

A computer whose model Takumi knows gets the tuning measured for it, on for
everyone, and the row reads "Speakers tuned for this laptop". Enter hears
the speakers as they are, and that choice is yours alone. On any other
laptop "Tune the speakers" tries a general tuning, `laptop-speakers`.

A tuning is data: `default/audio/tunings/<name>.conf` holds the `filter.graph`
of a PipeWire [filter-chain](https://docs.pipewire.org/page_module_filter_chain.html),
with three lines at its head: `# title:`, `# about:` and `# needs:` (the
package its plugins come from). Your own go in `~/.config/takumi/tunings/`
and win over Takumi's. The hardware data says which tuning a model needs by
running, as root, `takumi audio tuning default <name>`, which writes the
name to `/var/lib/takumi/audio/tuning`; `takumi audio tuning default none`
takes it away.

## Privacy marks

The Core shows separate marks for microphone, camera and screen capture, in
full ink and still, followed by words: the app capturing, what it takes and
for how long ("Studio · microphone · 4:12"). Ink, because the accent means
"chosen" and amber means something waits on you; a capture is neither. While
the Core is away over a full-screen window, a small pill with the same marks
and the app's name stays at its edge. `--privacy` ends with that app's name
(the capturing stream's `application.name`), when PipeWire knows it. The
[PipeWire media role](https://docs.pipewire.org/group__pw__keys.html) on a
linked, running source takes precedence over the receiving app's role. Video
with an unknown source means Takumi sees video but cannot identify it.
A screen share already shown by the desktop has just one screen mark.
Desktop audio and headset bridges do not count as microphone use.

Takumi also checks its own live recorder for direct camera or microphone
capture. The stop control names the camera, the screen or both. Other apps
opening a camera device directly can still bypass these indicators.

A left click on the speaker opens the sound rows; a right click mutes.

## Commands

```
takumi audio output <name|id|next> [serial]    send sound to an output; "hdmi" finds "HDMI 1"
takumi audio input <name|id|next> [serial]     use a microphone
takumi audio volume <0-100|up|down|mute|unmute> [--fine|--max|--min|--on]
                                               mute turns muting over (the mute key); mute --on only mutes
takumi audio mic [mute|unmute|toggle]          the microphone in use; alone, the other of the two
takumi audio app <stream id> <0-100|mute|unmute> [serial]  one app's own volume
takumi audio player [next|previous|<name>]     which app the media keys control; alone, the list
takumi audio media <play-pause|next|previous|forward|back|pause-all>
takumi audio test [left|right|both]            a short sound on the output in use: left, then right
takumi audio codec                             how a Bluetooth headset's sound travels
takumi audio quality [studio|balanced]         alone, the one in use
takumi audio tuning [on [<tuning>] [--for <output>] | off | list]
takumi audio tuning default <tuning|none>      the computer's own tuning (root)
takumi audio state [--marks|--privacy|--json]            resting Core, privacy marks or Sound panel graph
```

A command that changes something says what happened in its last line, and
the Core says it too.

| Exit | Means |
|---|---|
| 0 | done |
| 1 | the sound server is not running, or the change did not take |
| 2 | words the command does not know |
| 3 | no such device, app or tuning; no Bluetooth sound device; no media app open |
| 4 | `tuning on`: nothing to tune (no built-in speakers, or no such output) |
| 5 | `tuning on`: a package the tuning needs is not installed |
| 6 | `tuning default`: only an administrator can set it |

`--for <output>` tunes another output, a USB speaker or the VM's, on any
route. `takumi audio tuning run` is what `takumi-tuning.service` runs.

## How it works

Everything is read from one `pw-dump`, the whole PipeWire graph as JSON,
and turned into two tables by `lib/audio.sh`: devices and streams. A
device's plain name comes from its active route ("analog-output-speaker"
is Speakers). Volumes are shown as a person reads them: PipeWire keeps them
cubed, so the shown value is the cube root. Switching runs `wpctl
set-default` and pins every playing stream to the new output with
`pw-metadata`, so a stream an app pointed elsewhere moves too. The volume
and microphone keys ask `wpctl` alone, which answers faster than a whole
dump. The media keys go through `playerctl`; the app they control is in
`~/.local/state/takumi/player`.

**Each card's own volume.** PipeWire sets a sound card's own volume and
mute, and picks the path to the speakers or headphones, as it does by
default. Takumi once told it to keep every card's volume in software only
([`api.alsa.soft-mixer`](https://docs.pipewire.org/page_man_pipewire-props_7.html),
meant as a workaround for cards that report their volume wrongly); that left
each card where its driver started it, often muted, and nothing came out.
The install step now removes that rule, and `alsa-utils` keeps each card's
volume from one start to the next. When PipeWire finds no card at all it
plays into a stand-in, "Dummy Output": `takumi doctor` says so as no
output, and Radio says nothing can be heard.

**Bluetooth.** `default/wireplumber/wireplumber.conf.d/60-takumi-bluetooth.conf`
(installed in `/usr/share/wireplumber/wireplumber.conf.d/`) sets WirePlumber's
own [settings](https://pipewire.pages.freedesktop.org/wireplumber/daemon/configuration/settings.html):
`bluetooth.autoswitch-to-headset-profile` for headset mode only while an app
records, `bluetooth.use-persistent-storage`, `linking.pause-playback`, and
`bluez5.auto-connect = [ a2dp_sink hfp_hf hsp_hs ]` for every headset. A
headset coming back into range is BlueZ's own doing for a trusted device
(pairing trusts it, see [bluetooth.md](bluetooth.md)); its defaults power
the adapter at start and retry a dropped link seven times over about two
minutes, and BlueZ has no folder for extra settings, so Takumi leaves
`/etc/bluetooth/main.conf` alone. `default/pipewire/pipewire-pulse.conf.d/60-takumi-new-devices.conf`
(in `/usr/share/pipewire/pipewire-pulse.conf.d/`) loads PipeWire's
[module-switch-on-connect](https://docs.pipewire.org/page_pulse_module_switch_on_connect.html)
with HDMI left out. Changing the default alone can leave an existing stream
pinned to the speakers. On a paired device's connection, `Devices.qml` runs
`takumi audio bluetooth <address>` once, including during login. It gives the
output about ten seconds to appear, matching the Bluetooth address on the node,
its card or the node name. It sets that output as default and moves playback
streams just like a manual choice. It leaves recording and volume alone.
Disconnecting stops the wait. Once routed, a later manual choice holds
until the next connection. The codec is the node's `api.bluez5.codec`.

**Realtime.** PipeWire raises its audio threads to realtime priority through
RealtimeKit (`rtkit`), so sound does not crackle while the computer is busy.

**Quality.** `default/pipewire/studio.conf` and `balanced.conf` (in
`/usr/share/takumi/default/pipewire/`) are `pipewire.conf.d` files.
`takumi audio quality` copies the chosen one to
`~/.config/pipewire/pipewire.conf.d/60-takumi-quality.conf` for the next start,
and sets the same values now through PipeWire's `settings` metadata
(`default.clock.quantum` in the file is `clock.quantum` there), so nothing
restarts and nothing that plays stops.

**Tuning.** `takumi audio tuning run` writes a small PipeWire configuration
to `$XDG_RUNTIME_DIR/takumi-tuning.conf` and runs it as a PipeWire of its
own, as PipeWire's `filter-chain.conf` runs filters, so a tuning that fails
to load never touches the sound server. Its one filter is a WirePlumber
[smart filter](https://pipewire.pages.freedesktop.org/wireplumber/policies/smart_filters.html)
in front of the speakers' node: whatever plays to the speakers goes through
it, and it is never an output of its own. The speakers are the output whose
device has a speaker route, whichever route is in use. The command then
follows the graph (`pw-dump -m`) and turns the filter on while the speaker
route is in use and off for the headphones, through WirePlumber's `filters`
metadata. `takumi audio tuning on` starts `takumi-tuning.service`, or the
same command as a unit of its own for this session when the service is not
installed, and waits for the filter to join the graph. What you chose is in
`~/.config/takumi/sound.toml`; the computer's own tuning wins only until you
choose. The general tuning's limiter is `swh-plugins`' fast lookahead
limiter (LADSPA).

## Not yet

- Balance, and choosing a Bluetooth headset's profile by hand: the switch
  while an app records covers the everyday case.
- Tunings measured for particular models: only the general one ships, and
  the hardware data names the others as they come.
- The microphone key's light on laptops that do not link it to the sound
  chip's capture switch.

## Testing

`test/sound` runs on any machine with a fake PipeWire, a fake `playerctl`
and a fake systemd: plain names, the output in use first, apps with their
own volume, who is using the microphone, the privacy marks, that switching
moves what plays but not what records, every volume and microphone key,
the next output, the media keys' app, Bluetooth codecs in words, both
qualities set now and kept, and the speaker tuning from the Palette's row to
the configuration it runs and the route it follows. It also checks that
every bracket closes in the files PipeWire and WirePlumber read.

In the VM, `pw-cli` makes fake outputs and `pw-cat` a fake song and a fake
call ([vm.md](vm.md)). The VM's sound card is QEMU's HDA output, so the
tuning is tried there with `--for`. A real Bluetooth headset and real laptop
speakers are checked on hardware.
