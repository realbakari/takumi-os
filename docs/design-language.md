# Design language

What Takumi looks like, and why. [shell.md](shell.md) has the numbers.

## Content is the interface

A screenshot of Takumi is mostly your work: code, a page, a terminal. The
shell is one capsule at the bottom of the screen. Every pixel the shell takes
is a pixel your work does not get, so the shell earns each one.

## One theme recolours everything

A theme is not a wallpaper and an accent. It is the terminal, the editor's
syntax, the system monitor's graphs, the icons of Takumi's own apps and the
plate every other app's icon stands on, the file manager's folders, GTK chrome and controls, Firefox
tabs and address bar, the focus ring and the sky, all from one `theme.toml`,
all changing together. When something does not follow the theme, that is a
bug.

## The sky belongs to the theme

Takumi's seventeen native themes ship cohesive 16:9 artwork tailored to their
palettes (`themes/<name>/skies/default.jpg`). Themes without custom
images get a distinct procedural landscape painted from the theme's name, full
palette and the clock: a disc that rises, crosses and sets over theme-seeded
horizons, and a crescent among stars at night. Every theme is visually
distinct at rest and in the picker without requiring an external wallpaper daemon.

## One object

On top of your windows there is exactly one thing, the Core. It rests as
status, widens to tell you something, and grows into the Palette when you
ask, into Quick settings from its status marks and into Today from its clock. No menu bar, no dock, no popups, no notification stack. Everything the
shell says, it says from the same place, in the same shape.

## One mark

The emblem is 匠 (takumi, the artisan) in the surface colour on a tile of the
accent, one shape at every size (`shell/Parts/Emblem.qml`). It appears at the
moments that matter: in the Core, in its field, on the start and restart
screen, and at the end of an install. The Lock and the login screen are about
you, so your picture stands there instead. In the Core it is also a face: still at rest, it opens into a
wave that follows a voice when you talk to Takumi, and answers with small
moods ([voice.md](voice.md)). It never leaves the capsule.

## One line

The start screen, the restart screen, the login screen and the Lock are one
design: a line, one word on it, and nothing drawn as a box around either. In
quiet ink with a light running along it, the computer is working. In the
accent, it waits for your password. Red, the last one was wrong. It keeps its
length from one screen to the next, and grows with the screen it is on.

## App icons

Two rules, then a grid. Another maker's app keeps its maker's icon, untouched:
its brand is its own, and the rule from
[Fluent](https://fluent2.microsoft.design/iconography) holds: never change
the colour of a product's icon. Takumi gives it a plate, as Windows plates an
icon that brings no theme of its own
([app icon construction](https://learn.microsoft.com/en-us/windows/apps/design/iconography/app-icon-construction)),
so a grid of apps from many makers reads as one family
([look.md](look.md#takumis-app-icons)). Takumi's own apps get icons drawn for
them, and these are the rules they are drawn to. Each comes from Apple's
[App icons](https://developer.apple.com/design/human-interface-guidelines/app-icons)
or Microsoft's
[Windows app icons](https://learn.microsoft.com/en-us/windows/apps/design/iconography/app-icon-design),
and is made Takumi's here.

- **The emblem's tile.** 匠 is the ground colour on a tile of the accent;
  every icon of Takumi's is an object in the ground colour on a tile of a
  colour from the theme. Ask, which is Takumi speaking, has the accent itself,
  and nothing else does: an icon whose tile would pass for the accent's
  (the theme's accent is often its yellow or its blue) stands on slate, or,
  where slate would too, on the theme's colour furthest from the accent.
- **One grid.** 64 units, an 8 by 8 grid of 8. The tile runs from 4 to 60
  with a corner of 15, the same box as the plate. The subject sits in the
  middle: a round one about 30 across, a square one about 26, a tall one 24 by
  32, a wide one 34 by 24, so they weigh the same; nothing that matters
  falls outside the keyline circle that is 80% of the tile. Outer corners
  round by about 2.5, inner ones by 1.5, and no sharp points (Apple: avoid
  thin lines and sharp corners; Microsoft: 2 px outer, 1 px inner on 48).
- **One metaphor, literal.** What the app is for, in one or two familiar
  things, recognisable without its name; no letters (Microsoft: Metaphor;
  Apple: text only when essential). A stack of moments, a moving box, a
  phone, a pen lifting off paper.
- **A silhouette of its own.** Few shapes with few corners, no extremes of
  thick and thin, so each reads by its outline alone at 16 pixels, where one
  unit is a quarter of a pixel and nothing finer than 3 units survives
  (Microsoft: Silhouette, Detail; Fluent: simplify below 48).
- **Layers, back to front.** The tile, at most one layer behind the subject,
  the subject, and at most one spark of another colour on it (Apple: a
  background and one to three foreground layers, at most four groups).
  Filled, overlapping shapes with clear edges, and translucency where one
  layer shows through another (Apple: Design, Layer design). Flat layers seen
  straight on; only a thing whose volume is the point is drawn from above a
  corner, like the Windows box (Microsoft: Perspective).
- **One light, from the top left.** The tile turns from its lighter step
  there to its deeper one with a broad reflection across the
  upper left. A catch of light runs along
  its upper edge, a one-pixel edge holds it on a pale ground (Microsoft:
  Layering, a 1 px contour at every height). A subject casts a shadow only on
  the layers under it, down and right, in the tile's own shadow colour;
  shadows from light onto dark (Microsoft: Layering and shadow). No glows,
  bevels or blurs (Apple: Visual effects).
- **Colour from the theme, weighed the same.** A tile takes a role's hue and
  saturation from the theme and its lightness is moved until it stands from
  the ground as far as the accent does, so nine tiles read as one set of
  glazes and no hue shouts (Microsoft: a monochrome lane per icon, light,
  base and dark; yellow must darken toward brown on light themes and red is
  hard on dark ones, so only lightness moves, never hue). Red is a spark only
  where it means recording.
- **Readable everywhere.** Dark, medium and light values in each icon; the
  tile at 3:1 or better on the ground, the subject at 3:1 on its tile, the
  spark at 3:1 on the subject, in every theme and every phase (Microsoft:
  Colour contrast; Apple: Accessibility). Themes and phases are Takumi's
  appearances: the shapes never change, only the colours (Apple: Appearances).
- **Data, never code.** Shapes and gradients in SVG, nothing Qt's SVG Tiny
  renderer cannot draw; colours are tokens the theme fills in.

## Hierarchy through type

Inter for the interface, JetBrains Mono for data and code. Hierarchy comes
from size and weight, not colour: one large number where a number matters
(the time on the lock screen), small labels in sentence case for kinds and
dates, dimmed values beside bright ones. Seven sizes at most (12, 13, 14, 15,
18, 20, 28: 12 for labels that name, such as kinds, keys and
scales; 13 for the lines that are read, a row's second line and its hints), nothing under 12, and gaps from one scale (2, 4, 6, 8, 12, 16, 20,
28). Numbers are tabular so nothing jitters. Letter spacing follows the size
(`Style.tracking`, Inter's own curve): open at 12, tighter as text grows, so a
heading never wears a caption's spacing. From the one large size up, Inter's
display cut draws it.

## One material

Every surface the shell draws is the same optical material, respecting a strict
boundary between floating controls and work content:

- **Work windows stay solid and legible** (never smeared with stacked glass
  blur), lifted off the Sky with soft elevation shadows (`softness 30`) and a
  directional gradient focus catch instead of a harsh flat neon outline.
  Every window, focused or not, also carries a one-pixel hairline of the
  foreground, so it still has an edge on a dark sky where a shadow cannot show.
  Inside a GTK window there are three depths: the header is a band of the
  surface, 46 px tall like the Core; the sidebar sits halfway and ends in a
  hairline; the page is the background, the deepest.
- **The Core is adaptive optical glass** over niri's background blur (`0.72` at
  rest / `0.84` open on dark themes, automatically rising to `0.88` / `0.90` on
  light themes, whose ink is softer, so the words read at 4.5:1 even over a
  black sky, tunable via
  `glass_tint = "adaptive" | "tinted" | "clear"` in `shell.toml`). Without a
  GPU it falls back cleanly to `0.94` / `0.985` so window edges never show
  through.
- **The Core carries the time of day.** Its body is the surface with 10%
  (`Style.skyTint`) of the phase's light mixed in, the light the Sky draws
  its sun and moon in (`lights` in `Look/Sky.js`): amber at dawn, paper white
  at midday, orange at dusk, a cold blue at night. A theme's sky picture is
  the same all day, so over one the Core is what keeps the hour. `tone()` then brings the
  mix back to the surface's own luminance and, if faint text would read any
  worse on it, steps it away from the ink, so the hue moves and the contrast
  does not: every theme keeps text and its faint level at 4.5:1 in all four
  phases (`test/look` checks each). The body is no more transparent for it.
  It is taken once per palette applied (a theme, a phase, a look at either),
  never per frame; the mark kept while the Core is away and the word above it
  wear it too. Only glass takes the light: the high-contrast themes (kuro,
  shiro) and glass off keep the plain surface. It is never the accent, which
  stays for what is selected, and no rim or highlight follows the sun.
- **One mark per control, concentric corners:** every surface has one
  hairline edge (`Parts/Bevel.qml`), stronger on light themes. Inside the
  Core a control is coded once: at rest it is its fill alone
  (`Style.fillRest`, 0.08 of the ink, 0.12 on a light theme, where a fainter
  wash all but vanishes), with no outline, so Quick settings' discs, levels,
  header discs and capture capsules and the Core at rest's pills are shapes
  of fill. A hairline there means one thing: the surface itself, a control
  that is on or chosen (the accent's), a danger (red words and a red hairline,
  D10) or keyboard focus (the 2 px ring outset by 2, D11). Apps' raised
  controls keep their resting rim (`Pressable.rim`). No sheen, grain,
  specular catch or light that follows the pointer: a press scales and
  tints, and that says enough. Nested corners grow by their padding
  (`coreOpenRadius 24` → `fieldRadius 14`, `tileRadius 14`, `rowRadius 12`,
  Strip windows `14` at `10` px gap). A slider's thumb is a solid disc of ink.
- **One row language:** a deck's rows of one kind (Wi-Fi networks, paired
  devices, outputs, microphones) share one surface of fill at the tile's
  corner (`Core/DeckGroup.qml`), with a hairline between rows inset to where
  the words start, stepping aside beside a lit row. The current row is the
  Palette's: the accent's rail (`Core/RowRail.qml`, shared with
  `ResultRow.qml`) and the current row's wash (`fillCurrent`), never a lit
  box (`Core/DeckRow.qml`). The Display deck's choices of one kind (Extend or
  Mirror, scale, rate, side) share one capsule the same way, the chosen one
  the current wash with the accent's hairline.
- **One switch:** every on/off that is not a Quick settings disc is
  `Parts/Switch.qml`, `switchWidth` by `switchHeight` (40 by 22): a fill of
  the ink with an ink knob when off, the accent with its fitted ink
  (`accentInk`) when on, no outline, Space or Enter to flip, the focus ring.
  Inside a row that is the control (Phone's, a Focus kind's Do not disturb)
  it only shows the state, and the row takes the press, keys and name.
- **One check box:** every on/off among several (what a routine asks, what
  a report includes, what Move in brings, what Studio blurs) is
  `Parts/CheckBox.qml`, `checkBox` (18) square: a hairline when off that
  darkens under the pointer, a faint wash of the ink with the check in full
  ink when on. Grey, never the accent: many on at once must not become a
  column of colour. With its words it is `Parts/CheckRow.qml`, a Tab stop
  that Space and Enter toggle, saying why beside it when locked.
- **One choice row:** a list of a few, one of them chosen (Setup's language,
  keyboard, place and disk, Move in's pages), is `Parts/ChoiceRow.qml`: an
  optional icon in ink, the name, a quieter line under it (or after it while
  it fits), a word or size at the end in tabular figures, and the chosen one
  a faint wash of the accent with the accent's check, its room kept while
  unchosen. Nothing in it is cut short; the row grows instead.
- **One menu card:** anything that opens over an app from a button or the
  pointer (Files' menu, Sketch's paper, Use it and Recent) is
  `Parts/Popover.qml`: the surface, a hairline, the shadow of something
  lifted, `menuRadius` (14) holding `slotRadius` rows at `menuPad` (6). It
  grows from the corner nearest its trigger, and is there at once from the
  keys.
- **One sheet:** a short task that needs the whole window (the health
  report) is `Parts/Sheet.qml`: the window dims under the Core's scrim, and
  the card stands centred at `coreOpenRadius`, growing a little from the
  middle; a press on the dim or Escape closes it.
- **One set of window controls:** Takumi's own windows and a floating
  window's handle end with `Parts/WindowControls.qml`: minimise, fill the
  screen (back to its size once filled) and close, close last, marks in ink
  that are dim at rest and full under the pointer. None is coloured: none
  fails or waits on you.
- **Restraint:** no gradients on controls, and none behind open surfaces.
  Washes are faint (4 to 10% of the foreground or the accent) and lines are
  one pixel. The accent is spent only where it means something: the selected
  row's rail and the chosen item, a switch that is on, a primary action, now
  on the day rail, today in the month, the focused window. Folders, status
  icons, the sun and the day so far are ink.
- **Fitted ink:** text on an accent or red fill, and the dim and faint text
  levels, are fitted per theme and phase by `takumi theme render` so each
  reads at 4.5:1 (`on_accent`, `on_danger`, `text_dim`, `text_faint` in
  `palette.toml`), and so are red and amber when they are words (`text_danger`,
  `text_waiting`); the outline of a key that must be seen, as the Palette's
  Esc, is fitted the same way to 3:1 (`key_edge`). A theme that asks for high
  contrast is fitted to 7:1, with lines at 3:1. What cannot be used now is at
  one strength everywhere, the faint text's.

## Colour is a signal

Grey does the layout. The accent says "look here" or "selected". Amber, the
theme's yellow (`Theme.waiting`), says something waits on you: a low
battery, something to approve or answer. Red (`Theme.danger`) says something
failed or destroys work, and nothing else is red, so the real one is never
ignored. One thing speaks at a time: one pulse, one prominent action.

## Motion that explains

Things move only to show where they came from: the Palette grows out of the
capsule you were already looking at, results arrive from the field, the
capsule slides away when a window takes the whole strip. Windows rise a few
points into place as they come up from clear, and sink a little as they go
(niri custom shaders, [the-strip.md](the-strip.md)): the same small lift the
Palette's rows make. Exits are about 20% faster than entrances and decelerate
too; nothing eases in. Every press gives (0.975, 120 ms) as the pointer goes
down. Nothing moves for a keyboard action done many times an hour. With
`reduce_motion` all movement, scaling and pulsing stops, while fades and
colour changes stay, because they say what changed; `takumi switch motion
off` stills niri's too.

## What we avoid

- Glow blobs, rainbow accents, glassmorphism stacks.
- Redrawing, recolouring or replacing another maker's logo.
- Placeholder art. Shipped native themes carry bespoke visual identity; procedural skies are generated per theme from its palette and name.
- Icons from a patched font. Strokes, or the app's own icon.
- Anything on screen that is not either your work or the one object.
