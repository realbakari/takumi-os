"""A table as an OpenDocument spreadsheet, for every other program: its numbers, formulas and looks. Written, never read.
https://docs.oasis-open.org/office/OpenDocument/v1.3/os/part3-schema/OpenDocument-v1.3-os-part3-schema.html and, for the
formulas, part 4 (OpenFormula)."""
import io
import zipfile
from xml.sax.saxutils import escape, quoteattr as q

import formula as F
from formula import Wrong, Line, cell_name, letters

INK = {"red": "#c0392b", "yellow": "#9a6b00", "green": "#1e7d45", "cyan": "#0b7285", "blue": "#1f5fbf", "violet": "#7a3fb0"}
FILL = {"red": "#fbdcd8", "yellow": "#fdf0c4", "green": "#d6f2de", "cyan": "#d2f0f5", "blue": "#dbe7fd", "violet": "#eadcf8"}
MIME = "application/vnd.oasis.opendocument.spreadsheet"
SPACES = " ".join('xmlns:%s="urn:oasis:names:tc:opendocument:xmlns:%s:1.0"' % (a, b) for a, b in (
    ("office", "office"), ("style", "style"), ("text", "text"), ("table", "table"), ("number", "datastyle"), ("of", "of"), ("fo", "xsl-fo-compatible"), ("svg", "svg-compatible"), ("manifest", "manifest")))
HEAD = '<?xml version="1.0" encoding="UTF-8"?>\n'


def clean(s): return "".join(ch for ch in s if ch in "\t\n" or ch >= " " and ch not in "\ufffe\uffff" and not "\ud800" <= ch <= "\udfff")


PAIRED = {"SUMPRODUCT", "COUNTIFS", "SUMIF", "SUMIFS", "AVERAGEIF", "AVERAGEIFS", "MINIFS", "MAXIFS"}
# The newer functions go by another program's name in this writing.
NEWER = {n: "COM.MICROSOFT." + n for n in ("CONCAT", "TEXTJOIN", "IFS", "SWITCH", "MINIFS", "MAXIFS", "XLOOKUP")}
CLOSEST = {"MATCH": 2, "VLOOKUP": 3, "HLOOKUP": 3}      # with no more arguments than this Grid means the same, others the closest


def bracketed(out):
    """The pieces of a formula, its powers in brackets: 2^3^2 goes from the right here, and -2^2 is -(2^2), and neither is so
    in OpenFormula."""
    def seq(i, stop):
        got, value = [], True          # value: one is due, so a + or - here is its sign
        while i < len(out) and out[i] != stop:
            if value and out[i] != ";": s, i = unit(i); value = False
            else: s = out[i]; i += 1; value = True
            got.append(s)
        return "".join(got), i
    def unit(i):
        if i < len(out) and out[i] in ("+", "-"):
            s, j = unit(i + 1)
            return out[i] + ("(" + s + ")" if "^" in s else s), j
        s = out[i]; i += 1
        if s != "(" and i < len(out) and out[i] == "(": s += "("; i += 1
        if s.endswith("("): inner, i = seq(i, ")"); s += inner + ")"; i += 1
        while i < len(out) and out[i] == "%": s += "%"; i += 1
        if i < len(out) and out[i] == "^":
            p, i = unit(i + 1)
            s += "^" + ("(" + p + ")" if "^" in p or p[0] in "+-" else p)
        return s, i
    return seq(0, None)[0]


def spelled(table, src, at):
    """A formula in OpenFormula's writing: a heading becomes the cells under it. None when it cannot be said there."""
    try: ps, tree = F.pieces(src), F.read(src)
    except Wrong: return None
    if "SPARK" in F.calls(tree): return None
    said = [(n, w) for n, w in F.walk(tree) if n[0] == "head"]     # in the order they are written
    wides, spans = [w for _, w in said], []
    try: spans = [table.body(n[1], at) for n, w in said if w]
    except Wrong: return None
    # A heading passes over a total between its rows, and two of them over the rows only one has: cells cannot say that
    if any(r <= b for c, _, b in spans for r in table.feet.get(c, ())): return None
    if len({b for _, _, b in spans}) > 1 and any(f in PAIRED for f in F.calls(tree)): return None
    def ref(word):
        m = F.CELL.match(word)
        return "." + m[1] + m[2].upper() + m[3] + m[4]
    out, within = [], []          # within: the function each open bracket belongs to, and its arguments so far
    for i, p in enumerate(ps):
        kind, word = p[0], F.SAME.get(p[1], p[1])
        call = kind == "word" and i + 1 < len(ps) and ps[i + 1][1] == "("
        if kind == "cell": out.append("[" + ref(word) + "]")
        elif kind == "area": out.append("[" + ":".join(ref(x) for x in word.split(":")) + "]")
        elif kind == "cols":
            a, b = word.upper().replace("$", "").split(":")
            out.append("[.%s1:.%s%d]" % (a, b, max(1, table.last()[0] + 1)))
        elif kind == "gone": out.append("[.#REF!]")
        elif kind == "head" or kind == "word" and not call and word.upper() not in ("TRUE", "FALSE"):
            try: c, top, end = table.body(word.strip("[]"), at)
            except Wrong: return None
            out.append("[.%s:.%s]" % (cell_name(top, c), cell_name(max(top, end), c)) if wides.pop(0) else "[.%s]" % cell_name(at[0], c))
        elif call: out.append(NEWER.get(word.upper(), word.upper()))
        elif kind == "word": out += [word.upper(), "(", ")"]
        else:
            if word == "(": within.append([ps[i - 1][1].upper() if i and ps[i - 1][0] == "word" else "", 1])
            elif word == "," and within: within[-1][1] += 1
            elif word == ")" and within:
                name, n = within.pop()
                if CLOSEST.get(name) == n: out += [";", "0"]
            out.append(";" if word == "," else word)
    return "of:=" + (bracketed(out) if "^" in out else "".join(out))


def number_style(name, look):
    form, places = look.get("form"), look.get("places")
    num = lambda p, group: '<number:number number:decimal-places="%d" number:min-integer-digits="1"%s/>' % (p, ' number:grouping="true"' if group else "")
    if form == "money":
        sign = "<number:text>%s</number:text>" % escape(look.get("sign", "$") + ("\u00a0" if look.get("sign", "$")[-1:].isalpha() else ""))
        body = num(2 if places is None else places, True)
        return '<number:number-style style:name="%s">%s</number:number-style>' % (name, body + "<number:text>\u00a0%s</number:text>" % escape(look.get("sign", "$")) if look.get("after") else sign + body)
    if form == "percent": return '<number:percentage-style style:name="%s">%s<number:text>%%</number:text></number:percentage-style>' % (name, num(places or 0, False))
    day = '<number:day/><number:text> </number:text><number:month number:textual="true"/><number:text> </number:text><number:year number:style="long"/>'
    clock = '<number:hours number:style="long"/><number:text>:</number:text><number:minutes number:style="long"/>'
    if form == "date": return '<number:date-style style:name="%s">%s</number:date-style>' % (name, day)
    if form == "moment": return '<number:date-style style:name="%s">%s<number:text> </number:text>%s</number:date-style>' % (name, day, clock)
    if form == "time": return '<number:time-style style:name="%s">%s</number:time-style>' % (name, clock)
    if form == "number" or places is not None: return '<number:number-style style:name="%s">%s</number:number-style>' % (name, num(places or 0, form == "number"))
    return ""


def written(table, name):
    vals = table.work()
    last = table.last()
    looks, styles, numbers = {}, [], []
    def style(look):
        if not look: return ""
        key = repr(sorted(look.items()))
        if key not in looks:
            i = looks[key] = "c%d" % (len(looks) + 1)
            data = number_style("n" + i, look)
            if data: numbers.append(data)
            words = (' fo:font-weight="bold"' if look.get("bold") else "") + (' fo:font-style="italic"' if look.get("italic") else "") + (' fo:color="%s"' % INK[look["ink"]] if look.get("ink") else "")
            styles.append('<style:style style:name="%s" style:family="table-cell"%s>%s%s%s</style:style>' % (
                i, ' style:data-style-name="n%s"' % i if data else "",
                '<style:table-cell-properties fo:background-color="%s"/>' % FILL[look["fill"]] if look.get("fill") else "",
                '<style:paragraph-properties fo:text-align="%s"/>' % {"left": "start", "middle": "center", "right": "end"}[look["side"]] if look.get("side") else "",
                "<style:text-properties%s/>" % words if words else ""))
        return ' table:style-name="%s"' % looks[key]
    rows = []
    for y in range(last[0] + 1):
        out = []
        for x in range(last[1] + 1):
            at = (y, x)
            kept, _ = table.cells.get(at, ("", {}))
            look, v = table.form(at), vals.get(at)
            s, more = style(look), ""
            if kept[:1] == "=":
                f = spelled(table, kept[1:], at)
                if f: more = " table:formula=" + q(clean(f))
            if v is None or isinstance(v, Line): out.append("<table:table-cell%s%s/>" % (s, more)); continue
            words = clean(table.show(at)[0])
            if isinstance(v, bool): kind = 'boolean" office:boolean-value="%s' % str(v).lower()
            elif isinstance(v, float):
                form = look.get("form")
                raw = table.raw(at, vals).replace(" ", "T")
                kind = ('date" office:date-value="%s' % raw if form in ("date", "moment") and "-" in raw[1:]
                        else 'time" office:time-value="PT%02dH%02dM00S' % tuple(int(n) for n in raw.split(":")) if form == "time" and ":" in raw
                        else '%s" office:value="%s' % ("percentage" if form == "percent" else "float", F.plain(v)))
            else: kind = "string"
            out.append('<table:table-cell%s%s office:value-type="%s"><text:p>%s</text:p></table:table-cell>' % (s, more, kind, escape(words)))
        row = "<table:table-row>%s</table:table-row>" % "".join(out)
        rows.append("<table:table-header-rows>%s</table:table-header-rows>" % row if y == 0 and table.heading and last[0] > 0 else row)
    wides, cols = {}, []
    for x in range(max(0, last[1]) + 1):
        w = table.widths.get(x, 112)
        wides.setdefault(w, "w%d" % w)
        cols.append('<table:table-column table:style-name="w%d"/>' % w)
    for w, n in wides.items(): styles.append('<style:style style:name="%s" style:family="table-column"><style:table-column-properties style:column-width="%.2fcm"/></style:style>' % (n, w * 2.54 / 96))
    safe = clean("".join("-" if ch in "[]*?:/\\'" else ch for ch in name)) or "Table"
    body = ('<office:document-content %s office:version="1.3"><office:automatic-styles>%s%s</office:automatic-styles><office:body><office:spreadsheet>'
            '<table:table table:name=%s>%s%s</table:table></office:spreadsheet></office:body></office:document-content>') % (
        SPACES, "".join(numbers), "".join(styles), q(safe), "".join(cols), "".join(rows) or "<table:table-row><table:table-cell/></table:table-row>")
    f = io.BytesIO()
    with zipfile.ZipFile(f, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("mimetype", MIME, zipfile.ZIP_STORED)
        z.writestr("content.xml", HEAD + body)
        z.writestr("META-INF/manifest.xml", HEAD + '<manifest:manifest xmlns:manifest="urn:oasis:names:tc:opendocument:xmlns:manifest:1.0" manifest:version="1.3">'
                   '<manifest:file-entry manifest:full-path="/" manifest:media-type="%s"/><manifest:file-entry manifest:full-path="content.xml" manifest:media-type="text/xml"/></manifest:manifest>' % MIME)
    return f.getvalue()
