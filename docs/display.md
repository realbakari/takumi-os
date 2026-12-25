# Displays

Screens, text size and the night light live in the Core. Type "display"
(or "screen", "bigger", "text", "resolution", "refresh", "night light",
"brightness") and the Palette lists what you can change.

## What you see

- "Make everything bigger (125%)" and "Make everything smaller (100%)": the
  whole screen, windows and the Core together. The steps are 100, 125, 150,
  175, 200, 250 and 300%; the top ones are for a laptop's sharp panel and for
  4K screens.
- "Smoother motion: 165 Hz", when the screen can draw faster than it does
  now, and "Back to its full resolution (2560 × 1600)" when it is not showing
  its own size. Type "resolution" or "refresh" for every size and rate it can
  show.
- "Turn the screen": a quarter turn, for a monitor stood on its side.
- With a second screen: "DELL U2720Q on the right", "on the left",
  "DELL U2720Q above" and "below": where it stands on your desk, so the
  pointer crosses at the right edge. Above and below line up the left edges.
- With a monitor plugged into a laptop: "Use only the external screen" turns
  the laptop's own screen off, for a laptop on a stand with its lid open;
  "Use the laptop screen again" turns it back on. Unplugging the monitor
  turns the laptop screen on by itself, with a notice, so you are never left
  with no screen. The choice is kept for that monitor: plug it in again, or
  log in with it, and the laptop screen goes off. Closing and opening the lid
  always gives it back, should the monitor show nothing.
- "Text bigger (15)" and "Text smaller (11)": just the text, in the Core and
  in your apps. The sizes are 11, 13, 15, 17 and 20; 13 is where you start.
- "Night light on", "Night light off", and "Night light from 17:30 to 05:30",
  which follows the same clock as the sky.
- "Brightness 25%" to "100%", on a computer with a built-in screen or an
  external monitor that takes brightness over DDC/CI (most do), and "A
  little brighter" and "A little dimmer", one point at a time. The
  brightness keys work on external monitors too. With Alt they request one
  point instead of five. If a step is too small for the screen to show,
  each press moves one available level. Dimming stops at the last lit
  level. To turn the light off, set brightness to zero.

With two screens each row says which screen it is about.

## A change that goes back by itself

A screen that comes out wrong can leave you unable to read the button that
puts it right. So every change to a screen's size, resolution, refresh rate,
turn or place, and turning the laptop screen off or on, shows at once, and the Core asks "Keep this? · Goes back in 10 s", counting down.
Enter keeps it. Esc, or doing nothing, puts the screen back the way it was.

Text size and the night light change at once with a notice, because you can
always read your way back.

## Commands

```
takumi display scale <bigger|smaller|percent> [screen]
takumi display mode <native|smoother|WxH|WxH@Hz> [screen]
takumi display rotate [screen]
takumi display arrange <right|left|above|below> [screen]
takumi display arrange at <x> <y> [screen]
takumi display builtin <off|on|status>
takumi display text <bigger|smaller|11|13|15|17|20>
takumi display nightlight <on|off|schedule>
takumi display brightness <0-100|up|down> [--fine]
takumi switch nightlight
takumi display fit [--check]
takumi display wake [screen]
```

`scale`, `mode`, `rotate`, `arrange` and `builtin` exit 0 when you keep the
change, 3 when it went back, and 1 when niri would not make it (or, for `mode`,
when the screen cannot show that size). `builtin off` exits 4 when no other
screen is on, and `builtin` 5 on a computer without a built-in screen;
`builtin status` prints `on`, `off` or `none`. `fit` exits 0 when it wrote a
wide screen's widths (with `--check`, when it would), 4 when there was nothing
to do, and 1 when niri did not answer.

Without a screen name, `takumi display scale bigger` and the other scale
commands use the screen in focus when the command starts. Moving focus
during confirmation leaves that choice alone. If the screen disappears or
the new scale did not take effect, the saved layout stays untouched.

## How it works

niri reports the screens (`niri msg --json outputs`) and changes them for
the moment (`niri msg output <name> scale|transform|position`). A change you
keep is written, for every screen that is on, to
`~/.config/niri/takumi/outputs.kdl`, which the niri config includes, so niri
starts the same way next time. Nothing else writes that file, and
`takumi settings reset` keeps it.

A monitor is kept under its make, model and serial (`output "Dell Inc. DELL
U2720Q 7XK2P93"`), which niri matches as well as a port
([niri: outputs](https://github.com/niri-wm/niri/wiki/Configuration:-Outputs)),
so its scale and place follow it to any port or dock, and the next monitor
on that port does not inherit them. The built-in screen, a monitor that does
not say what it is, and two monitors that say the same are kept under their
port. What was kept for a monitor that is not plugged in stays in the file,
word for word, until it is back. niri turns the built-in screen off by itself
when the lid closes, and wakes the screens when it opens ([power.md](power.md)).
A screen that can vary its refresh rate is marked `variable-refresh-rate
on-demand=true` in its block, so it varies only for a game
([gaming.md](gaming.md#a-refresh-rate-that-follows-the-game)).

The laptop screen off by hand is `niri msg output eDP-1 off` (the built-in
screen is the output named `eDP`, `LVDS` or `DSI`), refused unless another
screen is on, and never written to `outputs.kdl`: a computer started without
the monitor must not start with no screen. Kept off, a guard (`takumi display
builtin --guard`, its pid and the port in `$XDG_RUNTIME_DIR/builtin-off`)
looks every two seconds: when the last other screen is gone it turns the
laptop screen on and says so, and when a config reload turned it back on
(niri forgets `niri msg output` changes then) it turns it off again. Which
monitors were on when you kept it is in `~/.local/state/takumi/builtin-off`
(make, model and serial). As the shell starts and 1.5 s after the screens
change, `takumi display fit` runs `takumi display builtin --again`: with one of
those monitors lit it turns the laptop screen off and says how to get it back.
Opening the lid turns the laptop screen on until the next login
(`$XDG_RUNTIME_DIR/builtin-wanted`), also when the lid was shut as you logged
in. "Use the laptop screen again", kept, forgets the monitors.
"Use the laptop screen again" is not offered while the lid is closed.

Above and below place the second screen with its left edge on the first's
(`position x=<first x> y=<first y minus its height>`), as niri's logical
coordinates, after scale.

Fine brightness steps are `brightnessctl set 1%+` and `ddcutil setvcp 10 +
1`, against five for the plain keys.

A resolution or refresh rate is niri's `mode`, from the modes the screen
reports (`niri msg --json outputs`); it is written to `outputs.kdl` only when
it is not the screen's own, so a better mode a new cable brings is taken.

External monitors' brightness goes over DDC/CI with `ddcutil` (the `i2c-dev`
module, loaded by `etc/modules-load.d/takumi-ddc.conf`). It takes a moment
per monitor, so the monitors found are kept for ten minutes in
`$XDG_RUNTIME_DIR/ddc`, the Palette never waits for them, and a held
brightness key never piles changes up. With a built-in screen the monitors
follow it. Otherwise the notice shows the first monitor that answered.
Takumi reads the [current and maximum levels](https://www.ddcutil.com/command_getvcp/)
of each monitor before writing its nearest available level. A 50-level
monitor and a 255-level monitor set to 50% receive 25 and 128 respectively.
An invalid range leaves that screen alone.

Text size is the Core's `font_size` in `~/.config/takumi/shell.toml`, which
the shell watches, and the apps' `text-scaling-factor` in GNOME's settings,
which GTK and most apps follow. The night light is one `wlsunset`, known by
its pid file in `$XDG_RUNTIME_DIR`; "on" keeps it warm all day. Your choice
of text size and night light is kept in `~/.config/takumi/display.toml`, and
the night light comes back at login.

## The map in the Display deck

The Display deck (Quick settings, the arrow beside Brightness or Mirror) draws the
screens niri has on, in proportion, where niri places them, each named. The
map's frame is every screen with half the largest one's size around them, so
a screen can be dragged past any side; it is held while the deck is open, so
moving one screen does not shift the others on the map. Connecting or removing a
screen refreshes the open map. Selection stays with the same connector while
it exists. When the selected screen changes, pending brightness adjustments
for the old screen are discarded.

A screen follows the pointer exactly once it has moved a few pixels (a click
only chooses it). While it moves, an outline in the accent shows where it
will rest: against the nearest side of another screen, sharing at least a
quarter of the shorter edge so the pointer has somewhere to cross, and lined
up with that screen's top, bottom, left or right edge, or its middle, when
within that quarter. A place that would cover a third screen is not taken.
Let go and the screen settles onto the outline in one short move (none with
reduced motion), and the deck runs

```
takumi display arrange at <x> <y> <screen>
```

with the logical place it was let go at. The command does the snapping
itself (`display_place` in `lib/display.sh`), so the outline and the result
are the same rule: `shell/Look/Place.js` is the map's copy, and
`test/display` runs both on the same drops. The change then goes through
the same keep-or-go-back conversation as every other ("Keep this? · Goes
back in 10 s"). Let go where it already was, and nothing is asked. `at`
exits like the sides do, and 2 for a place that is not two numbers.

Above the map, with two screens or more, **Extend** and **Mirror** are
`takumi display mirror off` and `on`. While mirroring, the copies say "Shows
the built-in" and the map does not drag. Under the map, Left, Right, Above
and Below place the chosen screen (or the second, when the first is chosen)
beside the first, for the keyboard.

Under the map, the chosen screen says what it shows and how fast ("DELL
U2720Q · 3840×2160 · 60 Hz"), and has a brightness level of its own: the
backlight for the built-in screen, DDC/CI for a monitor that takes it. The
level shows only once the screen has said its brightness, so a monitor
without DDC/CI shows none. A monitor answers slowly, so a drag sends one
change at a time, always the latest. The deck reads and sets one screen by
itself with

```
takumi display brightness get <screen>
takumi display brightness <0-100> --screen <screen>
```

When the chosen screen offers more than one refresh rate at the size it
shows, **Refresh rate** lists them (up to five, fastest first, the one in use
lit) beside the scale; a press runs `takumi display mode <W>x<H>@<Hz>
<screen>` in the Core, which keeps it or goes back like every size change.

The monitors are matched to their connector (`DP-1`) by the `DRM connector`
line `ddcutil detect --brief` prints, kept beside the monitors found in
`$XDG_RUNTIME_DIR/ddc-names`. The brightness keys still move every screen
together.

## A monitor that stays blank

Type "blank" (or "no signal", "hdmi", "wake") and choose "A monitor stays
blank". A blank monitor is one of three things, and `takumi display wake` goes
through them:

| What is wrong | How it shows | What is done |
|---|---|---|
| It is not seen | niri does not list it, and the port reads `disconnected`. An HDMI monitor counts as plugged in when the kernel can read what it is; asleep, or on a loose cable, it cannot, and nothing looks again | every port is asked again: `takumi-monitors.service` (root, only that; `etc/polkit-1/rules.d/50-takumi-monitors.rules` lets the person at the computer start it without a password) has udev say "change" for the cards, and niri reads each port afresh |
| It is dark | niri lists it without a place on the desktop: the graphics card would not send its size, and niri tries no other | its own size, then 1920 × 1080, 1280 × 720, 1024 × 768 and 640 × 480, those it says it can show, at 60 Hz or the nearest under it |
| It is sent a picture and shows none | everything looks right from here; only you can tell | off and on again, then the same smaller sizes, asking "Do you see a picture on DELL U2720Q now?" each time on the screen you are at |

The size you see a picture at is kept, and "Back to its full resolution" takes
it up again. No to every size leaves the monitor as it was, and says what is
left to try: another cable, port or input. It exits 0 with a picture, 1 when no
size works, 3 when you saw none and 4 when no monitor is seen.

`takumi-monitor-watch.service` (`takumi display wake --watch`) does the first
part by itself. It follows udev's graphics events, and a monitor that comes up
dark is given the first size that works, with a notice: "DELL U2720Q shows
1920 × 1080, 60 Hz · Its own size did not work". When none works it says so,
once. A monitor that says no size at all, as some do while they are switched
off, is asked again after 3 seconds and then less and less often, up to once a
minute. One that was on and that you turned off, or that your own config keeps
off, is left alone. The watcher compares the port and the monitor's make,
model and serial in memory so a quick swap on the same port can still wake a
different monitor. It cannot see a monitor the kernel does not, nor that a
picture sent is not shown: those are for the command.

The debug report's "screens" part says which of the three it is: every port,
what niri makes of each monitor, and what niri said as it switched them on,
without serial numbers.

## Small and wide screens

niri's defaults (`defaults.kdl`: new windows half the screen wide, presets of a
third, a half and two thirds) suit most laptops. On a small one a half is 680
pixels, too narrow for a web page or for an app's list beside its page; on a
wide monitor it is a very wide window, and moving between apps means long
slides along the strip. A screen's own `layout` block, inside its `output`
block, changes that for it alone
([niri: Outputs](https://github.com/niri-wm/niri/wiki/Configuration:-Outputs)):

| Logical width | New windows | `Super+R` steps |
|---|---|---|
| under 1500 (1366 × 768, 1440 × 900) | two thirds, the next one looking in from the side | a half, two thirds, the whole screen |
| 1500 to 2399 (a laptop, a 4K screen at 200%) | a half | a third, a half, two thirds |
| 2400 and wider (27-inch 1440p, 4K at 150%) | a half | a quarter, a third, a half, two thirds |
| 3200 and wider (an ultrawide, 4K at 100%) | a third | a quarter, a third, a half, two thirds |

niri reads that block only from `outputs.kdl`, so `takumi display fit` keeps a
small or wide screen there, as it is now, under the key that follows the
monitor from port to port. The shell runs it when it starts and 1.5 s after the
screens change; a screen that already has its widths is left alone, so it
writes once per monitor. `display_layout` in `lib/display.sh` holds the
thresholds, and every later keep (`scale`, `arrange`, …) writes the widths again
for the width the screen has then.

## Testing

`test/display` runs on any machine with a fake niri that keeps the screens'
state: the keep-or-go-back conversation answered yes, no and with silence,
what is written for next time, text size, the night light, arranging above
and below, a screen dropped on the map (where it comes to rest, with the map's
`Place.js` held to the same answers under node), the laptop screen off and the guard that brings it back, fine
brightness steps, the screens that can vary their refresh rate marked
on-demand, and wide screens: an ultrawide and a 1440p monitor given their
widths under their own keys, the laptop left alone, and nothing written twice. `test/blank` has a niri whose monitor lights up only at some sizes, for a monitor
that stays blank: every way through the conversation, and the watcher against
udev's events. In the VM, `TAKUMI_VM_SCREENS=2` gives a second connector to plug
and unplug ([vm.md](vm.md)); `mode custom=true "9000x9000@60"` in its output
block makes niri fail on it for real. In the VM,
niri runs nested with one output, `winit`, whose scale can change; see
[vm.md](vm.md).

## Mirroring

For a talk, a class or a film on the television, the other screen can show
exactly what the built-in screen shows. With two screens on, the Palette has
"Show this screen on the projector" (type "projector", "mirror" or
"present"); Enter starts it, and the Core says "Mirroring the built-in screen ·
it shows on DELL U2720Q too". The same row then reads "Stop showing this
screen on the projector". Unplugging the projector ends it by itself, with a
notice.

```
takumi display mirror <on|off|toggle|status>
```

`status` prints `on <source> <targets…>` or `off`. Without a built-in screen
(a desktop with two monitors), the first screen is the one shown.

niri gives every screen its own space and does not mirror one onto another, so
[wl-mirror](https://github.com/Ferdi265/wl-mirror) draws a live copy of the
built-in screen, full screen on each other screen (`wl-mirror
--fullscreen-output DP-1 eDP-1`), with the pointer. A window rule in
`config/niri/takumi/defaults.kdl` keeps the copy square and from taking the
keyboard, so the keys stay with the slides you present. One background job
holds the copies; its marker, `$XDG_RUNTIME_DIR/mirror`, holds its pid and the
screens. Every two seconds it checks that the copies and the screens are still
there: a screen unplugged or a copy closed ends mirroring, so a copy never
lands on the screen it copies. The other screen keeps its own resolution; the
copy is scaled to fit it.

`test/display` checks mirroring against the fake niri and a fake wl-mirror: the
row with two screens and none with one, the command line, the status, off
closing the copies, and a screen unplugged ending it. In the VM, QEMU's
virtio GPU with `max_outputs=2` gives niri a second screen.
