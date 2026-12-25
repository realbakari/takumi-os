# Power and battery

This page covers the battery, the power modes, keeping the computer awake,
sleep and hibernation, when the screen locks by itself, the lid, and turning
the computer off. Most of it is one word in the Palette: press `Super+Space`
and type `power`, `battery`, `lid`, `sleep` or `hibernate`.

| | Mac | Windows | Takumi |
|---|---|---|---|
| Battery and power settings | Battery in System Settings | Power & battery | `power` in the Palette, or **Power & battery** under **Settings** |
| Power mode | Low Power Mode | Power mode | Power mode in Quick settings (`Super+I`) |
| Keep the screen on for a film | a separate app | change the sleep time | Stay awake in Quick settings |
| Shut down, restart | the Apple menu | the Start menu | type `shut down` or `restart` in the Palette |

## See how much battery is left

Open Quick settings with `Super+I`. Under its title it says the battery and
the time left, such as "83% · about 2 h 10 min left". The lock screen shows
the battery too, at the bottom right.

In the Palette, `battery` shows a row such as "Battery 83%" with "On battery ·
2 h 10 min left", "Charging" or "Full, plugged in" under it.

A laptop with two batteries shows them as one: the percent and the time left
are for both together.

When the battery runs low, the Core says "Battery at 20%" with the time
left, then "Battery at 10% · plug in soon", which shows even with do not
disturb on and stays until you put it away or plug in. Each says it once;
plugging in starts them over. Below 5% it says "Plug in now · the computer
sleeps at 3%". At 3% the computer goes to sleep by itself, so nothing is
lost. With hibernation on it
hibernates instead, which keeps your work even if the battery runs out
completely.

![Quick settings](../docs/screens/quick.jpg)

## See what used the battery

In Quick settings, click the battery's words under the title. The switches
make way for the battery's last day: a line of the percent over 24 hours
(the parts on the charger in the accent colour, a break where the computer
slept), then how long it has been on battery since you unplugged it, how
long the screen was on in that time, how much of the battery that used, and
how much power the computer drew on average, such as "7.4 W". Plugged in
again, it shows the same for the last time on battery that day. Press Esc,
or the words again, to go back.

On a Mac or Windows this list also names the apps that used the most.
Takumi does not: the battery measures the whole computer, and nothing on the
computer measures one app's share honestly, so any such list would be a
guess. The screen is usually the biggest part, which is why its time is
shown.

The history starts when Takumi is installed and keeps seven days. At a
terminal, `takumi power history` says the same in words.

## Choose a power mode

In Quick settings, press the Power mode disc to move to the next mode. Its
words, under the disc, open the rest in the Palette. Each computer offers the
modes it can do:

- **Power saver**: longer battery, a little slower.
- **Balanced**: the everyday choice.
- **Performance**: fastest, louder and warmer.

A laptop remembers one mode for when it runs on battery and another for when
it is plugged in. Choose a mode and it is kept for the power source you are
on now; the notice says which. Plug in or unplug and the computer changes
mode by itself within two minutes. At first it is power saver on battery and
balanced when plugged in.

From a terminal: `takumi power profile power-saver`, `balanced` or
`performance`.

## Stay awake for a film or a talk

Press the Stay awake disc in Quick settings, or type `awake` in the Palette
and press Enter on "Stay awake for an hour". For that hour the screen does
not lock and the computer does not sleep. The row then reads "Awake until
14:30 · Enter to stop", and after the hour everything goes back to normal.

From a terminal: `takumi power awake 60`, and `takumi power awake stop`.

## Choose when the screen locks and the computer sleeps

Type `lock` or `sleep` in the Palette. Two rows say how it is now, for the
power source you are on: "Lock the screen after 10 min" and "Sleep after 30
min". Press Enter on one and type the minutes; 0 means never.

At first the screen locks after 10 minutes and the computer sleeps after 30
on battery. Plugged in, the screen locks after 20 minutes and the computer
never sleeps. A minute after the screen locks, the screens turn off. The
screen always locks right before the computer sleeps.

From a terminal: `takumi power when lock 15`.

## Choose what closing the lid does

On a laptop, type `lid` in the Palette:

- "Sleep when the lid closes", the first choice. It wakes the moment you
  open it.
- "Keep running when the lid closes": the screen locks, and music and
  downloads go on.
- "Hibernate when the lid closes", once hibernation is on.

A choice made on battery holds when plugged in too, unless you make a
different one while plugged in. With a second screen connected, closing the
lid never puts the computer to sleep. This changes the computer for everyone
who uses it, so the Core asks for your password first.

## Sleep and hibernation

Sleep keeps your work in memory, which needs a trickle of power: a laptop
asleep in a bag is empty after a day or two. Type `sleep` in the Palette and
choose **Sleep**, or close the lid. The screen locks, then the computer
sleeps; everything stays open.

Hibernation keeps your work on the disk and turns the computer off. At the
next start everything comes back as it was, behind the lock screen. To use
it, type `hibernate` in the Palette and choose "Turn on hibernation". The row
says how much of the disk it uses, as much as the computer's memory, such as
16 GB. Enter on the row starts it, and it asks for your password before it
changes anything; Esc there leaves it off. Once it is
on:

- **Hibernate** does it now.
- "Sleep, then hibernate after 2 hours" makes every sleep (the lid, the
  minutes after no use, the Sleep row) turn into hibernation after two hours,
  so the battery lasts for days.
- "Turn off hibernation" gives the space back.

Some computers cannot hibernate. Asked about it, they say why.

## Keep the battery at 80%

A battery that sits full on a charger wears out sooner. On a laptop that can
hold its battery below full, type `battery` and choose "Keep the battery at
80%". It stops charging at 80%. The battery row then says "Charging to 80%",
then "Plugged in · kept at 80% so it lasts". It asks for your password.
Other limits than 80% are not there yet.

### Charge to full once

Before a long day away from a socket, press **Charge to full once** in the
battery's panel in Quick settings, or Enter on "Battery kept at 80%" in the
Palette. The battery charges to 100%, and the 80% limit comes back by itself
the first time you unplug the charger. You do not have to remember to set it
again. Changed your mind? **Keep at 80% now** puts it back at once.

To let it charge to 100% for good, choose "Let the battery charge to 100%".

## Shut down, restart or log out

Type `shut down`, `restart`, `sleep` or `log out` in the Palette. Or open
Quick settings and press the power button at its top right: it shows the four
ways to stop. Shut down, Restart and Log out close your apps, so each asks
for a second press first.

![Press Enter again to shut down](../docs/screens/confirm.jpg)

Before the computer turns off, every open app is asked to close, as its own
close button does. An app with unsaved work asks you in its own window
("Save changes?"), and then nothing turns off. That window comes to the
front, and the Core says, for example, "Text Editor still open · Save or
close it, then shut down again". Answer it, then shut down again.

Once the apps have closed, the screen fades to the 匠 tile on the night, the
same picture you see while the computer starts and stops, and holds it a
moment before the computer goes. If the computer refuses (another account
is still using it, or a program is holding it on), the picture lifts and the
Core says "This computer could not restart" and why.

The login screen has Restart and Shut down at the bottom left too. With the
keys (Tab, then Enter) they ask for a second Enter, so a slip while typing
your password never restarts the computer.

From a terminal: `takumi power off`, `restart`, `sleep` or `logout`.

## Related pages

- [Privacy and security](privacy-and-security.md) for the lock screen.
- [Updates and going back](updates-and-going-back.md): an update is ready
  after a restart.
