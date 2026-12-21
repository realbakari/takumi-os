// The terminal's screen as a model, with no drawing and no process: a grid of cells, the lines that scrolled off
// above it, the cursor, the modes a program sets, and the commands the shell marked (OSC 133). The parser
// (parser.h) calls it; the view (view.h) reads it. QtCore only, so test/terminal drives it without a window.
#pragma once

#include <QString>
#include <QVector>
#include <QByteArray>
#include <QDateTime>
#include <deque>
#include <functional>

namespace takumi {

// A colour: the theme's own ink or ground, one of the 256 indexed colours, or a 24-bit one.
struct Color {
    enum Kind : quint8 { Default = 0, Indexed = 1, Rgb = 2 };
    quint32 v = 0;   // kind in the top byte, then the index or 0xRRGGBB
    static Color def() { return {}; }
    static Color indexed(int i) { Color c; c.v = (quint32(Indexed) << 24) | quint32(i & 0xff); return c; }
    static Color rgb(int r, int g, int b) { Color c; c.v = (quint32(Rgb) << 24) | (quint32(r & 0xff) << 16) | (quint32(g & 0xff) << 8) | quint32(b & 0xff); return c; }
    Kind kind() const { return Kind(v >> 24); }
    int index() const { return int(v & 0xff); }
    quint32 rgb24() const { return v & 0xffffff; }
    bool operator==(const Color &o) const { return v == o.v; }
    bool operator!=(const Color &o) const { return v != o.v; }
};

enum Attr : quint16 {
    Bold = 1 << 0, Dim = 1 << 1, Italic = 1 << 2, Underline = 1 << 3, Blink = 1 << 4, Inverse = 1 << 5,
    Hidden = 1 << 6, Strike = 1 << 7, DoubleUnderline = 1 << 8, Overline = 1 << 9, CurlyUnderline = 1 << 10,
};

struct Cell {
    char32_t ch = U' ';
    char32_t mark = 0;     // one combining mark on the character, if any
    Color fg, bg;
    quint16 attr = 0;
    quint8 width = 1;      // 1, 2 for the left half of a wide character, 0 for its right half
    quint16 link = 0;      // an OSC 8 link, by its number in Screen::links (0: none)
    bool operator==(const Cell &o) const { return ch == o.ch && mark == o.mark && fg == o.fg && bg == o.bg && attr == o.attr && width == o.width && link == o.link; }
};

struct Line {
    QVector<Cell> cells;
    bool wrapped = false;  // it goes on in the next line: the program wrote past the edge
};

// A command the shell marked: where its prompt, its command line and its output start, by absolute line
// (counted from the first line this terminal ever had), when it ran, and how it ended.
struct Block {
    qint64 prompt = -1, input = -1, output = -1, end = -1;
    int inputCol = 0;
    QString command;
    QDateTime started, finished;
    int exit = -1;          // -1 while it runs or when the shell did not say
    bool running() const { return output >= 0 && !finished.isValid(); }
};

class Screen {
public:
    Screen(int cols, int rows, int scrollbackLimit = 10000);

    int cols() const { return m_cols; }
    int rows() const { return m_rows; }
    void resize(int cols, int rows);

    // What the parser does.
    void print(char32_t c);
    void bell() { m_bells++; }
    void backspace();
    void tab(int n = 1);
    void backTab(int n = 1);
    void lineFeed();
    void carriageReturn() { m_cx = 0; m_pendingWrap = false; }
    void reverseIndex();
    void nextLine() { carriageReturn(); lineFeed(); }
    void setTabStop() { if (m_cx < m_tabs.size()) m_tabs[m_cx] = true; }
    void clearTabStop(int how);
    void moveTo(int row, int col);          // 0-based, inside the margins when origin mode is on
    void moveBy(int drow, int dcol);
    void setColumn(int col) { moveTo(m_originMode ? m_cy - m_top : m_cy, col); }
    void setRow(int row) { moveTo(row, m_cx); }
    void eraseInDisplay(int how);
    void eraseInLine(int how);
    void eraseChars(int n);
    void insertChars(int n);
    void deleteChars(int n);
    void insertLines(int n);
    void deleteLines(int n);
    void scrollUp(int n);                   // the region's content moves up: new blank lines at its bottom
    void scrollDown(int n);
    void setMargins(int top, int bottom);   // 0-based, inclusive; -1 for the whole screen
    void repeatLast(int n);
    void saveCursor();
    void restoreCursor();
    void reset();
    void alignmentTest();                    // DECALN: the screen full of E

    // Character sets: G0 and G1, each ASCII or the DEC line drawing set, and which one prints.
    void designate(int g, char set) { if (g >= 0 && g < 2) m_charset[g] = set; }
    void shift(int g) { m_gl = g & 1; }

    // Attributes for what prints next.
    Cell &pen() { return m_pen; }
    void resetPen() { quint16 link = m_pen.link; m_pen = Cell(); m_pen.link = link; }

    // Modes.
    bool autoWrap = true, insertMode = false, cursorVisible = true, appCursorKeys = false, appKeypad = false,
         bracketedPaste = false, focusEvents = false, syncOutput = false, reverseVideo = false, newlineMode = false;
    enum Mouse { MouseOff = 0, MouseClick = 1000, MouseDrag = 1002, MouseMotion = 1003 } mouse = MouseOff;
    bool mouseSgr = false;
    int cursorShape = 0;                     // DECSCUSR: 0 or 1 block blinking, 2 block, 3/4 underline, 5/6 bar
    void setOriginMode(bool on) { m_originMode = on; moveTo(0, 0); }
    bool originMode() const { return m_originMode; }
    void setAltScreen(bool on, bool saveCursor, bool clear);
    bool altScreen() const { return m_alt; }

    // Reading it back.
    int cursorRow() const { return m_cy; }
    int cursorCol() const { return m_cx; }
    const Line &row(int r) const { return m_lines[r]; }
    int scrollbackCount() const { return int(m_scrollback.size()); }
    const Line &scrollbackLine(int i) const { return m_scrollback[size_t(i)]; }   // 0 is the oldest kept
    int totalLines() const { return scrollbackCount() + m_rows; }
    const Line &lineAt(int i) const { return i < scrollbackCount() ? scrollbackLine(i) : row(i - scrollbackCount()); }
    // Absolute numbering: the first line ever is 0, so marks keep their place as lines scroll off and are dropped.
    qint64 firstKept() const { return m_dropped; }
    qint64 absoluteOfRow(int r) const { return m_dropped + scrollbackCount() + r; }
    int indexOfAbsolute(qint64 a) const { return int(a - m_dropped); }   // into lineAt; negative when dropped
    QString lineText(int i, int from = 0, int to = -1) const;   // a line as text, trailing blanks left out
    QString text(int fromLine, int fromCol, int toLine, int toCol) const;   // a stretch, wrapped lines joined
    quint64 version() const { return m_version; }
    quint64 bells() const { return m_bells; }

    // What the shell and programs said about themselves.
    QString title, iconTitle, cwd;
    QStringList links;
    QVector<Block> blocks;
    void markPrompt();
    void markInput();
    void markOutput();
    void markEnd(int exitCode);
    std::function<void()> onBlocksChanged;

private:
    Line blankLine() const;
    Cell blankCell() const;
    void scrollRegionUp(int top, int bottom, int n);
    void scrollRegionDown(int top, int bottom, int n);
    void pushScrollback(Line &&l);
    void touch() { m_version++; }
    void clampCursor();
    void resetTabs();

    int m_cols, m_rows, m_limit;
    QVector<Line> m_lines, m_saveLines;
    std::deque<Line> m_scrollback;
    qint64 m_dropped = 0;
    int m_cx = 0, m_cy = 0, m_top = 0, m_bottom = 0;
    bool m_pendingWrap = false, m_originMode = false, m_alt = false;
    Cell m_pen;
    char32_t m_last = 0;
    char m_charset[2] = {'B', 'B'};
    int m_gl = 0;
    QVector<bool> m_tabs;
    struct Saved { int cx = 0, cy = 0; Cell pen; bool originMode = false, pendingWrap = false; char charset[2] = {'B', 'B'}; int gl = 0; } m_saved, m_altSaved;
    quint64 m_version = 0, m_bells = 0;
};

}  // namespace takumi
