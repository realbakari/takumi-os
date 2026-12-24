# Time

The clock, the time zone, clocks for other cities, reminders, timers and the
weather live in the Core. Type "time", "clock" or "zone", a city's name,
"remind", "timer" or "weather", or press the clock in the resting Core to open
Today.

## What you see

### Lock screen clock

In Clock, open World and press the lock beside your local time. The three
previews use your current hour format. Use Left or Right to compare them,
Enter to apply one, or Escape to close without changing the clock.
The choice applies to your next lock screen, and to the sign-in screen, which
follows your clock's face and format ([shell.md](shell.md)). The command is `takumi clock face light`, `bold` or
`digital`. Other clock settings leave the saved face in place.

### In the Palette

The rows come from `commands/palette/time`. A row that sets something says
what it will do before Enter.

| You type | Row | Enter |
|---|---|---|
| "time", "clock", "zone" | Time zone: Lisbon · 14:05 · Portugal · Enter to change | asks "Which city?" in the Core |
| | Set the time zone by location · Off · on each new network, asks ipinfo.io which time zone your internet address is in | turns it on (asks first) |
| | Use the 12-hour clock · 2:05 PM in the Core, the lock and Today | switches the format |
| | Tokyo 23:05 · +9 h · in Today · Enter to take it out | takes that clock out of Today |
| | Add a clock to Today · Another city's time beside the month | asks "Which city?" |
| a city or a country: "tokyo", "japan" | Tokyo 23:05 · Japan · +9 h · Enter to add to Today | adds the clock |
| with "zone" or "travel": "zone tokyo" | Set the time zone to Tokyo · Japan · the clock would say 23:05 | moves the clock (asks first) |
| "remind me in 10 min to stretch" | Remind me in 10 min: stretch · Enter to set it | sets it |
| "remind me to call the bank" | Remind me to call the bank · Enter, then say when | asks when |
| "remind", "reminders" | Set a reminder; then each one: call Ana · Reminder at 15:00 · Enter to cancel | asks, or cancels (asks first) |
| "timer 10 tea", "25 min timer" | Start a 10 min timer: tea · Counts down in Today · rings at 14:15 | starts it |
| "timer" | Start a timer; then each running one: tea: 4 min left · Rings at 14:15 · Enter to stop | asks how long, or stops it |
| "weather", when it is off | Show the weather in Today · Asks Open-Meteo for Lisbon's weather, at most every 30 minutes | turns it on (asks first) |
| | Weather in Lisbon now · Asks Open-Meteo once | says the weather once |
| "weather", when it is on | Lisbon 19° · light rain · 24° later · Open-Meteo, 12 min ago · Enter for another place | asks which place |
| | Hide the weather in Today | turns it off |
| "weather tokyo" | Weather in Tokyo · Asks Open-Meteo once | says Tokyo's weather once |

A country with several time zones ("brazil") shows no city rows; a city of it
does. Under three letters the rows stay quiet, as every provider's do.

### In Today

Today keeps the month and the day as they were, and adds what is around them:

- **The weather**, when it is on, at the right of the day's name: "Lisbon 19°
  · light rain · 24° later". A press opens the Palette on "weather".
- **Clocks for other cities**: the first three of your cities, under the
  date, in the order you keep them in Clock: the city, its
  time, "+1" when it is already tomorrow there, and how far ahead or behind
  it is ("+9 h", "−5 h", "+5 h 30 min"). A press opens the Palette on "clock".
- **Coming up**, under the month: running timers counting down by the second,
  with a line that shortens as they run, then today's events from Calendar and
  your reminders with their moment ("15:00", "until 11:00" for one that is on
  now, "Tomorrow 09:00"), and last what lasts all day. Three at most; a press
  opens Calendar on today, or the Palette on the timer or reminder.
- **The month**: a day with anything in Calendar on it has a dot (your events,
  the calendars you follow, birthdays, reminders). A press on a day lists its
  things under the month, read from `takumi calendar list --month`.
- **Earlier**: what your apps said, the last three different messages, in the
  room that is left. Today is never taller than the Core's surface or the
  screen: the day, the month and what is coming up go first, and on a small
  screen or with large text the earlier messages make way, then the clocks for
  other cities, then the day's light.

Times follow the clock's format. Today reads `takumi clock today` (one JSON
line) when it opens and every half minute while it is open, and keeps the last
answer, so it opens at once. Offsets are seconds east of UTC, so Today works out
the time anywhere from the computer's own clock.

### In Clock

Clock is a window of its own (`takumi clock open`, `shell/apps/clock.qml`; type "clock" and choose the app).
`takumi clock open timer` (or `world`, `stopwatch`, `weather`) opens it at that page, or turns an open one to it.
Its first page is the time here, large, with the world as it is lit at that moment beside it, or under it in a
narrow window, so a laptop's screen has room for every city under both:

- **The map** is Natural Earth's 1:110m land outline (public domain,
  [naturalearthdata.com](https://www.naturalearthdata.com/downloads/110m-physical-vectors/)), kept as points
  in `shell/Look/Land.js`; nothing is fetched. Night is laid over it from the sun's height at every
  place, fading through twilight until the sun is 12° under the horizon, and a disc marks where the sun is
  overhead (`shell/Look/Sun.js`). It is drawn again when the minute changes.
- **Cities** are dots, each tied by a short line to its name and the time there at the hour shown, yours in
  the accent (`shell/Look/Pins.js` finds each name its room). A city's place comes from Takumi's table of
  cities (`default/clock/cities.tsv`), so Kyoto sits at Kyoto and not at Tokyo, or for any other city from
  its time zone's place in tzdata's `zone.tab`. Under the map each city has its time and how far ahead
  or behind it is.
- **The cities in a sentence**, above the map: how many there are, in how many it is night at the hour
  shown, and which is furthest ahead or behind ("3 cities · night in 2 · New York is furthest behind, 15 h").
  It is counted from the cities and the sun, and moves with the hour as you drag.
- **Dragging the map sideways**, or scrolling on it, moves the hour for the map and every city, twelve
  hours either way; a double press, or Esc, comes back to now.

Your cities are one list, in your order, in `~/.config/takumi/world-clocks.json`:
Clock shows all of them, Today the first three, and `takumi clock add` and
`remove` change the same list (`clock_world` in `lib/clock.sh`, through
Clock's own `cities.py`, under the same lock). A city added anywhere is
everywhere: an open Clock window reads the list again the moment it changes.
The list is made from clock.toml's `cities` the first time it is needed, and
clock.toml keeps a copy of it. Your own city is the large one above the map and always comes first;
the list under the map is your other cities, and you put them in the order you like:

- **With the keys**: Tab to the list, choose a city with the arrows and press Alt+Up or Alt+Down. It moves
  at once, and the focus ring goes with it. Delete takes the city off the list, with the same **Undo** as the
  cross; Tab goes on to **+ Add city**.
- **With the pointer**: rest on a city and a handle of six dots shows at its left. Take it and the row lifts
  a little and follows the pointer while the others slide out of its way (220 ms; with Reduce Motion they
  step at once); let go and it lands there. Held near the top or bottom of the list, the list scrolls.
  Esc while dragging puts it back where it was. The up and down buttons and the cross stand before a city's
  time only while the row is in use (the pointer is on it, or the keys or a finger chose it), with the same
  slide; at rest the list is only times.
- **With a screen reader**: each city's row says its time and how to move it, and holds **Move earlier**
  and **Move later** buttons.

The order shows wherever your cities do: in Clock's list, on the map (the first cities choose where their
names go first) and among the Weather page's places. The cross removes a city from Clock, and the
line that says so offers **Undo**, which puts it back where it was. Edits replace the saved file only after
the new list has been written. **+ Add city** opens a field: a city's
name or another name it goes by, from Takumi's table of cities ("Boston", "Okinawa" is listed as Naha) or the
zone database's own, or a zone typed in any case ("america/chicago" is listed as Chicago, the zone
database's spelling). As you type, up to eight cities of the table whose name, or a word of it, starts so
are offered, the biggest first, each with its country code; with nothing typed, the biggest you do not
have. `shell/apps/Clock/cities.py` reads the table beside the shell, then the installed one, then the copy `takumi update` keeps in `~/.local/share/takumi`; with none, only the zone database's own cities (Lagos, Nairobi) can be added.
The field keeps what you typed until the city is added, so a name that is not found can be corrected.

The next two
pages are a timer, which is `takumi timer` and so counts down in Today too, and a stopwatch with laps.
The timer's minutes stand between a − and a + that take one away or add one, with the usual lengths beside them.
While a timer runs, the presets, the length and the label rest, and every running timer is listed with
its own **Stop** (`takumi timer stop <number>`), so stopping one leaves the others.
On the stopwatch page, Space starts or pauses, L records a lap while running, and R resets
while paused. Each lap uses the press time rather than the last dial refresh. Escape never closes the window while the
stopwatch holds a time: it shows the stopwatch instead, and Ctrl+W still closes. Every control is a Tab stop
with the focus ring, and Enter or Space presses it.

In a short window the timer's and the stopwatch's dial shrinks, its figures with it, down to 160 points;
shorter than that, and wide enough, the controls stand beside the dial instead of under it, the presets in
two rows. A window too small even for that scrolls the page. So both are whole at the shell's least size.

What just happened shows on every page in one line at the bottom: a timer started, a city added. A failure
says why in red and stays until you dismiss it.

**Weather** is Clock's fourth page (`takumi clock open weather`). It is for knowing what the sky will do and
when, so it reads from the top:

- **Now**: the temperature, the sky, and one sentence saying what changes next and at what hour ("Light rain
  until about 11:00. Gusts up to 48 km/h."), then the day's high and low, and what it feels like, with why,
  when that is not what it is.
- **The next 24 hours** as one drawing: the temperature as a line through every hour, the chance of rain as
  bars under it and the night as shade behind it. Labels show the local time and sky every three hours,
  or every six when the window is narrow.
- **Ten days**: each with its sky in words, its chance of rain from 20% and its amount from a millimetre, and
  its low and high drawn against the whole stretch's range. When the longest day's words and figures do not
  fit on one line beside the range, every day puts them under its name; the figures are never cut, and the
  words give way first.
- **Now, measured**: the wind on a compass with its gusts, the sun's rise and set on its arc with the length
  of the day, rain today and tomorrow, ultraviolet now and at its highest, the air (humidity and dew point,
  in a word), how far you can see, the pressure and which way it is going, and the moon as it is lit. The
  moon is worked out here; nothing is asked for it.

Changing the palette or time-of-day colours redraws the graph, compass, sun and moon without
requesting another forecast.

Above them are the place Today's weather is for and your other cities; pressing one asks about it. The page
scrolls when the window is short, and puts the ten days above the measures when it is narrow. In a wide window the page keeps to a share of
the width, up to a limit, in the middle. All of it,
sentences included, is one answer from `takumi weather days [place] --json` (`weather_days` in
`lib/weather.sh`): one question to Open-Meteo, kept half an hour a place in `~/.cache/takumi/forecast/`.
Opening the page asks nothing while the weather is off (`--if-on`): it says what asking would send, and offers
**Ask once** and **Show it in Today too**. While the first answer is on its way it says "Asking Open-Meteo
about …"; when Open-Meteo does not answer it says why beside **Ask again**, and a forecast already on the
page stays if it belongs to the selected city. Switching cities clears the old forecast.
If you pick several cities while waiting, only the last one is requested after the current lookup finishes.

### In Calendar

Calendar (`takumi calendar open`, [calendar.md](calendar.md)) shows reminders and timers on their days beside
your events, and has a Reminders page: what is waiting, when each rings, a word to cancel it, and a line to
type a new one. An event's alert is a reminder too, added through `remind_add`.

## The time zone

`takumi clock zone <place>` takes a city ("Lisbon", "São Paulo", accents and
case aside), a country with one time zone ("Japan"), or a zone's own name
("Europe/Lisbon", "UTC"). The places are the ones the setup disc offers
(`takumi setup zones`) and Takumi's own table of cities, `default/clock/cities.tsv`
(installed in `/usr/share/takumi/default/clock/`): the big cities of every continent, every capital and the
places people travel to, each with the other names it goes by ("Bombay", "Bengaluru"), its country, its zone and
where it is, biggest first. A city named whole hides the ones that merely start the same way: "Porto" is
Lisbon's zone, not Porto Velho's. A town neither table names ("Carmel-by-the-Sea") is looked up on Open-Meteo's
place search, which answers with its time zone. A country with several time zones is asked again, its biggest
cities first: "Brazil has several time zones: try São Paulo, Recife, Fortaleza or Salvador". Two cities of one
name say their country: "San Jose (United States) or San José (Costa Rica)".

The change goes through timedated (`timedatectl set-timezone`). systemd's
polkit rule lets the person at the computer change the time zone without a
password; when it would want one (someone logged in from elsewhere), the
password is asked in the Core and `sudo timedatectl` makes the change. The
Core says "Time zone: Tokyo · 23:05".

## The time zone by location

Off until you turn it on. When it is on, each time a network comes up or the
internet appears, the computer sends one HTTPS request to `https://ipinfo.io/json`.
ipinfo.io sees your internet address, as every website does, and answers with
the city and time zone it belongs to. Nothing else is sent, nothing is sent
while a VPN is on (the answer would be the VPN's), and nothing at all more than
once every five minutes. When the zone changed, it is set and said: "You're in
Lisbon · clock set to 14:05".

How it is wired: NetworkManager runs
`default/networkmanager/dispatcher.d/90-takumi-clock` as root on network events.
For each person with an active session who turned it on (`auto = true` in their
`clock.toml`), it starts `takumi clock auto check --network` in that person's
own systemd (`systemd-run --machine=<user>@.host --user`), so the lookup, the
change through timedated and the notice are theirs. Nobody else is looked up.

The same goes for the weather: each active session whose Today shows it
(`show = true` in `weather.toml`) runs `takumi weather --refresh` when the
forecast it holds is ten minutes old or more, or there is none yet, so a
laptop opened after a night asleep shows the weather of now rather than a
forecast from before it slept, without waiting for Today to ask.

The same script also sets the clock itself again whenever a network comes up
(`systemctl try-restart systemd-timesyncd.service`, for everyone, nothing
looked up but the time servers). timesyncd learns of new networks only from
systemd-networkd, and Takumi runs NetworkManager instead, so without this a
clock that came back wrong after waking (a battery that ran flat, another
system that set the hardware clock to local time) would stay wrong until its
next poll, up to about half an hour later. A clock set by hand stays: the
restart only happens while network time is on.

## The clock's format

`takumi clock format 12h|24h` keeps the choice as `format` in
`~/.config/takumi/clock.toml`. Without it, the clock follows your language
(en_US reads the 12-hour clock). Everything that says a time follows it, and at
once: the bar, Today, the apps, the messages, a routine's schedule, and the
login screen, which has a copy of that line (`lib/greeter.sh`, [shell.md](shell.md#the-login-screen)).

One place writes a time for each side: `Style.formatTime` in the shell, and in
the commands `clock_hm <epoch>`, `clock_say <HH:MM>` for a time of day that is
kept as text, and `clock_col <epoch>` for a column, where "2:05 PM" ends under
"10:30 AM" (`lib/clock.sh`). A line that must take the same room at every hour
measures the widest one, not the one it shows.

## Reminders and timers

`takumi remind` takes the moment and the words in either order: "in 10 min
stretch", "call Ana at 3", "tomorrow 9:00 dentist", "water the plants on
friday", "in 1 h 30 tea". It understands "in <length>" (min, h, s, days, "an
hour", "half an hour"), "at <time>" ("15:00", "3pm", "8.30am", "15h30",
"noon"), "today", "tonight", "tomorrow" and the days of the week. A bare hour
after "at" is the next time the clock shows it: at 10:00, "at 3" is 15:00; at
16:00 it is 3:00 tomorrow. After a day, a bare hour from 1 to 7 is the
afternoon: "tomorrow at 3" is 15:00. A time that has passed today is tomorrow's.
What is missing is asked for in the Core; words that are not a time are asked
for again.

`takumi timer <length> [name]` counts down: a number on its own is minutes.
Started from the Palette, the Palette closes onto the timer already running in
the Core, with when it rings in words above it ([shell.md](shell.md)).

Each one is a line in `~/.local/state/takumi/reminders.tsv` and a timer in your
own systemd, `takumi-remind-<n>` or `takumi-timer-<n>`, made with
`systemd-run --user --on-calendar="<moment> UTC" --timer-property=AccuracySec=1s`.
A calendar moment, not `--on-active`: that clock stops while the computer sleeps
(systemd.timer(5)), so a reminder set before closing the lid would come late.
In UTC, so it keeps its moment when the time zone changes. To the second, not
systemd's usual minute.

When it rings, `takumi remind fire <n>` sends the message to the shell's
notification server, so the Core says it, through do not disturb (you asked for
it), and Today keeps it under Earlier. A reminder's message carries one action:
pressing it within the minute sets the same reminder again ten minutes on
("Again at 15:20"). A timer rings too, with the freedesktop sound theme's
alarm, when that theme is installed.

The timers in systemd stop when you log out or the computer turns off; the list
does not. `takumi remind restore`, at login, puts back the timers still to come,
rings the ones missed in the last 12 hours ("Reminder for 09:30") and drops
older ones.

## The weather

Off until you turn it on ("Show the weather in Today", `takumi weather on`).
Then Today asks Open-Meteo (https://open-meteo.com, no account, no key) for the
weather where the clock is, or in the place you chose
(`takumi weather place Porto`), at most every 30 minutes and only while Today
or the Palette is open. Two addresses are asked, both over HTTPS: the place
search (a name to where it is) and the forecast (where to the weather now and
over the next six hours). The answer is kept in `~/.cache/takumi/weather.json`;
older than three hours, it is not shown.

The line is the place, the temperature, what the sky is doing, and what comes
later: "rain later" when it is dry now and rain is 60% likely within six hours,
else the warmest or coolest of the next six hours when it is 2 or 3 degrees
away ("24° later"). It is said in your language, and so are the sentences and
words of the Weather page (`weather_words` and `weather_says` in
`lib/weather.sh`): they are worked out as the answer is kept, so changing the
language asks once more. Degrees are Celsius, or Fahrenheit where the language says
so (the United States and a few others) or `units = "fahrenheit"` asks.

`takumi weather tokyo` asks about another place once and keeps nothing.

## Commands

```
takumi clock [place]                         the time here and in your cities; or in a place
takumi clock zone [place]                    set the time zone (asks which city without one)
takumi clock auto on|off|check               the time zone by location
takumi clock format 12h|24h                  the clock's format
takumi clock add [city] | remove <city>      your cities, in Clock and Today (its first three)
takumi remind <when> <what>                  a reminder, either order; asks for what is missing
takumi remind list [--json] | cancel <n>     what is coming; cancel one
takumi timer <length> [name] | stop [n]      a timer; stop one, or all
takumi weather [place] [--json]              the weather here, or once in a place
takumi weather on [place] | off | place [p]  the weather in Today
```

Hidden: `takumi clock today` (Today's JSON line), `takumi remind fire <n>`
(run by its timer), `takumi remind restore` (at login),
`takumi clock auto check --network` (run by the dispatcher) and
`takumi weather --refresh` (in the background, for Today and the Palette).

The conversations end with a line that says it in words, and an exit status:

| Exit | `clock zone`, `clock add` | `remind`, `timer` | `weather`, `weather place` |
|---|---|---|---|
| 0 | set, added, or already so | set or started | said |
| 1 | it could not be changed | systemd would not keep the timer | Open-Meteo did not answer |
| 3 | an answer was needed and none came | an answer was needed and none came | an answer was needed and none came |
| 4 | no such place, or one with several time zones | not a time, or not a length (a day at most) | no such place |

## Files

```
~/.config/takumi/clock.toml       format = "24h" | "12h" | ""   auto = true | false   cities = ["Tokyo|Asia/Tokyo"]
~/.config/takumi/weather.toml     show = true | false   place = "Porto, Portugal" | ""   units = "celsius" | "fahrenheit" | ""
~/.config/takumi/world-clocks.json   your cities in your order, for Clock, Today and takumi clock: [{"city": "Tokyo", "zone": "Asia/Tokyo"}, …]
~/.local/state/takumi/reminders.tsv   id, remind or timer, moment, made, words (tab-separated)
~/.cache/takumi/weather.json      the last forecast for Today's place
```

Both settings files are written whole by the commands, like `power.toml`.

## Not yet

- A city name only finds the places in tzdata's table, Takumi's table of cities or Open-Meteo's search;
  a street address does not.
- A VPN that sends everything through another country turns the lookup off
  rather than guessing.
- Reminders that repeat ("every Monday").

## Testing

`test/time` runs on any machine with fake timedated, systemd-run, systemctl,
curl, NetworkManager and notify-send, and a small zone table: words to moments
either way round, timer lengths, places by city (Takumi's table of cities too), country and zone name, the
hints biggest city first, the
time zone set without and then with a password, a town found on Open-Meteo, the
conversations' lines in the Core, the format, clocks for other cities (in
Clock's order, by name or zone, and as clock.toml has them when Clock's list
cannot be read), Clock's own list (`test/clock-cities.py`: added, moved a
place, dragged to a place, removed and put back), the time
zone by location (once per network, never within five minutes, never with a
VPN, never when off), the dispatcher asking only the person who turned it on,
and fetching the weather again only for a Today that shows it and holds a
forecast ten minutes old or none,
reminders and timers with their systemd timers, "Again in 10 min", restoring at
login, the weather line from canned Open-Meteo answers, the kept forecast, and
every row the Palette shows.

The code: `lib/clock.sh`, `lib/weather.sh`, `commands/clock/*`,
`commands/remind/*`, `commands/timer/*`, `commands/weather/*`,
`commands/palette/time`, `default/networkmanager/dispatcher.d/90-takumi-clock`
and `shell/Core/Today.qml`.
