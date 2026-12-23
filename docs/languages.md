# Languages

Your apps can speak your language. Type "language" in the Core and the
Palette shows the language in use, the way dates and numbers are written,
and the languages most people choose. A language's name finds it, in English
or in its own words: "german", "deutsch", "日本語".

Takumi speaks eight languages of its own: English, Spanish, French, German,
Portuguese (Brazil), Japanese, Chinese (Simplified) and Swahili. In those,
the setup screens, the login screen, the Lock, Quick settings, Today, the
Core's decks and cards, the Palette's own words and its rows' titles and
summaries, the Core's conversations, and all of Takumi's own apps follow
the language too, dates included. Each catalogue holds about 5,100 sentences.
In any other, Takumi's own words stay English, and the language row says so.
"Takumi's own words", below, says how they work and how to add a language.

Keyboards and typing Japanese, Korean or Chinese are in
[harmony-keys.md](harmony-keys.md), "Layouts and input methods".

## What you see

| Row | Says | Enter |
|---|---|---|
| Language: English (US) | Enter to change; for a language Takumi does not speak, "Enter to change · Takumi's own words stay English for now" | asks "Which language?" in the Core |
| Formats: United States | 12/31/2026 · 1,234.56 · Letter paper · Enter to change | asks "Formats of which place?" |
| English (UK), Portuguese (Brazil), … | its own name, "português (Brasil)", or "In use" | uses it from your next login |
| Formats like the language, English (US) | only while the formats are set apart | puts them back with the language |

"language" alone lists twenty-one languages: English (US and UK), Spanish
(Spain and Mexico), Portuguese (Brazil and Portugal), French, German,
Italian, Dutch, Polish, Swedish, Turkish, Russian, Ukrainian, Arabic, Hindi,
Japanese, Korean and Chinese (China and Taiwan). Any other is a name away:
every language glibc can make is there. "formats" with a country finds that
country's formats: "formats germany" shows "Formats: Germany".

## Changing the language

Enter on a language runs `takumi language set` as a conversation in the
Core. A name that fits several asks again with them: "Several match:
Portuguese (Brazil), Portuguese (Portugal). Type more, like a country".
Then it asks for your password once, in the Core, and:

1. makes the language ready when this computer has never used it: its line
   in `/etc/locale.gen` is turned on and `locale-gen` runs;
2. hands it to systemd-localed, which writes `/etc/locale.conf`;
3. gets Firefox's and LibreOffice's language packs when they are installed
   (`firefox-i18n-pt-br`, `libreoffice-fresh-pt-br`; the language's own
   pack when its country has none, `firefox-i18n-de`).

The Core says "Your apps and Takumi speak Portuguese (Brazil) from your next
login." For a language Takumi has no words in, it says "Your apps speak Dutch
(Netherlands) from your next login. Takumi's own words stay in English for
now." Apps read the language when
they start, so the open ones keep theirs until you log out. Without the
internet the packs cannot come: the language changes all the same, and the
Core says Firefox and LibreOffice follow once it runs again online.

The language is the computer's, so the login screen and every account on
it follow.

Setup asks the language first; the setup disc writes `/etc/locale.conf`
for it ([setup.md](setup.md)).


## Formats

Dates, times, numbers, money, paper and units (`LC_TIME`, `LC_NUMERIC`,
`LC_MONETARY`, `LC_PAPER`, `LC_MEASUREMENT`) change together, apart from the
language: English menus with dates written as in Germany. The formats row
shows how they write the last day of 2026, a number and the paper size.
Choosing a new language keeps formats you set apart; choosing the language's
own formats puts them back with it. Other apps write the names of days and
months in the formats' language, since glibc keeps the names with the date
formats; Takumi writes them in the language of the sentence they stand in
(`Words.date` in QML, `words_day` and `words_weekday` in bash), so German with
the formats of the United States says "am Samstag um 3:00 PM".

Takumi's own windows and commands write numbers as the formats do when those
are set apart, and as the language does when they are not: `1.5 GB` is
`1,5 GB` in German and `1,5 Go` in French, `1,234` is `1.234` and `1 234`,
and a percent sign stands where that language puts it (`40%`, `40 %`). A
number and its unit are joined by a space no line breaks at, so "34" never
ends one line with "mph" on the next. In QML that is `Words.figure(value[,
places])`, `Words.count(value)`, `Words.percent(value[, places])`,
`Words.size(bytes)` and `Words.sizeSaid("1.5 TB")`, for a size a tool wrote;
in bash `words_figure`, `words_size`, and `words_marks` with `words_join` for
a library that hands its marks to `jq` (`lib/words.sh`). A screen or a command
never puts a decimal point or a unit on by hand. What keeps the point: the
Calculator, whose lines are a language of their own, a terminal's line that is
still an English sentence, Drop's page on the phone, which is in English, and
numbers meant for a program, in JSON and in arguments.

## Commands

```
takumi language                     the language and the formats in use
takumi language set [<code>]        the language from your next login; asks which without a code
takumi language formats [<code>]    dates, numbers, money and paper apart from the language
takumi language list [<words>]      every language this computer can speak, by name
```

A code is glibc's (`de_DE.UTF-8`, `hi_IN`) or the way people write it
(`de-DE`, `de`). `takumi language set` and `formats` are conversations
(`lib/core.sh`); their exit status says what happened and their last line
says it in words:

| Exit | Means |
|---|---|
| 0 | done, or already so |
| 2 | not a usage they know |
| 3 | an answer or the password was needed and none came; nothing changed |
| 5 | not a language this computer knows |
| 1 | anything else; nothing changed |

## How it works

The names come from glibc itself. `/usr/share/i18n/SUPPORTED` lists every
locale it can make, and each one's source in `/usr/share/i18n/locales/`
names it in English (`LC_IDENTIFICATION`) and in its own words
(`LC_ADDRESS`). They are read once into
`~/.cache/takumi/languages-1.tsv`, and again when glibc's list changes.

When the language is made and nothing is to be installed, `localectl
set-locale` asks polkit, and the Core asks for the password ("Changing the
language needs your password", [approvals.md](approvals.md)). When there is
more to do, one password through `sudo` covers it all: `/etc/locale.gen`
(written whole through `tee`), `locale-gen`, `localectl` and `pacman`. What
they print goes to `~/.local/state/takumi/language.log`.

`localectl set-locale` replaces every variable at once, so the command hands
it the whole set: the new `LANG`, the formats set apart, and anything else
already there. A new language drops `LANGUAGE` and `LC_MESSAGES`, which
would speak over it.

In a few languages a to z is not the plain alphabet: Latvian files y beside i,
so `[a-z]` in bash, grep and sed leaves out y. The router looks once, and
where that is so it runs commands with the plain order (`LC_COLLATE=C`); dates,
numbers and words stay in your language.

At every login `takumi-session` reads `/etc/locale.conf` and gives it to the
session's service manager, before the shell starts. The shell, and every app
it opens, take the language from there, even when a login follows a change
so quickly that the last session's manager is still running.

## Takumi's own words

What Takumi itself says, in the shell and in the commands, comes from one
catalogue per language, read the same way by both.

**The catalogues.** `default/words/<code>.json`, installed in
`/usr/share/takumi/default/words/`. The key is the English sentence exactly
as the code writes it; the value is the translation:

```json
{
  "_review": { "Mirror": "Quick settings label: mirror the screen, or a verb?" },
  "Connected to {name}": "Verbunden mit {name}",
  "Locked for {n} minutes": { "one": "{n} Minute gesperrt", "other": "{n} Minuten gesperrt" }
}
```

- English needs no file: it is the keys. A sentence a catalogue lacks, or a
  language with no catalogue, is said in English.
- `{name}`, `{n}`, `{percent}` are filled in by the code, with the same
  braces in bash and QML. A translation keeps every placeholder of its key
  and adds none.
- A date in words is `Words.date(day, "ddd d MMM")` in QML: the form as
  English orders it, said in the language's own order and names ("Di. 22.
  Dez.", "12月22日(火)"; `inOrder` in `shell/Look/Dates.js`), a month with its
  year (`"MMMM yyyy"`) too: "Dezember 2026", "2026年12月". `Qt.formatDate`
  with a form written out is always English, and `test/qml` refuses it. The
  first day of the week and the 12 or 24 hour clock follow the formats.
- A date that is typed is read back the same way: `Words.day(text)` gives
  `2026-12-22` for "22 December", "22. Dez.", "22/12", "12月22日", and for
  "tomorrow" or a weekday in your language, or `""` when it is no day
  (`plain` in `shell/Look/Dates.js`, checked by `test/look`). The commands keep reading what they always read; the window
  hands them the plain date. In a terminal, dates are still typed in English.
- A sentence with a number is kept under its English "other" form, as
  `one` and `other`. One is n = 1, except French and Portuguese (Brazil),
  where 0 is one too, as in [CLDR's plural rules](https://www.unicode.org/cldr/charts/latest/supplemental/language_plural_rules.html);
  Japanese and Chinese have only `other`.
- `_review` names sentences a native speaker should check, and why. Keys
  that start with `_` are notes, never words.

**Which language.** `LANGUAGE` (its first), `LC_ALL`, `LC_MESSAGES`, then
`LANG`, the order gettext reads them in; the session gets them from
`/etc/locale.conf` ([above](#how-it-works)), the login screen reads them from
there when it starts. `pt_BR.UTF-8` finds `pt_BR.json`, then `pt.json`; none,
English. `TAKUMI_LANGUAGE` comes before them all (the tests set it to `en`).
The language is the computer's; there is no per-account choice yet.

**Commands.** `lib/words.sh` (`lib/core.sh` reads it in):

```bash
words "Connected to {name}" name="$ssid"             # a line, in the language
words -v line "Joining {name}…" name="$ssid"          # into $line, no process
words_n "$n" "{n} update is waiting" "{n} updates are waiting"
words_day "$epoch"                                    # "22 Dec", "22. Dez", "12月22日"; with `year`, the year too
words_day "$epoch" long                               # "Tuesday 22 December", "Dienstag, 22. Dezember", "12月22日 火曜日"
words_weekday "$epoch"                                # "Tuesday", "Dienstag"; with `short`, "Tue", "Di"
words_as_is unit "GB"                                 # a word handed on: "Go" in French, or as it is
```

What a command puts together from pieces is said through words too, so each
language can order and join them its own way: `{list}, {next}`, `{said}. {next}`
(a full stop is 。 in Japanese), `{n}%` (a narrow space before it in French),
`{name}: {why}`.

Every Core line (`core_note`, `core_done`, `core_ask`, `core_confirm`, …),
every `takumi notice` title and detail, and every ABOUT block's `title` and
`summary` in `takumi --manifest` is looked up whole, so a fixed sentence
needs nothing more; one with a name or a number in it is written with
`words`. `notify-send` looks nothing up: a message sent straight with it, and
the words on its buttons, go through `words` too. The name a message comes
under stays Takumi's English one ("Reminder", "Focus"), which is what do not
disturb and Today go by, and the shell says it in the language
(`Faces.sender`). `test/said.py` reads every message as bash would split it:
`whole` lists the sentences handed over whole, which every catalogue should
have, and `by-hand` the ones joined to a name or a number in English, which
`test/words` refuses. A catalogue is read from a copy compiled for bash
(`~/.cache/takumi/words/<code>/`, which `jq` writes when the catalogue is
newer), so a lookup starts no process: Palette providers run on every key. The
copy is in 64 parts, by how many of a few letters a sentence has, and a command
reads only the parts its own sentences are in: reading 6,500 sentences to say
three took most of a small command's time. In English nothing is read at all.

**The shell.** `shell/Look/Words.qml`, a singleton beside Style and Theme
(apps reach it through their `Look` link), reads the catalogue once with a
`FileView` and answers `Words.tr("Search languages")`,
`Words.tr("Takumi starts in {language}.", { language: name })` and
`Words.n(count, "Locked for {n} minute", "Locked for {n} minutes")`. Its rules
are `shell/Look/Words.js`, plain JavaScript that `test/words` runs under
node against the same cases as the bash. A binding that calls `tr` follows
the catalogue, so setting `Words.language` changes every word on the screen
at once, without starting the shell again.

**The setup disc.** The language page sets `Words.language` as a language is
picked, so the setup's own words change at once; for a language Takumi does
not speak they stay English and the page says so. The installer's steps
("Copying Takumi") are sent in English and said through `Words` on the
screen. The first guess, from the firmware's language, already speaks it.

**Words that get longer.** German and French run a third longer than
English. Labels in fixed places shrink a little rather than overlap: Quick
settings' names and details under their discs, and the capture row, whose
capsules share the width by the length of each word in the language. The
setup's titles, lines and buttons wrap. In the apps and the Core's decks,
lines and details wrap and their rows grow; rows of buttons flow onto a
second line; a word in a fixed place (a deck's tile, a window menu's
choice, a verb in Capture Studio's pane) shrinks to 12 px (`Style.micro`) before
anything is cut.

### Adding a language, or a sentence

1. Copy a catalogue to `default/words/<code>.json` (glibc's code: `it`,
   `nl`, `ko`, `zh_TW`), translate each value, and keep each `{placeholder}`.
   Plurals take the forms the language has; `lib/words.sh`'s `__words_one`
   and `Words.js`'s `isOne` say which numbers are "one", and a language with
   other rules (Russian, Polish: one, few, many) is added to both first.
2. Put what you are unsure of in `_review`.
3. Run `./test/run words`: it fails on a key the code no longer says, a
   placeholder that differs, or an empty value, and counts what each
   catalogue still lacks (`TAKUMI_WORDS_LIST=1` lists it). More than 100
   lacking fails too, so a window never drifts back into two languages.

What a command says for a terminal or an agent stays English there, and the
window that shows it says it again in the language: `shell/Look/Events.js`
does this for `takumi calendar list` ("Every weekday", "Turns 40"), with
`Words` handed in as `W`. The Palette's live rows (`commands/palette/`) are
written in English too, and `Providers.qml` says a title or a line under it
in the language when it is a whole sentence the catalogue has, and says a line
of parts joined by " · " part by part; one with a name or a number joined into
it is still English unless its command uses `words`, and a title of one word
stays as it came, since it may be a name. The tables of keys and settings go
through `words_as_is` as their rows are made. An app to get
(`install/shelf.tsv`) keeps its maker's name, and its line is in every
catalogue; the Palette finds it by its name whatever the language. `test/said.py rows` lists the whole ones, wherever they stand in a
row's `if … then … else`, and `rows-by-hand` the joined ones. A row said
through `words` keeps its English search words in `keywords`.

An app is listed under its own name in the language: `commands/palette/index`
reads `Name[de]=` and `Comment[de]=` from its desktop entry, as the
[specification](https://specifications.freedesktop.org/desktop-entry-spec/latest/localized-keys.html)
has it, and a Takumi app's name and comment through `Words`. The English name
still finds it.

A new sentence in the shell is written `Words.tr("…")`; in a command, a
fixed one in a Core line needs nothing, one with a value is
`words "… {name} …" name="$value"`. The English stays byte for byte what it
was, so the tests that read it keep passing. A sentence with no translation
yet is said in English until a catalogue has it. A sentence with a double
quote in it is written in single quotes in bash (`words 'Type "sound"'`):
`test/words` finds each key in the source as it is written, and `\"` is not
`"`. A whole sentence is a key, never pieces joined: "{name} is on the right
of {other}", not "{name} is" and "on the right of {other}", since other
languages put the words in another order.

One English word with two meanings is two keys, since only English says both
the same way: the way on in Files is "Forward", not "On" (switched on); ruled
paper is "Ruled", so "Lines" can be how many a file has; the short names of
the days come from the locale (`Words.date(day, "ddd")`), so "Sun" is the
star. When a one-word label is reused, look at what it says in German and
Japanese in the new place.

A reason one function hands to another is a sentence too: why a password is
asked, why the assistant could not answer, what a card says. The function that
makes it uses `words -v`, so it can hold a name; one it only passes on is looked
up whole where it is shown. `test/said.py` follows a text through such
functions, reads the lists in a heredoc, and lists what it finds with the rest.
A plain line a command prints in the Core is looked up whole as well.

A name the shell picks from a table (`Words.tr(sectionNames[kind])`) is a
heading on the screen: `test/words` reads the table and wants every one of
its names in every catalogue, with no allowance.

`test/words` also keeps the first screens whole: the setup screens, the login
screen and the Lock may not write a sentence out instead of through `Words`
(a line the code means to keep, such as a name from glibc, says
`// words: …` and why).

## Not yet

- Takumi's own words in a language with no catalogue, and in right-to-left
  languages (Arabic, Hebrew, Persian, Urdu): the shell's layouts do not turn
  around yet, so they get no catalogue until they do.
- Every sentence. What the shell and the commands mark for translation is in
  all seven catalogues, and so is every short message in the Core. Still
  English: about 110 of the Palette's rows, put together from pieces
  (`python3 -I test/said.py rows-by-hand`: displays, drives, keyboards,
  sound); the themes' own one-line descriptions; about 120 lines a
  conversation in the terminal says with a name or a number in them; some words a few libraries hand on (`lib/share.sh`,
  `lib/update.sh`), so a translated line can carry an English part; the names
  of cities and keyboard layouts; some lists joined with "and"; and what other
  programs say (polkit, pacman, the assistant).
  `TAKUMI_WORDS_LIST=1 test/words` lists the command lines that pass on a
  sentence built elsewhere.
- Words a person types back stay English inside a translated sentence:
  `here`, `last`, "first 30 seconds", schedule words like `daily`, the
  word that confirms erasing a drive.
- The window titles of Takumi's apps stay English, since the Core finds an
  app's window and icon by its title.
- Search words in the language: a Palette row is found by its translated
  title and summary, and by its English words.
- A language for one account only: the language is the computer's.
- Spelling dictionaries for LibreOffice and Firefox (`hunspell-*`).
- Apps from Flathub keep the languages they were installed with until
  Flatpak's own list of languages includes the new one.

## Testing

`test/language` runs on any machine against a fake glibc, systemd-localed,
`sudo` and `pacman`: names in English and in their own words (escaped ones
too), a language picked from what is typed, codes in every usual spelling,
the locale made first when it must be, with one password, the language
packs, the formats kept apart, every exit code, the conversation's lines,
and the rows. `test/words` checks Takumi's own words and every catalogue
(above). Changing the language for real is checked in the VM: the password
in the Core, `locale -a`, `/etc/locale.conf`, an app and the Core in the new
language after logging out and in, and the setup disc switching its words
as a language is picked.
