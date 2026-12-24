"""Rebuild the bundled KJV data from eBible.org, or from a saved VPL ZIP."""
import argparse
import hashlib
import io
import json
from pathlib import Path
import subprocess
import zipfile

URL = "https://ebible.org/Scriptures/eng-kjv_vpl.zip"
DIGEST = "75924cc273a68e7c890f819df17a3c2ecf70360da0acbbbb57e30b5724c6309a"
CODES = """GEN EXO LEV NUM DEU JOS JDG RUT 1SA 2SA 1KI 2KI 1CH 2CH EZR NEH EST JOB
PSA PRO ECC SOL ISA JER LAM EZE DAN HOS JOE AMO OBA JON MIC NAH HAB ZEP HAG ZEC MAL
MAT MAR LUK JOH ACT ROM 1CO 2CO GAL EPH PHI COL 1TH 2TH 1TI 2TI TIT PHM HEB JAM
1PE 2PE 1JO 2JO 3JO JUD REV""".split()
NAMES = (
    "Genesis|Exodus|Leviticus|Numbers|Deuteronomy|Joshua|Judges|Ruth|1 Samuel|2 Samuel|"
    "1 Kings|2 Kings|1 Chronicles|2 Chronicles|Ezra|Nehemiah|Esther|Job|Psalms|Proverbs|"
    "Ecclesiastes|Song of Solomon|Isaiah|Jeremiah|Lamentations|Ezekiel|Daniel|Hosea|"
    "Joel|Amos|Obadiah|Jonah|Micah|Nahum|Habakkuk|Zephaniah|Haggai|Zechariah|Malachi|"
    "Matthew|Mark|Luke|John|Acts|Romans|1 Corinthians|2 Corinthians|Galatians|Ephesians|"
    "Philippians|Colossians|1 Thessalonians|2 Thessalonians|1 Timothy|2 Timothy|Titus|"
    "Philemon|Hebrews|James|1 Peter|2 Peter|1 John|2 John|3 John|Jude|Revelation"
).split("|")
CHAPTERS = [
    50, 40, 27, 36, 34, 24, 21, 4, 31, 24, 22, 25, 29, 36, 10, 13, 10, 42, 150, 31,
    12, 8, 66, 52, 5, 48, 12, 14, 3, 9, 1, 4, 7, 3, 3, 3, 2, 14, 4,
    28, 16, 24, 21, 28, 16, 16, 13, 6, 6, 4, 4, 5, 3, 6, 4, 3, 1, 13, 5, 5, 3, 5, 1, 1, 1, 22,
]
EMPTY = set()
def convert(data):
    if hashlib.sha256(data).hexdigest() != DIGEST:
        raise ValueError("The publisher's text has changed. Review it before updating the digest.")
    books = []
    empty = set()
    previous = None
    for line in data.decode("utf-8-sig").splitlines():
        code, ref, text = line.split(" ", 2)
        if code not in CODES:
            continue
        chapter, verse = map(int, ref.split(":"))
        if code != previous:
            if len(books) >= len(CODES) or code != CODES[len(books)]:
                raise ValueError("Unexpected book " + code)
            chapters = []
            books.append({"name": NAMES[len(books)], "chapters": chapters})
            previous = code
        if chapter == len(chapters) + 1:
            chapters.append([])
        if chapter != len(chapters) or verse != len(chapters[-1]) + 1:
            raise ValueError("Unexpected reference " + code + " " + ref)
        if not text:
            empty.add(code + " " + ref)
        chapters[-1].append(text)
    count = sum(len(c) for b in books for c in b["chapters"])
    if [len(b["chapters"]) for b in books] != CHAPTERS or count != 31102 or empty != EMPTY:
        raise ValueError("Unexpected KJV chapter or verse counts")
    return books


def main():
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("zip", type=Path, nargs="?", help="Local eng-kjv_vpl.zip")
    args.add_argument("--output", type=Path, default=Path(__file__).with_name("bible.json"))
    options = args.parse_args()
    source = options.zip or io.BytesIO(subprocess.check_output([
        "curl", "-fsSL", "--proto", "=https", "--max-time", "90", URL
    ]))
    with zipfile.ZipFile(source) as archive:
        books = convert(archive.read("eng-kjv_vpl.txt"))
    result = json.dumps(books, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    options.output.write_bytes(result)
    print(hashlib.sha256(result).hexdigest(), options.output)


if __name__ == "__main__":
    main()
