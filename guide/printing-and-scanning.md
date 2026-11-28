# Printing and scanning

This page covers setting up a printer, printing, and scanning a page. There is
no printer settings window and, for a printer made in the last ten years or
so, no driver to download. Press `Super+Space` and type `printer`, `print` or
`scan`: the Palette lists the printers set up here, the ones it can see, and
scanning when a scanner answers.

| | Mac | Windows | Takumi |
|---|---|---|---|
| Add a printer | Printers & Scanners | Printers & scanners | `printer` in the Palette, Enter on "Add …" |
| Print | File › Print | File › Print | Print in the app |
| Scan a page | Image Capture | Windows Scan | "Scan a document" in the Palette |

## Add a printer

Turn the printer on and connect it to the same network, or plug it in by USB.
Type `printer` in the Palette. Looking for printers takes a few seconds, so
"Looking for printers…" shows until it is done. Then each printer it found
has a row:

- "Add EPSON ET-2850 Series" with "On this network · Enter sets it up".
- "Add Brother HL-1110 series" with "Plugged in by USB · Enter sets it up".

Press Enter. The Core says "Setting up HP LaserJet M110w…", then "HP
LaserJet M110w is ready to print". Most printers made since about 2015 need
nothing else. The first printer you set up becomes the one apps print to.

A printer that needs a driver gets the closest one this computer has,
offered in words: "HP LaserJet 1020 needs a driver. Use “HP LaserJet 1020,
hpcups 3.22.10”?" Enter takes it; Esc offers the next one, three at most.
When there is none, the Core says the printer needs a driver this computer
does not have.

### A printer that does not show up

A printer on another network, or one that does not announce itself, is added
by its address. Choose "Add a printer by its address" and type it, for example
`192.168.1.20`.

## Print

Choose Print in the app, the way you do on a Mac or a Windows PC. The app's
print dialog lists your printers and holds the options: two-sided, paper size,
colour. Takumi has no rows for those. `Super+P` does not print: it shows
everything you copied.

When a document is done, the Core says "Printed · Quarterly report.pdf · HP
LaserJet M110w". It also tells you, once each, when the printer needs you:

- "HP LaserJet M110w is out of paper · add paper and it goes on by itself"
- Paper is stuck, a cover is open, out of toner, low on ink
- "Office Color is offline · turn it on; your document waits for it"
- "Could not print", when the printer gave up on a document

A printer that is off or asleep keeps your document and prints it when it
wakes, without holding up the ones after it.

## See how your printers are

Type `printer`. Each printer set up here says how it is, in words: Ready,
Printing, Out of paper, Paper is stuck, Out of ink (or toner), A cover is
open, Offline, Paused, Stopped. "Ready · low on toner" still prints.

- Enter on another printer makes it the one apps print to.
- Enter on a stopped one ("Offline · Enter starts it again") starts it again,
  so what waits for it prints.
- Type `test page` for "Print a test page on …".
- Type `remove printer` for "Remove …", which asks before it removes the
  printer and the documents waiting for it. You can set it up again later.

## Scan a page

Put the page on the scanner, type `scan` and choose:

- **Scan a document**: one page at 300 dpi, in colour, as a PDF.
- **Scan a photo**: a PNG picture, every detail kept.

The scan lands in Documents, named by the date and time, such as `Scan
2026-11-09 14-32-05.pdf`. The Core says "Scanned"; pressing the notice opens
it. Scanners on the network work without a driver.

From a terminal: `takumi scan` or `takumi scan png`.

## Not there yet

- Scanning several pages into one PDF, and making scans searchable.
- Adding or removing printers from an account that is not an administrator.
- Two identical printers on one network show with the short tag they
  announce, such as `[4C1A2B]`, which is all that tells them apart.

## From a terminal

```
takumi printer                       the printers, how each one is, the default
takumi printer add 192.168.1.20      set one up by its address
takumi printer default "<name>"      the one apps print to
takumi printer test "<name>"         a test page
takumi printer remove "<name>"       remove it
```
