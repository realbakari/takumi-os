# Accessibility

This page is about the settings that make the computer easier to see, hear
and use: the screen reader, zoom, bigger text, high contrast, a bigger
pointer, sticky keys and fewer animations. Each one says below what it
changes.

## Find these settings

Press `Super+U`, the key Windows uses for the same settings, or type
`accessibility` in the Palette (`Super+Space`). Six rows appear: **Screen
reader**, **Pointer size**, **Sticky keys**, **High contrast**, **Zoom** and
**Animations**. Enter on a row turns it on when it is off, and off when it is
on. The rows do not yet show whether a setting is on.

| | Mac | Windows | Takumi |
|---|---|---|---|
| Accessibility settings | System Settings, Accessibility | `Win+U` | `Super+U` |
| Screen reader on or off | `Cmd+F5` | `Win+Ctrl+Enter` | `Super+Ctrl+Enter` or `Super+F5` |
| Zoom in, out | `Option+Cmd+=`, `-` | `Win+=`, `Win+-` | `Super+Alt+=`, `Super+Alt+-` |

## The screen reader

The screen reader speaks what is on the screen: the window you are in, the
Palette and every new notice. `Super+Ctrl+Enter` turns it on or off, and so
does `Super+F5`. Both work at the lock screen too.

Once on, it starts again at every login until you turn it off. When it stops,
it says "Screen reader off". The screen reader is Orca, and it speaks with
the voices of espeak-ng.

## Zoom

Zoom shows a strip along the top of the screen, a third of its height, with
the screen below it larger: two times to start. It follows the window you
are in.

| Keys | Does |
|---|---|
| `Super+Alt+=` | closer: 1.5, 2, 3, 4, 6 and 8 times; turns zoom on when it is off |
| `Super+Alt+-` | farther; off past 1.5 times |
| `Super+Alt+0` | off |
| `Super+Alt+` and an arrow | moves what the strip shows, a quarter at a time |

The strip takes no clicks. Windows move down under it, so you click them
where they are.

Zoom over the whole screen, following the pointer, is not there yet.

## Bigger text

Type `text` and choose "Text bigger" or "Text smaller". The text grows in the
Palette and in your apps; windows stay the same size. The sizes are 11, 13,
15, 17 and 20, and you start at 13.

To make everything bigger, windows included, type `bigger` and choose "Make
everything bigger". [Screens](screens.md) has more.

## High contrast

**High contrast** moves to the clearest theme: Kuro, white on black, after a
dark theme, or Shiro, black on white, after a light one. Every word stands out
at least seven to one from what is behind it, and the lines round things are
plain to see. Many apps take their
own high-contrast look as well. Turning it off brings back the theme you had.
Choosing another theme while it is on ends it.

## A bigger pointer

**Pointer size** makes the pointer twice as big, 48 pixels instead of 24,
everywhere. Most apps change at once; the few that draw their own pointer
change when they next open. Choose the row again for the normal size.

## Sticky keys

With **Sticky keys** on, you press keys one after another instead of holding
them together. Tap Shift, let go, then press A, and you get a capital A. Tap
Super, then C, and you copy. Tap a key such as Shift twice and it stays down
until you tap it again. Holding keys together still works.

Sticky keys work everywhere, the login and lock screens included. Turning
them on or off asks for your password.

Slow keys and bounce keys are not there yet.

## Fewer animations

**Animations** turns motion off: windows, desktops and the Palette appear and
move at once instead of sliding. Choose it again to bring motion back.

## From a terminal

Each row is also a command, for a script or a terminal:

```
takumi switch reader [on|off]
takumi switch zoom [on|off|closer|farther]
takumi switch contrast [on|off]
takumi switch pointer [bigger|normal]
takumi switch sticky [on|off]
takumi switch motion [on|off]
takumi display text <bigger|smaller|11|13|15|17|20>
```

Run without a word, each one turns its setting over.

## Related pages

- [Making it yours](making-it-yours.md): themes, fonts and night light.
- [Languages and typing](languages-and-typing.md): dictation, for speaking
  instead of typing.
- [Keys](keys.md): every key Takumi uses.
