# Documents

Signing a PDF, the job a lease, a school form or a job offer asks for in
the first week, without printing it or opening an app.

## Signing a PDF

"Sign a PDF" in the Palette (or "sign", "signature", "contract", "form")
is a conversation in the Core. "sign lease" finds the PDFs whose names
hold "lease" in Downloads, Documents and on the Desktop, newest first, as
"Sign lease.pdf" rows that start on that file (`takumi palette files`).

1. **Which PDF.** The PDF you copied in Files (`Super+C`) is offered
   first ("Sign lease.pdf, the PDF you copied?"), then the newest PDF in
   Downloads ("Sign lease.pdf, the newest PDF in Downloads?"). A no opens
   the file chooser in Downloads; the Core steps aside for it.
2. **Your signature.** The first time: "Draw your signature with the
   mouse, the touchpad or a pen? Esc types your name instead". Enter opens
   the signature pad over the screen in front; Esc asks for your name and
   sets it in an italic serif. Either is kept in
   `~/.local/share/takumi/signature.png`. The next time the question is
   "Use your saved signature?", and a no makes a new one in its place.
   A signature drawn in [Sketch](sketch.md), with more room and a pen's
   pressure, is kept the same way: Use it › Make this my signature.
3. **Where.** "Put it at the bottom right of the last page, page 3?" Enter
   does that. A no asks which page ("1 to 3, or last") and which corner
   ("bottom right, bottom left, top right or top left"; anything with "top"
   is at the top, with "left" on the left).
4. The signed copy is `lease (signed).pdf` beside the original, then
   `lease (signed 2).pdf`; nothing is ever written over, and the original is
   never changed. A folder that cannot be written to (a phone, a read-only
   drive) sends it to Downloads. It opens in Papers to look at, and the Core
   says "Signed at the bottom right of page 3: lease (signed).pdf, beside the
   original".

The signature sits half an inch in from the edges of the page as it is
seen, a turned page included, at most 6 cm wide and 2.25 cm tall.

### The signature pad

`shell/Core/SignaturePad.qml`: one window on the overlay layer over the
screen in front, the screen dimmed behind a sheet with "Sign here", a white
paper with a line and a × to sign above, **Clear** and **Use this
signature**. The paper is white whatever the theme, as the page the
signature goes on; the ink is a dark blue-black, the same as a typed
signature. Enter uses it, Delete clears it, Esc puts it away (and nothing is
signed). The ink is saved as a PNG with nothing behind it, at twice the size
it shows so it prints sharp, then cut to the ink with ImageMagick.

`takumi pdf sign` shows it through the shell's `signature` target
(`qs -c takumi ipc call signature draw <png> <output>`) and asks
`signature progress` until it says `done` or `cancelled`. A shell that cannot
show it (no shell, an older one) answers otherwise, and the conversation asks
for your name instead.

### A drawing instead of the signature

"Put a drawing into a PDF" in the Palette (`takumi pdf stamp`), or Use it ›
Put into a PDF in [Sketch](sketch.md), puts a drawing where the signature
would go: a diagram on a form, initials, a stamp. The drawing is the one
Sketch handed over, else the newest sketch in `~/Pictures/Sketches` (its ink
alone, on nothing), or a picture named on the command line. Then it is the
same conversation as signing, in its own words: "Put the drawing on
lease.pdf, the newest PDF in Downloads?", the page and the corner, and the
copy `lease (with drawing).pdf` beside the original. The saved signature is
neither asked for nor touched. A drawing may be larger than a signature: up
to 9 cm wide and 7 cm tall, and never more than 45% of the page's width or
40% of its height. Underneath it is `takumi pdf sign --stamp <picture.png>`.

### How it is stamped

[pikepdf](https://pikepdf.readthedocs.io/) (qpdf's library for Python)
opens the PDF and [Pillow](https://pillow.readthedocs.io/) reads the
signature. The signature goes onto the page as one image with its own
transparency (a soft mask), drawn last, over what is there. What was on the
page is wrapped in a `q … Q` of its own first, so nothing it leaves set moves
the signature. The page's visible box (its CropBox, else its MediaBox, either
inherited from the page tree) and its `/Rotate` decide where "bottom right"
is as you see the page. Nothing else on the page or in the file is touched.

Both come from Arch's `extra` repository (`python-pikepdf`,
`python-pillow`, in `install/packages/desktop.txt`). On a computer set up
before they were in that list, the first signing offers to install them,
with your password.

## Commands

```
takumi pdf sign [file] [--page <number|last>] [--corner bottom-right|bottom-left|top-right|top-left] [--new-signature] [--type <name>] [--stamp <picture.png>]
takumi pdf stamp [picture.png] [file.pdf] [--page <number|last>] [--corner …]
```

From a terminal or the assistant, a file with no flags signs with the
saved signature at the bottom right of the last page and asks nothing.
`--type "Aiko Tanaka"` makes the signature from a name (and keeps it);
`--new-signature` makes a new one in the conversation. `--stamp` puts a
PNG picture there instead (neither of the other two with it).

| Exit | |
|---|---|
| 0 | signed |
| 1 | it could not be signed |
| 2 | usage, not there, not a PDF, or a page it does not have |
| 3 | nothing chosen, no signature or drawing, or what it needs was not installed |
| 4 | the PDF is locked with a password |

The last line says what happened in words.

## Not yet

- A digital signature (a certificate that proves who signed): this is the
  picture of your signature, which is what most forms ask for. A PDF that
  already carries a digital signature loses it in the signed copy.
- Filling in a form's fields: Papers does that.
- Dragging the signature to an exact spot: it goes in a corner.
- A PDF locked with a password: it says so. Papers can open it with the
  password and print it to a PDF to sign.

## Testing

`test/pdf` runs with fake Python, the signature pad, the chooser,
ImageMagick and the clipboard: which PDF is offered, the signature drawn,
typed or kept, the page and corner asked and asked again, the copy beside the
original and never over another, a locked PDF, a failed stamp, the packages
offered, and the Palette's rows; a drawing in place of the signature, which
drawing `takumi pdf stamp` takes, and the signature left alone. Where a real
Python has pikepdf and Pillow it also stamps real pages, upright and turned,
and checks where the signature and a larger drawing landed.

The code: `commands/pdf/sign`, `commands/pdf/stamp`, `lib/pdf.sh`, `lib/files.sh`,
`commands/palette/files`, `shell/Core/SignaturePad.qml` and its IPC target in
`shell/shell.qml`.
