#!/usr/bin/env python3
"""Grid's engine without a window (test/grid): what is typed, what formulas answer, what each change does to them, and
that a table worked on from two sides loses nothing. Prints a line a group; exit status 1 when something is not so."""
import datetime as dt
import json
import os
import subprocess
import sys
import tempfile
import time
import zipfile
from pathlib import Path

ENGINE = Path(__file__).resolve().parent.parent / "lib" / "grid"
sys.dont_write_bytecode = True
sys.path.insert(0, str(ENGINE))
import formula as F   # noqa: E402
import table as T     # noqa: E402

bad, seen = [], 0
NOW = dt.datetime(2026, 12, 23, 10, 30)


def same(got, want, what):
    global seen
    seen += 1
    if got != want: bad.append("%s: %r, not %r" % (what, got, want))


def group(name):
    global bad, failed
    print("   %s  %s" % ("FAIL" if bad else "ok  ", name))
    for b in bad: print("         " + b)
    failed, bad = failed or bool(bad), []


failed = False


def table(rows=(), heading=False, **env):
    t = T.Table(T.Marks({"TAKUMI_GRID_" + k: v for k, v in env.items()}), lambda: NOW)
    t.heading = heading
    if rows: t.enter((0, 0), [list(r) for r in rows])
    return t


def answer(src, rows=(), heading=False, at=(30, 10)):
    t = table(rows, heading)
    t.enter(at, [["=" + src]])
    v = t.work()[at]
    return v.kind if isinstance(v, F.Wrong) else round(v, 9) if isinstance(v, float) else v


# --- What is typed
def typed(s, **env):
    t = table([[s]], **env)
    kept, look = t.cells.get((0, 0), ("", {}))
    return kept, look.get("form"), t.show((0, 0))[0] if kept else ""


for s, want in {"1200": ("1200", None, "1200"), "1,200": ("1200", "number", "1,200"), "1,200.50": ("1200.5", "number", "1,200.50"), "-3.5": ("-3.5", None, "\u22123.5"),
                "1.50": ("1.5", None, "1.50"), "$1,200": ("1200", "money", "$1,200"), "-$4.5": ("-4.5", "money", "\u2212$4.50"), "($20)": ("-20", "money", "\u2212$20"), "20 \u20ac": ("20", "money", "20\u00a0\u20ac"),
                "MK 1500": ("1500", "money", "MK\u00a01,500"), "12%": ("0.12", "percent", "12%"), "7.25%": ("0.0725", "percent", "7.25%"), "24 December": ("2026-12-24", "date", "24 Dec 2026"),
                "Dec 24, 2027": ("2027-12-24", "date", "24 Dec 2027"), "2026-02-30": ("2026-02-30", None, "2026-02-30"), "9:05": ("09:05", "time", "09:05"), "true": ("TRUE", None, "TRUE"),
                "007": ("007", None, "007"), "+265 999 123": ("+265 999 123", None, "+265 999 123"), "1234 5678 9012 3456": ("1234 5678 9012 3456", None, "1234 5678 9012 3456"),
                "'42": ("'42", None, "42"), "1,2,3": ("1,2,3", None, "1,2,3"), "3 apples": ("3 apples", None, "3 apples"), "1e400": ("1e400", None, "1e400"), "=1+1": ("=1+1", None, "2"), "=": ("=", None, "="),
                "R 5": ("5", "money", "R\u00a05"), "Rent": ("Rent", None, "Rent"), "24.12.2026": ("2026-12-24", "date", "24 Dec 2026")}.items():
    same(typed(s), want, s)
group("what is typed is what it looks like: money, percent, days, times, and codes left alone")
de = {"POINT": ",", "COMMA": ".", "DAY": "{day}. {month} {year}"}
same(typed("1.200,50", **de), ("1200.5", "number", "1.200,50"), "German thousands")
same(typed("3,5", **de), ("3.5", None, "3,5"), "German decimals")
same(typed("1.5", **de)[0], "'1.5", "a point is no decimal there")
same(typed("1\u202f200,5", POINT=",", COMMA="\u202f"), ("1200.5", "number", "1\u202f200,5"), "French thousands")
t = table([["0,12%"]], **de); same(t.typed((0, 0)), "0,12%", "opened again as typed")
group("decimals and thousands as they are written here")

# --- What formulas answer
PRICES = [("Item", "Price", "Count", "Unit cost"), ("Pen", "2", "3", "=Price*Count"), ("Ink", "10", "4", "=Price*Count"), ("Pad", "", "5", "=Price * Count"), ("Total", "=SUM(Price)", "=SUM(count)", "=SUM(Unit cost)")]
for src, want in {
    "1+2*3": 7.0, "-2^2": -4.0, "2^3^2": 512.0, "2^-2": 0.25, "(1+2)*3": 9.0, "50%": 0.5, "10*5%": 0.5, "1/0": "divide", "0.3-0.1-0.2": 0.0, "0.1+0.2=0.3": True, "\"a\"&1": "a1", "\"A\"=\"a\"": True,
    "1<2": True, "\"10\"+1": 11.0, "\"x\"+1": "value", "2\u00d73": 6.0, "9\u00f73": 3.0, "NOPE(1)": "name", "nope": "name", "1+": "read", "+": "read", "(1": 1.0, "SUM(1,2;3)": 6.0, "ROUND(2.675,2)": 2.68, "ROUND(-2.5)": -3.0,
    "ROUNDUP(2.01,1)": 2.1, "INT(-2.5)": -3.0, "TRUNC(-2.5)": -2.0, "MOD(-3,5)": 2.0, "CEILING(7.1,5)": 10.0, "FLOOR(0.3,0.1)": 0.3, "SQRT(-1)": "number", "LOG(8,2)": 3.0, "POWER(2,10)": 1024.0, "10^400": "number",
    "IF(1>2,\"a\",\"b\")": "b", "IF(FALSE,1/0,5)": 5.0, "IFERROR(1/0,\"none\")": "none", "IFNA(1/0,2)": "divide", "IFS(1>2,1,TRUE,2)": 2.0, "SWITCH(2,1,\"a\",2,\"b\")": "b", "SWITCH(9,1,\"a\",\"z\")": "z", "CHOOSE(2,\"a\",\"b\")": "b",
    "AND(TRUE,1)": True, "OR(FALSE,0)": False, "NOT(TRUE)": False, "UPPER(\"ab\")": "AB", "PROPER(\"ana maria\")": "Ana Maria", "LEFT(\"takumi\",3)": "tak", "RIGHT(\"takumi\",2)": "mi", "MID(\"takumi\",2,3)": "aku", "LEN(\"caf\u00e9\")": 4.0,
    "TRIM(\"  a  b \")": "a b", "FIND(\"m\",\"takumi\")": 5.0, "FIND(\"M\",\"takumi\")": "match", "SEARCH(\"M\",\"takumi\")": 5.0, "SUBSTITUTE(\"a-b-c\",\"-\",\"+\",2)": "a-b+c", "REPT(\"ab\",3)": "ababab", "TEXT(1234.5,\"#,##0.00\")": "1,234.50", "TEXT(0.25,\"0%\")": "25%",
    "TEXT(DATE(2026,12,4),\"yyyy-mm-dd\")": "2026-12-04", "VALUE(\"12.5\")": 12.5, "TEXTJOIN(\", \",TRUE,\"a\",\"\",\"b\")": "a, b", "DATE(2026,12,23)": 46379.0, "TODAY()": 46379.0, "DATE(2026,14,1)": 46419.0, "DAY(EOMONTH(DATE(2026,2,3),0))": 28.0,
    "DAY(EDATE(DATE(2026,1,31),1))": 28.0, "WEEKDAY(DATE(2026,12,23),2)": 3.0, "YEAR(TODAY())": 2026.0, "HOUR(NOW())": 10.0, "MINUTE(NOW())": 30.0, "NETWORKDAYS(DATE(2026,12,21),DATE(2026,12,27))": 5.0, "DAYS(DATE(2026,12,25),DATE(2026,12,23))": 2.0,
    "ROUND(PMT(5%/12,360,200000),2)": -1073.64, "ROUND(FV(5%,10,-100),2)": 1257.79, "ROUND(PV(5%,10,-100),2)": 772.17, "ROUND(NPV(10%,100,100),2)": 173.55, "SUM()": "read", "LEFT()": "read", "PI(1)": "read"}.items():
    same(answer(src), want, "=" + src)
group("numbers, words, days, choices and money work out, and say why when they do not")
for src, want in {
    "SUM(B2:B4)": 12.0, "SUM(B:B)": 24.0, "AVERAGE(B2:B4)": 6.0, "COUNT(A1:D5)": 11.0, "COUNTA(A2:A5)": 4.0, "COUNTBLANK(B2:B4)": 1.0, "MIN(C2:C4)": 3.0, "LARGE(C2:C4,2)": 4.0, "LARGE(C2:C4,9)": "number", "RANK(4,C2:C4)": 2.0, "MEDIAN(C2:C4)": 4.0,
    "COUNTIF(C2:C4,\">3\")": 2.0, "COUNTIF(A2:A5,\"p*\")": 2.0, "SUMIF(A2:A4,\"Ink\",C2:C4)": 4.0, "SUMIFS(C2:C4,B2:B4,\">1\",C2:C4,\"<4\")": 3.0, "AVERAGEIF(C2:C4,\">9\")": "divide", "MAXIFS(C2:C4,A2:A4,\"<>Pad\")": 4.0, "SUMPRODUCT(B2:B4,C2:C4)": 46.0,
    "SUM(B2:B4*C2:C4)": 46.0, "VLOOKUP(\"ink\",A2:D4,2)": 10.0, "VLOOKUP(\"x\",A2:D4,2)": "match", "HLOOKUP(\"Count\",A1:D4,3)": 4.0, "XLOOKUP(\"Pad\",A2:A4,C2:C4)": 5.0, "XLOOKUP(\"no\",A2:A4,C2:C4,\"none\")": "none", "MATCH(\"Ink\",A2:A4)": 2.0,
    "MATCH(4,C2:C4,1)": 2.0, "INDEX(A2:C4,2,1)": "Ink", "INDEX(A2:A4,9)": "gone", "ROW(C7)": 7.0, "COLUMN(C7)": 3.0, "ROWS(A1:A9)": 9.0, "COLUMNS(A1:C1)": 3.0, "ISBLANK(B4)": True, "ISNUMBER(B2)": True, "ISTEXT(A2)": True, "ISERROR(1/0)": True,
    "A1:B2+1": "value", "CONCAT(A2:A4)": "PenInkPad", "SUM(ZZ30000)": "name", "STDEV(C2)": "divide"}.items():
    same(answer(src, PRICES, True), want, "=" + src)
group("sums, counts and searches over cells")
t = table(PRICES, True)
same([t.show((r, 3))[0] for r in range(1, 5)], ["6", "40", "0", "46"], "each row's own cells, and the total of them")
same(answer("SUM(Price)", PRICES, True), 12.0, "a total under a column is not counted again")
same(answer("SUM(Price * Count)", PRICES, True), 46.0, "a sum over two columns")
same(answer("SUM([Unit cost])", PRICES, True), 46.0, "a heading in brackets")
same(answer("SUM(Price)", PRICES), "name", "no headings, no names")
same(answer("Prise*2", PRICES, True), "name", "a heading that is not there")
t.enter((0, 1), [["Each"]])
same(t.cells[(1, 3)][0], "=Each*Count", "a heading renamed is renamed in the formulas")
t.enter((0, 1), [["Price (net)"]])
same(t.cells[(1, 3)][0], "=[Price (net)]*Count", "and in brackets when it needs them")
same(t.show((4, 3))[0], "46", "and they go on working")
group("a column by its heading")
t = table([["=B1", "=C1", "=A1", "=A1+1", "1"], ["=A2"], ["=SUM(A3:A9)"]])
same([t.show((0, c))[1] for c in range(5)], ["e", "e", "e", "e", "n"], "what reads itself, and what reads that")
same(t.work()[(0, 0)].args_["cells"], "A1, B1, C1", "it says through which cells")
same([t.work()[(r, 0)].kind for r in (1, 2)], ["loop", "loop"], "a cell that reads itself")
t = table([["1"]] + [["=A%d+1" % i] for i in range(1, 6000)])
same(t.show((5999, 0))[0], "6000", "a chain of six thousand cells")
same(answer("(" * 200 + "1"), "read", "brackets without end")
group("a formula that reads itself says so, and a long chain does not fall over")

# --- What a cell shows its number as
t = table([["$1,200.50", "2", "=A1*B1", "=A1/A1", "=TODAY()", "=TODAY()+1", "=E1-F1", "=A1*10%", "=SUM(A1:A1)"], ["900", "$3"], ["=B2*2"]])
same([t.show((0, c))[0] for c in range(9)], ["$1,200.50", "2", "$2,401", "1", "23 Dec 2026", "24 Dec 2026", "\u22121", "$120.05", "$1,200.50"], "forms carry over")
t.dress([(0, 0, 0, 0)], {"more": -1}); same(t.show((0, 0))[0], "$1,200.5", "fewer places")
t.dress([(0, 0, 0, 0)], {"form": "percent"}); same(t.show((0, 0))[0], "120050%", "another form")
t.dress([(0, 0, 0, 0)], {"form": None}); same(t.show((0, 0))[0], "1200.5", "and none")
t = table([["12%"], ["15 March"]]); t.enter((0, 0), [["20"]]); same(t.show((0, 0))[0], "20%", "a number typed over a percent is one")
t.enter((1, 0), [["8"]]); same(t.show((1, 0))[0], "8", "a number typed over a day is a number")
t.dress([(1, 0, 1, 0)], {"form": "words"}); same(t.show((1, 0)), ("8", "t"), "words")
t = table([["Price"], ["1", "=SUM(A1:A2)"], [""], ["$10", "=SUM(A3:A4)"]], True)
same((t.form((1, 1)).get("form"), t.form((3, 1)).get("form")), (None, "money"),
     "the first populated price in range supplies its form without looking past the last row")
group("money, percent and days carry on into what reads them")

# --- Rows, columns, sorting, filling, copying
t = table(PRICES + [("=B2", "=SUM(B2:B4)", "=SUM(C3:C3)", "=$B$3")], True)
t.make_room(True, 2, 2)
same([t.cells[(7, c)][0] for c in range(4)], ["=B2", "=SUM(B2:B6)", "=SUM(C5:C5)", "=$B$5"], "formulas follow rows put in")
t.close_up(True, 2, 2)
same([t.cells[(5, c)][0] for c in range(4)], ["=B2", "=SUM(B2:B4)", "=SUM(C3:C3)", "=$B$3"], "and rows taken out")
t.close_up(True, 2, 1)
same([t.cells[(4, c)][0] for c in range(4)], ["=B2", "=SUM(B2:B3)", "=SUM(#REF!)", "=#REF!"], "what read them says they are gone")
t.make_room(False, 1, 1); same(t.cells[(4, 2)][0], "=SUM(C2:C3)", "columns")
t = table(PRICES, True)
same(t.sort(1, True), True, "sorted"); same([t.show((r, 0))[0] for r in range(5)], ["Item", "Ink", "Pen", "Pad", "Total"], "falling, empty last, headings and total in place")
same([t.show((r, 3))[0] for r in range(1, 5)], ["40", "6", "0", "46"], "each row's formulas went with it")
t = table([["3", "=A1*2"], ["1", "=A2*2"], ["2", "=A3*2"], ["=SUM(A1:A3)", ""]]); t.sort(0)
same([t.cells[(r, 1)][0] for r in range(3)], ["=A1*2", "=A2*2", "=A3*2"], "a formula reads its own row still"); same(t.show((3, 0))[0], "6", "the total stays")
t = table([["1", "Week 1", "2026-01-31", "=A1+1", "x", "5"], ["2", "", "2026-02-28"], [], [], []])
t.fill((0, 0, 1, 0), (0, 0, 4, 0)); same([t.show((r, 0))[0] for r in range(5)], list("12345"), "numbers go on")
t.fill((0, 1, 0, 1), (0, 1, 2, 1)); same(t.show((2, 1))[0], "Week 3", "a name with a number")
t.fill((0, 3, 0, 3), (0, 3, 2, 3)); same(t.cells[(2, 3)][0], "=A3+1", "formulas move along")
t.fill((0, 5, 0, 5), (0, 5, 2, 5)); same(t.show((2, 5))[0], "5", "one number is repeated")
t = table([["2026-01-15"], ["2026-02-15"]]); t.fill((0, 0, 1, 0), (0, 0, 3, 0)); same(t.cells[(3, 0)][0], "2026-04-15", "months")
t = table([["1", "=A1", "=B1"], ["2"]]); h = t.copy((0, 1, 0, 1)); t.paste(h, [(1, 1, 3, 1)], False); same(t.cells[(3, 1)][0], "=A4", "a copy moves along")
h = t.copy((0, 0, 0, 0)); t.paste(h, [(5, 5, 5, 5)], True); same((t.cells[(0, 1)][0], (0, 0) in t.cells), ("=F6", False), "what is moved is followed")
same(table([["1", "a\tb"], ["=A1", ""]]).copy((0, 0, 1, 1))["text"], "1\ta b\n1\t", "copied as words for others")
group("rows, columns, sorting, filling, copying and moving keep every formula right")

# --- The file
t = table(PRICES, True); t.widths = {1: 200}; t.dress([(0, 0, 0, 3)], {"bold": True, "fill": "blue"})
u = table(); u.take(t.text())
same((u.cells, u.heading, u.widths), (t.cells, True, {1: 200}), "read as written")
for text in ("", "[]", "{}", '{"takumi":"table"}', '{"takumi":"table","version":2,"cells":{}}'):
    try: table().take(text); same(True, False, "taken: " + text)
    except ValueError: pass
u.take('{"takumi":"table","version":1,"heading":1,"widths":{"A":"x","B":9999,"nope!":3},"cells":{"A1":["1",{"form":"evil","fill":"javascript:","bold":"yes","sign":"<b>toolong"}],"A2":5,"$A$3":"x","B0":"x","ZZZZ1":"x","C1":["",{}]}}')
same((u.cells, u.heading, u.widths, u.lost), ({(0, 0): ("1", {}), (1, 0): ("5", {})}, False, {1: 1200}, ["$A$3", "B0", "ZZZZ1"]), "nothing in a file is trusted, and what is no cell is known of")
group("the file holds the whole table, and a strange one does no harm")


# --- What an independent reading found
def found():
    heads = [["Kind", "Price", "Count"], ["a", "10", "2"], ["b", "20", "3"], ["Total", "=SUM(Price)", ""]]
    for src, want in {"SUMPRODUCT(Price,Count)": 80.0, 'COUNTIFS(Kind,"a",Price,">1")': 1.0, 'SUMIFS(Price,Kind,"b")': 20.0, "SUM(Price)": 30.0, "ROWS(Price)": 2.0}.items(): same(answer(src, heads, True), want, src)
    mid = [["Price"], ["10"], ["20"], ["=SUM(B2:B3)".replace("B", "A")], ["30"], ["40"], ["=SUM(Price)"]]
    same((answer("SUM(Price)", mid, True), table(mid, True).work()[(6, 0)]), (100.0, 100.0), "a subtotal between the rows is passed over")
    t = table([["Q1", "Q2", "All"], ["1", "2", "=Q1+Q2"]], True); same((t.work()[(1, 2)], t.cells[(1, 2)][0]), (3.0, "=[Q1]+[Q2]"), "a heading that looks like a cell")
    t = table([["Price", "Twice"], ["3", "=Price*2"]], True); t.enter((0, 0), [["Price [USD]"]]); same((t.cells[(1, 1)][0], t.work()[(1, 1)]), ("=[Price (USD)]*2", 6.0), "a heading with brackets")
    t = table([["Count", "Price", "x"], ["3", "100", "=Price*2"]], True)
    try: t.enter((0, 1), [["Count"]]); same(1, 0, "a taken name")
    except F.Wrong as e: same((e.kind, e.args_["name"]), ("name", "Count"), "a name formulas would mistake is refused")
    t = table([["Notes", "Price"], ["a", "1"]], True); t.enter((0, 2), [["Notes"]]); same(t.show((0, 2))[0], "Notes", "one nobody says is not")
    try: t.make_room(True, 0, 1); same(1, 0, "over the headings")
    except F.Wrong: pass
    for s, want in {"nan": "value", "inf": "value", "1_000": "value", "12": 12.0}.items(): same(answer("A1+0", [["'" + s]]), want, "is it a number: " + s)
    same((answer('COUNTIF(A1:A3,"nan")', [["nan"], ["x"], ["1"]]), answer("-A1", [["inf"]])), (1.0, "value"), "words Python takes for numbers")
    same((answer("+".join(["A1"] * 300), [["1"]]), answer("+".join(["A1"] * 1200), [["1"]])), (300.0, "read"), "a long formula, and one too long")
    for s, want in {"099 123 456": "099 123 456", "1.2.10": "1.2.10", "1E5": "1E5", "1.5e3": "1500", "1e+5": "100000", "24.12.2026": "2026-12-24", "1 234": "1 234"}.items(): same(typed(s)[0], want, s)
    same(typed("24.12.26", **de)[0], "2026-12-24", "a short German day")
    t = table([["1e+20"]]); same(typed(t.typed((0, 0)))[0], t.cells[(0, 0)][0], "opened and kept again, the same")
    for form, v, want in (("000", "5", "005"), ("h:mm AM/PM", "0.4375", "10:30 AM"), ("h:mm am/pm", "0.75", "6:00 PM"), ('0.0" kg"', "2.25", "2.3 kg"), ("#,##0.00", "-1234.5", "-1,234.50"), ("0.0#", "1.5", "1.5"), ("d/m/yy", "46379", "23/12/26"), ("0%", "0.25", "25%"), ('"day" d', "46379", "day 23")):
        same(answer("TEXT(%s,\"%s\")" % (v, form.replace('"', '""'))), want, "TEXT " + form)
    for p, w_, want in (("a*", "abc", True), ("*b", "ab", True), ("*b*", "abc", True), ("a?c", "abc", True), ("a*a", "a", False), ("a*?", "a", False), ("*", "", True), ("*a*ab", "aab", True), ("x*b*", "abc", False)): same(F.pattern(p)(w_), want, "%s in %s" % (p, w_))
    for a, want in ((["Monday"], ["Tuesday", "Wednesday"]), (["mon", "wed"], ["fri", "sun"]), (["Nov"], ["Dec", "Jan"]), (["Tea"], ["Tea", "Tea"])):
        t = table([[x] for x in a]); t.fill([0, 0, len(a) - 1, 0], [0, 0, len(a) + 1, 0]); same([t.cells[(len(a) + i, 0)][0] for i in (0, 1)], want, "carried on from " + a[-1])
    t = table([["1", "", "=SUM(A:A)"], ["2"]]); t.paste(t.copy([0, 0, 1, 0]), [[0, 4, 0, 4]], True); same((t.cells[(0, 2)][0], t.work()[(0, 2)]), ("=SUM(E:E)", 3.0), "a whole column cut goes on being summed")
    import ods
    for src, want in {"-2^2": "-(2^2)", "2^3^2": "2^(3^2)", "3-2^2": "3-2^2", "2*-3^A1": "2*-(3^[.A1])", "SUM(A1,-2^2)^2": "SUM([.A1];-(2^2))^2", "(1+2)^-1": "(1+2)^(-1)", "MATCH(3,A1:A3)": "MATCH(3;[.A1:.A3];0)", "MATCH(3,A1:A3,1)": "MATCH(3;[.A1:.A3];1)",
                      "VLOOKUP(3,A1:B3,2)": "VLOOKUP(3;[.A1:.B3];2;0)", "CONCAT(A1,TRUE)": "COM.MICROSOFT.CONCAT([.A1];TRUE())", "-A1+2^50%": "-[.A1]+2^50%"}.items(): same(ods.spelled(table([["1", "2"]]), src, (5, 5)), "of:=" + want, "written for others: " + src)
    t = table(mid, True); t.work(); same(ods.spelled(t, "SUM(Price)", (9, 3)), None, "what cells cannot say goes out as its value")


found()
group("what an independent reading found stays mended")

# --- Totals put under what is chosen
def totals():
    t = table([["What", "Price", "Count"], ["Tea", "$4", "2"], ["Cake", "$6.50", "1"]], heading=True)
    same(t.add_up((1, 0, 2, 2)), [3, 1, 3, 2], "under the columns with numbers in them")
    same((t.cells[(3, 1)][0], t.show((3, 1))[0], (3, 0) in t.cells), ("=SUM(Price)", "$10.50", False), "a whole column by its heading")
    try: t.add_up((1, 1, 2, 1)); same(1, 0, "over something")
    except F.Wrong as e: same(e.args_.get("cell"), "B4", "never over what is there")
    t = table([["1"], ["2"], [""], ["3"], ["4"]])
    same((t.add_up((5, 0, 5, 0)), t.cells.get((5, 0), ("",))[0]), ([5, 0, 5, 0], "=SUM(A4:A5)"), "one cell: the numbers right over it")
    same(table([["a"], ["b"]]).add_up((2, 0, 2, 0)), None, "nothing to add up")
    t = table([["1", "2"], ["3", "4"]]); same((t.add_up((0, 0, T.ROWS - 1, 1), "MAX"), t.cells[(2, 1)][0]), ([2, 0, 2, 1], "=MAX(B1:B2)"), "whole columns end where the table does")
    same(answer('CONCATENATE("a", 1)'), "a1", "a name other sheets say")


totals()
group("totals go where they belong")

# --- The window's side: one table, two hands
with tempfile.TemporaryDirectory() as home:
    env = dict(os.environ, HOME=home, TAKUMI_GRID_FOLDER=home + "/T", XDG_STATE_HOME=home + "/state", TAKUMI_NOW=str(int(NOW.timestamp())), XDG_DATA_HOME=home + "/data", PATH=home + "/bin:/usr/bin:/bin")
    os.makedirs(home + "/bin")
    Path(home + "/bin/gio").write_text("#!/bin/sh\nexit 1\n"); os.chmod(home + "/bin/gio", 0o755)
    def run(*a, **more):
        r = subprocess.run([sys.executable, "-I", str(ENGINE / "engine.py"), *a], env=dict(env, **more), capture_output=True, text=True)
        return r.returncode, json.loads(r.stdout or "{}")
    class Window:
        def __init__(self):
            self.p = subprocess.Popen([sys.executable, "-I", str(ENGINE / "engine.py"), "serve"], env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
            self.n = 0; self.kept = []
        def ask(self, do, **r):
            self.n += 1
            self.p.stdin.write(json.dumps(dict(r, do=do, n=self.n)) + "\n"); self.p.stdin.flush()
            while True:
                v = json.loads(self.p.stdout.readline())
                if v.get("n") == self.n: return v
                self.kept.append(v)
        def rest(self):
            while not self.kept: self.kept.append(json.loads(self.p.stdout.readline()))
            return self.kept.pop(0)
        def end(self): self.p.stdin.close(); self.p.wait(10)
    w = Window()
    v = w.ask("new", name="Trip", rows=[["What", "Cost"], ["Bus", "$4"]])
    same((v["ok"], v["info"]["id"], v["cells"]["1,1"]["t"]), (True, "Trip.grid", "$4"), "made")
    v = w.ask("set", at=[2, 0], rows=[["Hotel", "$60"]])
    same(sorted(v["cells"]), ["2,0", "2,1"], "only what changed is told")
    same(w.rest()["kept"], True, "written")
    code, r = run("set", "trip", "A4", "Total | =SUM(Cost)", TAKUMI_WHO="claude")
    same((code, r["out"], r["count"]), (0, "B4 = $64", 2), "an agent writes in the same table")
    v = w.ask("look")
    same((v["came"]["who"], v["came"]["count"], v["cells"]["3,1"]["t"]), ("claude", 2, "$64"), "the window sees it, and whose it is")
    v = w.ask("undo"); same(v["gone"], ["3,0", "3,1"], "and can take it back"); w.rest()
    same(w.ask("redo")["cells"]["3,1"]["t"], "$64", "and again"); w.rest()
    run("set", "Trip", "D1", "Note"); v = w.ask("set", at=[1, 1], rows=[["$5"]])
    same((v["cells"]["0,3"]["t"], v["cells"]["3,1"]["t"]), ("Note", "$65"), "a change made meanwhile is under this one")
    w.rest(); same("Note" in Path(home + "/T/Trip.grid").read_text() and '"5"' in Path(home + "/T/Trip.grid").read_text(), True, "both are in the file")
    v = w.ask("draft", src="=SUM(co", caret=7)["draft"]
    same(([o["say"] for o in v["offers"]][:2], v["call"]["name"], v["word"]), (["Cost", "COLUMN"], "SUM", 2), "what could come next")
    v = w.ask("draft", src="=Cost*SUM(Cost, B2)", caret=1, at=[5, 3])["draft"]; same([a["a"] for a in v["areas"]], [[5, 1, 5, 1], [1, 1, 2, 1], [1, 1, 1, 1]], "a heading alone is this row, in a sum the column")
    v = w.ask("draft", src="=IF(B2>1,", caret=9)["draft"]; same((v["areas"][0]["a"], v["call"]["at"]), ([1, 1, 1, 1], 1), "what is read, and which argument it is at")
    v = w.ask("sums", areas=[[1, 1, 2, 1]], at=[3, 1]); same((v["sums"]["sum"], v["sums"]["mean"], v["reads"]), ("$65", "$32.50", [[1, 1, 2, 1]]), "what is chosen adds up")
    v = w.ask("duplicate", id="Trip.grid"); same((v["whole"], v["info"]["id"], v["cells"]["3,1"]["t"]), (True, "Trip 2.grid", "$65"), "a copy, open")
    v = w.ask("remove", id="Trip 2.grid"); same((v["shut"], v["binned"], os.path.exists(home + "/T/Trip 2.grid")), (True, "Trip 2.grid", False), "in the Trash")
    v = w.ask("unremove"); same((v["info"]["id"], os.path.exists(home + "/T/Trip 2.grid")), ("Trip 2.grid", True), "and back at once")
    same(w.ask("unremove").get("whole"), None, "once only")
    w.ask("open", id="Trip.grid"); v = w.ask("remove", id="Trip 2.grid"); same((v.get("shut"), w.ask("sums", areas=[[1, 1, 2, 1]])["sums"]["sum"]), (None, "$65"), "another table's going leaves the open one")
    same(w.ask("remove", id="../x.grid")["ok"], False, "nothing outside the folder is put away")
    same(w.ask("open", id="../x.grid")["ok"], False, "no table outside the folder"); same(w.ask("open", id="no.grid")["ok"], False, "none that is not there")
    same(w.ask("set", at=[19999, 0], rows=[["1"], ["2"]])["ok"], False, "not past the last row")
    os.remove(home + "/T/Trip.grid"); v = w.ask("set", at=[5, 0], rows=[["kept"]])
    same((v["ok"], v["code"], os.path.exists(home + "/T/Trip.grid")), (False, 4, False), "a table deleted elsewhere is not made again unasked")
    v = w.ask("duplicate", id="Trip.grid"); same((v["info"]["id"], v["cells"]["3,1"]["t"]), ("Trip.grid", "$65"), "a copy keeps what was in it")
    os.chmod(home + "/T", 0o500); w.ask("set", at=[6, 0], rows=[["later"]]); v = w.rest(); os.chmod(home + "/T", 0o700)
    same(v["kept"] if os.geteuid() else False, False, "what cannot be written is said"); w.ask("set", at=[7, 0], rows=[["now"]]); w.rest()
    same("later" in Path(home + "/T/Trip.grid").read_text(), True, "and written with the next one")
    same(w.ask("rename", name="Trip/2027")["info"]["name"], "Trip-2027", "a name no file can have"); same(w.ask("remove")["shut"], True, "taken out")
    same((os.path.exists(home + "/T/Trip-2027.grid"), os.path.exists(home + "/data/Trash/files/Trip-2027.grid")), (False, True), "to the Trash")
    w.p.stdin.write("nonsense\n[]\n"); same(w.ask("list")["ok"], True, "nonsense is answered, not the end of it")
    w.end(); same(w.p.returncode, 0, "it ends with the window")
    group("the window and an agent work in one table, and nothing is lost")

    w = Window()
    same(w.ask("new", name="Prices")["info"]["heading"], True, "a blank table starts with headings")
    v = w.ask("set", at=[0, 0], rows=[["Price", "Count", "Cost"], ["125", "5", "=Price*Count"]])
    same(v["cells"]["1,2"]["t"], "625", "the example works without a trip to the menu")
    same(w.ask("save")["ok"] and w.rest()["kept"], True, "save waits for the write")
    w.ask("set", at=[2, 0], rows=[[s] for s in "a b c d e f g h Bluebérry".split()])
    w.ask("new", name="Second"); w.rest()
    same(w.ask("search", word="BLUEBERRY")["matches"], ["Prices.grid"], "find a later cell even in a closed table")
    same(w.ask("search", word="price*count")["matches"], ["Prices.grid"], "find a formula by its input")
    same(w.ask("search", word="second")["matches"], ["Second.grid"], "find a blank table by name")
    same(w.ask("open", id="Prices.grid")["info"]["back"], True, "the other table kept its undo")
    same("10,0" in w.ask("undo")["gone"], True, "undo after switching"); w.rest()
    w.ask("open", id="Second.grid")
    same(w.ask("open", id="Prices.grid")["info"]["again"], True, "redo survives switching too")
    same(w.ask("redo")["cells"]["10,0"]["t"], "Bluebérry", "redo after switching"); w.rest()
    w.ask("open", id="Second.grid"); run("set", "Prices", "A11", "Pear")
    same(w.ask("open", id="Prices.grid")["info"]["back"], False, "an external change invalidates saved history")
    w.ask("undo")
    same(run("show", "Prices")[1]["json"]["cells"]["A11"]["shows"], "Pear", "stale undo never touches the new file")
    if os.geteuid():
        os.chmod(home + "/T", 0o500)
        try:
            w.ask("set", at=[11, 0], rows=[["Recovered"]])
            same(w.rest()["kept"], False, "write failure reported")
            for action in ("close", "new", "import", "open", "save"):
                same(w.ask(action, id="Second.grid")["ok"], False, "blocked after a failed write: " + action)
        finally: os.chmod(home + "/T", 0o700)
        same(w.ask("save")["ok"], True, "retry the same edit without typing again")
        w.ask("open", id="Second.grid")
        same(w.ask("open", id="Prices.grid")["cells"]["11,0"]["t"], "Recovered", "recovered value survives reopening")
        w.kept.clear()
        os.chmod(home + "/T", 0o500)
        try:
            w.ask("set", at=[11, 0], rows=[["Discard me"]])
            same(w.rest()["kept"], False, "another write failure reported")
        finally: os.chmod(home + "/T", 0o700)
        w.ask("look"); w.ask("list")
        same(w.ask("close", leave=True).get("shut"), True, "explicit discard can close the table")
        same(w.ask("open", id="Prices.grid")["cells"]["11,0"]["t"], "Recovered", "a poll or discard never retries a failed edit")
    w.end()
    group("new table headings, full search, retained history and recovery from a failed save")

    w = Window()
    run("new", "Stock", "What | Count", "Pens | 10", "Pens | 20", "Folders | 30")
    before = w.ask("open", id="Stock.grid")["info"]["revision"]
    run("insert", "Stock", "2")
    refresh = w.ask("look")
    same(refresh["came"]["shift"], {"down": True, "at": 1, "delta": 1}, "exact displacement even for duplicate row labels")
    same(w.ask("set", revision=before, at=[2, 1], rows=[["25"]]).get("missed"), True, "a stale draft is refused even after a refresh")
    w.ask("set", revision=refresh["info"]["revision"], at=[3, 1], rows=[["25"]]); w.rest()
    stock = run("show", "Stock")[1]["json"]["cells"]
    same((stock["B3"]["shows"], stock["B4"]["shows"]), ("10", "25"), "only the second Pens count changed")
    run("delete", "Stock", "4")
    same(w.ask("look")["came"]["shift"], {"down": True, "at": 3, "delta": -1}, "the window knows the draft's row was deleted")
    run("insert", "Stock", "B", "2")
    same(w.ask("look")["came"]["shift"], {"down": False, "at": 1, "delta": 2}, "the exact columns inserted")
    run("sort", "Stock", "What")
    moved = w.ask("look")["came"]
    same((moved["moves"], moved["shift"]), (True, None), "a sort cannot be guessed from the labels")
    run("insert", "Stock", "2"); run("set", "Stock", "D4", "101")
    moved = w.ask("look")["came"]
    same((moved["moves"], moved["shift"]), (True, None), "a batch needs a decision")
    w.end()
    group("a draft follows the exact command, and changes that race the editor are rejected")

    # A file that is not what the window last saw
    T_ = home + "/T/"
    def write(name, cells, **more): Path(T_ + name + ".grid").write_text(json.dumps({"takumi": "table", "version": 1, "heading": True, "cells": cells, **more}))
    w = Window()
    run("new", "New", "a | b", "1 | 2"); w.ask("open", id="New.grid"); write("New", {"A1": "precious"}, version=2)
    v = w.ask("set", at=[1, 0], rows=[["x"]]); same((v["ok"], "precious" in Path(T_ + "New.grid").read_text()), (False, True), "a newer Takumi's file is not written over")
    w.ask("duplicate", id="New.grid")
    run("new", "Old", "a | b", "1 | 2"); w.ask("open", id="Old.grid"); run("rename", "Old", "Fresh")
    v = w.ask("set", at=[1, 0], rows=[["7"]]); w.rest(); same((v["ok"], v["info"]["name"], os.path.exists(T_ + "Old.grid"), run("show", "Fresh")[1]["json"]["cells"]["A2"]["shows"]), (True, "Fresh", False, "7"), "a table renamed by a command is followed")
    run("new", "Moving", "n | v", "r1 | 1", "r2 | 2", "r3 | 3"); w.ask("open", id="Moving.grid"); run("insert", "Moving", "2")
    v = w.ask("set", at=[3, 1], rows=[["333"]]); same((v.get("missed"), v["cells"]["4,1"]["t"]), (True, "3"), "rows moved meanwhile: nothing goes into the wrong one")
    v = w.ask("set", at=[4, 1], rows=[["333"]])
    code, r = run("set", "Moving", "B3", "11"); w.rest(); w.ask("look"); c = run("show", "Moving")[1]["json"]["cells"]
    same((code, c["B3"]["shows"], c["B5"]["shows"]), (0, "11", "333"), "a command waits for what the window is writing")
    w.ask("insert", down=True, at=1, count=1); run("set", "Moving", "A1", "name"); w.rest(); w.ask("look")
    same(run("show", "Moving")[1]["json"]["cells"]["B6"]["shows"], "333", "and for rows it adds")
    copied = w.ask("copy", area=[3, 0, 3, 1], cut=True)["copied"]
    w.ask("paste", areas=[[7, 0, 7, 0]], text=copied, move=False)
    same(w.ask("copy", area=[3, 0, 3, 1])["copied"], copied, "Escape cancels a cut even with identical clipboard text")
    same(w.ask("copy", area=[7, 0, 7, 1])["copied"], copied, "the cancelled cut still pastes a copy")
    w.ask("copy", area=[3, 0, 3, 1], cut=True); run("insert", "Moving", "2"); w.ask("look")
    v = w.ask("paste", areas=[[9, 0, 9, 0]], text="r1\t11"); same((v["ok"], v["say"]), (False, "What was cut has changed since: cut it again"), "a cut row that moved is not another one")
    same(w.ask("paste", areas=[[9, 0, 9, 0]], text='"half\ta')["cells"]["9,0"]["t"], '"half', "a quote that is not closed is a quote"); w.rest()
    same(w.ask("paste", areas=[[11, 0, 11, 0]], text='"' + "x" * 200000)["ok"], False, "more than a cell holds is refused"); same(w.ask("list")["ok"], True, "and the engine goes on")
    w.ask("set", at=[12, 0], rows=[["a\ud800b"]]); same(w.rest()["kept"], True, "half a letter is written as none")
    os.symlink(T_ + "Moving.grid", T_ + "Link.grid"); same(w.ask("open", id="Link.grid")["ok"], False, "a link is not written over")
    w.ask("open", id="Fresh.grid"); write("Fresh", {"A1": "n", "A2": 1200, "A20001": "far", "A3": ["a", "b", "c"], "B2": True}); v = w.ask("look")
    same((v["cells"]["1,0"]["t"], v["cells"]["1,1"]["t"]), ("1200", "TRUE"), "a bare number is a number")
    before = Path(T_ + "Fresh.grid").read_text(); v = w.ask("set", at=[1, 0], rows=[["5"]]); code, r = run("set", "Fresh", "A2", "5")
    same((v["ok"], code, Path(T_ + "Fresh.grid").read_text() == before), (False, 6, True), "a file with something Grid does not know is left as it is")
    w.end()
    group("a file changed, renamed, spoilt or gone elsewhere is never written over")

    # Ways back
    way = home + "/way"
    def step(*a): run(*a, TAKUMI_UNDO_FILE=way); return Path(way).read_text().split()[-1]
    run("new", "Sorted", "Name | n", "b | 2", "a | 1", "c | 3"); s_ = step("sort", "Sorted", "Name"); run("set", "Sorted", "C2", "note")
    same(run("back", s_)[0], 5, "a sort goes back only while the table is as it left it"); run("clear", "Sorted", "C2"); same((run("back", s_)[0], run("show", "Sorted")[1]["json"]["cells"]["A2"]["shows"]), (0, "b"), "and then does")
    s_ = step("insert", "Sorted", "2"); run("set", "Sorted", "D1", "=B3"); same(run("back", s_)[0], 5, "nor rows added, once a formula counts on them")
    s_ = step("set", "Sorted", "B3", "9"); run("rename", "Sorted", "Kept"); run("new", "Sorted", "a | b", "x | y", "z | 9")
    same((run("back", s_)[0], run("show", "Kept")[1]["json"]["cells"]["B3"]["shows"], run("show", "Sorted")[1]["json"]["cells"]["B3"]["shows"]), (0, "2", "9"), "a change goes with its table to its new name")
    group("a way back never touches what came after, or another table")

    run("new", "Two", "A | B", "1 | 2"); ps = [subprocess.Popen([sys.executable, "-I", str(ENGINE / "engine.py"), "set", "Two", "A%d" % (i + 3), str(i)], env=env, stdout=subprocess.DEVNULL) for i in range(12)]
    [p.wait() for p in ps]
    same(run("show", "Two")[1]["json"]["cells"].get("A14", {}).get("shows"), "11", "twelve at once"); same(len(run("show", "Two", "A3:A14")[1]["json"]["cells"]), 12, "none lost")
    group("twelve commands at once each keep their change")

    p = Path(home + "/orders.csv")
    p.write_bytes("\ufeffName;Amount;Code;When\r\nAna;1.234,50;007;24.12.2026\r\n\"B;o\";-3,5;+265 1;=1+1\r\n".encode())
    code, r = run("import", str(p)); v = run("show", r["json"]["id"])[1]["json"]
    same((v["heading"], v["cells"]["B2"]["shows"], v["cells"]["A3"]["shows"], v["cells"]["C2"]["shows"], v["cells"]["D3"]), (True, "1,234.50", "B;o", "007", {"shows": "=1+1"}), "a German file of values, its = left as words")
    p.write_bytes("a\tb\n1\t2\n".encode("utf-16")); same(run("show", run("import", str(p))[1]["json"]["id"])[1]["json"]["cells"]["B2"]["shows"], "2", "tabs, two-byte letters")
    p.write_bytes(b"x\0y"); same(run("import", str(p))[0], 6, "not values")
    run("new", "Out", "Item | Price | When", "Pen & <ink> | $2.50 | 24 December", "Total | =SUM(Price) | =SPARK(B2:B9)")
    same(run("export", "Out", home + "/o.csv")[0], 0, "out as values"); same(Path(home + "/o.csv").read_text(), "Item,Price,When\nPen & <ink>,2.5,2026-12-24\nTotal,2.5,\n", "values anyone can read")
    same(run("export", "Out", home + "/o.csv")[0], 5, "never over a file"); same(run("export", "Out", home + "/o.xlsx")[0], 2, "no other ending")
    run("new", "Odd", "Said", "'=cmd(1)", "'@SUM(1)", "'-3+HYPERLINK(1)", "'+265 1", "'- milk", "=1+1"); run("export", "Odd", home + "/odd.csv")
    same(Path(home + "/odd.csv").read_text().split(), ["Said", "'=cmd(1)", "'@SUM(1)", "'-3+HYPERLINK(1)", "+265", "1", "-", "milk", "2"], "words no other program runs")
    v = run("show", run("import", home + "/odd.csv")[1]["json"]["id"])[1]["json"]["cells"]
    same([v[c]["shows"] for c in ("A2", "A3", "A4", "A5")], ["=cmd(1)", "@SUM(1)", "-3+HYPERLINK(1)", "+265 1"], "and back as they were")
    same(run("export", "Out", home + "/o.ods")[0], 0, "out as a spreadsheet")
    from xml.dom import minidom
    with zipfile.ZipFile(home + "/o.ods") as z:
        x = z.read("content.xml").decode(); minidom.parseString(x); minidom.parseString(z.read("META-INF/manifest.xml"))
        same((z.infolist()[0].filename, z.infolist()[0].compress_type), ("mimetype", 0), "its kind first, as it is")
        same("of:=SUM([.B2:.B2])" in x and "Pen &amp; &lt;ink&gt;" in x and 'office:date-value="2026-12-24"' in x, True, "with its formulas, words and days")
    group("in from other people's files, and out to other programs")

# --- How long it takes
t = table([["Item", "Price", "Count", "Cost"]] + [["a", str(i), "2", "=Price*Count"] for i in range(3000)] + [["Total", "=SUM(Price)", "", "=SUM(Cost)"]], True)
at = time.perf_counter(); t.forget(); t.work(); took = time.perf_counter() - at
same(took < 3, True, "%.2f s" % took)
group("three thousand rows work out in %d ms" % (took * 1000))
def timed(what, most, rows, heading=False):
    t = table(rows, heading); at = time.perf_counter(); t.forget(); t.work()
    for k in t.cells: t.show(k)
    took = time.perf_counter() - at; same(took < most, True, "%s: %.2f s" % (what, took)); return t
timed("running totals", 6, [[str(i), "=SUM(A$1:A%d)" % (i + 1)] for i in range(6000)])
timed("running totals of formulas", 6, [[str(i), "=A%d*2" % (i + 1), "=SUM(B$1:B%d)" % (i + 1)] for i in range(4000)])
timed("each cell the sum of the row over it", 2, [["1"] * 12] + [["=" + "+".join("%s%d" % (F.letters(c), r) for c in range(12))] * 12 for r in range(1, 12)])
t = timed("words that double", 1, [['=REPT("x",10000)']] + [["=A%d&A%d" % (i, i)] for i in range(1, 30)]); same(t.work()[(29, 0)].kind, "value", "words stop at what a cell holds")
timed("a pattern of many stars", 1, [["a" * 200], ['=COUNTIF(A1:A1,"*a*a*a*a*a*a*a*b")']])
group("long sums, long chains and unkind patterns end")
print("   %d things looked at" % seen)
sys.exit(1 if failed else 0)
