# Finding things

This page is about the Palette and Today: where you open apps, find
settings, work out sums, get back something you copied, type an emoji, set
a timer or a reminder, see the time in other cities and the weather, and
read what your apps said while you were away.

## Open the Palette

`Super+Space` grows the capsule at the bottom of the screen into the
Palette. Type a few letters and press Enter. `Esc` clears what you typed,
and a second `Esc` closes it.

![The Palette](../docs/screens/palette.jpg)

Before you type, it offers what you were in the middle of: under **Pick up
again**, the windows you worked in last, today or yesterday (a closed one comes
back with its document), then the last things apps said, and a row of the four
apps you open most with **Settings** and **All apps** at its end.

Every word you type must be in the row somewhere, in any order: "wifi off"
and "turn off wifi" both find "Turn Wi-Fi off". Rows you pick often rise to
the top. A slip is forgiven in a longer word: `firfox` and `thunderbrid`
still find Firefox and Thunderbird, and the first letters of an app's words
find it too: `vsc` is Visual Studio Code. Rows that match what you typed
exactly always come first.

| | Mac | Windows | Takumi |
|---|---|---|---|
| Find an app, a file, a setting | Spotlight, `Cmd+Space` | Start, `Win` | the Palette, `Super+Space` |
| Settings | System Settings | Settings | type the setting's name, or **Settings** in the empty Palette |
| Calculator | Spotlight | Calculator | type the sum in the Palette |

## Open an app or a window

Type part of an app's name: `fire` finds Firefox. Open windows show too,
by their title and their app, and Enter goes to the window.

With nothing typed, a row of your most-used apps sits above the field;
`Down` reaches it and `Left` and `Right` move along it. **All apps** at its
end, or typing `apps`, shows every app as a grid, A to Z.

An app you do not have yet shows as a "Get …" row: see [Apps](apps.md).

## Find a setting

Type what you want to change: `bluetooth`, `sound`, `night light`, `dark`.
When you do not know the word, Enter on **Settings** in the empty Palette.
It lists the topics: Wi-Fi, Bluetooth, Sound, Displays, Keyboard & mouse,
Power & battery, Look, Apps, Privacy & security, Backups, and Help. Enter on
a topic shows everything in it. Typing "preferences", "control panel" or
"options" lists them too.

**Help** opens this guide in the browser; "help", "guide" or "manual" find it.

Some rows change something big. Those ask in place first: the first Enter
arms the row, the second runs it.

## Use the app you are in

Takumi has no menu bar along the top of the screen. Instead, the Palette
knows which app you were in when you opened it, and shows that app's own
commands under its name: Firefox's **New Private Window**, a new window of
Files. Type what you want to do, such as `private` or `export`, and the
command is there with every other result.

Some apps share their whole menu. Then a **Menu** row shows too: press Enter
on it, or type `menu`, to see every command the app has, with where it sits
in the app's menu ("File › Export"). Many apps keep their menu inside their
own window instead; for them, the Palette shows only the few commands their
maker lists for the app (the same ones a Mac shows when you right-click an
app in the Dock).

## Work out a sum

Type it with numbers and `+ - * / ^ ( )`: `3 * 7.5`, `(120 + 80) / 4`. The
answer is the top row, and Enter copies it.

## Paste something you copied earlier

`Super+P` shows what you copied, newest nearest the field: text and
pictures, the last 200. Type more words to narrow it, and Enter pastes the
one you pick into the app you were in. Typing "clipboard", "paste", "copied"
or "history" in the Palette shows the same.

![Clipboard history](../docs/screens/clipboard.jpg)

The history only shows when you ask for it, so a copy never turns up under
another search. A password manager marks its copies as private, and those
are never kept, and neither is one copy larger than 32 MB, such as a long
video; it still pastes. "Clear the clipboard history" forgets everything,
after asking.

## Type an emoji

`Super+.` opens a grid of emoji and symbols. Type a name ("heart", "party",
"thanks"), move with the arrow keys, and Enter types it where you were and
copies it. `Super+;` opens the same grid. Any search of three letters or more
also shows the three best emoji at the bottom: "fire" finds the flame under
Firefox.

![Emoji by name](../docs/screens/emoji.jpg)

## Open Today

Click the time in the capsule. Today shows the day, the sun's path through
it, the month, what is coming up and what your apps said earlier. Click a
date to see what is set for it; **Add reminder** sets one.

![Today](../docs/screens/today.jpg)

## Set a timer

Type `timer 10 tea` or `25 min timer` and press Enter on "Start a 10 min
timer: tea". A number on its own is minutes. The timer counts down in
Today and in the capsule, and rings when it is done. Typing `timer` shows
the running ones; Enter on one stops it.

Second route: `takumi timer 10 tea`.

## Set a reminder

Type a sentence: "remind me in 10 min to stretch", "remind me at 15:00 to
call Ana", "remind me tomorrow 9:00 dentist". Takumi understands "in 10
min", "at 3pm", "tonight", "tomorrow" and the days of the week. When the
time or the words are missing, it asks for them.

The reminder rings in the capsule, even when do not disturb is on, because
you asked for it. Pressing it within a minute sets it again ten minutes on.
Typing `reminders` lists the ones waiting; Enter on one cancels it, after
asking. Reminders last through a restart; one missed while the computer
was off rings when you log in, if it is less than twelve hours old.

Second route: `takumi remind in 10 min stretch`.

## See the time in other cities

Type `clock tokyo` and press Enter on "Tokyo 23:05" to add it to Today.
Today shows three cities at most, each with how far ahead or behind it is.
Typing `clock` lists them; Enter on one takes it out.

The same rows let you change your own time zone ("Time zone: Lisbon"),
switch to the 12-hour clock, or let the time zone follow you when you
travel. That last one is off until you turn it on: it then asks ipinfo.io
on each new network which time zone your internet address is in.

## See the weather

The weather is off until you turn it on. Type `weather` and press Enter on
"Show the weather in Today". Today then shows a line such as "Lisbon 19° ·
light rain · 24° later". It asks Open-Meteo, with no account, at most every
30 minutes and only while Today or the Palette is open. "Hide the weather
in Today" turns it off. `weather tokyo` asks about another place once and
keeps nothing.

## Read what apps said earlier

A message from an app widens the capsule for a few seconds and settles
back. Click it to go to the app, or right-click it to put it away. The
pointer resting on it keeps it on show.
`Super+Shift+Space` does what the message offers, or copies a one-time code;
`Super+Escape` puts every message away.

The last three are in Today. Typing `earlier`, `notifications` or `missed`
lists the rest, newest first; Enter copies one.

## Everything apps said today

Open Today and press Enter, or click **Everything today** beside "Earlier".
Every message since midnight is there, grouped by app, the app that spoke
last at the top and each app's messages newest first.

- `↑` and `↓` go through the messages. Enter does what a click on the
  message does: the app comes forward at it.
- A message the app still holds keeps its buttons, such as "Mark as read".
  `←` and `→` choose one, Enter presses it.
- A chat app that lets you answer in place has **Reply**: type and press
  Enter, and the answer goes without opening the app. **Reply** on a message
  as it arrives brings you here with the line open.
- A verification code has **Copy code** for ten minutes, or `Ctrl+C`
  (`Super+C`). The code itself is never shown on the list, so nobody watching
  your screen reads it.
- Esc goes back to Today.

You can also type `earlier` in the Palette and choose **Everything today**.

## Turn on do not disturb

Press the **Do not disturb** switch in Quick settings (`Super+I`), or type
`do not disturb` in the Palette. Messages are then counted instead of shown;
urgent ones, like a nearly empty battery, still show. When you turn it off,
the capsule says how many came in and from which apps, and a press lists
them.

While a window is full screen, such as a film or a game, messages wait
without your turning anything on, and show when you leave full screen.

## Put back something you changed

Type `undo` in the Palette. Everything changed today that can go back is
there, newest first, whoever changed it: a setting, a renamed file, a theme.
Press Enter on one and it is as it was; the rest of your work stays.

- Something changed again since then is left as it is, and Undo says so.
- **Do it again**, in Earlier, brings back what you put back.
- Some things cannot be taken back, such as a message you sent. The list says
  which.
- What you do inside an app is that app's own to undo, with `Super+Z`.

Takumi keeps this list for 14 days, on this computer only. **Forget what you
changed** deletes it; your changes stay.

## Go back through your day

**Earlier** puts your day on one line, midnight to midnight, and lets you get
things back from it. Open it from the Palette (type `earlier`), or type a time:
`yesterday 3pm`, `monday morning`, `11:00`. It opens there.

What it shows, hour by hour:

- **Files.** Every version the hourly backups kept, and the files you changed
  since the last one. **Restore this version** puts that version beside the
  file you have, named for its time (`Report (14.00).odt`); it never replaces
  your file. A file you deleted has **Restore it**. Type `restore` in the
  Palette to see the files alone.
- **What you copied**, with **Copy again**. Paste it with `Super+V`.
- **What apps said**, with **Copy again** and a way to open the app.
- **The apps you used**, with how long, and **Open** to go back to them.
- **What was changed on this computer**, by you, Ask, Hands or an agent, each
  with **Undo**. Choose **Changes** at the top to see only those.
- Updates and restore points, when they happened.

Drag along the line at the top, or use the keys: `↑` `↓` from moment to
moment, `←` `→` from hour to hour, `Page Up` and `Page Down` from day to day,
`Tab` to choose a button and Enter to press it. Typing searches the day.

**On an empty workspace your day is on the desktop.** What you worked on stands
on the line, what is coming is outlined ahead, and what the assistant changed
hangs below with **Undo**. Drag back along the line to see how your windows
stood, and press **Open it like this** to have them back. Or type it:
`takumi earlier reopen "10:34"`. Apps open again where they choose to, so a
browser may not be on the same page. Type `your day on the desktop` in the
Palette to have only the clock there instead.

**App history stays on this computer.** To show the apps you used, Takumi
notes the app and window in front once a minute, keeps it 14 days, and never
sends it anywhere, not even in a backup. A private browser window is noted
without its title. Press **Turn off** at the bottom of Earlier, or type
`app history` in the Palette, to stop it; **Forget app history** deletes
what it noted.

Files come back only once backups are on (type `backup`). Without them,
Earlier still shows which files you changed today, by their own times.
