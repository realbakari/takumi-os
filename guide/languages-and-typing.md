# Languages and typing

This page is about the language your apps speak, how dates and numbers are
written, the keyboards you type with, typing Chinese, Japanese or Korean,
speaking instead of typing, and emoji.

| | Mac | Windows | Takumi |
|---|---|---|---|
| Change the language | Language & Region | Time & language | `language` in the Palette |
| Add a keyboard | Keyboard, Input Sources | Language, Keyboards | `keyboard` in the Palette |
| Dictate | the Dictation key | `Win+H` | `Super+H` |
| Emoji | `Ctrl+Cmd+Space` | `Win+.` | `Super+.` |

## The language of your apps

Type `language` in the Palette (`Super+Space`). The first row shows the
language in use, such as "Language: English (US)". Below it are the formats
for dates and numbers, and the languages most people choose. Type a
language's name to find it, in English or in its own words: "german",
"deutsch", "日本語".

Enter on a language asks for your password once, then gets it ready. When
Firefox or LibreOffice is installed, their language packs come too, if the
computer is online. Your apps speak the new language from your next login;
the apps already open keep theirs until then.

The language belongs to the computer, so the login screen and every account
follow it.

Takumi speaks English, Spanish, French, German, Portuguese (Brazil),
Japanese, Chinese (Simplified) and Swahili. Choose one of those and the
Palette, Quick settings, the lock screen, the login screen and what Takumi
says in the Core follow it from your next login. Setup already speaks the
language you pick on its first page. For any other language your apps
follow, and Takumi's own words stay in English; the language row says so.
Some less common messages are still in English in every language.

## Dates, numbers and paper

The formats row, such as "Formats: United States", shows how dates, numbers
and the paper size are written. Enter on it and type a place to use its
formats while keeping your language, for example English menus with dates
written as in Germany. Type `formats germany` to find a country's directly.

## Your keyboards

Type `keyboard`. The first row lists your keyboards, for example "Keyboards:
English (US), German". Enter on it asks "Which keyboard?"; type a language
or a country, such as French, and choose one. Adding a keyboard asks for
your password.

Once you have two, a keyboard mark appears in the capsule at the bottom of
the screen. Press it to go to the next keyboard. "Switch to German" in the
Palette does the same. There is no key for switching keyboards yet.

You can have up to four keyboards. The first is the one you type your
password with when the computer starts and at the login screen. To remove
one, type `keyboard` and choose a row such as "Remove the German keyboard".
Removing the first one asks first, and says which keyboard your password
will be typed with from then on.

## Accents and other letters

Add the keyboard for the language you write, such as French or German. Its
keys type that language's letters and accents, the way they are printed on a
keyboard from that country. Dictation, below, also types accented letters
whole.

## Type Chinese, Japanese or Korean

These take an input method, which turns what you type into the language's
characters. Type `japanese`, `korean`, `chinese` or `pinyin` and choose a
row:

| Row | Switch it on and off |
|---|---|
| Type Japanese | `Ctrl+Space`, or 半角/全角 on a Japanese keyboard |
| Type Korean | `Ctrl+Space`, or 한/영 on a Korean keyboard |
| Type Chinese with Pinyin | `Ctrl+Space` |
| Type Chinese with Zhuyin (Bopomofo) | `Ctrl+Space` |
| Type Chinese with Cangjie | `Ctrl+Space` |

Enter installs it with your password and starts it. From then on,
`Ctrl+Space` switches between your keyboard and the input method, in every
app at once. With more than one, hold `Ctrl` and press Space again to go on to
the next. `Super+Space` still opens the Palette.

To stop, type `keyboard` and choose a row such as "Stop typing Japanese".
Some apps, such as Visual Studio Code and Slack, do not take an input method
yet.

## Speak instead of typing

Press `Super+H` and speak. The capsule says "Listening…" and shows how loud
you are. Press `Super+H` again: what you said is typed in the window you were
in, and the capsule says "Typed what you said". **Dictate** in the Palette
starts and stops it too.

Your voice never leaves the computer. The speech is written down on this
computer and the recording is deleted straight after.

The first time, the Palette opens on **Set up dictation**. Enter asks before
downloading the speech model, and says its size, up to 574 MB depending on the
computer's memory. It downloads once.

Good to know:

- When nothing was heard, nothing is typed and the capsule says "Nothing
  heard".
- A dictation left running stops by itself after five minutes, and what you
  said is typed.
- The words come when you stop, not while you speak.
- Spoken punctuation and commands, such as "new line", do not work yet.
- Dictation does not work on Arm computers yet.

## Emoji

Press `Super+.` (or `Super+;`, or `Super+Ctrl+Space`). A grid of emoji and
symbols opens. Type a name, such as "party" or "thanks", move with the arrow
keys and press Enter: the emoji is typed where you were, and copied.

![Emoji by name](../docs/screens/emoji.jpg)

Any other search of three letters or more also shows the three best emoji
at the bottom: "fire" finds the flame below Firefox.

## From a terminal

```
takumi language set de_DE           the language, from your next login
takumi keys layout add              add a keyboard; it asks which
takumi keys layout next             switch to the next keyboard
takumi keys input add japanese      type Japanese
takumi voice                        start dictation; again to stop
```
