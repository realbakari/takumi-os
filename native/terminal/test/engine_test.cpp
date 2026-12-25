// The terminal's engine without a window: sequences a program writes, fed to the parser, and the screen read back.
// Built and run by test/terminal where Qt's qmake is installed (the test VM, a Takumi computer).
#include "../src/boxes.h"
#include "../src/keys.h"
#include "../src/parser.h"
#include "../src/screen.h"

#include <QCoreApplication>
#include <QImage>
#include <QPainter>
#include <QTextStream>
#include <clocale>

using namespace takumi;

static int failures = 0, checks = 0;
static void check(bool ok, const char *what) {
    checks++;
    if (!ok) { failures++; QTextStream(stdout) << "   FAIL: " << what << "\n"; }
}

struct T {
    Screen s;
    Parser p;
    QByteArray replies;
    T(int c = 20, int r = 5, int history = 100) : s(c, r, history), p(&s) { p.reply = [this](const QByteArray &b) { replies += b; }; }
    T &w(const char *x) { p.feed(QByteArray(x)); return *this; }
    QString row(int r) const { return s.lineText(s.scrollbackCount() + r); }
};

// A character that is drawn, alone in the middle of a picture three cells by three: how much ink is on each pixel.
struct Drawn {
    int w, h;
    QImage at;
    Drawn(char32_t ch, int w, int h, int light) : w(w), h(h), at(w * 3, h * 3, QImage::Format_ARGB32_Premultiplied) {
        at.fill(Qt::transparent);
        QPainter p(&at);
        p.setRenderHint(QPainter::Antialiasing, true);         // as the window paints
        p.translate(w, h);
        drawItself(&p, ch, w, h, light, Qt::white);
    }
    int ink(int x, int y) const { return qAlpha(at.pixel(w + x, h + y)); }
    bool kept() const {                                        // nothing outside its cell
        for (int y = 0; y < 3 * h; y++) for (int x = 0; x < 3 * w; x++)
            if ((x < w || x >= 2 * w || y < h || y >= 2 * h) && qAlpha(at.pixel(x, y))) return false;
        return true;
    }
    bool crisp() const {                                       // every pixel all or nothing
        for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) if (ink(x, y) != 0 && ink(x, y) != 255) return false;
        return true;
    }
    // The ink along one edge: 0 left, 1 top, 2 right, 3 foot
    QByteArray edge(int side) const {
        QByteArray out;
        for (int i = 0; i < (side % 2 ? w : h); i++) out += char(side % 2 ? ink(i, side == 1 ? 0 : h - 1) : ink(side == 0 ? 0 : w - 1, i));
        return out;
    }
};

static void boxes(int w, int h, int light) {
    const QByteArray size = QByteArray::number(w) + "x" + QByteArray::number(h) + ": ";
    const auto say = [&](bool ok, const char *what) { check(ok, (size + what).constData()); };
    bool kept = true, crisp = true, joins = true;
    for (char32_t c = 0x2500; c <= 0x28FF; c = c == 0x259F ? 0x2800 : c + 1) {
        const Drawn d(c, w, h, light);
        kept = kept && d.kept();
        if (c != 0x2591 && c != 0x2592 && c != 0x2593 && !(c >= 0x256D && c <= 0x2573)) crisp = crisp && d.crisp();
    }
    for (char32_t c = 0xE0B0; c <= 0xE0B7; c++) kept = kept && Drawn(c, w, h, light).kept();
    say(kept, "nothing is drawn outside its own cell");
    say(crisp, "lines, blocks and dots have no soft edge");
    // Each line leaves its cell where every other of its weight comes in
    const struct { char32_t across, down; const char32_t *with; } kinds[] = {
        {0x2500, 0x2502, U"\u250C\u2510\u2514\u2518\u251C\u2524\u252C\u2534\u253C\u256D\u256E\u256F\u2570"},
        {0x2501, 0x2503, U"\u250F\u2513\u2517\u251B\u2523\u252B\u2533\u253B\u254B"},
        {0x2550, 0x2551, U"\u2554\u2557\u255A\u255D\u2560\u2563\u2566\u2569\u256C"}};
    for (const auto &k : kinds) {
        const Drawn across(k.across, w, h, light), down(k.down, w, h, light);
        joins = joins && across.edge(0) == across.edge(2) && down.edge(1) == down.edge(3) && across.edge(0).contains(char(255)) && down.edge(1).contains(char(255));
        for (const char32_t *c = k.with; *c; c++) {
            const Drawn d(*c, w, h, light);
            for (int side = 0; side < 4; side++) {
                const QByteArray e = d.edge(side);
                if (e.count(char(0)) < e.size()) joins = joins && e == (side % 2 ? down : across).edge(side);
            }
        }
    }
    say(joins, "every line meets the next one, light, heavy, double and rounded");
    // Halves and quarters are the whole, with nothing twice
    const auto whole = [&](std::initializer_list<char32_t> parts) {
        QVector<int> sum(w * h, 0);
        for (char32_t c : parts) { const Drawn d(c, w, h, light); for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) sum[y * w + x] += d.ink(x, y); }
        for (int v : sum) if (v != 255) return false;
        return true;
    };
    say(whole({0x2588}) && whole({0x2580, 0x2584}) && whole({0x258C, 0x2590}) && whole({0x2596, 0x2597, 0x2598, 0x259D})
        && whole({0x2599, 0x259D}) && whole({0x259A, 0x259E}) && whole({0x259B, 0x2597}) && whole({0x259C, 0x2596}) && whole({0x259F, 0x2598}),
        "halves and quarters make the whole cell, with no seam and nothing twice");
}

int main(int argc, char **argv) {
    std::setlocale(LC_ALL, "C.UTF-8");
    QCoreApplication app(argc, argv);

    { T t; t.w("hello\r\nworld");
      check(t.row(0) == "hello" && t.row(1) == "world" && t.s.cursorRow() == 1 && t.s.cursorCol() == 5, "text, CR and LF"); }
    { T t(10, 3); t.w("0123456789ab");
      check(t.row(0) == "0123456789" && t.row(1) == "ab" && t.s.row(0).wrapped, "a long line wraps at the edge and says so"); }
    { T t(10, 3); t.w("0123456789\r\n");
      check(t.row(1).isEmpty() && t.s.cursorRow() == 1 && !t.s.row(0).wrapped, "writing to the last column waits to wrap"); }
    { T t(10, 2); t.w("a\r\nb\r\nc\r\nd");
      check(t.s.scrollbackCount() == 2 && t.s.lineText(0) == "a" && t.row(1) == "d", "lines scrolled off go into the history"); }
    { T t; t.w("\033[2;3HX\033[1;1HY");
      check(t.row(1) == "  X" && t.row(0) == "Y", "CUP moves, 1-based"); }
    { T t; t.w("abcdef\033[3D\033[K");
      check(t.row(0) == "abc", "EL erases to the end"); }
    { T t; t.w("abcdef\033[1;3H\033[2P");
      check(t.row(0) == "abef", "DCH deletes characters"); }
    { T t; t.w("abcdef\033[1;3H\033[2@");
      check(t.row(0) == "ab  cdef", "ICH inserts blanks"); }
    { T t; t.w("\033[31;1mred\033[0m plain");
      const Cell &c = t.s.row(0).cells[0], &d = t.s.row(0).cells[4];
      check(c.fg == Color::indexed(1) && (c.attr & Bold) && d.fg == Color() && d.attr == 0, "SGR colour and bold, then reset"); }
    { T t; t.w("\033[38;2;10;20;30mx\033[48;5;200my\033[38:2::1:2:3mz");
      check(t.s.row(0).cells[0].fg == Color::rgb(10, 20, 30) && t.s.row(0).cells[1].bg == Color::indexed(200)
            && t.s.row(0).cells[2].fg == Color::rgb(1, 2, 3), "24-bit and 256 colours, semicolon and colon forms"); }
    { T t; t.w("\033[4:3mx\033[4:0my");
      check((t.s.row(0).cells[0].attr & CurlyUnderline) && !(t.s.row(0).cells[1].attr & (Underline | CurlyUnderline)), "curly underline and none"); }
    { T t; t.w("\xe6\x97\xa5\xe6\x9c\xac" "a");
      check(t.s.row(0).cells[0].width == 2 && t.s.row(0).cells[1].width == 0 && t.s.row(0).cells[4].ch == U'a' && t.s.cursorCol() == 5, "wide characters take two columns"); }
    { T t(5, 3); t.w("abcd\xe6\x97\xa5");
      check(t.row(0) == "abcd" && t.s.row(1).cells[0].width == 2, "a wide character never splits across the edge"); }
    { T t; t.w("e\xcc\x81x");
      check(t.s.row(0).cells[0].mark == 0x301 && t.s.row(0).cells[1].ch == U'x', "a combining mark joins its character"); }
    { T t; t.w("\xff" "a");
      check(t.s.row(0).cells[0].ch == U'\uFFFD' && t.s.row(0).cells[1].ch == U'a', "broken UTF-8 prints a replacement"); }
    { T t; t.w("main\033[?1049hfull\033[?1049l");
      check(t.row(0) == "main" && !t.s.altScreen(), "the alternate screen keeps the main one underneath"); }
    { T t(10, 3); t.w("\033[?1049h1\r\n2\r\n3\r\n4\033[?1049l");
      check(t.s.scrollbackCount() == 0, "the alternate screen keeps no history"); }
    { T t(10, 4); t.w("1\r\n2\r\n3\r\n4\033[2;3r\033[2;1H\033[S");
      check(t.row(0) == "1" && t.row(1) == "3" && t.row(2).isEmpty() && t.row(3) == "4" && t.s.scrollbackCount() == 0, "scrolling inside margins"); }
    { T t(10, 4); t.w("1\r\n2\r\n3\r\n4\033[1;1H\033[L");
      check(t.row(0).isEmpty() && t.row(1) == "1" && t.row(3) == "3", "IL inserts a line"); }
    { T t; t.w("\033[3;4H\033[6n");
      check(t.replies == "\033[3;4R", "DSR answers where the cursor is"); }
    { T t; t.w("\033[c");
      check(t.replies == "\033[?62;22c", "DA answers what terminal this is"); }
    { T t; t.w("\033]2;my title\007\033]7;file://localhost/home/me/Work\033\\");
      check(t.s.title == "my title" && t.s.cwd == "/home/me/Work", "OSC 2 title and OSC 7 folder, both ends"); }
    { T t; t.w("\033(0lqk\033(B");
      check(t.row(0) == QString::fromUtf8("┌─┐"), "DEC line drawing"); }
    { T t; t.w("a\tb");
      check(t.s.row(0).cells[8].ch == U'b', "tab stops every eight"); }
    { T t; t.w("\033[?25l\033[?2004h\033[?1h\033[?1006h\033[?1002h");
      check(!t.s.cursorVisible && t.s.bracketedPaste && t.s.appCursorKeys && t.s.mouseSgr && t.s.mouse == Screen::MouseDrag, "private modes"); }
    { T t; t.w("\033[5 q");
      check(t.s.cursorShape == 5, "DECSCUSR sets the cursor's shape"); }
    { T t; t.w("ab\033[3b");
      check(t.row(0) == "abbbb", "REP repeats the last character"); }
    { T t; t.w("\033]0;x\033[31mR");
      check(t.s.title == "x" && t.s.row(0).cells[0].fg == Color::indexed(1), "a string ended by another escape still counts"); }
    { T t(10, 3); t.w("one\r\ntwo\033[2J");
      check(t.s.scrollbackCount() == 2 && t.s.lineText(0) == "one" && t.row(0).isEmpty(), "clearing the screen keeps what was on it in the history"); }
    { T t; t.w("x\033]8;;https://example.org\007link\033]8;;\007y");
      check(t.s.row(0).cells[0].link == 0 && t.s.row(0).cells[1].link == 1 && t.s.row(0).cells[5].link == 0 && t.s.links.value(0) == "https://example.org", "OSC 8 links"); }
    {
        // A command, as shell integration marks it: prompt, command line, output, end with its status.
        T t(30, 6);
        t.w("\033]133;A\007~ $ \033]133;B\007ls -la\r\n\033]133;C\007a\r\nb\r\n\033]133;D;2\007");
        t.w("\033]133;A\007~ $ ");
        const Block &b = t.s.blocks.value(0);
        check(t.s.blocks.size() == 2 && b.command == "ls -la" && b.exit == 2 && b.prompt == 0 && b.output == 1 && b.end == 2
              && b.finished.isValid(), "OSC 133 marks a command, its output and how it ended");
        check(t.s.blocks.value(1).running() == false && t.s.blocks.value(1).output < 0, "the next prompt starts a new block");
    }
    { T t(10, 2); t.w("\033]133;A\007$ \033]133;B\007x\r\n\033]133;C\007o1\r\no2\r\no3\r\no4");
      check(t.s.blocks.value(0).prompt == 0 && t.s.firstKept() == 0 && t.s.indexOfAbsolute(t.s.blocks.value(0).output) == 1, "marks keep their place as lines scroll"); }
    { T t(10, 4); t.w("1\r\n2\r\n3\r\n4"); t.s.resize(10, 2);
      check(t.row(0) == "3" && t.row(1) == "4" && t.s.scrollbackCount() == 2, "shrinking keeps the cursor's lines in sight");
      t.s.resize(10, 4);
      check(t.row(0) == "1" && t.row(3) == "4" && t.s.scrollbackCount() == 0, "growing brings lines back from the history"); }
    { T t(10, 2); t.w("\033[8;1H\033[99;99HZ");
      check(t.s.cursorRow() == 1 && t.s.cursorCol() == 9, "the cursor never leaves the screen"); }
    { T t(20, 3); t.w("abc\033[?6h\033[2;3r\033[1;1HZ");
      check(t.row(1) == "Z", "origin mode counts from the top margin"); }

    // Review fixes: a sequence cut short before a colour keeps the colour; copying ends on a whole emoji; colour
    // questions are answered by number only; a reset ends a synchronized frame.
    { T t; t.w("ab\xe2\x94\033[31mred");
      check(t.row(0) == QString::fromUtf8("ab\xef\xbf\xbdred") && t.s.row(0).cells[3].fg == Color::indexed(1), "broken UTF-8 then ESC: the colour is read, not printed"); }
    { T t; t.w("done \xf0\x9f\x8e\x89");
      const QString r = t.row(0);
      check(r.endsWith(QString::fromUtf8("\xf0\x9f\x8e\x89")) && !r.back().isHighSurrogate(), "a line ending in an emoji is copied whole"); }
    { T t; t.p.colourOf = [](int i) { return i == 1 ? QStringLiteral("#ff0000") : QStringLiteral("#000000"); };
      t.w("\033]4;1;?\007\033]4;\nrm -rf x\n;?\007\033]4;999;?\007");
      check(t.replies == QByteArray("\033]4;1;rgb:ffff/0000/0000\033\\"), "OSC 4: an index 0-255 is answered by its number; anything else is not echoed"); }
    { T t; t.w("\033[?2026h\033c");
      check(!t.s.syncOutput, "a reset ends a synchronized frame"); }

    // --- A new size: lines are broken and joined, nothing written is lost ---
    const auto all = [](const T &t) { return t.s.text(0, 0, t.s.totalLines() - 1, -1).trimmed(); };
    { T t(20, 4); t.w("the quick brown fox jumps\r\nshort\r\n$ ");
      const QString before = all(t);
      t.s.resize(8, 4);
      check(all(t) == before && t.s.lineText(0) == "the quic" && t.s.lineAt(0).wrapped, "narrower: a long line goes on in the next, whole");
      check(t.row(t.s.cursorRow()) == "$" && t.s.cursorCol() == 2, "narrower: the cursor stays on its line");
      t.s.resize(20, 4);
      check(all(t) == before && t.s.lineText(0) == "the quick brown fox" && t.s.cursorCol() == 2, "wide again: the line comes back whole"); }
    { T t(10, 3); t.w("0123456789abcde\r\n"); t.s.resize(30, 3);
      check(t.s.lineText(0) == "0123456789abcde" && t.s.cursorRow() == 1, "wider: a line broken by the edge is one line again"); }
    { T t(10, 6); t.w("one\r\ntwo"); t.s.resize(10, 3); t.s.resize(5, 6);
      check(t.row(0) == "one" && t.row(1) == "two" && t.s.scrollbackCount() == 0 && t.s.cursorRow() == 1, "a screen with room keeps its top where it was"); }
    { T t(5, 3); t.w("abcd\xe4\xbd\xa0x");
      check(t.s.text(0, 0, 1, -1) == QString::fromUtf8("abcd\xe4\xbd\xa0x"), "a wide letter that did not fit leaves no blank in a copy");
      t.s.resize(12, 3);
      check(t.row(0) == QString::fromUtf8("abcd\xe4\xbd\xa0x"), "nor in the line made whole"); }
    { T t(4, 3); t.w("ab\xe4\xbd\xa0"); t.s.resize(3, 3);
      check(t.s.text(0, 0, 1, -1) == QString::fromUtf8("ab\xe4\xbd\xa0") && t.s.row(1).cells[0].width == 2, "a wide letter is never cut in two"); }
    { T t(30, 6);
      t.w("\033]133;A\007$ \033]133;B\007cmd\r\n\033]133;C\007a long line of thirty letters.\r\nend\r\n\033]133;D;0\007\033]133;A\007$ \033]133;B\007");
      t.s.resize(12, 6);
      const Block b = t.s.blocks.value(0), c = t.s.blocks.value(1);
      check(t.s.lineText(t.s.indexOfAbsolute(b.output)) == "a long line" && t.s.lineText(t.s.indexOfAbsolute(b.end)) == "end"
            && t.s.lineText(t.s.indexOfAbsolute(c.prompt)) == "$" && c.inputCol == 2, "a command's marks go with its lines"); }
    { T t(20, 4); t.w("a line of the shell's own\r\n\033[?1049hvim");
      t.s.resize(10, 2); t.s.resize(20, 4); t.w("\033[?1049l");
      check(all(t) == "a line of the shell's own", "a resize under a full-screen program keeps the shell's lines"); }
    { T t(10, 2); t.w("\033]133;A\007$ \033]133;B\007typed too long"); t.s.resize(6, 3);
      check(!t.s.lineAt(0).wrapped, "the line being typed is left to its shell, which draws it anew"); }
    {   // Anything at all, at every size: no crash, and the cursor and marks stay inside
        unsigned seed = 7; const auto roll = [&seed](int n) { seed = seed * 1103515245u + 12345u; return int((seed >> 16) % unsigned(n)); };
        const char *bits[] = {"word ", "\r\n", "\xe4\xbd\xa0\xe5\xa5\xbd", "\033[H", "\033[2J", "\033[K", "\033[3P", "\033[2@", "\xf0\x9f\x91\xa9\xe2\x80\x8d\xf0\x9f\x92\xbb", "\033[41m", "\033[m",
                              "\033]133;A\007$ \033]133;B\007", "ls\r\n\033]133;C\007", "\033]133;D;1\007", "\033[?1049h", "\033[?1049l", "\033[5;3H", "\033[1J", "\033[2L", "\033[M", "\xe2\x9d\xa4\xef\xb8\x8f", "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "\033[3J", "\t"};
        T t(20, 6); bool ok = true; QByteArray last;
        for (int i = 0; i < 60000; i++) {
            const char *b = bits[roll(int(std::size(bits)))];
            if (roll(12) == 0) { last += "R"; t.s.resize(1 + roll(40), 1 + roll(12)); } else { last = last.right(80) + QByteArray(b).toPercentEncoding(); t.w(b); }
            ok = ok && t.s.cursorRow() >= 0 && t.s.cursorRow() < t.s.rows() && t.s.cursorCol() >= 0 && t.s.cursorCol() < t.s.cols() && t.s.scrollbackCount() <= 100;
            for (int r = 0; r < t.s.rows(); r++) ok = ok && t.s.row(r).cells.size() == t.s.cols();
            if (!ok) { QTextStream(stdout) << "   step " << i << ": " << t.s.cols() << "x" << t.s.rows() << " cursor " << t.s.cursorRow() << "," << t.s.cursorCol() << " history " << t.s.scrollbackCount() << " alt " << t.s.altScreen() << " row " << (t.s.rows() ? t.s.row(0).cells.size() : 0) << " prompt " << (t.s.blocks.isEmpty() ? -9 : t.s.indexOfAbsolute(t.s.blocks.last().prompt)) << " of " << t.s.totalLines() << " last " << last << "\n"; break; }
            if (!t.s.blocks.isEmpty()) ok = ok && t.s.indexOfAbsolute(t.s.blocks.last().prompt) < t.s.totalLines();
        }
        check(ok, "sixty thousand random writes and sizes: the screen stays whole");
        bool kept = true;
        for (int k = 0; k < 300; k++) {
            T u(30, 8, 5000);
            for (int i = 0; i < 12; i++) { QByteArray l; for (int j = roll(70); j > 0; j--) l += roll(9) ? "x" : roll(2) ? "\xe4\xbd\xa0" : " y"; u.p.feed(l + "\r\n"); }
            const QString was = all(u);
            for (int i = 0; i < 5; i++) u.s.resize(3 + roll(50), 2 + roll(10));
            kept = kept && all(u) == was;
        }
        check(kept, "three hundred texts through five sizes each: every character is still there");
    }

    // --- Copies, marks after a clear, characters of several parts, answers ---
    { T t(8, 3); t.w("echo aa bbb");
      check(t.s.text(0, 0, 1, -1) == "echo aa bbb", "a blank at the edge is kept in a copy"); }
    { T t(8, 6); t.w("\033]133;A\007$ \033]133;B\007echo  aa bbb\r\n\033]133;C\007");
      check(t.s.blocks.value(0).command == "echo  aa bbb", "and in the command that Run again types"); }
    { T t(20, 5); t.w("\033]133;A\007$ \033]133;B\007clear\r\n\033]133;C\007\033[H\033[2J\033]133;D;0\007\033]133;A\007$ ");
      const Block b = t.s.blocks.value(0);
      check(b.end < t.s.absoluteOfRow(0) && t.s.blocks.value(1).prompt == t.s.absoluteOfRow(0), "clear: its own block ends above the new prompt"); }
    { T t(20, 5); t.w("x\r\n\033]133;A\007$ \033]133;B\007\033[H\033[2J$ ls\r\n\033]133;C\007out");
      check(t.s.blocks.value(0).prompt >= t.s.absoluteOfRow(0) && t.s.blocks.value(0).command == "ls", "Ctrl+L at the prompt: the next command is read as typed"); }
    { T t(20, 5); t.w("\033]133;A\007$ \033]133;B\007");
      const bool none = t.s.typed().isEmpty(); t.w("echo a\033[D");
      const bool some = t.s.typed() == "echo a"; t.w("\r\n\033]133;C\007out");
      check(none && some && t.s.typed().isEmpty(), "what stands at the prompt is known, and nothing while a command runs"); }
    { T t(20, 6); t.w("\033]133;A\007$ \033]133;B\007one\r\n\033]133;C\0071\r\n\033]133;D;0\007\033]133;A\007$ \033]133;B\007top\r\n\033]133;C\007\033[H");
      const bool before = t.s.blocks.value(0).prompt >= 0; t.w("load");
      check(before && t.s.blocks.value(0).prompt == -1 && t.s.blocks.value(1).prompt == t.s.absoluteOfRow(0), "a program that writes over earlier commands takes their lines"); }
    { T t; t.w("\xf0\x9f\x91\xa9\xe2\x80\x8d\xf0\x9f\x92\xbb|");
      check(t.s.row(0).cells[2].ch == U'|' && t.row(0) == QString::fromUtf8("\xf0\x9f\x91\xa9\xe2\x80\x8d\xf0\x9f\x92\xbb|"), "an emoji of several parts is one character, two columns"); }
    { T t; t.w("\xf0\x9f\x87\xaf\xf0\x9f\x87\xb5|\xf0\x9f\x91\x8d\xf0\x9f\x8f\xbd|\xe2\x9d\xa4\xef\xb8\x8f|");
      check(t.s.row(0).cells[2].ch == U'|' && t.s.row(0).cells[5].ch == U'|' && t.s.row(0).cells[8].ch == U'|', "a flag, a skin tone and a picture heart are two columns each"); }
    { T t; t.w("e\xcc\x81\xcc\xa3x");
      check(t.row(0) == QString::fromUtf8("e\xcc\x81\xcc\xa3x") && t.s.row(0).cells[1].ch == U'x', "two marks on a letter are both kept"); }
    { T t; t.w("\xe4\xbd\xa0\xe5\xa5\xbd\033[1;2HZ\033[1;4H\033[K");
      check(t.row(0) == " Z", "half of a wide letter is never left behind"); }
    { T t; t.w("abc\033[!p");
      check(t.row(0) == "abc", "a soft reset leaves the screen"); }
    { T t; t.w("\033[?2026$p\033[?9999$p\033[>q\033P$qm\033\\\033P+q544e\033\\\033[?6n");
      check(t.replies == QByteArray("\033[?2026;2$y\033[?9999;0$y\033P>|takumi 1\033\\\033P0$r\033\\\033P0+r\033\\\033[?1;1R"), "a program that asks is answered"); }
    { T t; t.w("\033[?u\033[>1u\033[?u\033[?1049h\033[?u\033[?1049l\033[<u\033[?u");
      check(t.replies == QByteArray("\033[?0u\033[?1u\033[?0u\033[?0u"), "the keyboard protocol is pushed, asked and popped, each screen its own"); }
    check(encodeKey(Qt::Key_Escape, Qt::NoModifier, "\033", false, false, true) == "\033[27u"
          && encodeKey(Qt::Key_Return, Qt::ShiftModifier, "\r", false, false, true) == "\033[13;2u"
          && encodeKey(Qt::Key_I, Qt::ControlModifier, "\t", false, false, true) == "\033[105;5u"
          && encodeKey(Qt::Key_A, Qt::NoModifier, "a", false, false, true) == "a"
          && encodeKey(Qt::Key_Return, Qt::NoModifier, "\r", false, false, true) == "\r"
          && encodeKey(Qt::Key_I, Qt::ControlModifier, "\t", false, false) == "\t", "with it, no key is taken for another; without it, as before");
    { T t; t.w("\033]2;two\nlines\tof  title\007");
      check(t.s.title == "two lines of title", "a title is one line"); }
    { T t; t.w("\033]7;file://localhost/tmp\007\033]7;file://some-other-computer/etc\007");
      check(t.s.cwd == "/tmp", "a folder on another computer is not taken for one here"); }

    // What is drawn rather than written, at a laptop's size, at twice it, and small
    boxes(8, 23, 1);
    boxes(17, 45, 2);
    boxes(5, 11, 1);
    check(drawsItself(0x2500) && drawsItself(0x259F) && drawsItself(0x28FF) && drawsItself(0xE0B7)
          && !drawsItself('-') && !drawsItself('|') && !drawsItself(0x25A0) && !drawsItself(0xE0A0), "letters and symbols stay the font's");

    QTextStream(stdout) << "   " << checks << " engine checks\n";
    return failures ? 1 : 0;
}
