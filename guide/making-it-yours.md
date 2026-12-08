# Making it yours

This page is about how Takumi looks: its theme and colours, the way they
change through the day, the fonts and the size of the text. The last part is
for people who want to go further, with a few settings kept in files.

## Choose a theme

Type `theme` in the Palette (`Super+Space`), or press **Look** in Quick
settings (`Super+I`). The themes show as a gallery of small pictures, with
**All**, **Dark** and **Light** at the top to narrow it (`Tab` steps through
them). Move through the themes with the arrow keys or the pointer, and each
one shows itself on the whole desktop before you choose.

- Enter keeps the theme, and every app takes its colours.
- Esc puts yours back.

Apps such as VLC, KeePassXC, OBS and qBittorrent follow too, a few seconds
after the rest, with the theme's icons and your fonts.

![Themes shown before choosing](../docs/screens/themes.jpg)

Fifty-five themes come with Takumi, light and dark. A theme's name finds it
from anywhere: type `matcha` or `nord`.

| | Mac | Windows | Takumi |
|---|---|---|---|
| Change the look | Appearance, Wallpaper | Personalisation | `theme` in the Palette, or **Look** in Quick settings |
| Dark mode | Appearance | Personalisation | pick a dark theme (most are) |
| Warmer screen at night | Night Shift | Night light | **Night light** in Quick settings |

## The theme through the day

Every theme has four phases: dawn, day, dusk and night. Dawn and dusk are
warmer, and night is deeper and quieter, so a late-night screen is easier on
your eyes than a midday one. The desktop moves between them by itself, with a
slow fade.

The clock starts as dawn at 05:30, day at 08:00, dusk at 17:30 and night at
20:30.

To keep one phase, type `theme` and press one of the words at the top right
of the gallery: **Dawn**, **Day**, **Dusk** or **Night**. Resting the pointer
on one shows it first, and moving away puts yours back. **Auto** follows the
clock again; while it does, it is the lit word and says which phase the
clock is showing now ("Auto · Dusk"). From a terminal,
`takumi phase set night` and `takumi phase set auto` do the same.

## Make a theme from a picture

Type `picture` and choose **Make a theme from a picture…**. Pick a photo from
Pictures. A moment later the Palette opens on the new theme and shows it on
the desktop, with your photo as the background. Enter uses it; Esc keeps
yours.

**Make a theme from my background** does the same with the picture on your
desktop now.

The colours come from the photo. A bright photo gives a light theme and a
dark one a dark theme, and Takumi adjusts every colour until the text is easy
to read in every phase. The new theme is named after the file, and it is
yours: it stays in your home folder, and updates never change it.

## Fonts

Type `fonts`. The Palette lists the font for the interface and the font for
code and the terminal, then every font on this computer, each drawn in its own
letters. Enter on one uses it: a regular font for the interface, a monospaced
one for code. Three letters of a font's name find it: `plex`, `fira`.

Fonts you do not have yet show as rows such as "Get IBM Plex". Enter asks for
your password and installs it. Takumi starts with Inter and JetBrains Mono.

The Palette and most of the apps that come with Takumi change at once. The
terminal, browsers and some other apps change the next time they open.

## Text size

Type `text` and choose "Text bigger" or "Text smaller". This changes only the
text, in the Palette and in your apps. The sizes are 11, 13, 15, 17 and 20;
you start at 13.

To make everything bigger, windows included, type `bigger` and choose "Make
everything bigger". See [Screens](screens.md).

## Night light

**Night light** in Quick settings warms the screen for the evening. Type
`night light` for more: "Night light on", "Night light off", and a row that
turns it on by the same clock as the phases.

## Colour your browsers and terminal

- **Colour the browsers with the theme** gives Firefox, Chromium, Chrome and
  Brave the theme's colours. Firefox changes the next time it starts.
  Chromium needs your password, and after you change theme you choose the row
  again to bring it the new colour.
- **Terminal prompt in the theme's colours** gives the terminal a prompt in
  the theme's colours. Choose it again to turn it off.

## Glass windows

Type `glass` and press Enter on **Turn glass on**: the terminal and your apps
let the sky show through, softly blurred, as frosted glass does. New windows
take it at once; open ones the next time they start. **Turn glass off** makes
them solid again. High contrast always stays solid, for reading.

## The capsule at the top

The capsule rests at the bottom of the screen to begin with. Type `capsule`
and press Enter on **Capsule at the top** to have it rest at the top centre
instead: windows make room under it, and the Palette, Quick settings and
Today open downward from it, with the place you type nearest the capsule.
Choose it again to put the capsule back at the bottom.

## App icons

Every app keeps its own icon: Firefox looks like Firefox, Spotify like
Spotify, and an app you get from the Shelf or the web like itself. Takumi
sets each one on the same rounded plate, in your theme's colours, so a screen
of apps from many makers still looks like one set.

Takumi's own apps (Ask, Earlier, Capture Studio, Move in, Phone, Computer
Health, Focus, Sketch and Windows) wear icons drawn for Takumi, on tiles in
your theme's colours. Change the theme and they change with it.

## Going further

A few settings live in files in your home folder. You can open them in Text
Editor. Takumi never overwrites the ones named here.

### The capsule's glass

The capsule is see-through, more or less
depending on whether the theme is light or dark. To choose for yourself, add
one line to `~/.config/takumi/shell.toml`:

```toml
glass_tint = "clear"
```

`"clear"` lets more of the background through, `"tinted"` less, and
`"adaptive"` is where you start. The capsule follows as soon as you save.

### Your own keys and window gaps

The way windows are laid out and the keys that move them come from
`~/.config/niri/takumi/defaults.kdl`, which is Takumi's. Do not change that
one. Put your own settings in `~/.config/niri/takumi/overrides.kdl` instead:
it is read last, so what you write there wins, and it is empty to begin with.

For example, wider space between windows (Takumi starts with 10):

```
layout {
    gaps 16
}
```

A key of your own goes in a `binds` block in the same file. The keys Takumi
uses are on the Keys sheet (`Super+K`) and in [Keys](keys.md); repeat one in
`overrides.kdl` to make it yours.

If something goes wrong, **Reset settings to Takumi defaults** in the
Palette (`takumi settings reset`) puts Takumi's own settings back and keeps
what you chose, `overrides.kdl` included.

### Your own themes

The themes you make live in `~/.config/takumi/themes`, one folder each. A
theme is only colours and pictures, never a program.

### An app icon of your own

To draw an icon for one of Takumi's apps yourself, put a file in
`~/.config/takumi/app-faces` named after the icon the app asks for (Focus's
is `takumi-focus.svg`; the list is `/usr/share/takumi/app-faces/apps.tsv`).
Draw it on a 64 by 64 grid, name the colours of its tile and its one bright
detail from your theme, and write `{{ink}}` for the colour of its subject:

```
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" data-tile="green" data-spark="accent">
  <circle cx="32" cy="32" r="14" fill="{{ink}}"/>
  <circle cx="32" cy="32" r="5" fill="{{spark}}"/>
</svg>
```

Takumi sets it on its tile, in your theme's colours, the next time the
theme changes (or type `theme` and choose the one you have). The other colours
you can use are in the developers' notes (`docs/look.md`).
