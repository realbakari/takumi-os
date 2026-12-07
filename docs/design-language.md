# Design language

What Takumi looks like, and why. [shell.md](shell.md) has the numbers.

## Content is the interface

A screenshot of Takumi is mostly your work: code, a page, a terminal. The
shell is one capsule at the bottom of the screen. Every pixel the shell takes
is a pixel your work does not get, so the shell earns each one.

## One theme recolours everything

A theme is not a wallpaper and an accent. It is the terminal, the editor's
syntax, the system monitor's graphs, the faces Takumi draws for every app it
ships or offers, the file manager's folders, GTK chrome and controls, Firefox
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
moments that matter: in the Core, in the field, on the lock screen, on the
login screen as the boot splash's tile rises onto it, and at the end of an
install. In the Core it is also a face: it breathes at rest, opens into a
wave that follows a voice when you talk to Takumi, and answers with small
moods ([voice.md](voice.md)). It never leaves the capsule.

## Hierarchy through type

Inter for the interface, JetBrains Mono for data and code. Hierarchy comes
from size and weight, not colour: one large number where a number matters
(the time on the lock screen), small labels in sentence case for kinds and
dates, dimmed values beside bright ones. Seven sizes at most (12, 14, 15, 18,
20, 28), nothing under 12, and gaps from one scale (2, 4, 6, 8, 12, 16, 20,
28). Numbers are tabular so nothing jitters.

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
  rest / `0.84` open on dark themes, automatically rising to `0.80` / `0.90` on
  light themes so light skies never cause contrast whiteout, tunable via
  `glass_tint = "adaptive" | "tinted" | "clear"` in `shell.toml`). Without a
  GPU it falls back cleanly to `0.94` / `0.985` so window edges never show
  through.
- **Dual-stroke solar rim & concentric geometry:** Each surface carries a dark
  outer ambient-occlusion contour paired with an inner glass hairline whose
  upper specular catch shifts smoothly with the Sky's phase azimuth (left at
  dawn, overhead at day, right at dusk), plus a faint lower refraction bounce.
  Nested controls scale concentrically (`coreOpenRadius 24` → `fieldRadius 14`,
  `tileRadius 14`, `rowRadius 12`, Strip windows `14` at `10` px gap). Sliders
  and switches stay quiet at rest and activate localized bevel refraction while
  hovered or dragged.
- **Restraint:** Fine sub-perceptual grain, an optical smoke gradient behind
  open surfaces, and no gradients on individual controls. Washes are faint
  (4 to 10% of the foreground or the accent) and lines are one pixel. The
  accent is spent in a few places only: the focused window's directional
  catch, the selected row's rail, a switch that is on, today in the month,
  the disc in the sky.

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

- Glow blobs, gradient app tiles, rainbow accents, glassmorphism stacks.
- Placeholder art. Shipped native themes carry bespoke visual identity; procedural skies are generated per theme from its palette and name.
- Icons from a patched font. Strokes, or the app's own icon.
- Anything on screen that is not either your work or the one object.
