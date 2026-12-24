# The look

A theme ([phase-themes.md](phase-themes.md)) is where the look starts. This
page is the rest of it: a theme made from your own picture, your fonts, the
apps that wear the theme beyond GTK and the terminal, and About this
computer.

## A theme from a picture

"Make a theme from a picture…" opens a file chooser in Pictures. Choose a
photo and, a moment later, the Core opens on the new theme's row and shows
it on the shell with the photo as the sky. Enter uses it; Esc keeps yours.
"Make a theme from my background" does the same with the picture on the sky
now, and names the theme after the one it came with ("Ion sky"). When the
sky is painted rather than a picture, it says so and points to the first row.

The theme is yours: `~/.config/takumi/themes/<name>/`, named after the file
(`Beach at dusk.jpg` becomes "Beach at dusk", `beach-at-dusk`). Making it
again from the same file gives "Beach at dusk 2"; a name you give yourself
(`takumi theme from photo.jpg "Summer"`) makes that theme anew. One of
Takumi's own names always gets a number, so your theme never hides it. The
folder holds `theme.toml`, the photo as its sky, `skies/default.jpg` (a PNG
or WebP stays one; turned the way the camera held it, at most 4K, without its
camera details, which in a phone photo include where it was taken), and a
480 by 270 `sample.png` for its row.

Every theme Takumi ships now has a photograph as its sky. The themes after
other projects' colours (Nord, Catppuccin, Rosé Pine and the rest) take
theirs from Wikimedia Commons, under public domain, CC0 or CC BY only, and
credit it in `theme.toml` as `sky = "<title> by <author>, <licence> (<file
page>)"` beside the colours' `credit`. The painted sky remains for a theme
you make without a picture.

### How a picture becomes colours

ImageMagick reduces the picture to its eight main colours at 64 by 64 pixels
(`magick <picture> -resize 64x64 -colors 8 -format %c histogram:info:-`).
From those, Takumi's own rules in `lib/theme.sh`:

- **Light or dark** follows how light the picture is overall: a snowy field
  or a beach at noon gives a light theme, a city at night a dark one.
  `--light` and `--dark` choose for you.
- **The background** takes the hue of the picture's largest area on that
  side, calmed and pushed very dark or very light; the surface is one step
  from it.
- **The accent** is the picture's most vivid colour, preferring one away
  from the background's hue. A black and white photo gets a quiet steel blue.
- **The six named colours** (red, yellow, green, cyan, blue, magenta) keep
  their meaning, each pulled halfway towards a picture colour near it.
- **The phases**: dawn warms the accent from the picture's own reds and
  oranges (peach when it has none) and warms the background a little; dusk
  warms the accent further; night sinks the background, softens the text and
  quiets the accent, blues most.

Then every colour moves lighter or darker, never to another hue, until it
reads: text at 7:1 against the background and the surface, quiet text and
the accent at 3:1, the named colours at 4.5:1, in every phase. A theme is
written only when `takumi theme check` passes it, whose rules are the floor
under those targets: text at 4.5:1 or better, the accent and red at 3:1 or
better against the background and the surface. Themes made from a picture ask for
glass (below).

`takumi theme check` also holds the accent and red at least 15 degrees of
hue apart in every phase (unless the accent is nearly grey): a password
field being typed in wears the accent and a wrong one wears red, and the
two must never look alike. Every theme Takumi ships keeps it (`test/themes`):
Kiln's red is a crimson beside its clay, and a dusk or dawn accent that was
the theme's red is warmed toward its yellow instead. `takumi theme from` does
not apply this rule yet.

## Fonts

Type "fonts" and the Palette lists the interface font and the code font in
use, then every family on this computer that sets English text. Each row's
line is a sample ("Sphinx of black quartz, judge my vow", or `0O 1lI {} []`
for a monospaced family) that the Core draws in that family. Enter on a
family uses it: a proportional one for the interface, a monospaced one for
code and the terminal. Three letters of a family's name find it from
anywhere ("plex", "fira").

Text size is one setting with the display's "Text bigger" and "Text
smaller" rows ([display.md](display.md)); `takumi font size` is the same
setting by number.

| Where | Interface font | Code font | Size |
|---|---|---|---|
| The Core | `font_ui` in `~/.config/takumi/shell.toml` | `font_mono` | `font_size`, 13 as drawn |
| GTK apps | GNOME's `font-name` and `document-font-name` | `monospace-font-name` | 11 points, scaled by `text-scaling-factor` |
| foot | | `font=` in `look/foot-theme.ini` | 11 points at 13, in step |
| Qt apps | `general` in qt6ct's and qt5ct's settings | `fixed` | 11 points at 13, in step |
| Browsers, Electron apps | fontconfig's `sans-serif` and `system-ui` | fontconfig's `monospace` | their own |

Arabic beside any of these faces is drawn in Noto Sans Arabic
(`~/.config/fontconfig/conf.d/61-takumi-arabic.conf`, which a home starts with, and the same rule in
`look/fontconfig.conf` for a face you chose): without it fontconfig takes the first face with the letters, often
Noto Nastaliq Urdu, twice as tall as a row.

The fontconfig aliases are `look/fontconfig.conf`, linked as
`~/.config/fontconfig/conf.d/60-takumi-fonts.conf`. If that path already holds personal
rules, Takumi uses `60-takumi-fonts-generated.conf` when available and
leaves both files alone if both are taken. It keeps using the existing
link if you later move the personal rules. GTK apps change at once,
Qt apps within three seconds ("Qt and KDE apps", below); the others as they
next start. Takumi starts with Inter and JetBrains Mono.

### Getting more families

Rows for the families below that are not here yet read "Get IBM Plex", with
the package and its repository. Enter asks for your password in the Core and
pacman installs it. Every one comes from Arch's own `extra` repository and
fits any computer Takumi runs on (they are `any` packages):

| Family | Package | Choose it as |
|---|---|---|
| Inter | `inter-font` | Inter (installed with Takumi) |
| JetBrains Mono | `ttf-jetbrains-mono` | JetBrains Mono (installed with Takumi) |
| Noto | `noto-fonts` | Noto Sans (installed with Takumi) |
| IBM Plex | `ttf-ibm-plex` | IBM Plex Sans, IBM Plex Mono |
| Fira Sans, Fira Mono, Fira Code | `ttf-fira-sans`, `ttf-fira-mono`, `ttf-fira-code` | the same |
| Source Sans, Source Serif, Source Code Pro | `adobe-source-sans-fonts`, `adobe-source-serif-fonts`, `adobe-source-code-pro-fonts` | Source Sans 3, Source Serif 4, Source Code Pro |
| Cascadia Code | `ttf-cascadia-code` | Cascadia Code, Cascadia Mono |
| Hack | `ttf-hack` | Hack |
| Roboto, Roboto Mono | `ttf-roboto`, `ttf-roboto-mono` | the same |
| Ubuntu | `ttf-ubuntu-font-family` | Ubuntu, Ubuntu Mono |
| DejaVu | `ttf-dejavu` | DejaVu Sans |
| Open Sans | `ttf-opensans` | Open Sans |
| Iosevka | `ttc-iosevka` | Iosevka |
| Nerd Font builds of JetBrains Mono, IBM Plex Mono, Fira Code, Source Code Pro, Cascadia Code, Cascadia Mono and Hack | `ttf-jetbrains-mono-nerd`, `ttf-ibmplex-mono-nerd`, `ttf-firacode-nerd`, `ttf-sourcecodepro-nerd`, `ttf-cascadia-code-nerd`, `ttf-cascadia-mono-nerd`, `ttf-hack-nerd` | JetBrainsMono Nerd Font, BlexMono Nerd Font, FiraCode Nerd Font, SauceCodePro Nerd Font, CaskaydiaCove Nerd Font, CaskaydiaMono Nerd Font, Hack Nerd Font |
| Nerd Fonts' symbols alone | `ttf-nerd-fonts-symbols` | nothing: tools that draw the symbols find them |

## Apps in the theme

**Icons and folders.** Whenever the theme changes, Takumi builds a small icon
theme of its own, `~/.local/share/icons/Takumi`: its own apps' icons (below), Papirus
folders in Papirus's grey, as Files draws them (folders, their Documents,
Downloads and other faces, and the home folder), and the icons inside apps,
inheriting everything else from Papirus dark or light with the theme. GTK uses
`Takumi` (and `breeze_cursors` when installed, with a single `:close` window
button on headerbars) unless you chose another icon or cursor theme yourself.
Papirus's own files are never touched, so this needs no password;
`papirus-folders`, which changes them, is not in Arch's repositories.

**Glass.** With glass on, foot and GTK windows go a little see-through (0.86)
and niri blurs the sky behind every window, so a window shows the sky softly,
never the window behind it sharply. It is yours to choose: `takumi switch
glass` (the Palette's **Turn glass on**, "glass", "blur", "transparent")
writes `~/.config/takumi/glass`, and `takumi theme render` writes
`look/niri-glass.kdl`, a `background-effect { blur true }` window rule that
`defaults.kdl` includes (niri 26.04, its wiki, Window Effects). niri's xray,
on by default once blur is, blurs the sky once and reuses it, so it costs
little, and an opaque window simply hides it. Until you choose, a theme that
says `glass = true` in its `[meta]` turns it on (none does now). A theme
that asks for high contrast (Kuro, Shiro) is always solid. Each rendered palette records this
effective glass setting, including the four copies used by the login screen.

**Applying a theme.** Takumi checks that the current phase has a valid mode
and all eleven colours. It renders the templates in a private directory
before replacing changed files and publishes the palette last. Only after
a successful render does `takumi theme set` save the choice for next login.
The desktop wears the theme from that moment and the Core says so; telling the
open apps follows, and the two slow parts, drawing the icons in the theme's
colours and writing the login screen's copy, are done beside it.
Applying a manual render uses its palette name for icons, the login screen
and the theme-change hook. The greeter receives readable copies even when
your default permissions are private. Removing the phase file clears the
greeter’s copy on the next sync.

**The window you are in.** Its focus ring turns from the theme's accent
toward its blue, mixed in Oklch (`in="oklch shorter hue"`), so the colours
between stay as bright as the ends; every window has a hairline edge of the
foreground. A column shown as tabs has a strip of tabs in the accent, and a
window shared in a call has an amber edge ([sharing.md](sharing.md)). All of it
is in `default/app-colours/niri-theme.kdl`.

**The icons inside apps.** Home, back, search, trash, the star and about
a hundred others are Takumi's, under the names every GTK app asks for
(`default/app-icons/`, linked into the Takumi icon theme as
`symbolic/actions`). They are Hugeicons' free Stroke Rounded shapes (MIT, the
licence beside them), the same strokes as the shell's. An icon Takumi does not
have falls back to the stock one.

**Every app's parts.** The rendered `gtk.css` also skins the parts all apps
are built from, so Text Editor, Image Viewer, Document Viewer, Disk Usage
Analyzer, Celluloid and anything you add take the Core's shapes without a
skin of their own: tabs are capsules and the one you are on takes the accent's
tint; header buttons that say something, and the ones that confirm or destroy,
are capsules; the find bar holds a capsule to type in; a slider is a capsule
that fills with the accent; menu rows are pills; controls floating over a
picture or a film are one glass capsule; toasts and tooltips are capsules;
cards and lists of settings have a 14 px corner and a hairline. Image Viewer
paints the space around a picture itself, so that stays its own grey.

**Every control, every state.** The skin styles each control at rest, under
the pointer, pressed, switched on, unavailable and wrong, in light and dark:
buttons (the one that confirms is filled with the accent; the one that
destroys is a tint of red, never a filled button), buttons that stay down,
choices side by side as one capsule, tick boxes (off, a tick, a dash for
mixed), round ones for one choice of several, switches (the knob moves and the
track fills), fields (red with the reason when wrong), number fields, lists
to pick from, sliders, progress, and a month. What is on changes shape as
well as colour, so on and off never differ by colour alone, and a button that
carries a word is one shape wherever it sits.

`test/sheet/controls.ui` holds all of them on one page. See it as an app
built the way the bundled ones are, on the theme you are using:

```bash
python3 test/sheet/show.py
```

Change the theme (`takumi theme set washi`) to judge light and dark; a new
control or state goes on the sheet first, then in the skin.

**Open and save dialogs.** The rendered `gtk.css` ends with a skin for Nautilus, which draws
every app's open and save dialog for the desktop portal (Takumi's own Files is its own window), in the
Core's shapes and under Files' own class names: the path is a capsule, a file
in the grid is a tile with a 14 px corner, a row in the list is a pill 40 px
tall, a chosen one takes the accent's tint and a hairline of it, the column
names are small quiet labels, and the line that says what is selected floats
as a capsule. It changes how Files looks, not what it holds or where. niri draws the focus ring as a ring around each
window rather than a plate behind it, so the sky, not the ring's colour, is
what shows through. Themes made from a picture ask for it; set it to
`false` in the theme's `theme.toml` to keep yours solid.

**Browsers.** "Colour the browsers with the theme" (`takumi theme
browsers`) reaches Firefox through each profile: its `user.js` allows a
stylesheet (`toolkit.legacyUserProfileCustomizations.stylesheets`) and its
`chrome/userChrome.css` imports `chrome/takumi.css`, a link to the look's
`firefox-userChrome.css`. The tab strip, toolbars, address bar, menus and
sidebar take the theme's colours from Firefox's next start, and follow the
theme at every start after. Takumi adds one marked line to each file and
keeps yours; a profile made later is picked up at the next theme or phase
change.

Chromium, Chrome and Brave build their colours from one colour given as a
managed policy, `{"BrowserThemeColor": "<accent>"}` in
`/etc/chromium/policies/managed/takumi-theme.json` (and Chrome's and Brave's
own policy folders when they are installed). Only root may write there, so
the row asks for your password. Their dark mode follows the theme through
`--force-dark-mode` in `~/.config/chromium-flags.conf`. After you choose
another theme, its notice says when Chromium is still on the old colour;
choosing the row again brings the new one. `takumi theme browsers off`
takes away Takumi's lines, links and policy files and leaves yours.

**The prompt.** "Terminal prompt in the theme's colours" (`takumi theme
prompt`, which turns it on when it is off and off when it is on) installs
starship from Arch's `extra` repository when it is missing, links
`~/.config/starship.toml` to the look's `starship.toml` (the folder, the git
branch and its state, a long command's time, a `›` in the accent, red after
a failure), and adds one marked line that starts it to `~/.bashrc`, and to
zsh's and fish's start files when you use them. A `starship.toml` of your own
is kept as `starship.toml.before-takumi` and comes back when it is turned
off. The prompt follows every theme and phase.

**Qt and KDE apps.** VLC, qBittorrent, KeePassXC, OBS, KDE's apps and every
other app built on Qt widgets wear the theme and its phase as GTK apps do:
the window, fields and lists in the background, buttons and tooltips on the
surface, the text, a selection filled with the accent, links in the accent,
and what is unavailable in quiet text. niri starts apps with
`QT_QPA_PLATFORMTHEME=qt6ct`, so a Qt 6 app loads the platform theme of
[qt6ct](https://www.opencode.net/trialuser/qt6ct) and a Qt 5 app that of
[qt5ct](https://qt5ct.sourceforge.io/) (both from Arch's `extra`; neither
needs KDE). Each reads its settings,
`~/.config/qt6ct/qt6ct.conf` and `~/.config/qt5ct/qt5ct.conf`, which
`takumi theme apply` writes at every theme and phase change: the colour
scheme is the look's `qt6ct.conf` (one colour per
[QPalette role](https://doc.qt.io/qt-6/qpalette.html#ColorRole-enum), linked
as `colors/takumi.conf`), the icon theme is the one GTK uses (Takumi's,
unless you chose another), the fonts are yours at the size the Core's text is,
the style is Fusion and the file chooser is the portal's, the same one GTK
apps open. A running Qt app watches that folder and takes the new colours,
fonts and icons about three seconds after a change. Selected text on the
accent is `{{on_accent}}`, which reads at 4.5:1 in every theme and phase
([phase-themes.md](phase-themes.md)). Change a setting in the qt6ct app and
the file is yours: Takumi leaves it as you made it and the colours still
follow the theme. KDE apps also read colours a Qt palette does not hold
(quiet, positive, neutral and negative text, focus and hover) from
`~/.config/kdeglobals`; `takumi theme apply` puts the look's `kdeglobals`
groups ([KColorScheme](https://api.kde.org/frameworks/kcolorscheme/html/classKColorScheme.html))
and the icon theme there. It keeps unrelated groups and settings such as
the icon size in `[Icons]` and the title font in `[WM]`.

**Editors, terminals, IME and TUIs.** Alongside GTK, foot, btop, Neovim and
starship, `takumi theme render` renders matching theme files in
`~/.local/state/takumi/look/` for **GtkSourceView 5** (`gtksourceview.xml`,
linked automatically for GNOME Text Editor), **Ghostty** (`ghostty.conf`), **Kitty** (`kitty.conf`),
**Alacritty** (`alacritty.toml`), **Zed** (`zed-theme.json`, linked when Zed
is present), **Helix** (`helix.toml`, linked when Helix is present), **VS Code**
(`vscode-theme.json`), **fcitx5** (`fcitx5-theme.conf`, linked when fcitx5 is
present), **Lazygit** (`lazygit.yml`) and **Tmux** (`tmux.conf`).
`takumi theme apply` recolours open foot terminals in place (foot reads its
config only when it starts, so the colours are sent to each terminal as the
escape sequences it answers to). Open terminals also take a custom
`selection-foreground` from your foot template. The command reloads running Kitty, Ghostty, btop and
Tmux and sets GNOME's `accent-color`. For a change within the same light
or dark mode, Takumi switches `color-scheme` briefly only when the GTK
stylesheet differs from the last applied one. A missing generated app icon
triggers a rebuild even if the palette is unchanged. Takumi refreshes the
icon theme after a rebuild, then asks the shell to reload.

## Takumi's app icons

Two kinds of app share one grid. **Takumi's own apps** (Ask, Earlier, Capture
Studio, Move in, Phone, Computer Health, Focus, Sketch, Windows, Notes,
Grid, Workshop, Calendar, Clock, Calculator, People, Vault, Connections, Audio Deck, Pulse,
Drop, Radio and Files) wear icons
Takumi drew for them. **Every other app** (Firefox, Steam, Spotify,
VS Code, LibreOffice, anything from the Shelf, Flathub or the web) keeps its
maker's icon exactly as made: never redrawn, recoloured, masked or swapped for
a generic mark. What Takumi gives it is the plate it stands on.

**The plate** (`shell/Parts/AppIcon.qml`) is the one way the shell draws an
app's icon: in the Palette's grid and rows, on the capsule's marks and the
apps it offers when nothing is open, in a window's menu, in Today and in
Messages. It has the same box as Takumi's own tiles (a margin of 4 and a
corner of 15 on a 64 grid), the theme's surface fading into its background
with a faint wash of the accent and a hairline, and the same small lift toward
the bottom right. The maker's icon is set on it whole, its own canvas and
margins included, at two thirds of the box (a little more under 32 pixels),
in its own proportions. Makers draw their icons to keylines on their canvas,
so this gives every logo the same optical size without touching it. An app
with no icon gets the plate with a window drawn on it in ink (`window` in
`Look/Icons.js`, half the box), its name beside it or under it.

**Takumi's own icons** (`default/app-faces`) are drawn to the rules in
[design-language.md](design-language.md#app-icons): the emblem's tile in a
colour from the theme, one subject in the ground colour (as 匠 is drawn on
the emblem), a layer behind it and one spark of colour, one light from the top
left.

| Icon | What it shows, and its tile |
|---|---|
| Ask | a conversation: your words in front with a voice in them, the answer behind; on the accent, the emblem's own tile, and the only icon on it |
| Earlier | three receding frames with a rewind mark on the nearest one, in blue |
| Capture Studio | the area you chose, held by its four corners, and a lens over it with the dot that says it records; magenta, the dot red |
| Move in | an open moving box, flaps folded out, with what you bring going into it; yellow |
| Phone | your phone upright, a message on its screen, the link to this computer reaching out; green |
| Computer Health | a computer with a steady pulse across its screen; cyan |
| Focus | a lamp hung low and the pool of light it makes on the desk: the one place you are working; on slate, the theme's quiet colour, the light in the accent |
| Kata | three plain lines, each set further in, and the last in the spark: a plan's steps, and the one just done; cyan |
| Folio KJV | an open Bible on blue with a gold ribbon marking the page |
| Sketch | on a sheet of the theme's paper (its text colour), a loose line and the pen just lifted off it, its shadow further away than anything else's |
| Windows | an app's window in front, minimise, maximise and close on its title bar, another behind it: your Windows apps, here; one pane each, never anyone's logo; indigo (its own tile, between the theme blue and magenta) |
| Notes | one sheet with its corner turned down, its first line in the spark, as a note's first line is its title, and two lines of writing under it; blue |
| Grid | a ruled sheet, and the last of its cells in the spark, lifted off the corner on an edge of its own: the answer; green |
| Workshop | a project as a small world, its land on it, and one at work coming round it with the spark at its middle; indigo |
| Calendar | one leaf of a wall calendar, its band along the top held by two rings, six days under it and one of them in the spark: the day with something on it; red |
| Connections | two routes above a curved horizon connecting three points on slate |
| Audio Deck | three faders side by side, each a track and a handle at its own height, the highest handle in the spark; magenta |
| Pulse | two stacked readings on red with a bright point at the last sample |
| Drop | three corners of a code a camera reads, and a sheet with its corner turned down in the spark where the fourth would be; green |
| Files | a folder seen straight on, a sheet in the spark standing in it, the front leaf over its foot; blue |
| Radio | a curve of the earth low across the tile, a short mast on it with the station in the spark at its top, and two arcs of signal going out to each side; blue |
| Clock | a yellow dial with four quarter marks and two hands |
| Calculator | the instrument: a readout, four keys, and the equals key tall in the spark; cyan |
| People | two overlapping portraits on indigo, with a ring around the second face |
| Vault | a folded green shield with a padlock and a yellow clasp |

**Colours from the theme.** `lib/theme.sh` (`theme_face_colours`) turns the
theme's day palette into each icon's colours. A tile takes a role's hue and
saturation (the accent, yellow, green, cyan, blue, magenta, red, or the two
neutrals, paper and slate) and its lightness is moved until it stands from
the ground as far as the accent does, between 5:1 and 9:1, so every tile
weighs the same and the set reads as one family of glazes, not a rainbow. Its
lighter step is where the light falls, its deeper step away from it; the
object is the ground colour lifted a little toward the tile on its lit side.

Ask alone stands on the accent, as 匠 does. Where a theme's accent is one of
its own colours (ayu's yellow, washi's blue, ion's cyan), the tile of that
colour would pass for Ask's, so an icon asking for it stands on slate instead
and keeps its spark: in ayu Mirage, Clock is a slate dial with yellow hands.
"That close" is measured, two ways. Two tiles within 0.05 of each other in
OKLab, lightness counted at half (every tile is fitted to one lightness, so
hue and chroma are what tell two apart), are one colour. So are two vivid
tiles, both of chroma 0.09 or more, within 6 degrees of hue: a light and a
deep shade of one colour, as Kuro's lemon accent and its mustard yellow. Set
side by side, every pair of tiles in the shipped themes inside those figures
read as one colour and nearly every pair outside them as two; the nearest pairs
outside the hue gate are 9 degrees apart and read as two colours (Dayfox's
indigo), and no neutral reaches a chroma of 0.07 (`apart`, `clash` and
`<role>.wears` in `theme_face_colours`).

When slate is that close too (Iceberg's grey-blue accent), the icons that
clash do not all fall to one grey: they are spread over the theme's colours
that are free of the accent, the one furthest from it in hue first, so the
set keeps its colour. Red is left out, since it says recording and danger;
paper is the last resort. In Iceberg, whose blues, cyan, purples and slate
all pass for its accent, those icons stand on its orange and its green. After
the rule, no theme has more than 9 of its 22 icons on a neutral tile (Nord,
Yoru, Tokyo Night and Storm, Nightfox and Kanagawa). The SVGs keep the colour they ask for; only
the tile they are drawn on moves.
`test/themes` holds every icon to 3:1 or better in every theme and phase: the
tile on the ground, the object on its tile, the spark on the object; and no
icon but Ask on a tile that passes for the accent's by either measure.

**The files** are data, rendered like the app colours:

| File | What it is |
|---|---|
| `default/app-faces/<icon-name>.svg` | an icon's layers on the 64 grid, named as the app's `Icon=`. Its first line is its `<svg>` tag naming its tile's colour and its spark's: `data-tile="blue" data-spark="red"`. Shapes and gradients only: Qt draws these as SVG Tiny |
| `default/app-faces/tile.svg` | the tile every icon stands on; the icon goes where its `{{glyph}}` line is |
| `default/app-faces/apps.tsv` | every app Takumi ships or offers: its icon if Takumi makes it, else `plated`, `hidden` or `none`, and why |
| `~/.config/takumi/app-faces/` | yours: an icon (or the tile) here wins over Takumi's of the same name |

The colours an icon can use: `{{ink}}` (the ground), `{{ink-hi}}`, `{{ink-md}}`
and `{{ink-lo}}` (an object in ink on its lit side, between, and turned away),
`{{tile}}`, `{{tile-hi}}`, `{{tile-lo}}`, `{{tile-deep}}` (its shadow colour)
and `{{tile-mid}}` (halfway to the ink, for a layer behind), and `{{spark}}`,
`{{spark-hi}}` and `{{spark-lo}}` in the spark's colour. `theme_faces` wraps
each icon in the tile and fills in the colours with the same sed program as
every template in `default/app-colours`. A glyph of the older kind (strokes on
a 24 grid in `{{ink}}`) is still drawn, larger, on the accent. The Palette is
handed one of Takumi's icons as its file under `icons/Takumi` (`takumi
palette index apps`), which is how the shell knows to draw it whole
(`shell/Look/Icons.js`, `isOwnApp`); any other app's icon goes by its name.

## About this computer

"About this computer" opens a card in the Core: the model as its title, then
Takumi's version and the room in use, the processor, memory, graphics, the
disk, the kernel and how long the computer has been on.

At a terminal, `takumi about` draws a screen (`--screen` asks for it
anywhere). On the left is Takumi's emblem, 匠 cut into a rounded tile as the
shell draws it (`shell/Parts/Emblem.qml`), sixteen squares a side, each two
cells wide so they are square. It is worn quietly, as on the Lock: the tile
is a faint wash of the theme's accent and the glyph is the accent itself, so
the facts stay what the screen is for. On the right are the facts in three
parts, each under a quiet heading:

- **This computer**: model, processor, graphics, the screens in use and
  their refresh rate (niri), memory and how much is in use, the disk.
- **Takumi**: the version and room, the compositor (niri's version), the
  kernel, how many packages (pacman), the theme by its title with a dot in
  each of its six colours, and the computer's name.
- **Time**: when Takumi was put on (pacman's log begins then), how long it
  has been on, and the last full update (pacman's log).

Labels are in the theme's muted ink, values in its text colour, and a unit
is dimmer than its number. Colours come from the rendered palette
(`~/.local/state/takumi/look/palette.toml`), as true colour. A heading with
nothing under it is left out. A terminal narrower than 92 columns gets the
facts alone, and `NO_COLOR` draws the glyph in plain blocks. Every label,
unit and date is in your language, the values in line whatever its labels are
(a Japanese or Chinese character takes two cells). Sent on to another command,
`takumi about` prints one fact a line instead; `--json` keeps English names
for its facts, for scripts:

```
Takumi     0.1.0, room from 8 Nov 2026, 09:30
Computer   Framework Laptop 13 (AMD Ryzen 7040Series)
Processor  AMD Ryzen 7 7840U, 8 cores
Memory     32 GB
Disk       412 GB free of 1 TB
Graphics   AMD Phoenix1
Kernel     Linux 6.17.7-arch1-1
On for     3 h 12 min
```

The model is the firmware's (`/sys/class/dmi/id`, Lenovo's by its product
version, not its type code; placeholders such as "To Be Filled By O.E.M."
are left out), or the device tree's on ARM boards. The processor is
`/proc/cpuinfo`'s name without its trade marks and clock speed. Memory is
the size on the box: the kernel keeps some for itself, so the next common
size above what it reports. The disk is the one Takumi runs from, its size
as its maker counts it (1 TB, not 931 GiB). Graphics are lspci's product
names, or each card's driver without lspci. The room is the one the computer
started ([atomic-rooms.md](atomic-rooms.md)), at the time it was made.

**Its name.** `takumi about name` says what the computer is called, and
`takumi about name "Ada's laptop"` renames it, with your password. It has two
names, as systemd-hostnamed keeps them
([hostnamectl](https://www.freedesktop.org/software/systemd/man/latest/hostnamectl.html)):
the one you give, as you wrote it, which LocalSend, KDE Connect and
Bluetooth show; and the network's, made from it (`adas-laptop`: lower case,
letters, digits and dashes, accents dropped), which Move in, ssh and the
router see. A name that is already fit for the network is kept as the only
one.

## Commands

```
takumi theme from [picture] [name] [--dark|--light]   a theme from a picture; none: the sky's
takumi theme pick                                     choose the picture first
takumi theme check <name>                             each phase's contrast, against the rules
takumi theme browsers [on|off]                        Firefox and Chromium in the theme's colours
takumi theme prompt [on|off]                          the starship prompt in the theme's colours
takumi font set <ui|mono> <family>                    the interface or the code font
takumi font size <10-20|bigger|smaller>               the text size everywhere
takumi font get <family>                              a family from Arch's repositories; none: the list
takumi font list [ui|mono]                            the fonts in use and the families here
takumi about [--screen|--json|--card]                 About this computer
takumi about name [new name]                          its name; with one, rename it
takumi switch glass [on|off]                          glass windows, or solid
```

For scripts, each says how it ended in its exit status and its last line:

| Command | Exit status |
|---|---|
| `theme from`, `theme pick` | 0 made (pick: or nothing chosen) · 2 usage · 3 no picture, or none ImageMagick can read · 4 ImageMagick is missing (pick: no file chooser to open, without Quickshell or a display) · 1 anything else |
| `theme check` | 0 reads well · 1 a phase breaks a rule · 3 no such theme |
| `theme browsers` | 0 done · 1 no browser to colour · 2 usage · 3 no password: Chromium kept its colours |
| `theme prompt` | 0 done · 1 starship did not install · 2 usage |
| `font set` | 0 chosen · 2 usage · 3 not on this computer, with how to get it |
| `font size` | 0 set · 2 usage |
| `font get` | 0 here now, or already · 1 it did not install · 3 a family Takumi does not know, or several match |
| `about` | 0 · 2 usage |
| `switch glass` | 0 done · 2 usage |

## Not yet

- Glass reaches an open terminal or app when it starts again: foot and GTK
  read how see-through to be when they start (niri's blur behind them is at
  once).
- Running foot terminals keep their font until they start again; Firefox
  reads its stylesheet only at start.
- Qt Quick apps that draw their own controls, and KDE apps' own colours,
  take a new theme when they start again; the palette of Qt widgets changes
  at once.
- Chromium's colour is set when you choose the row, not at each theme change,
  because its policy needs your password.
- Takumi's app icons are drawn from the theme's day palette, as the folders
  are: they change with the theme, not with the phase. A theme cannot bring
  icons of its own (a theme folder holds its colours and pictures only); yours
  go in `~/.config/takumi/app-faces`.
- Another maker's icon is set on the plate at one size; one drawn edge to edge
  (some web apps' icons) stands on it as a tile of its own, not masked to it.
- Video backgrounds, several pictures per theme, and themes shared between
  computers.

## Testing

`test/themes` runs the render and apply commands with a temporary home
and stand-ins for desktop services and terminals. It checks rejection of an
incomplete theme, glass overrides, unchanged GTK colours, Qt and KDE settings,
a lost icon and login-screen files made under a restrictive umask.

`test/look` runs on any machine with fake ImageMagick, fontconfig,
pacman, sudo, GNOME settings, Quickshell and a fake /sys and /proc. It makes
themes from fixed colours (a beach, a night city, pure white, black, grey,
yellow and blue) and checks each phase against the contrast rules, then
checks the folder a theme is written to, its name and sky, the Core opened
on it, the chooser, fonts chosen and fetched as a conversation, the Palette's
font rows, the browsers coloured and given back, the prompt, the folder
icons for a dark and a light theme, Takumi's app icons (drawn on their tile
in the theme, none under another maker's names, one of yours winning, an
older stroke glyph still drawn, handed to the Palette as files), and About this computer for a Framework,
a Lenovo and a computer whose firmware says nothing. `test/templates` checks
that glass and your fonts reach foot, GTK and fontconfig, and that qt6ct's
and qt5ct's settings and kdeglobals are written and yours kept; `test/themes`
checks that every shipped theme's text reads at 4.5:1 or better in every
phase, that its accent and red stay 15 degrees of hue apart, that its Qt and KDE colours are well formed with selected text
and body text at 4.5:1, that every app in `install/packages/desktop.txt` and
`install/shelf.tsv` has a row in `default/app-faces/apps.tsv`, that only
Takumi's own apps have a drawn icon and no plated app's names lead to one,
that each icon is shapes and gradients on the 64 grid and nothing else, and
that every icon renders to well-formed SVG in every theme and phase, its tile,
object and spark at 3:1. `test/qml` checks that every place the shell draws an
app's icon uses `Parts/AppIcon.qml` and that it never paints over a logo.
