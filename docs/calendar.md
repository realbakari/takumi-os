# Calendar

Calendar shows your days: the events you keep, the calendars you follow,
your reminders and timers, and the birthdays of the people in People. It is a
window of its own (`shell/apps/calendar.qml`, opened by
`takumi calendar open` or the Palette's **Calendar** row), and every part of
it is a command. What an event means (when it
repeats, its time zone, its words) is the command's: the window lays out what
`takumi calendar list` returns, and reads the clock only to draw now across the
week, to lay a year's months out and to step from one week to the next.

## What it does

The window's bar names the five pages, Week, Month, Year, Agenda and
Reminders (Ctrl+1 to 5), and says at its right what the last change did.
Ctrl+L focuses the quick event field in Week, Month or Year. Ctrl+N opens
the detailed form. While editing an event, navigation waits until you save
or leave the form with Escape. Holding Escape cannot also close the window.

Ctrl+F opens **Find in your calendar** at the top of Agenda, from any page:
what you type is matched in titles, places, notes and calendar names from a
year ago to a year ahead, and each thing found sits under its day (past days
fainter), with how many were found. Enter or a press opens its day in Month;
Escape clears the words, then leaves the field.

Week, Month and Year are the same days at three distances. They share one
heading with three quiet words to move through them (before, **Today**,
after), and the line that adds an event in a sentence. The week starts on the day the
language says (`locale first_weekday week-1stday`), on Monday when it does not
say. What is yours has the strongest ink and the most room; the accent marks
today, now and what is chosen, and nothing else, and no red is used for
either: red is for what failed or takes something away.

From the keyboard, while no line is being typed on, the arrows walk the days:

| Key | Does |
|---|---|
| `←` `→` | the day before or after |
| `↑` `↓` | the same day a week before or after; in Week, whose days lie side by side, its hours |
| `Page Up` `Page Down` | the month, the week or the year before or after |
| `T` | today |
| `Enter` | in Year, opens the chosen day's month; in a week that keeps the whole width, brings the chosen day beside it or puts it away |

Held down, they go on past the end of the month, and the page follows the day they reach.
**Week.** Seven days by the hour. A thing sits where it starts and is as tall
as it lasts, a faint wash of its calendar's colour with a rail; things at one
time share the day's width, three at most: past three, the third column says
how many more there are ("+2"), and pressing it chooses the day, whose pane
lists them all. A title takes as many lines as its block is tall for, whole
words to a line; a word wider than the block has a line to itself, and only a
line that cannot hold all of its words is cut short with an ellipsis, so a
short block shows as much of its title as one line holds. A thing too narrow
for a word (under 40 points) keeps its rail and wash, and its title is in the
day's pane. A long thing whose start is scrolled away keeps its name at the
top of what shows of it. In a narrow window (under about 70 points a day) each
day is named by its initial over its number. What lasts all day is in a strip
under the days' names. What is over is dimmed, so what is still to come is
what you see, and a line crosses today at this minute, with the minute in the
margin. The week opens on a whole hour: an hour before its first thing, or
before now when that is earlier, and always with now in sight.
Pressing a day chooses it; pressing an hour twice starts an event at that
hour. Beside the month a sentence says how many things the week holds and how
many of its hours they take; a thing with no end counts for half an hour, as
it is drawn, and an all-day thing for none. When the sentence does not fit
whole beside the month's name it is not shown; Year's sentence does the same.

**Month.** The month in whole weeks. A day shows its number (today's on the
accent) and as many things as its cell has room for, a line each with a rail
in its calendar's colour, then how many more; a cell with the width says when
each starts. Each week carries its ISO 8601 number, faint, in its last day's top
right corner: the week its Thursday falls in, whichever day weeks start on. A
cell too short for a line marks a day with something on it by a dot beside its
number, and where the last day's cell is too narrow for its dot and the week's
number side by side the number is left out.

**Year.** Twelve months, each showing only its own days. A day with something
on it is washed in the accent, stronger the fuller it is (one, two, three,
four or more), so the full weeks and the open ones show before a number is
read; beside the year a sentence says how much is on it and which month is
fullest. The rows of months close up (from 20 points apart to 12) when that
is all the year needs to fit. Otherwise it scrolls: it opens at the first row
that shows the chosen day's month whole, with that row's names just clear of
the fade at the top (scrolling past December's row if it must), and a new year
or a new day brings that month back into view. Pressing a day opens its month on
that day. The counts come from
`takumi calendar list --from --to` for the year; reminders and timers are not
counted.

**The day chosen** is written out beside the week or the month in a wide
window (a quarter of it, between 244 and 320) and under it in a narrow one,
with everything on it in full: its time, its place, its note, how it repeats,
when it alerts. The week's subject is its hours, so where the day beside it
would leave each of the seven under 96 points, too narrow for the names in
them, the week keeps the whole width. Pressing a day (or Return) then brings
that day beside the week, and pressing it again, its arrow, Return or Esc puts
it away.

**A short window.** The days are never squeezed below what reads: a month's
weeks as tall as a day's number on its disc, three hours of the week, one row
of the year, and under them a day pane of 168 points. A window shorter than
that scrolls the whole page, as far as it needs; the week's hours, the year
and the day keep their own wheel inside it, and give it to the page when they
have nothing to scroll. So the window is whole at the shell's least size,
240 points tall. An event of yours has **Change** and **Take out**, which asks
first, in place; for an event that repeats it asks whether every time or only
that day.

**An event.** A title; all day or at a time; its day, and its last day when it
runs over several; when it starts and ends; how it repeats (never, every day,
week, 2 weeks, month or year) and until when; an alert (none, at the time, 10
minutes, 1 hour or 1 day before); a place; a note. The form opens in the day's
own place, not over it. Each line has its name above it, and what stands in an
empty one is only an example. Days and times are typed as you say them, in your
language and in the order you write them ("11 December", "11.12.", "12月11日",
"tomorrow", "Friday"; "9:30", "3pm"), and are shown back to you that way
(`Words.day`, `store.hour`); the command gets what it always read. What it
cannot read it says in your language, the line it was typed on gets a red
hairline until you change it, and nothing is kept. How it repeats and its alert
are each one of a short list. With no end, an event lasts an hour; an end
before its start is the next day.

**In a sentence.** The line at the top of Week, Month and Year, and `takumi calendar add`,
take what and when together: "Lunch with Ana Friday 1pm", "Lunch 24 December
1pm", "Flight Dec 20 6:15am to 9am", "Team sync every Monday 10am". A date is
written as 2026-12-24, 24 December, Dec 24 or 24/12 (the day first, unless the
second number cannot be a month), with a year or the next one. "to", "until"
or a dash gives the end; with none it lasts an hour. "every day", "every week",
"every month", "every year" or "every Monday" repeats it. A day with no time
is an all-day event. A date that is no day ("31 February") is said, and nothing
is added. The calendar's engine reads a sentence with a date (`calendar_engine
sentence`); one without, such as "Friday" or "tomorrow 9:30", is read by the
words `takumi remind` takes.

**Agenda.** The next 30 days that have anything on them, each under its
heading ("Today", "Tomorrow", "Thursday 10 December"). Pressing a thing opens
its day in the month.

**Reminders.** What `takumi remind` holds ([time.md](time.md)), soonest first,
each with when it rings and a word to cancel it, and one line to type a new
one as you would to the Palette.

**From the Palette.** "today", "tomorrow", "this week" and "calendar" list
what is coming; a title finds the next time that event comes
(`commands/palette/calendar`). Choosing a row opens Calendar at its day.

## What it shows, and from where

| What | From | Mark |
|---|---|---|
| Your events | `~/.config/takumi/calendar/events.json` | a dot in plain ink: the accent is for today, now and what is chosen |
| A calendar you follow | its copy of an `.ics` file, read each time | a dot in its colour |
| Reminders and timers | `remind_json` in `lib/clock.sh`, the list `takumi remind` keeps | a bell, a clock |
| Birthdays | `takumi people list` ([people.md](people.md)) | a person; it opens `takumi people open <id>` |

A birthday on 29 February is on 28 February in a year without one, as People
has it. An event's own alert is a reminder (see Alerts) and is not shown a
second time among the days; the Reminders page says that it is one.

## Where things are kept

| What | Where |
|---|---|
| Your events | `~/.config/takumi/calendar/events.json`, mode 600, its folder 700 |
| The calendars you follow: name, colour, address | `~/.config/takumi/calendar/calendars.json`, mode 600 |
| A followed calendar brought from a file | `~/.config/takumi/calendar/brought/<id>.ics`: the file may be gone tomorrow, so the copy is yours |
| A followed calendar fetched from an address | `~/.cache/takumi/calendar/<id>.ics`: it can be fetched again |
| The alerts set, and for which moment | `~/.local/state/takumi/calendar/armed.tsv` |
| An export | `~/Documents/Calendar <date>.ics`, or the file you name; never written over |

Nothing is kept in Takumi's own checkout (`~/.local/share/takumi`), which an
update replaces. Every file is written beside itself and moved into place,
with only you able to read it.

**A file that does not read is never written over.** If `events.json` is there
and is not a list of events (or one event in it has a start that is not a
time), every command that would write refuses with a sentence and status 6,
`list` still prints the other things with `problem` saying why, and the window
shows that sentence and offers no way to add or change. The same holds for
`calendars.json`. An empty file is no events.

**An event's time is kept where it was made.** A timed event holds its start
and end as the clock read there, and its zone's name: 09:00 in
`Europe/Lisbon` stays 09:00 in Lisbon through the change to summer time, and
is shown at its moment wherever the computer is. An event with no zone (a
floating time from a calendar file) is that hour everywhere. An all-day event
holds days and no zone.

**Nothing personal is in an argument.** `save` takes the event as JSON on
standard input and prints its id; the window sends the sentence for `add` the
same way. A followed calendar's address, which is often its own secret, is
handed to `curl` on its standard input (`-K -`) and is never printed by
`list`. Reminders typed in the window go as `takumi remind`'s own words, as
they do from the Palette.

## Calendars you follow

`takumi calendar subscribe <name> <file-or-address>` keeps a calendar beside
yours, read-only, under its name and one of the theme's colours (blue, green,
magenta, cyan, in turn; red and yellow are left to mean what they mean). A
file is copied once. An address must be `https://` (`webcal://` is read as
https; anything else is refused), is fetched when you subscribe, when you ask
(`takumi calendar refresh`), and when the window opens if its copy is a day
old (`refresh --stale`), never otherwise. An address that does not answer, or
answers with something that is not a calendar, leaves the last copy in place
and says so. `takumi calendar unsubscribe <name>` gives it up with its copy.
The window shows each one's name and colour under the month.

## iCalendar files

`takumi calendar import <file.ics>` brings events into your own; an event
whose `UID` is already there is not brought twice. `takumi calendar export
[file]` writes yours out. Both follow
[RFC 5545](https://www.rfc-editor.org/rfc/rfc5545).

Read:

- `VEVENT` with `UID`, `SUMMARY`, `LOCATION`, `DESCRIPTION`, `STATUS`
  (a cancelled event is left out).
- `DTSTART` and `DTEND` or `DURATION`: with `TZID`, in UTC (`Z`), floating,
  and `VALUE=DATE` (all day; `DTEND` is the day after the last).
- Lines folded at 75 octets, and the text escapes `\n`, `\,`, `\;`, `\\`.
- `RRULE` with `FREQ` of `DAILY`, `WEEKLY`, `MONTHLY` or `YEARLY`, `INTERVAL`,
  `COUNT`, `UNTIL`, `WKST`, and `BYDAY` for a weekly rule. `BYMONTHDAY` and
  `BYMONTH` are read when they only say again what the start says.
- `EXDATE`, and `RECURRENCE-ID`: one day of a series moved or reworded.
- The first `VALARM`'s `TRIGGER`, when it is a length before the start: the
  event's alert, for your own events only.

Not read:

- Any other part of a rule (`BYSETPOS`, a numbered `BYDAY` such as `1TU`,
  `BYMONTHDAY` lists, `BYYEARDAY`, `BYWEEKNO`, `BYHOUR`, `SECONDLY` to
  `HOURLY`) and `RDATE`. Such an event is shown **the first time it comes
  only**, says so where it would say how it repeats, and keeps its rule as it
  was written, so an export gives it back unchanged.
- `VTIMEZONE`. A `TZID` is looked up in this computer's own zones; one it does
  not know (a name from another system, such as "W. Europe Standard Time") is
  shown at the time written, and the import says which.
- `VTODO`, `VJOURNAL`, `VFREEBUSY`, attendees, attachments, and the alarms of
  a calendar you follow.

A rule is read as the RFC has it, not as some calendars bend it: every month
on the 31st skips the months without one, and every year on 29 February comes
in leap years only.

Written: `VERSION:2.0`, CRLF line ends, lines folded at 75 octets and never
inside a character, text escaped, `DTSTAMP`, `UID`, the rule and its
exceptions, a moved day as its own `VEVENT` with `RECURRENCE-ID`, an alert as
a `VALARM`. A time is written with its `TZID`, in UTC with `Z` when the event
is kept in UTC, or floating. No `VTIMEZONE` is written: the file leans on the
reader knowing the zone by its IANA name. The RFC asks for one (3.6.5), and a
reader that insists on it may read those times as floating. The only reader
the export is tested against is Calendar itself.

## Alerts

An alert is a reminder: `takumi calendar arm` adds one through `remind_add`
(`lib/clock.sh`), so it rings in the Core like any other, shows in
`takumi remind list`, and is put back at login by `takumi remind restore`.
An all-day event's alert counts back from 09:00 on its day.

`arm` sets **one** reminder per event, for the next time its alert comes, and
writes down what it set (`armed.tsv`: the event, the day, the moment, the
reminder's number, its words). It is safe to run any number of times: what is
already set is left, what has moved or gone is cancelled and set again, and a
reminder that is not an event's is never touched. It runs after `save`,
`remove`, `import` and `add`, and when the window opens.

A repeating event needs its next alert set after the last one rang, and
nothing runs at that moment. So while any alert is waiting, `arm` turns on
`takumi-calendar.timer` (`default/systemd/user/`), which runs `arm` after
login and at 00:00 and 12:00 (and once at the next login, if one was missed
while the computer was off), and turns it off when none is left. This is where it can fall short: **after an
alert rings, the one for the event's next time is set at the following run,
up to twelve hours later.** An event that repeats every day with an alert a
day before is the case that can miss one. Opening Calendar sets them at once.
An alert you cancel yourself stays cancelled for that time of the event.

## The commands

`takumi calendar add`, `import`, `export`, `subscribe`, `unsubscribe` and
`refresh` are for the Palette and the terminal; asked without what they need,
`add`, `import`, `subscribe` and `unsubscribe` ask for it in the Core. The rest are what the window runs:
`open [week|month|year|agenda|reminders] [day]`, `list`, `save`, `remove <id> [--this
<day>]`, `arm`.

`list` prints one JSON line: `--from` and `--to` give `items`, each thing once
with its `source`, `day` and `last_day`. These dates include each day the event
touches in local time. Events ending at midnight leave the next day clear.
`--month` gives the month laid out in weeks, the months
beside it, and the day to show; `--agenda` the days ahead. Every time and date
in it is already in words, in the clock's format (`clock.toml`), and the words
of the form's choices come with it.

Exit status, the same across them: 0 done · 1 something outside failed (a
file in the way, an address that did not answer, systemd not taking a timer) ·
2 usage · 4 nothing to do it to (no such event, calendar or day; nothing new
in a file) · 5 what was given cannot be read (a title, a day, a time, a file
that is no calendar) · 6 your events or calendars cannot be read, and nothing
was written. The last line says it in words.

## What it leaves out

- **Accounts.** Calendar does not sign in to a calendar service or write to
  one. A calendar you follow is read; your own events leave as a file.
- **Invitations and replies.** Attendees are not read.
- **Changing one day of a series** in the window. A day can be taken out;
  a moved day in an imported file is shown and kept.
- **A day view.** The day chosen is beside the month, and the week has its
  hours.
- **The commands' lines in other languages.** What `takumi calendar` prints
  with a date or a name in it is English, in a terminal and for an agent. The
  window and Today say the same things in your language
  (`shell/Look/Events.js`, [languages.md](languages.md)). A day typed in the
  form is read in English or as 2026-12-31.

## Tests

`test/calendar` runs the commands in a home of its own against fake systemd,
curl, locale and Quickshell and a fake `takumi people list`: keeping and
changing, all day and timed, each repeat across a month's end, 29 February,
the 31st, until-dates, an event at its hour through the change to summer
time, one day taken out, a hand-written calendar file in and an export back
again, a calendar followed from a file and from an address, a file that does
not read left untouched, reminders and birthdays among the days, an event in a
sentence, alerts set, moved, cancelled and set again, the Palette's rows, and
that the window asks only `takumi calendar`, `takumi remind` and
`takumi people open` and works out no date itself. `test/parts` runs the page
itself, off screen, and works it by the keys above ([testing.md](testing.md));
`test/qml` checks its tokens, icons and component names. How it looks is judged
in the VM ([vm.md](vm.md)).
