# Screens

This page is about what you see: making everything bigger or smaller, text
size, a second screen, showing your screen on a projector, brightness and
the night light. Type `display` (or `screen`, `bigger`, `text` or
`brightness`) in the Palette (`Super+Space`) and it lists what you can
change.

| | Mac | Windows | Takumi |
|---|---|---|---|
| Make everything bigger | Displays, Larger Text | Display, Scale | **Make everything bigger** in the Palette |
| Only the text bigger | Text size | Text size | **Text bigger** in the Palette |
| Show the screen on a projector | Screen Mirroring | `Win+P` | **Show this screen on the projector** |
| Warmer screen at night | Night Shift | Night light | Night light in Quick settings (`Super+I`) |

## A change goes back by itself unless you keep it

A screen change can come out wrong and leave you unable to read the button
that puts it right. So when you change a screen's size, resolution, refresh
rate, turn or place, the change shows at once and the capsule asks "Keep
this? · Goes back in 10 s", counting down.

Press Enter to keep it. Press Esc, or do nothing, and the screen goes back
the way it was.

Text size and the night light change at once without asking, because you
can always read your way back.

## Make everything bigger or smaller

Type `bigger` and choose **Make everything bigger**, or type `smaller`. The
row says the next size in brackets, such as "Make everything bigger (125%)".
Windows, text and the capsule all grow together. The steps are 100, 125,
150, 175, 200, 250 and 300%. The higher ones are for sharp laptop screens
and 4K monitors.

## Make only the text bigger

Type `text` and choose **Text bigger** or **Text smaller**. This changes the
text in the capsule and in your apps, and leaves everything else as it is.
The sizes are 11, 13, 15, 17 and 20; you start at 13.

## Resolution and refresh rate

When the screen can draw faster than it does now, the Palette offers
"Smoother motion", such as "Smoother motion: 165 Hz". When it is not showing
its own size, it offers "Back to its full resolution". Type `resolution` or
`refresh` for every size and rate the screen can show.

## Turn a screen on its side

For a monitor stood upright, type `turn` and choose **Turn the screen**.
Each press turns it a quarter.

## Add a second screen

Plug it in. Takumi remembers each monitor by its make, model and serial
number, so its size and place follow it to any port or dock.

To tell Takumi where it stands on your desk, type `display` and choose the
row with its name and a side: "DELL U2720Q on the right", "on the left",
"above" or "below". The pointer then crosses at that edge.

With two screens, each row says which screen it is about, and Quick settings
gets a ninth switch, **Mirror**. Its arrow opens the **Displays** panel,
which draws your screens as they stand, each in proportion and named.

Drag a screen on that map to where it stands on your desk. An outline shows
where it will go: against the nearest side of another screen, lined up with
its edges or its middle when you are close. Let go, and the screen moves and
the capsule asks "Keep this?", as for every screen change. A screen can sit
anywhere along another's side, a little higher or lower, the way monitors on
a desk rarely line up exactly. From the keyboard, the **Left**, **Right**,
**Above** and **Below** buttons under the map place the chosen screen beside
the first.

**Extend** and **Mirror** above the map choose between each screen showing
its own windows and the other screens showing the laptop screen.

### The second screen stays blank

Type `blank` and choose **A monitor stays blank**. Takumi looks for it again,
turns it off and on, and tries smaller sizes, asking each time whether you see
a picture. When it says no monitor is seen, check that it is on, that it shows
the right input (HDMI 1, HDMI 2…) and that the cable sits firmly at both ends.

## Show your screen on a projector

For a talk, a class or a film on the television: with two screens on, type
`projector` (or `mirror`, or `present`) and choose **Show this screen on the
projector**, or press the **Mirror** switch in Quick settings. The other
screen shows exactly what the laptop screen shows, pointer included. Your
keys stay with your slides.

The same row then reads **Stop showing this screen on the projector**.
Unplugging the projector ends it by itself, with a notice.

## Use only the external screen

With a monitor plugged into a laptop, **Use only the external screen** turns
the laptop's own screen off, for a laptop on a stand with its lid open.
**Use the laptop screen again** turns it back on. If you unplug the monitor,
the laptop screen comes back on by itself, so you are never left with no
screen. Takumi remembers it for that monitor: plug it in again, or log in
with it, and the laptop screen goes off by itself. If the monitor ever shows
nothing, close the lid and open it: the laptop screen is back until you next
log in.

## Brightness

The brightness keys step by 5%, and with `Alt` by 1%. They work on most
external monitors too.

In Quick settings (`Super+I`), drag the **Brightness** level. It shows on
screens with a backlight, such as a laptop's; external monitors keep their
keys and the Palette rows. Type `brightness` for "Brightness 25%" to "100%",
**A little brighter** and **A little dimmer**.

## Night light

The night light makes the screen warmer, which is easier on the eyes in the
evening. Press **Night light** in Quick settings. Its words say "Dusk to
dawn" or "All day" while it is on.

Type `night light` for the choices you are not using now: **Night light
on** keeps it warm all day, **Night light off** turns it off, and a row such
as "Night light from 17:30 to 05:30" follows the same clock as the sky. Your
choice comes back at the next login.

## A drawing tablet

With two screens, a drawing tablet first covers both, so a stroke across it
crosses them. With the tablet plugged in, type `tablet` and choose **Draw on**
one screen, **Draw on the screen you are using** (it follows you), or **Draw
on every screen together**.

## At a terminal

```
takumi display scale bigger
takumi display text bigger
takumi display arrange left
takumi display arrange at 1536 -400 DP-1
takumi display mirror on
takumi display brightness 30
takumi display nightlight schedule
```
