# Sound

This page is about what you hear and what the computer hears: where sound
goes, the volume for everything or for one app, the microphone and the mark
that shows while it is in use, Bluetooth headphones, and how good the sound
is.

| | Mac | Windows | Takumi |
|---|---|---|---|
| The volume | Sound in Control Center | Quick Settings (`Win+A`) | `Super+I`, or the volume keys |
| Choose speakers or headphones | Sound in Control Center | the arrow by the volume | the arrow by Volume in Quick settings, or type `sound` |
| One app quieter | not built in | Volume mixer | App volumes, under that arrow |

## Change the volume

The volume keys step the sound by 5%. With `Alt` they step by 1%, and with
`Shift` they go all the way up or to silent. The mute key mutes and unmutes.
Turning the sound up also unmutes it.

Without keys, press `Super+I` and drag the **Volume** level in Quick
settings; its icon mutes. The mouse wheel over the marks at the right of the
capsule turns the sound up or down too.

In the Palette, type `volume` for **Mute** and the rows "Volume 25%" to
"Volume 100%".

## Choose where sound goes

Press `Super+I`, then the arrow next to Volume. The **Sound** panel lists
each output under Output: Speakers, Headphones, HDMI, or a Bluetooth
headset by its name. Press one to send sound there.

Or type `sound` in the Palette. The output in use says "Sound goes here ·
60%"; the others say "Enter to send sound here". Three letters of a name
find it: `hdm` finds HDMI.

Whatever is playing moves along at once, so the song follows you to the
headphones. `Shift` with the mute key goes to the next output, and the
capsule names it, such as "Sound: AirPods Pro".

Plugging in a monitor does not take the sound away from where it was.

## Give one app its own volume

In the **Sound** panel, App volumes shows a level for each app that is
playing. Drag it, or press its icon to mute that app alone.

In the Palette, each app playing has a row, such as "Firefox · 75%", with
what it plays under it. Enter steps it down: 100, 75, 50, 25, mute, and back
to 100.

## Media keys

Play pauses and plays, Next and Previous skip, and with `Alt` they jump ten
seconds. With two music or video apps open, `Shift` with Play moves the keys
to the next app, and the capsule names it. `Alt` with Play pauses every app
that is playing. In the Palette, "Media keys: Spotify" shows which app they
control.

## The microphone

The **Microphone** switch in Quick settings mutes it and says "On",
"In use" or "Muted". The microphone key on your keyboard does the same; on a
keyboard without one, `Alt` with the mute key does. `Shift` with the
microphone key goes to the next microphone.

To choose a microphone, use the list under Microphone in the **Sound**
panel, or type `microphone` and press Enter on "Enter to use this
microphone". The row **Mute the microphone** mutes it, and **Unmute the
microphone** brings it back.

## Who is listening

While any app records from the microphone, a microphone mark sits in the
capsule with the app's name and how long it has listened. Click it to see who: a row such as "Zoom is
using the microphone" comes first. While an app uses the camera, a camera
mark shows beside it.

The camera mark sees apps that ask for the camera the usual way, which most
browsers do. An app that opens the camera directly is not seen.

## Bluetooth headphones

Pair them once (see [Bluetooth and phones](bluetooth-and-phones.md)). After
that, they connect by themselves at login when they are on and nearby, and
when they connect, sound moves to them. If you choose another output while
the headphones connect, your choice wins. When the headphones disconnect,
Takumi asks compatible players to pause. Other apps may keep playing
through the speakers.

Headphones play music in high quality. While an app uses their microphone,
for a call, the sound drops to call quality; when the call ends it goes back
by itself. Type `bluetooth sound` and choose **Bluetooth sound quality** to
see how the sound travels, for example "AirPods Pro · AAC · good quality".

## Sound quality

Type `sound` and look at the bottom rows:

- **Sound: Balanced** is where every computer starts. It uses less battery
  and never crackles.
- **Sound: Studio quality** plays each song at its own sample rate with a
  short delay, for hi-res music, recording and instruments.

The change is at once and stays.

## Laptop speakers

Laptop speakers are small and can sound thin. A tuning shapes their sound
and stops it from distorting when turned up. Headphones on the same jack are
left alone.

If Takumi knows your laptop, the row reads "Speakers tuned for this laptop",
and Enter lets you hear them as they are. On other laptops, **Tune the
speakers** tries a general tuning. Only the general tuning ships so far.

## Not there yet

- A balance between left and right.
- A test sound.
- Choosing a Bluetooth headset's mode by hand.

## At a terminal

```
takumi audio volume 30
takumi audio output Headphones
takumi audio mic mute
takumi audio codec
takumi audio quality studio
takumi audio tuning on
```
