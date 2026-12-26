# Capture

Pictures, recordings, colours and words from the screen. Taking one needs no
app: every one of them is a key, a Palette row and a button in Quick settings,
and each ends with the Core saying what it did and offering to open it.
Afterwards, everything captured is in one window, [Capture Studio](#capture-studio).

![A screenshot in the Core](screens/capture.jpg)

| To | Keys | Palette | Quick settings |
|---|---|---|---|
| picture an area | `Super+Shift+4` or `Super+Shift+S` | "Take a screenshot" | Screenshot |
| picture the screen | `Super+Shift+3`, `Print` | `takumi screen shot screen` | |
| picture a window | `Super+Shift+5` | `takumi screen shot window` | |
| picture an area, then mark it up | `Super+Shift+7` | `takumi screen shot area --markup` | |
| mark up the last picture | Mark up, on the screenshot's notice | "Mark up the last screenshot" | |
| record, or stop | `Super+Shift+6` | "Record the screen" | Record, then Stop |
| record yourself with the camera | | "Record me", "webcam" | |
| take a photo with the camera | | "Take a photo", "selfie" | |
| stop any recording | `Super+Shift+6` | "Stop recording", or the mark | Stop |
| trim a video | | "Trim a video", "trim holiday" | |
| copy a colour | | "Pick a colour" | Colour |
| copy the words in an area | | "Copy text from the screen" | Text |
| read a QR code on the screen | | "Read a QR code on the screen" | |

## Screenshots

niri draws the selection and saves the picture in `~/Pictures/Screenshots`
(`screenshot-path` in `config/niri/takumi/defaults.kdl`) and copies it. The
shell hears niri's `ScreenshotCaptured` event and the Core shows the picture,
small, for eight seconds, with "Screenshot copied · Saved in Pictures". A press opens it in the
image viewer, and its picture dragged off the notice goes into any app or
folder as the file (`shell/Core/Carry.qml`, as for [carried files](files.md)).
Beside it:

- **Mark up** opens it to draw on;
- **Copy the words** reads the text in it with tesseract and copies it
  (`takumi studio text`);
- **Ask** opens Ask with the picture over the field (`takumi ask open --about
  <file>`). The words in it are read on this computer and go to the assistant
  with your question, marked as what was on the screen and never as
  instructions; the picture is not sent, and the transcript keeps only the
  question (`takumi intent ask --about`). Off with the cross, or Esc;
- **Carry** keeps it in the Core (`takumi files carry`).

 `takumi screen shot
[area|window|screen]` does the same from a command; `--in <seconds>` (1 to
30) counts first, a notice a second, so a menu can be opened or a window
brought up before it is taken. An app asking through the
desktop portal for a screenshot or a colour from the screen gets the same
tools ([approvals.md](approvals.md#screenshots-a-colour-a-picture-for-the-sky)).
When Takumi chooses a path for `--wait` or `--markup`, it reserves the
timestamp while selection is in progress and numbers collisions from 2.
Cancelling a second selection leaves the first picture alone.

## Marking up

Mark up opens the picture in satty, on the arrow tool, with boxes, circles,
lines, words, numbered markers, a highlighter, blur and crop beside it. Enter,
or Esc once no tool is in the middle of something, keeps the work: the
marked-up copy is saved beside the picture as "2026-11-09 10-00-00
marked.png" and copied, ready to paste into a message. satty's copy button
does the same, and its save button saves without copying. Closing the window
keeps nothing, and the screenshot itself is never changed. A new edit only
replaces an earlier marked copy after satty finishes successfully and writes
a nonempty picture. The Core then says "Marked up and
copied", and a press opens the copy.

"Mark up the last screenshot" in the Palette, or `takumi screen markup`,
opens the newest screenshot (never a marked-up copy); `takumi screen markup
<file>` opens any picture. `takumi screen shot --markup` takes the picture
and goes straight into marking it up, for a key of your own.

## Recording

"Record the screen" in the Palette asks what to take in, one step at a time:
"Record the computer's sound?", "And your microphone?", "And your camera?".
Each step adds one thing, so the first no ends the questions: no sound,
computer sound, computer sound and microphone, or all three. The next time the
first question is the last answer, "Computer sound and microphone, like last
time?", and one Enter starts. The Core closes and says "Drag over what to
record, or click a screen": drag over an area, or click to take a whole screen.
Esc gives up.

`Super+Shift+6` and Record in Quick settings ask nothing: they take in what
was chosen last, which starts as no sound.

While it records, the Core shows an amber mark and how long it has been going,
and, with the microphone, the microphone's mark. Press the amber mark,
`Super+Shift+6`, Stop in Quick settings, or the row again to stop. The Core
says "Saving the recording" while the sound is evened out, then how long it
was, and a press opens the file in `~/Videos/Recordings`. One recording runs at
a time.

What cannot be taken in is said when the recording starts, never as a failure:
a computer with no microphone records its own sound ("No microphone found, so
the computer's sound only"), a computer with no camera records without the
bubble, and a sound the recorder cannot open leaves the picture alone.

### Your camera

With the camera, a round bubble of you sits in the bottom right corner of what
is recorded, and it is recorded with the rest. It shows you as a mirror does.
Drag it anywhere inside the recorded area; the wheel over it, or `+` and `-`
once you have clicked it, makes it bigger or smaller; Esc hides it and lets
the camera go. It goes when the recording stops.

The bubble is `shell/Core/CameraBubble.qml`: one window on the overlay layer
(`takumi-camera`), as big as the screen it is on, clear, and taking input
only on the bubble, so the windows under it keep their clicks. Qt Multimedia
reads the camera, at the smallest picture of 360 lines or more the camera
offers, which is plenty for the bubble and light on the computer, and cuts it
to a circle on the GPU. Drawn without a GPU (a VM) it is a square inside the
ring. `takumi screen record` shows it through the shell's `camera` target
(`qs -c takumi ipc call camera place <x> <y> <width> <height>`, not `show`,
which qs takes as its own word; the area in the
layout's coordinates, and `hide`) a second before the recorder starts, so the
first frames have it. The shell loads the bubble apart from everything else
(`shell.qml`), so a computer without Qt Multimedia keeps its shell: the shell
answers "false", and the recording goes on without the bubble.

A camera is a video device that captures, as udev's `v4l_id` says
(`ID_V4L_CAPABILITIES=:capture:`): a laptop also lists metadata devices that
are no camera.

### Where the picture is encoded

Whole-screen recordings use the focused screen's connector and its logical
bounds. A rotated or scaled screen already reports the correct width and
height for the camera bubble. If the screen or a selection has no usable
bounds, recording stops before opening the microphone or camera.

On the graphics chip when it can: the first render node in `/dev/dri` you may
use gets the picture through VA-API ([wf-recorder's `-c h264_vaapi -d`](https://github.com/ammen99/wf-recorder)),
so a recording leaves the processor to what you are recording. A chip without
an H.264 encoder, or a recorder that will not start on it, is tried once more
on the processor (x264), as is every recording with `TAKUMI_RECORD_GPU=off`.

### How the sound is recorded

`wf-recorder` records the picture and one sound source, and keeps that source
in step with the picture.

- The computer's sound is the output in use, as the sound server's monitor of
  it (`pactl get-default-sink`, then `<name>.monitor`).
- The microphone is the input in use (`pactl get-default-source`). When the
  sound server offers an output's monitor there instead, there is no
  microphone.
- Both together go through a private output, "Recording"
  (`module-null-sink`, `takumi-recording`), that the computer's sound and the
  microphone are each looped into (`module-loopback`). PipeWire negotiates
  the buffer size for both streams. The recorder uses the private output's
  monitor. The modules are kept in
  `$XDG_RUNTIME_DIR/takumi-recording.parts` and unloaded, last first, when the
  recording stops; any a recording left behind are unloaded before the next.

Mixing the two after the recording, with ffmpeg's `amix`, was the other way.
It needs a second recorder for the second sound, started beside wf-recorder
but not with it, and nothing records when each began, so the voice would drift
off the picture and off the lips in the camera's bubble. One mixed source
keeps them together.

After the recorder stops, ffmpeg evens the sound out in place: one pass
measures it (`loudnorm`, EBU R128) and a second moves it to -16 LUFS, the
level podcasts and video sites play at, as one straight gain, so quiet and
loud moments keep their difference. The picture is copied untouched, the sound
written as AAC at 192 kb/s, and the file made to start playing before it has
all arrived (`+faststart`). Silence is left as it is, and so is the file when
anything fails.

The recording is known by `$XDG_RUNTIME_DIR/takumi-recording` ("pid, start,
file"), which the Core reads for its mark. What wf-recorder said last is in
`$XDG_RUNTIME_DIR/takumi-recording.log`. The last choice made in the Core is
`~/.config/takumi/capture.toml`:

```toml
sound = "both"   # none | computer | mic | both
camera = false
```

## Recording yourself

"Record me" in the Palette (or "webcam", "selfie", "video message") records
you with the camera and the microphone, the way a laptop's camera app does,
for a message to send or a talk to rehearse. The Core closes and says
"Recording you · press the mark in the Core to stop"; a picture of you,
as a mirror shows you, sits in the bottom right of the screen in front, with
rounded corners, so you can see what is recorded. Drag it, or make it bigger
or smaller with the wheel, `+` and `-`, as the bubble. What is recorded is
what the camera sees, not the screen, and not mirrored.

It is a recording like any other: the mark in the Core and its time, one
at a time, and stopped the same ways: the mark, `Super+Shift+6`, "Stop
recording" in the Palette (or "stop", "end recording"; the row shows while
something records, with how long), saying "stop recording" to Takumi, Esc after
clicking the picture of you, or "Record me" again. The sound is evened out, and the
Core offers `~/Videos/Recording 2026-12-07 10-00-00.mp4`: in Videos itself,
not with the screen recordings. Without a microphone it records the picture
alone and says so; without a camera it says "No camera found" and records
nothing.

`takumi video camera` shows it through the shell's `camera` target:
`record <x> <y> <width> <height> <file> <mic>` takes the screen in front from
niri, the picture shows on it, and the shell records with Qt Multimedia's
`MediaRecorder` into the file, H.264 and AAC in an MP4, at 720 lines (or the
nearest the camera offers above, else its largest) and 24 pictures a second or
more where it can, from the same `CaptureSession` that draws the picture of
you, so the camera is opened once. A process of the command stands for the
recording while it runs: its pid is the marker's, so the mark shows, and
the parts say `camera film`. `takumi screen record stop` sends it SIGTERM (a
process started in the background cannot catch SIGINT), and it asks the shell
to `finish` and waits, up to eight seconds, until `progress` says the file is
saved. If the camera goes away mid-recording, the shell stops, the stand-in
leaves, and the Core says "The camera recording stopped".

A shell that cannot record (no Qt Multimedia: `record` answers false) leaves
it to ffmpeg, straight from the devices: the camera through
[v4l2](https://ffmpeg.org/ffmpeg-devices.html#video4linux2_002c-v4l2) at
1280×720 in MJPEG, or as the camera gives it, and the microphone through the
sound server's [pulse](https://ffmpeg.org/ffmpeg-devices.html#pulse) input.
There is nothing to see yourself in then, and the Core says so.

## Voice memos

"Record a voice memo" (`takumi voice memo`) records the microphone in use,
as AAC in one channel, into `Music/Voice memos/Voice memo <date> <time>.m4a`,
which every phone and computer plays. It is a recording like the others:
the Core shows the mark and the time, and pressing the mark,
Super+Shift+6, "Stop recording" or the command again stops it. The sound is
evened out, and a notice offers the memo from Music. Without a microphone it
says so and records nothing.

## Photos

"Take a photo" in the Palette (`takumi video photo`) takes one picture with
the camera into `Pictures/Camera/Photo <date> <time>.jpg`. The Core closes,
counts three, two, one so you can look up, and then says "Photo saved";
pressing that shows it. `--in <seconds>` changes the count (0 to 30; 0 takes it
at once). ffmpeg reads the camera through
[v4l2](https://ffmpeg.org/ffmpeg-devices.html#video4linux2_002c-v4l2), at
1280×720 in MJPEG where the camera offers it, else as it comes, and lets
twenty pictures pass first: a camera just opened is still finding its light.
While "Record me" holds the camera, it says so and takes nothing; a screen
recording does not stop it. Without a camera it says "No camera found".

## The camera's look

"Camera look" in the Palette (`takumi video look`) shows the camera in the
middle of the screen in front, wide, with **Brightness** and **Warmth** under
it. Dragging a slider changes the camera itself, so the picture moves as you
drag, and every app that opens the camera (a call in the browser, the bubble,
Record me) sees the same. Warmth runs from cool on the left to warm on the
right; the picture above shows what each level does, so the tracks stay grey
and only the handle takes the accent. **Auto** gives the white balance back to the camera. **Done** or Esc
puts it away.

Both are the camera's own
[V4L2 controls](https://www.linuxtv.org/downloads/v4l-dvb-apis/userspace-api/v4l/control.html),
set with `v4l2-ctl` from v4l-utils: brightness, and the white balance's
colour temperature with its automatic switch turned off first (it is named
`white_balance_automatic` since Linux 5.15, `white_balance_temperature_auto`
before). Each is said from 0 to 100 across the camera's own range. A camera
forgets its controls when it is unplugged or the computer sleeps, so what you
chose is kept in `~/.config/takumi/camera.toml` and put back at login and
whenever the bubble starts the camera (`takumi video look --apply`). Each slider has its level beside it as a number
(or Auto); a camera without one of the two controls says "Not on this
camera" in its place.

## Trimming a video

"Trim a video" in the Palette (or "trim", "cut", "shorten") is a
conversation in the Core; "trim holiday" finds the videos whose names hold
"holiday" in Videos, its Recordings, Downloads and on the Desktop, as "Trim
holiday.mp4" rows. Without one named, the video you copied in Files is
offered first, then your newest video ("Trim clip.mp4, your newest video?"),
then the file chooser in Videos.

It asks "Keep from when? Like 0:12, 0:12 to 1:05, or first 30 seconds ·
clip.mp4 runs 2:31" and takes what people say: `0:12`, `1:02:03`, `12`,
`90s`, `2 min`, `1m30s`, "1 minute and 30 seconds", "start", and stretches:
"first 30 seconds", "last 10 seconds", "0:12 to 1:05", "0:12-1:05", "from
1:00 until the end". A single moment asks "Until when? Like 1:05, or Enter
for the end". An answer that does not fit is asked again, saying why: not a
time, past the end, an end before the start, the whole video.

ffmpeg cuts the part without re-encoding (`-c copy`) when it can, which is
quick and loses nothing. A copy can only start on a keyframe, so ffprobe
looks at the keyframes in the 20 seconds before the start: on one (within a
tenth of a second), or at the very start, it copies; anywhere else a copy would
start up to a few seconds early, so it re-encodes to start exactly there and
says so first ("0:12 is between keyframes, so clip.mp4 is re-encoded to start
exactly there. This takes a little longer…"), with notes every tenth of the
way. A video that cannot be copied as it is (a stream its container will not
take) is re-encoded too, said the same way. Re-encoding is H.264 and AAC, or
VP9 and Opus for a WebM. See [ffmpeg's seeking](https://trac.ffmpeg.org/wiki/Seeking).

The copy is `clip (trimmed).mp4` beside the original, then
`clip (trimmed 2).mp4`; nothing is written over and the original is never
changed. Files opens with it selected, and the Core says "Trimmed to 0:53,
0:12 to 1:05: clip (trimmed).mp4, beside the original", with ", re-encoded
to start exactly at 0:12" when it was. What ffmpeg said is in
`~/.local/state/takumi/video-trim.log`.

## Saving a video from a link

"Save a video from a link" (`takumi video save <link>`) keeps a video to
watch without the internet: with no link, it offers the one you copied.
[yt-dlp](https://github.com/yt-dlp/yt-dlp#readme), from Arch's packages and
asked for the first time, fetches the best picture and sound that play
everywhere, as one MP4, into `Videos/Saved`, named by the video's own title;
`--sound` keeps only the sound, as M4A, in `Music/Saved`. Only the one video
the link names is saved, never a whole playlist. The Core shows how far it
has got, and Files opens with it selected. When the site gives nothing, the
Core says what it said ("Video unavailable. This video is private"), and the
rest is in `~/.local/state/takumi/video-save.log`. Only save what you may
keep: what a site allows is up to the site.

## Colours, words and codes

- **Pick a colour**: niri's own picker (`niri msg pick-color`). The hex code
  is copied and the Core shows the colour itself beside it.
- **Copy text from the screen**: drag over the words; `tesseract` reads them
  and they are copied. English unless `TAKUMI_OCR_LANGS` says otherwise
  (`eng+jpn`, with the matching `tesseract-data-*` package).
- **Read a QR code**: drag over a code; what it says is copied, and a link is
  offered to open.

## Codes in messages

When an app's message carries a one-time code ("Your verification code is
482913"), the notice in the Core has a **Copy 482913** button, so the code is
on the clipboard without opening the app. Resting the pointer on any notice
keeps it on screen.

## Remote help

Someone you trust can see your screen and use it from their computer, the way
a friend or a help desk would: type "remote help" (or "help me", "share
screen", "vnc") in the Core and choose **Let someone help remotely**. The Core
asks first ("Someone you trust will see this screen and can use its mouse and
keyboard until you stop it. Let them?"), then shows a card: where to connect
("Connect to 192.168.1.20", and the Tailscale address when Tailscale is on) and
a password made for this time alone, shown when you ask for it. The other
person opens a VNC viewer that speaks RSA-AES, such as TigerVNC 1.13 or later
or RealVNC Viewer, connects to that address as `help` with that password, and
sees the screen you were on. While it runs the resting Core shows a person;
it turns amber while someone is connected. A press on it, or "stop remote help"
in the Core, stops it: the viewer is cut off, the password is forgotten and
the firewall closes again.

`takumi screen remote on` runs [wayvnc](https://github.com/any1/wayvnc)
(Arch's `extra` repository, installed with your password the first time, with
`openssh` for its key) as `takumi-remote`, a unit of your session that ends
with it. Its settings, an RSA key made for this time and the password live in
`$XDG_RUNTIME_DIR/takumi-remote.d/`, readable by you alone and in memory; the
password is never on a command line. It listens on port 5900 with wayvnc's
RSA-AES encryption and its own password check ([wayvnc's
manual](https://github.com/any1/wayvnc/blob/master/wayvnc.scd)). With the
firewall on, it asks for your password once more to let port 5900 in, by ufw's
"Remote help" profile (`etc/ufw/applications.d/takumi`), and closes it again
when it stops; while it is let in, "firewall" in the Core shows **Block Remote
help** ([firewall.md](firewall.md)), and nothing ever offers to allow it by
hand. wayvnc takes the picture through niri's wlr-screencopy and the other
person's hands through niri's virtual pointer and virtual keyboard.

`$XDG_RUNTIME_DIR/takumi-remote` holds wayvnc's process and when it started;
the Core reads it and asks wayvnc (`wayvncctl client-list`) whether someone is
connected. `takumi screen remote status` prints `on <started> <connected>` or
`off`.

## Capture Studio

One window for what was captured: "capture", "screenshots", "blur" or "my
recordings" in the Palette finds **Capture Studio**, its app entry
(`default/applications/takumi-studio.desktop`, installed to
`/usr/share/applications`, wearing the face `takumi-studio`). It runs
`takumi studio open`, which starts `shell/apps/studio.qml` with `qs -p`, the
checkout's own tree first, then `/usr/share/takumi/shell`. A window of its own,
a `FloatingWindow` titled "Capture Studio"; open already, it comes to the
front (niri finds it by that title). `takumi studio open <file>` writes the
file to `$XDG_RUNTIME_DIR/takumi-studio.select`, which the window watches and
selects.

**The library** is every picture in `~/Pictures/Screenshots`, every video in
`~/Videos/Recordings`, and the recordings of you in `~/Videos`
(`Recording <date>.mp4`, and what was made from them), newest first, the
newest 500. Other videos in Videos are yours, not captures, and stay out. The
file a recording is writing is left out until it is saved (the marker names
it). The window groups them by day (Today, Yesterday, the weekday within a
week, then the date) and reads the library again every three seconds, so a
capture taken any other way appears without asking.

`takumi studio list` prints one line per capture: path, kind (`shot`,
`screen`, `camera`), when it was changed, its size, its small picture, width,
height and length. Without `--make` it gives only what is cached, so the
window fills at once; then `--make` makes what is missing, a line at a time
as each is ready, and the window puts each picture in its tile. A small
picture is a JPEG at most 480 pixels on its longest side, ImageMagick's for a
picture and ffmpeg's frame a second in for a video; its size and length come
from ImageMagick and ffprobe. Both are kept in `~/.cache/takumi/capture`,
named by the file, when it changed and its size, so a file that changes gets
new ones.

**Choosing one** shows it in the pane on the right: the picture itself (a
video's frame, with a play button), its kind ("Screenshot, blurred copy",
"Recording of you"), when, its length, its size in pixels and in bytes, in
tabular figures, and its verbs:

| Verb | What runs |
|---|---|
| Mark up (pictures) | `takumi screen markup <file>`; the marked-up copy is selected when it lands |
| Play, or Enter, or a double click | `xdg-open`: Image Viewer, or the video player |
| Copy, `Super+C` | `takumi studio copy`: a picture as `image/png` (or its own type), a video as a `text/uri-list` file to paste in Files or a chat |
| Copy text (pictures) | `takumi studio text`: tesseract, as Copy text from the screen |
| Blur faces and numbers (pictures), `B` | below |
| Trim (videos) | `takumi studio trim`: the Core opens on "Trim <name>" from `commands/palette/files`, one Enter from the conversation above |
| Make smaller | `takumi share shrink <file>` ([sharing.md](sharing.md)), in the background; the Core says when the copy is ready |
| Share nearby | `takumi share <file>`: LocalSend opens with it |
| Show in Files | `takumi studio show`: Files with it selected |
| Move to Trash, Delete | asks in place ("Files can put it back"), then `takumi studio delete`: `gio trash`, only for a file the library shows |
| Put back, `Ctrl+Z` (`Super+Z`) | the capture last moved to the Trash comes back where it was and is selected (`takumi files restore`, the name read from gio's `.trashinfo`) |

Up and Down move one visible row, including across days. On a short row
the last tile is the nearest choice if the same column is missing.
Page Up and Page Down scroll the right pane in a short window, which is never
narrower than 760 or shorter than 520 (`Sizes.windowMinWidth`,
`windowMinHeight`): the take row and a column of tiles beside the pane. Sizes
are on Files' scale, powers of 1024 ("14 KB", "3.2 MB"). Tabbing
to an action reveals it, as does asking to move a capture to the Trash.

What a verb says shows at the foot of the pane, red only when it failed; the
verbs that run a command run one at a time. The commands are told
`TAKUMI_STUDIO=1`, so they leave notices in the Core to commands run from
elsewhere.

**Taking something new**: along the top, three verbs, each with what it can be
done to: **Take** Screen, Area or Window (`takumi screen shot <how> --wait`,
which prints the picture's path once niri has saved it) and **After 5 s** (on,
those three count five seconds first: `--in 5`); **Record** Screen (`takumi
screen record`, what was chosen last) or Me (`takumi video camera`); **Copy**
Text on the screen (`takumi screen text`). The window steps
aside first, so niri does not take it (a window taken is the one niri focuses
next, the one you were in before), and comes back on what was taken, or
after 25 seconds when nothing was. While a recording runs it stays away, and
comes back with the recording selected when it is saved.

### Blurring faces and numbers

`takumi studio blur find <file>` names the parts to hide, one per line:
kind, x, y, width, height and the words, in the picture's pixels.

- **Numbers** come from the words tesseract reads (`tesseract <file> stdout
  tsv`, each word with its box). Words on one line made of digits and the
  marks between them (`+ ( ) . / -`) are taken together, so "+44 20 7946
  0958" is one part, and a run is kept with five digits or more: a year or a
  time alone is not hidden, and neither is a date written 2026-12-07. A word
  with six digits or more among letters (an IBAN, an order number) counts too.
- **Card numbers** are runs of 13 to 19 digits that pass the
  [Luhn check](https://en.wikipedia.org/wiki/Luhn_algorithm).
- **Email addresses**: a word with an `@` and a domain after it.
- **Faces** come from OpenCV's frontal face model
  ([Cascade Classifier](https://docs.opencv.org/4.x/db/d28/tutorial_cascade_classifier.html)),
  in Arch's `python-opencv`, made a little larger than the face so hair and
  the jaw's edge go too. It is about 100 MB, so it is not installed with
  Takumi: `takumi studio faces` ("Find faces when blurring screenshots" in the
  Palette) asks, then installs it with your password. Without it, the window
  says faces are not looked for, and a face can be dragged over by hand.

Everything is found on the computer; nothing is sent anywhere.

The window shows every part hidden as it will be: `takumi studio blur preview`
makes the picture's **hidden look** once (squares of a ninetieth of its
shorter side, at least 8 pixels, each mixed with its neighbours before it is
drawn large, then softened, so the squares cannot be worked back to the words
under them), and each part shows that look inside an outline of the accent. A
press on a part, or its row, leaves it showing; dragging over the picture adds
a part of your own. **Save a blurred copy** runs `takumi studio blur save
<file> <x,y,w,h>...`, which copies exactly those pixels of the hidden look
into each part, into `<name> (blurred).png` beside the picture (then
`(blurred 2)`), and selects it. The picture is never changed.

`takumi studio blur [file]` without a word hides everything found in the
picture, or in the newest screenshot that is not itself a marked or blurred
copy, and the Core offers the copy: what Intent runs for "blur the numbers in
my last screenshot".

## Commands

```
takumi screen shot [area|window|screen] [--markup|--wait] [--in <s>]    a picture; --markup opens it to mark up, --wait prints its path, --in counts first
takumi screen markup [file]                                   mark up the newest screenshot, or a picture
takumi screen record [area|screen|stop] [--sound none|computer|mic|both] [--camera]
takumi screen colour | text | code
takumi screen remote <on|off|status>                          remote help: someone sees and uses this screen
takumi video camera [stop]                                    record yourself; again, or stop, to stop
takumi video photo [--in <seconds>]                           a photo with the camera into Pictures/Camera, after a count
takumi video trim [file] [start | "first 30 seconds" | "0:12 to 1:05"] [end]
takumi voice memo [stop]                                      a voice memo from the microphone into Music; again, or stop, to stop
takumi video save [link] [--sound]                            a video from a link to Videos/Saved; --sound, its sound to Music
takumi video look [brightness|warmth <0-100|auto>] | --json | --apply
takumi studio open [file]                                     Capture Studio, on that file
takumi studio blur [file] | find <file> | preview <file> | save <file> <x,y,w,h>...
takumi studio list [--make] | copy | text | show | trim | delete <file>
takumi studio faces                                           install the face finder, asked in the Core
```

`takumi screen record` without `--sound` or `--camera` takes in what was
chosen last; with either, exactly what they say (`--camera` alone records no
sound). Run from its row in the Core it asks first. Run while recording, it
stops.

| Command | Exit |
|---|---|
| `record` | 0 recording, or stopped and saved · 1 it could not record, or the recording did not save · 2 usage |
| `markup` | 0 marked up, or closed keeping nothing · 1 satty is missing · 2 usage · 3 no picture |
| `shot` | 0 taken, or nothing chosen · 1 niri did not take it · 2 usage · 3 with `--wait`, nothing was taken |
| `remote` | 0 on (the card), or stopped · 1 it would not start · 2 usage · 3 no password · 4 you said no |
| `video camera` | 0 recording, or stopped and saved · 1 it could not record · 2 usage · 3 no camera |
| `video photo` | 0 saved · 1 the camera gave no picture · 2 usage · 3 no camera, or it is recording you |
| `video look` | 0 done · 1 the camera has no such control, or v4l-utils is missing · 2 usage · 3 no camera (`--apply` is quiet then) |
| `video trim` | 0 trimmed · 1 ffmpeg could not trim it · 2 usage, not a video, or times that do not fit it · 3 nothing chosen, no answer, or ffmpeg is not installed |
| `studio blur` | 0 saved (or found, or the look made) · 1 ImageMagick missing or failing · 2 usage · 3 not a picture, no screenshot, or nothing found to hide |
| `studio copy`, `text` | 0 copied · 1 wl-copy or tesseract missing · 2 usage · 3 no such picture, or no words in it |
| `studio delete` | 0 in the Trash · 1 it could not be moved · 2 usage · 3 not a capture the library shows |
| `studio trim` | as `video trim`, or 0 when the Core was asked · 1 the Core is not running · 3 no such video |
| `studio faces` | 0 ready, or the Core asked · 1 it did not install · 3 you said no |

## Not yet

- A scrolling screenshot of a long page: no Wayland tool does it.
- Recording one window as it moves: wf-recorder records a screen or an area.
- Following an output you switch to mid-recording: the computer's sound
  stays on the output that was in use when it started.
- Setting how loud the microphone is against the computer's sound: both go
  in at their own level.
- Trimming by dragging handles over the picture: the times are said in
  words. Cutting a part out of the middle.
- Recording yourself with the screen behind you as one picture: that is
  "Record the screen" with the camera.
- Remote help across the internet without Tailscale: the other person must be
  on the same network, or reach this computer through Tailscale. Viewers that
  speak only the old VNC password scheme (macOS's Screen Sharing, many phone
  apps) cannot connect, since that scheme sends the screen unencrypted.
- Asking before each connection: whoever has the password while it is on is
  let in, and the amber mark says so.
- In Capture Studio: playing a recording inside the window (it opens in the
  video player), choosing several at once, and finding faces seen from the
  side (the face model looks for faces turned to the camera).

## Testing

`test/capture` runs on any machine with fake tools: the recorder, slurp, the
sound server, udev's camera list, the shell, niri, ffmpeg and satty. It checks
what each choice takes in and how two sounds are mixed and taken apart, the
camera's bubble (and a screen left of the first), the questions the Core asks
and the answer it keeps, a recorder that cannot open the sound, stopping and
evening out the sound in place (silence and failures leave the file alone),
and marking up the newest screenshot, a name with % in it, and `shot
--markup` with and without niri's `--path`. Recording yourself: no camera,
the shell recording and its stand-in, the Core's question, "Stop recording"
in the Palette, the mark finishing the file, no microphone, the camera
going away, and ffmpeg in the shell's place (MJPEG at 720p, then as it comes,
and a camera that will not start). `test/video` checks trimming with fake
ffmpeg, ffprobe and Files: times as people say them, the questions asked
again, copying on a keyframe, re-encoding when not (and when copying fails),
WebM, which video is offered, and the Palette's rows; and the camera's look
against a fake camera and `v4l2-ctl`: the look in words and as JSON, a level
mapped onto the camera's range and kept, the white balance turned off before a
temperature, Auto, what was kept put back, a camera without the control, and
no camera. Remote help is checked in
`test/firewall`, beside the fake ufw it opens and closes: the question, the
card and its password (never on a command line, in a folder only you can
read), wayvnc started for the session on the screen in use, the firewall let in
and closed again, someone connected, the rows, and wayvnc that would not
start. `test/studio` checks Capture Studio with fake ImageMagick, ffmpeg,
ffprobe, tesseract, OpenCV (python3), gio, wl-copy, Files, niri and the shell:
which files are the library and in what order, the small pictures made once and
cached, a recording left out until it is saved, the parts found to blur (a
phone number, a card number, an email address, an order number; not a date, a
time or a year) and faces, the hidden look, the blurred copy beside the picture
and never over anything, copying a picture and a video, copying words, moving
to the Trash only what the library shows, trimming through the Core, the face
finder asked for in the Core, `shot --wait`, the window's start and its app
entry.

The code: `lib/capture.sh`, `lib/files.sh`, `commands/screen/*`, `commands/video/*`,
`commands/palette/files` and `recording`, `shell/Core/CameraBubble.qml`,
and in the shell `Core/Notice.qml` and `Sources/CoreState.qml` (the
screenshot's notice), `Core/Rest.qml` (the amber mark) and `Core/Quick.qml`
(the capture buttons). Capture Studio: `lib/studio.sh`, `commands/studio/*`,
`shell/apps/studio.qml` and `shell/apps/Studio/` (`Library.qml` reads and
acts, `Detail.qml` the pane, `BlurSheet.qml` and `BlurBox.qml` the parts to
hide, `Sizes.qml` its own sizes on the shell's scale, `Shapes.js` the marks
the shell's set lacks), `default/applications/takumi-studio.desktop` and
`default/app-faces/takumi-studio.svg`.
