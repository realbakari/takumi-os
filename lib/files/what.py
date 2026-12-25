# What a file truly is, read from its contents and not from its name (docs/files.md, "What a file really is").
#
# look(path) -> None, or {"type", "name", "kind", "ext", "mime", "by"}; judge(path) adds what that says about the
# file's name. Three readers, each only for what it is good at:
#   1. Signatures, here: the formats that say what they are in their first bytes. Strict: a format is named only
#      when its own structure is there, and only these may say that a name is wrong.
#   2. Text, here: a script's first line, a web page, XML, JSON, a patch, a key.
#   3. Magika (https://securityresearch.google/magika/), when it is installed: for text whose name says nothing and
#      that 2 does not know. It names a language; it never says that a name is wrong, for it can be mistaken.
# Not sure is an answer: then nothing is said. At most 8 KB of the start and 64 KB of the end are read. This is
# no virus scanner, and a file made to be two formats at once is called the one its start says.
import json, os, re, shutil, stat, struct, subprocess

HEAD, TAIL = 8192, 65536
# type: (its name, kind in Files, the ending it goes by, its MIME type). A name in words is translated where shown.
TYPES = {
    "png": ("PNG", "picture", "png", "image/png"), "jpeg": ("JPEG", "picture", "jpg", "image/jpeg"),
    "gif": ("GIF", "picture", "gif", "image/gif"), "webp": ("WebP", "picture", "webp", "image/webp"),
    "bmp": ("BMP", "picture", "bmp", "image/bmp"), "tiff": ("TIFF", "picture", "tif", "image/tiff"),
    "heif": ("HEIF", "picture", "heic", "image/heif"), "avif": ("AVIF", "picture", "avif", "image/avif"),
    "jxl": ("JPEG XL", "picture", "jxl", "image/jxl"), "psd": ("Photoshop", "picture", "psd", "image/vnd.adobe.photoshop"),
    "svg": ("SVG", "picture", "svg", "image/svg+xml"),
    "pdf": ("PDF", "pdf", "pdf", "application/pdf"),
    "mp4": ("MP4", "video", "mp4", "video/mp4"), "mov": ("QuickTime", "video", "mov", "video/quicktime"),
    "m4a": ("M4A", "audio", "m4a", "audio/mp4"), "webm": ("WebM", "video", "webm", "video/webm"),
    "mkv": ("Matroska", "video", "mkv", "video/x-matroska"), "avi": ("AVI", "video", "avi", "video/x-msvideo"),
    "wav": ("WAV", "audio", "wav", "audio/x-wav"), "flac": ("FLAC", "audio", "flac", "audio/flac"),
    "ogg": ("Ogg", "audio", "ogg", "audio/ogg"), "mp3": ("MP3", "audio", "mp3", "audio/mpeg"),
    "midi": ("MIDI", "audio", "mid", "audio/midi"),
    "zip": ("ZIP", "archive", "zip", "application/zip"), "gzip": ("gzip", "archive", "gz", "application/gzip"),
    "bzip2": ("bzip2", "archive", "bz2", "application/x-bzip2"), "xz": ("xz", "archive", "xz", "application/x-xz"),
    "zstd": ("Zstandard", "archive", "zst", "application/zstd"), "7z": ("7z", "archive", "7z", "application/x-7z-compressed"),
    "rar": ("RAR", "archive", "rar", "application/vnd.rar"), "tar": ("tar", "archive", "tar", "application/x-tar"),
    "deb": ("Debian package", "archive", "deb", "application/vnd.debian.binary-package"),
    "rpm": ("RPM package", "archive", "rpm", "application/x-rpm"),
    "docx": ("Word", "document", "docx", "application/vnd.openxmlformats-officedocument.wordprocessingml.document"),
    "xlsx": ("Excel", "sheet", "xlsx", "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"),
    "pptx": ("PowerPoint", "slides", "pptx", "application/vnd.openxmlformats-officedocument.presentationml.presentation"),
    "odt": ("OpenDocument text", "document", "odt", "application/vnd.oasis.opendocument.text"),
    "ods": ("OpenDocument spreadsheet", "sheet", "ods", "application/vnd.oasis.opendocument.spreadsheet"),
    "odp": ("OpenDocument slides", "slides", "odp", "application/vnd.oasis.opendocument.presentation"),
    "epub": ("EPUB", "document", "epub", "application/epub+zip"),
    "jar": ("Java archive", "archive", "jar", "application/java-archive"),
    "apk": ("Android app", "app", "apk", "application/vnd.android.package-archive"),
    "ole": ("Microsoft Office 97", "document", "", "application/x-ole-storage"),
    "rtf": ("RTF", "document", "rtf", "application/rtf"), "sqlite": ("SQLite database", "other", "sqlite", "application/vnd.sqlite3"),
    "pe": ("Windows program", "app", "exe", "application/vnd.microsoft.portable-executable"),
    "elf": ("Linux program", "program", "", "application/x-executable"), "macho": ("macOS program", "program", "", "application/x-mach-binary"),
    "script": ("Script", "text", "", "text/x-shellscript"),
    "html": ("Web page", "text", "html", "text/html"), "xml": ("XML", "text", "xml", "application/xml"),
    "json": ("JSON", "text", "json", "application/json"), "patch": ("Patch", "text", "patch", "text/x-patch"),
    "pem": ("Key or certificate", "text", "pem", "application/x-pem-file"),
    "text": ("Plain text", "text", "txt", "text/plain"),
}
PROGRAMS = {"pe", "elf", "macho", "script"}
ZIPS = {"zip", "docx", "xlsx", "pptx", "odt", "ods", "odp", "epub", "jar", "apk"}
FILM = {"mp4", "mov", "m4a"}
# What each ending may hold. Only these names are judged; the others promise nothing that can be checked here.
CLAIMS = {}
for _names, _may in (
    ("png", {"png"}), ("jpg jpeg jfif", {"jpeg"}), ("gif", {"gif"}), ("webp", {"webp"}), ("bmp", {"bmp"}), ("tif tiff", {"tiff"}),
    ("heic heif", {"heif", "avif"}), ("avif", {"avif", "heif"}), ("jxl", {"jxl"}), ("psd", {"psd"}), ("pdf", {"pdf"}),
    ("mp4 m4v mov 3gp m4a", FILM), ("mkv webm", {"mkv", "webm"}), ("avi", {"avi"}), ("wav", {"wav"}), ("flac", {"flac", "ogg"}),
    ("ogg oga ogv opus", {"ogg"}), ("mp3", {"mp3"}), ("mid midi", {"midi"}),
    ("zip", ZIPS), ("gz tgz", {"gzip"}), ("bz2", {"bzip2"}), ("xz", {"xz"}), ("zst", {"zstd"}), ("7z", {"7z"}), ("rar", {"rar"}),
    ("tar", {"tar"}), ("deb", {"deb"}), ("rpm", {"rpm"}),
    # A locked Office document is an old Office container around the new one, and .doc has long been used for RTF.
    ("docx", {"docx", "ole"}), ("xlsx", {"xlsx", "ole"}), ("pptx", {"pptx", "ole"}), ("doc", {"ole", "rtf", "docx"}),
    ("xls", {"ole", "xlsx"}), ("ppt", {"ole", "pptx"}), ("odt", {"odt"}), ("ods", {"ods"}), ("odp", {"odp"}), ("epub", {"epub"}),
    ("jar", {"jar", "zip"}), ("apk", {"apk", "jar", "zip"}), ("exe", {"pe"}), ("msi", {"ole"}), ("appimage", {"elf"})):
    for _n in _names.split(): CLAIMS[_n] = _may
# Names that promise text (not .go: Guile's compiled files have it too): any of the text types will do, and so will what nobody can name.
WORDY = set("txt md markdown rst log csv tsv json toml yaml yml ini conf xml html htm css js py sh c h cpp rs java rb php lua sql srt vtt".split())
TEXTS = {"script", "html", "xml", "json", "patch", "pem", "text", "svg", "rtf"}
# An innocent ending before one that runs: "invoice.pdf.exe".
MASK = re.compile(r"\.(pdf|jpe?g|png|gif|webp|docx?|xlsx?|pptx?|odt|ods|txt|mp[34]|mov|zip)[\s_]*\.(exe|msi|scr|com|pif|bat|cmd|vbs)$", re.I)
# Marks that turn the direction of writing, with which "gpj.exe" can be made to read "exe.jpg".
TURNS = re.compile("[\u202a-\u202e\u2066-\u2069]")

def ending(name):
    low = name.lower()
    return low.rsplit(".", 1)[1] if "." in low[1:] else ""

def signature(head, tail, size):
    h = head
    if h.startswith(b"\x89PNG\r\n\x1a\n"): return "png"
    if h.startswith(b"\xff\xd8\xff"): return "jpeg"
    if h[:6] in (b"GIF87a", b"GIF89a"): return "gif"
    if h[:4] == b"RIFF": return {b"WEBP": "webp", b"WAVE": "wav", b"AVI ": "avi"}.get(h[8:12])
    if h[:2] == b"BM" and len(h) >= 30 and struct.unpack("<I", h[14:18])[0] in (12, 40, 52, 56, 64, 108, 124): return "bmp"
    if h[:4] in (b"II*\0", b"MM\0*"): return "tiff"
    if h[:12] == b"\0\0\0\x0cJXL \r\n\x87\n": return "jxl"
    if h[:4] == b"8BPS" and h[4:6] in (b"\0\x01", b"\0\x02"): return "psd"
    if h[4:8] == b"ftyp":
        brand = h[8:12]
        if brand in (b"avif", b"avis"): return "avif"
        if brand in (b"heic", b"heix", b"hevc", b"heim", b"heis", b"mif1", b"msf1"): return "avif" if b"avif" in h[16:64] else "heif"
        return "mov" if brand == b"qt  " else "m4a" if brand in (b"M4A ", b"M4B ") else "mp4"
    if h[:4] == b"\x1aE\xdf\xa3": return "webm" if b"webm" in h[:64] else "mkv" if b"matroska" in h[:64] else None
    if h[:4] == b"fLaC": return "flac"
    if h[:4] == b"OggS": return "ogg"
    if h[:3] == b"ID3" and len(h) > 10 and h[3] in (2, 3, 4) and all(b < 128 for b in h[6:10]): return "mp3"
    if h[:4] == b"MThd" and h[4:8] == b"\0\0\0\x06": return "midi"
    if h[:4] in (b"PK\x03\x04", b"PK\x05\x06"): return zipped(h, tail)
    if h[:3] == b"\x1f\x8b\x08": return "gzip"
    if h[:3] == b"BZh" and h[4:10] == b"1AY&SY": return "bzip2"
    if h[:6] == b"\xfd7zXZ\0": return "xz"
    if h[:4] == b"(\xb5/\xfd": return "zstd"
    if h[:6] == b"7z\xbc\xaf'\x1c": return "7z"
    if h[:6] == b"Rar!\x1a\x07": return "rar"
    if h[257:262] == b"ustar": return "tar"
    if h[:21] == b"!<arch>\ndebian-binary": return "deb"
    if h[:4] == b"\xed\xab\xee\xdb": return "rpm"
    if h[:8] == b"\xd0\xcf\x11\xe0\xa1\xb1\x1a\xe1": return "ole"
    if h[:16] == b"SQLite format 3\0": return "sqlite"
    if h[:4] == b"\x7fELF" and len(h) > 5 and h[4] in (1, 2) and h[5] in (1, 2): return "elf"
    if h[:4] in (b"\xcf\xfa\xed\xfe", b"\xce\xfa\xed\xfe"): return "macho"
    if h[:2] == b"MZ" and len(h) >= 64:
        at = struct.unpack("<I", h[60:64])[0]
        if h[at:at + 4] == b"PE\0\0" and at >= 64: return "pe"
    if b"%PDF-" in h[:1024]: return "pdf"      # readers take a few bytes of anything before it
    if h[:5] == b"{\\rtf": return "rtf"
    return None

def zipped(head, tail):
    # The names in a ZIP are not packed: its list of them is at the end. OpenDocument and EPUB say it first of all.
    if head[30:38] == b"mimetype":
        for mark, t in ((b"opendocument.text", "odt"), (b"opendocument.spreadsheet", "ods"), (b"opendocument.presentation", "odp"), (b"epub+zip", "epub")):
            if mark in head[38:120]: return t
    both = head + tail
    if b"[Content_Types].xml" in both:
        for mark, t in ((b"word/document", "docx"), (b"xl/workbook", "xlsx"), (b"ppt/presentation", "pptx")):
            if mark in both: return t
    if b"AndroidManifest.xml" in both: return "apk"
    return "jar" if b"META-INF/MANIFEST.MF" in both else "zip"

def written(head, whole):
    # The start of a text, or None: UTF-8 (cut in the middle of a letter or not) with no control characters.
    if head[:2] in (b"\xff\xfe", b"\xfe\xff"): return None
    for cut in range(1 if whole else 4):
        try: text = head[:len(head) - cut].decode("utf-8-sig"); break
        except UnicodeDecodeError: continue
    else: return None
    return None if re.search("[\0-\x08\x0e-\x1a\x1c-\x1f]", text) else text

def wording(text, whole):
    t = text.lstrip()
    low = t[:512].lower()
    if text.startswith("#!/"): return "script"
    if low.startswith(("<!doctype html", "<html")): return "html"
    if low.startswith("<svg") or low.startswith("<?xml") and "<svg" in low: return "svg"
    if low.startswith("<?xml"): return "html" if "<html" in low else "xml"
    if low.startswith("-----begin "): return "pem"
    if t.startswith("diff --git ") or re.match(r"--- \S.*\n\+\+\+ \S.*\n@@ ", t): return "patch"
    if whole and t[:1] in ("{", "["):
        try: json.loads(t); return "json"
        except ValueError: pass
    return "text"

def answer(t, by="contents"):
    n = TYPES[t]
    return {"type": t, "name": n[0], "kind": n[1], "ext": n[2], "mime": n[3], "by": by}

def look(path, deep=True):
    # The type its contents say, or None. Never waits on a pipe or a device. deep: the end too, which tells one
    # kind of ZIP from another.
    try:
        fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK | getattr(os, "O_CLOEXEC", 0))
    except OSError: return None
    try:
        with os.fdopen(fd, "rb") as f:
            st = os.fstat(f.fileno())
            if not stat.S_ISREG(st.st_mode) or st.st_size < 8: return None
            head, tail = f.read(HEAD), b""
            if deep and head[:2] == b"PK" and st.st_size > HEAD:
                f.seek(max(HEAD, st.st_size - TAIL)); tail = f.read(TAIL)
    except OSError: return None
    t = signature(head, tail, st.st_size)
    if t is None:
        whole = st.st_size <= HEAD
        text = written(head, whole)
        if text is not None and text.strip(): t = wording(text, whole)
    return answer(t) if t else None

# Magika's labels for the languages Files has a name and a mark for. Those it is known to take for one another, or
# that say too little (ignorefile, handlebars, textproto…), are left out: then the text is plain text.
SPOKEN = {"python": "Python", "javascript": "JavaScript", "typescript": "TypeScript", "rust": "Rust", "go": "Go", "c": "C", "cpp": "C++",
          "cs": "C#", "java": "Java", "kotlin": "Kotlin", "scala": "Scala", "groovy": "Groovy", "swift": "Swift", "dart": "Dart", "ruby": "Ruby",
          "php": "PHP", "perl": "Perl", "lua": "Lua", "shell": "Shell", "powershell": "PowerShell", "batch": "Batchfile", "haskell": "Haskell",
          "julia": "Julia", "r": "R", "asm": "Assembly", "solidity": "Solidity", "sql": "SQL", "makefile": "Makefile", "cmake": "CMake",
          "dockerfile": "Dockerfile", "html": "HTML", "css": "CSS", "scss": "SCSS", "vue": "Vue", "latex": "TeX", "xml": "XML", "json": "JSON",
          "yaml": "YAML", "toml": "TOML", "ini": "INI", "csv": "CSV", "markdown": "Markdown", "rst": "reStructuredText", "zig": "Zig"}
def spoken(path, least=0.9):
    # The language Magika hears in a text, or None: not installed, too slow, not sure, or one it is not asked about.
    tool = shutil.which("magika")
    if not tool: return None
    try:
        r = subprocess.run([tool, "--jsonl", os.path.abspath(path)], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=4)
        v = json.loads(r.stdout.splitlines()[0])["result"]["value"] if r.returncode == 0 else {}
        return SPOKEN.get(v["output"]["label"]) if v["score"] >= least else None
    except (OSError, ValueError, KeyError, IndexError, TypeError, subprocess.TimeoutExpired): return None

def judge(path, name=None):
    # look(), and what it says about the name: "wrong" (its ending promises another format), "says" (that ending),
    # "risky" (it runs, and its name hides that), "to" (the name it would go by). None: nothing worth saying.
    name = name or os.path.basename(path)
    ext, t = ending(name), look(path)
    mask = bool(MASK.search(name) or TURNS.search(name) and (t or {}).get("type") in PROGRAMS)
    if t is None: return {"type": "", "name": "", "risky": True, "wrong": False, "says": "", "mask": True} if mask else None
    kind = t["type"]
    if ext in CLAIMS: wrong = kind not in CLAIMS[ext]
    elif ext in WORDY: wrong = kind not in TEXTS
    else: wrong = False
    t.update(wrong=wrong, says=ext.upper() if wrong else "", risky=mask or wrong and kind in PROGRAMS and ext not in ("exe", "msi", "appimage", "sh", "py"))
    if mask: t["mask"] = True
    if t["ext"] and not t["risky"]:
        if wrong: t["to"] = name[:len(name) - len(ext)] + t["ext"]
        elif not ext and kind != "text": t["to"] = name + "." + t["ext"]
    return t
