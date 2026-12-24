# Folio KJV

Open **Folio KJV** from the Palette or run `takumi kata bible`. The reader
and text ship together. No account, model or network connection is required.
Find a passage with Ctrl+F, for example `1 John 4:8`, `Psalm 23` or a phrase.
Enter opens an exact reference or a single match. For several matches use
the arrows and Enter. Ctrl+L focuses the book list. Use Up and Down to
choose a book, then Right to enter its chapters. Move with the arrows,
press Enter to read or Escape to return to your passage. Alt+Left and
Alt+Right move between chapters while reading.

Press a verse number or use Ctrl+D to toggle a bookmark. After scrolling,
Ctrl+D marks the verse at the top of the page. Press Ctrl+K and
type `bookmarks` to jump back. The same menu changes the type size.
The installed reader keeps its own reading position, bookmarks and type size
in `~/.local/share/takumi/folio/state.ini`. It leaves personal projects alone.

## Make your own edition

Run `takumi kata project new "My reader" --bible` and open
`takumi kata open project:my-reader`. This gives you a separate, editable
copy with the full text and no private state. In **Refine**, describe what
to change. Review the new files before running them. The original reader
continues to receive system updates. A copy keeps its own settings.

## Source and verification

The [reader source](../../../default/kata/folio) began as a description
of an offline reader with a book index, chapter navigation, exact and phrase
search and a remembered place. A second agent edited that project through
Kata to add bookmarks, command search and narrow layouts. The shipped code
also includes fixes made after testing and a system launcher.

The [standardized 1769 KJV](https://ebible.org/eng-kjv/copyright.htm)
comes from the CrossWire Bible Society and eBible.org. See the publisher’s
notice on UK printing and imports. The converter selects Genesis through
Malachi and Matthew through Revelation from the
[verse archive](https://ebible.org/Scriptures/eng-kjv_vpl.zip).
It keeps paragraph marks and brackets. The reader contains 66 books,
1,189 chapters and 31,102 verses.

From the repository root, run `node docs/examples/folio/verify.cjs` to
look up every verse and check ranges, searches, bookmarks and navigation.
To reproduce the bundled data, supply a local copy of the archive to
`python3 docs/examples/folio/build-bible.py eng-kjv_vpl.zip --output copy.json`
and run `cmp copy.json default/kata/folio/bible.json`. Omitting the archive
argument fetches it. The converter checks the verse file digest before writing.
