# People

People keeps the people you write to and call: a name, a photo and what you
know of each one, the time where they are, how far their birthday is, and vCard files
in and out. Type `people` or `contacts` in the Palette; the app row is
**People** (`default/applications/takumi-people.desktop`), and `takumi people
open [id]` opens it, at one person when given their id.

## What it shows

The window's bar says **People** and, quietly, how many are kept (and how
many of them the field finds). Under that, in a wide window, the list is at
the left and the person chosen at the right; in a narrow one there is one of
them at a time, with **All people** to go back.

**The list.** A field to find someone, **Add**, then one row a person: their
face, small (their photo, or the first letters of their name on grey), their name,
under it the one thing most worth saying (a birthday within a week,
else their role, email, number or city), and at the right the time where they
are. A small pin marks the people kept at the top. What you type is looked
for in everything kept of a person, without accents or capitals, every word
anywhere: "zola em" finds Émile Zola, "5551234" finds "+1 (555) 123-4567".

**In the window's bar**: **Where everyone is** (below), and a menu with what is
done now and then: **Bring in a vCard file** and **Save all as a vCard**. In a
narrow window the first is in the menu too.

**A person.** Their face, large, beside their name and role. When their city gives a
time zone, the time there is the one large number on the page, and under it the
city, how far ahead or behind it is ("+9 h", "−3 h", "same time", as Today's
clocks say it, [time.md](time.md)) and "tomorrow there" or "yesterday there"
when the date differs. Times follow the clock's format (`takumi clock
format`). Then what is kept, each with what can be done with it:

| Kept | Shown as | Verbs |
|---|---|---|
| Email | the address | **Copy**; **Write** starts an email in the mail app (`mailto:`), when the address is one address and nothing more |
| Phone | the number | **Copy** |
| Handle | as written | **Copy** |
| City | in the time's line; when it gives no time zone, "Sintra · no time for it: the zone table does not know this place" | |
| Birthday | "14 March 1990 · turns 37 in 95 days", "14 March · tomorrow", "today", written as your language writes a date | |
| Group | as written: "Family, Work" | |
| Notes | as written, wrapped | |

and the verbs for the person: **Edit**, **Keep at the top** (or **Unpin**),
**Save vCard**, and **Remove**, which asks first,
in place, and only then removes. What a verb said, or why it failed (in red),
is the line under them.

**Adding or changing someone** takes the person's place: for someone
already kept their face, with **Choose a photo** and, when they have one,
**Take the photo off**, then name, role or company, email, phone, city,
birthday, handle, group, notes. Only the name is
needed. Return saves, Esc leaves. A birthday is shown and typed as your
language writes one ("14 March 1990", "14. März", "3月14日"), with a year or
without, or as `1990-03-14`; one that is not a date, or is still to come, is
refused with a line saying how to write it. The notes field is one paragraph: line breaks in a note (from a vCard)
show as ¶ and are line breaks again when saved. A photo is a file named for
the person's id, so someone new is given one once they are saved.
When editing a contact, the form sends only fields you changed. Updating
a phone number preserves imported notes and edits to other fields made
while the form was open.

**Where everyone is** (in the window's bar, or `takumi people open --where`) takes the person's
place: the people who have a city, on the world as it is lit now, each place tied to its name and the time
there; a sentence that counts them ("4 people in 4 places · night for 1 · 2 whose city gives no time zone ·
1 without a city"); and under the map a line a place, earliest hour first, with who is there. Pressing a line
opens the first person in it; Escape or **Back to one person** goes back. A city the Clock's list cannot put on
the map is listed without a point. A city that gives no time zone is listed after the others, without a point
or a time, saying a large city nearby gives their time. A name is never laid over another place's point: with
no room left, the name is dropped and the point stays.
The map is the part Connections draws on too (`shell/Parts/WorldMap.qml`); nothing is asked of anyone.
In a window wide enough for both (1400 and up, a full screen), the map stays
beside the person's page and the button is not shown.

**With nobody kept** there is one page: what People is for, **Add a person**
and **Bring people in from a vCard file**. **With a file it cannot read** it
says so and lists no one; nothing is written until the file is mended or
moved away.

The keyboard: the field has the keys when the window opens. The arrows walk
the list, Return opens the person, Tab goes from field to field in the form.
Ctrl+F returns to search, Ctrl+N adds a person, and Ctrl+E edits the selected
person. While editing, list navigation and these shortcuts leave the draft
alone. An outside request to open a person waits for the form to close.
Esc steps back one thing at a time: out of "Remove?", out of the form, from a
person to the list (narrow), then it clears what was typed. A page that is
not on show never holds the keys.

## The time where someone is

The city is looked up in the zone table (`takumi setup zones`) and in Takumi's own table of cities
(`default/clock/cities.tsv`: the big cities of every continent, every capital and the places people travel
to, biggest first), through `clock_match` in `lib/clock.sh`: a city or another name it goes by ("Bombay",
"Bengaluru"), with or without its accents, a country with one zone ("Japan"), or a zone's own name
(`Europe/Lisbon`). Only a name the tables know whole is sure, and its zone is kept with the person. A town
written in pieces ("Ikeja, Lagos, Nigeria") is tried whole, then piece by piece. Otherwise the city is kept as
written, without a time, and saving says why: "Brazil has several time zones: try São Paulo, Recife, Fortaleza
or Salvador" (the biggest cities first), "no time zone found for Tok: did you mean Tokyo?" when it only starts
a name, or "no time zone found for Sintra: a large city nearby gives their time". A person's town is never sent
anywhere to be looked up.

The list carries each zone's seconds east of UTC, and the window works the
time out from its own clock every few seconds, so nothing runs each minute.
The list is read again every five minutes, for summer time and for the date.

## Birthdays

Kept as `YYYY-MM-DD`, or `--MM-DD` without the year. How far it is counts
whole days from today's date here. Someone born on 29 February has their
birthday on 28 February in a year without one. "Turns 37" needs the year.
The list shows a birthday within seven days; on the day itself the line is
amber, the colour for what waits on you ([design-language.md](design-language.md)).

## Photos

A person's photo is a copy of the picture you choose, kept as
`~/.config/takumi/people/photos/<id>.jpg`, `.png` or `.webp`; the picture
chosen stays where it was. `takumi people photo <id> [file]` sets it (without
a file the chooser asks, opening in Pictures) and `takumi people photo <id>
--remove` takes it off. What a file is is read from its first bytes, never
from its name: a JPEG, PNG or WebP of 8 MB at most, and anything else is
refused with a line saying so. The copy is yours alone (0600, the folder
0700) from its first byte and renamed into place; a new photo takes the old
one's place, and a person's photo goes when they are removed. The file of
people holds no picture and no path: a person has a photo when the file named
for their id is there.

`takumi people list` gives each person `photo`, the whole path or `""`, and
`photoAt`, the file's time and size, which changes when the picture does. The
window (`shell/apps/People/Portrait.qml`) loads `file://<photo>?v=<photoAt>`, at
twice the circle's size and no larger, cut to fill the circle
(`shell/Parts/Picture.qml`); with no photo, and until one has loaded, the circle
holds the first letters of the name on grey. Without a GPU that cut draws
nothing, so there a canvas draws the middle of the picture inside a round one.

## vCard files

Both ways follow [RFC 6350](https://www.rfc-editor.org/rfc/rfc6350).

**Out** is vCard 4.0 in UTF-8: every line ends CRLF, a line longer than 75
octets continues on the next after a space and is never cut inside a
character (section 3.2), and backslash, comma and line end are escaped in
text, a semicolon inside the address too (section 3.4). A card has `FN`, and
where they are kept `TITLE` (the role), `EMAIL`, `TEL`, `BDAY` (`19900314`,
or `--0314` without the year, section 4.3.1), `ADR` with the city as its
locality, `TZ`, `CATEGORIES` (the groups), `NOTE`, `X-TAKUMI-HANDLE` (the
handle; section 6.10 allows private properties) and, for someone with a
photo, `PHOTO` as a `data:` address holding the picture in base64 (section
6.2.4), folded like any line. There is no `N`: 4.0 does
not require it, and People keeps a name whole, not in parts. One person goes
to `~/Downloads/<name>.vcf`, everyone to `~/Downloads/People <date>.vcf`,
never over a file ("… 2.vcf").

**In** reads version 3.0 and 4.0 cards in UTF-8, one or thousands, as a phone
or an address book on the web writes them. Folded lines are joined by octets
first. Of each card it takes the name (`FN`, or `N` put together), the
preferred or first `EMAIL` and `TEL`, `TITLE` and the first part of `ORG` as
the role, `BDAY` (a time on it is dropped), the locality of `ADR` as the
city (its pieces kept apart by commas; the region, else the country, when the card has no locality), `TZ`
when it names a zone, `CATEGORIES`, every `NOTE` and
`X-TAKUMI-HANDLE`, and a `PHOTO` that holds its picture: 4.0's `data:`
address or 3.0's `ENCODING=b`, kept when it is a JPEG, PNG or WebP of 8 MB at
most. A `PHOTO` that is an address on the web is left out: nothing is
fetched. Without a `TZ`, the zone comes from the locality, else from the region, else from a country with
one zone, as above. Every other `TEL` goes into the notes, each with what the card calls it: "Other numbers:
home 01 555 0102, work +234 1 555 0101" (a number the same as the phone, digits aside, is not said again).
Other properties (street addresses, the region and the country once the zone is found) are not kept. A card
without a name, or of another version, is left out and counted.

A card for someone already here is merged, not doubled: the same name
(accents and capitals aside) and no email or number that differs from the
one kept. A merge fills in what the kept person lacks, a photo too, and
changes nothing they have. The answer counts it all: "Added 2 people · 1 filled in · 3 were
here already · 1 card left out: no name, or not vCard 3.0 or 4.0".

## In the Palette

`takumi palette people <query>` prints rows ([palette.md](palette.md)) for a
person named by the search, three people at most: the person (opens People at
them), **Email Ana Silva** and **Copy Ana Silva's number**. "birthdays" lists
the ones in the next thirty days. A name is matched without accents or
capitals, by its start or by the start of each word typed.

The Core asks it for every search of two letters or more (its line in
`shell/Core/Providers.qml`).

## How it works

The window (`shell/apps/people.qml`, `shell/apps/People/`) only shows and
asks; `lib/people.sh` does the work, through these commands, all hidden:

```
takumi people open [id | --where]       the window; open already, it shows that person; --where: on the map
takumi people list                      one JSON line: {format, offset, today, people: [...], problem}
takumi people save [--json] < person    a new person, or with an id a change; the person is JSON on standard input
takumi people remove <id>
takumi people pin <id> on|off
takumi people email <id>                xdg-open mailto:<their address>
takumi people copy <id> email|phone|handle   through wl-copy's input
takumi people photo <id> [file]         their photo from a picture; without a file, the chooser asks (Takumi's)
takumi people photo <id> --remove       their photo taken off
takumi people export [--stdout] [id]    a vCard file in Downloads: one person, or everyone
takumi people import [file.vcf]         without a file, the chooser asks (Takumi's)
takumi palette people <query>           the Palette's rows
```

A person's details reach a command on its standard input or are read from
the file by id; none is ever an argument, so none shows in the list of
processes. `save` changes only the fields its object names: the others, and
anything else the kept object holds, stay.

| Exit | Means |
|---|---|
| 0 | done; the last line says it in words |
| 1 | the file could not be written, or wl-clipboard is missing |
| 2 | usage, not a person, or no such file |
| 3 | nothing chosen, no chooser, or nothing opens links |
| 4 | no such person; already here; nothing kept there; nobody in the file |
| 5 | no name, not a birthday, not a vCard file in UTF-8, or not a JPEG, PNG or WebP picture of 8 MB at most |
| 6 | the file is not a list of people: it is left exactly as it is |

### The file

```
~/.config/takumi/people/people.json    the people: a JSON list, one object each
~/.config/takumi/people/photos/        a person's photo: <id>.jpg, .png or .webp
~/Downloads/<name>.vcf                 a person saved as a vCard; People <date>.vcf for everyone
```

Each object has `id`, `name`, `role`, `email`, `phone`, `handle`, `city`,
`zone`, `birthday`, `group`, `pinned` and `notes`. The folder is yours alone
(0700) and so is the file (0600) from its first byte: it is written under a
mask, whole, into a new file beside it, which then takes its place, so a
reader sees the old list or the new one and never half. Two programs
changing it in the same instant are not held apart: the later one wins.

People first kept this file at `~/.local/share/takumi/people.json`. That
folder is Takumi's own checkout ([where-things-live.md](where-things-live.md))
and a reinstall replaces it whole, so the first reading moves the file to
`~/.config/takumi/people/`, byte for byte, and removes the old one only once
the new one is in place. With a file in both places the new one is used and
the old one is left alone.

A file that is not one JSON list of objects is never written over: every
command that would change it stops with 6 and the window says so. An empty
file is nobody. A person without an `id`, or with one another person has, is
given `p<place in the list>` at every reading, the same each time, until the
next change writes it down. A new id is eight hex digits no one else has.

## Not here

Calling (no `tel:` app is part of Takumi), more than one email or number a
person, cropping a photo or making it smaller (the picture is kept as it
is and cut to the circle when shown), syncing with an address book elsewhere (CardDAV), and
birthdays in Today or as reminders: Today reads `takumi clock today`, and a
reminder is a systemd timer that would have to follow every change here.

## Tests

`./test/run people` ([testing.md](testing.md)).
