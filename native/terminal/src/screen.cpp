#include "screen.h"

#include <algorithm>
#include <cwchar>

namespace takumi {

// The DEC line drawing set, as programs select it with ESC ( 0: the letters ` to ~ draw boxes.
static char32_t lineDrawing(char32_t c) {
    static const char32_t map[] = {
        U'◆', U'▒', U'␉', U'␌', U'␍', U'␊', U'°', U'±', U'␤', U'␋', U'┘', U'┐', U'┌', U'└', U'┼', U'⎺',
        U'⎻', U'─', U'⎼', U'⎽', U'├', U'┤', U'┴', U'┬', U'│', U'≤', U'≥', U'π', U'≠', U'£', U'·'};
    if (c >= 0x60 && c <= 0x7e) return map[c - 0x60];
    return c;
}

// How many columns a character takes: 0 for a combining mark, 2 for a wide one (CJK, most emoji).
static int widthOf(char32_t c) {
    if (c < 0x7f) return c >= 0x20 ? 1 : 0;
    int w = ::wcwidth(wchar_t(c));
    if (w >= 0) return w;
    // The C library does not know it (a new emoji, or no UTF-8 locale): the emoji planes are wide.
    if ((c >= 0x1f300 && c <= 0x1faff) || (c >= 0x2600 && c <= 0x27bf)) return 2;
    return 1;
}

Screen::Screen(int cols, int rows, int scrollbackLimit)
    : m_cols(std::max(1, cols)), m_rows(std::max(1, rows)), m_limit(scrollbackLimit) {
    m_bottom = m_rows - 1;
    m_lines.fill(blankLine(), m_rows);
    resetTabs();
}

Cell Screen::blankCell() const {
    // Erasing fills with the pen's ground, as xterm does (back colour erase), and nothing else of it.
    Cell c;
    c.bg = m_pen.bg;
    return c;
}

Line Screen::blankLine() const {
    Line l;
    l.cells.fill(blankCell(), m_cols);
    return l;
}

void Screen::resetTabs() {
    m_tabs.fill(false, m_cols);
    for (int i = 8; i < m_cols; i += 8) m_tabs[i] = true;
}

void Screen::clampCursor() {
    m_cx = std::clamp(m_cx, 0, m_cols - 1);
    m_cy = std::clamp(m_cy, 0, m_rows - 1);
}

void Screen::pushScrollback(Line &&l) {
    if (m_alt) return;   // the full-screen programs' screen keeps no history
    m_scrollback.push_back(std::move(l));
    while (int(m_scrollback.size()) > m_limit) { m_scrollback.pop_front(); m_dropped++; }
}

void Screen::resize(int cols, int rows) {
    cols = std::max(1, cols); rows = std::max(1, rows);
    if (cols == m_cols && rows == m_rows) return;
    // Fewer rows: the top lines go into the history while the cursor would fall off the bottom, so what was just
    // written stays in sight; then the bottom ones go.
    while (m_rows > rows) {
        if (m_cy == m_rows - 1 || m_cy >= rows) { Line l = m_lines.takeFirst(); pushScrollback(std::move(l)); m_cy--; }
        else m_lines.removeLast();
        m_rows--;
    }
    // More rows: lines come back from the history first, as a terminal grown taller shows more of what went.
    while (m_rows < rows) {
        if (!m_alt && !m_scrollback.empty()) { m_lines.prepend(std::move(m_scrollback.back())); m_scrollback.pop_back(); m_cy++; }
        else m_lines.append(blankLine());
        m_rows++;
    }
    for (Line &l : m_lines) {
        Cell blank;
        if (l.cells.size() > cols && cols > 0 && l.cells[cols - 1].width == 2) l.cells[cols - 1] = blank;
        l.cells.resize(cols);
        for (int i = m_cols; i < cols; i++) l.cells[i] = blank;
    }
    for (Line &l : m_saveLines) l.cells.resize(cols);
    m_cols = cols;
    // The screen kept under a full-screen program follows the new size too.
    if (m_alt) {
        while (m_saveLines.size() > rows) m_saveLines.removeFirst();
        while (m_saveLines.size() < rows) m_saveLines.append(blankLine());
    }
    m_top = 0; m_bottom = m_rows - 1;
    resetTabs();
    m_pendingWrap = false;
    clampCursor();
    touch();
}

void Screen::print(char32_t c) {
    if (m_charset[m_gl] == '0') c = lineDrawing(c);
    int w = widthOf(c);
    if (w == 0) {
        // A combining mark joins the character before it.
        int x = m_pendingWrap ? m_cx : m_cx - 1;
        if (x >= 0) {
            Cell &cell = m_lines[m_cy].cells[x];
            if (cell.width == 0 && x > 0) m_lines[m_cy].cells[x - 1].mark = c; else cell.mark = c;
            touch();
        }
        return;
    }
    if (m_pendingWrap) {
        if (autoWrap) { m_lines[m_cy].wrapped = true; carriageReturn(); lineFeed(); }
        m_pendingWrap = false;
    }
    if (w == 2 && m_cx == m_cols - 1) {
        // A wide character never splits: it goes to the next line, leaving the last column blank.
        if (autoWrap) { m_lines[m_cy].cells[m_cx] = blankCell(); m_lines[m_cy].wrapped = true; carriageReturn(); lineFeed(); }
        else return;
    }
    Line &line = m_lines[m_cy];
    if (insertMode) {
        for (int i = m_cols - 1; i >= m_cx + w; i--) line.cells[i] = line.cells[i - w];
    }
    // Writing over half of a wide character blanks its other half.
    auto clearPair = [&](int x) {
        if (x < 0 || x >= m_cols) return;
        if (line.cells[x].width == 0 && x > 0) line.cells[x - 1] = blankCell();
        if (line.cells[x].width == 2 && x + 1 < m_cols) line.cells[x + 1] = blankCell();
    };
    clearPair(m_cx);
    if (w == 2) clearPair(m_cx + 1);
    Cell cell = m_pen;
    cell.ch = c; cell.mark = 0; cell.width = quint8(w);
    line.cells[m_cx] = cell;
    if (w == 2) { Cell right = m_pen; right.ch = 0; right.width = 0; line.cells[m_cx + 1] = right; }
    m_last = c;
    if (m_cx + w >= m_cols) { m_cx = m_cols - 1; m_pendingWrap = true; }
    else m_cx += w;
    touch();
}

void Screen::repeatLast(int n) {
    if (!m_last) return;
    n = std::min(n, m_cols * m_rows);
    for (int i = 0; i < n; i++) print(m_last);
}

void Screen::backspace() {
    if (m_pendingWrap) { m_pendingWrap = false; return; }
    if (m_cx > 0) m_cx--;
}

void Screen::tab(int n) {
    m_pendingWrap = false;
    while (n-- > 0) {
        int x = m_cx + 1;
        while (x < m_cols - 1 && !m_tabs[x]) x++;
        m_cx = std::min(x, m_cols - 1);
    }
}

void Screen::backTab(int n) {
    m_pendingWrap = false;
    while (n-- > 0 && m_cx > 0) {
        int x = m_cx - 1;
        while (x > 0 && !m_tabs[x]) x--;
        m_cx = x;
    }
}

void Screen::clearTabStop(int how) {
    if (how == 0 && m_cx < m_tabs.size()) m_tabs[m_cx] = false;
    else if (how == 3) m_tabs.fill(false);
}

void Screen::lineFeed() {
    m_pendingWrap = false;
    if (m_cy == m_bottom) scrollRegionUp(m_top, m_bottom, 1);
    else if (m_cy < m_rows - 1) m_cy++;
    if (newlineMode) m_cx = 0;
    touch();
}

void Screen::reverseIndex() {
    m_pendingWrap = false;
    if (m_cy == m_top) scrollRegionDown(m_top, m_bottom, 1);
    else if (m_cy > 0) m_cy--;
    touch();
}

void Screen::moveTo(int row, int col) {
    m_pendingWrap = false;
    if (m_originMode) { row += m_top; m_cy = std::clamp(row, m_top, m_bottom); }
    else m_cy = std::clamp(row, 0, m_rows - 1);
    m_cx = std::clamp(col, 0, m_cols - 1);
    touch();
}

void Screen::moveBy(int drow, int dcol) {
    m_pendingWrap = false;
    int top = (m_cy >= m_top && m_cy <= m_bottom) ? m_top : 0;
    int bottom = (m_cy >= m_top && m_cy <= m_bottom) ? m_bottom : m_rows - 1;
    m_cy = std::clamp(m_cy + drow, top, bottom);
    m_cx = std::clamp(m_cx + dcol, 0, m_cols - 1);
    touch();
}

void Screen::eraseInLine(int how) {
    Line &l = m_lines[m_cy];
    int from = how == 0 ? m_cx : 0, to = how == 1 ? m_cx : m_cols - 1;
    if (how == 2) { from = 0; to = m_cols - 1; }
    for (int i = from; i <= to && i < m_cols; i++) l.cells[i] = blankCell();
    if (how != 1) l.wrapped = false;
    m_pendingWrap = false;
    touch();
}

void Screen::eraseInDisplay(int how) {
    if (how == 0) {
        eraseInLine(0);
        for (int r = m_cy + 1; r < m_rows; r++) m_lines[r] = blankLine();
    } else if (how == 1) {
        eraseInLine(1);
        for (int r = 0; r < m_cy; r++) m_lines[r] = blankLine();
    } else if (how == 2) {
        // A clear screen (the shell's Ctrl+L, `clear`) keeps what was on it: it moves into the history first, so
        // scrolling up still finds it.
        if (!m_alt) {
            int last = m_rows - 1;
            while (last >= 0) {
                bool blank = true;
                for (const Cell &c : m_lines[last].cells) if (c.ch != U' ' || c.bg != Color()) { blank = false; break; }
                if (!blank) break;
                last--;
            }
            for (int r = 0; r <= last; r++) pushScrollback(Line(m_lines[r]));
        }
        for (int r = 0; r < m_rows; r++) m_lines[r] = blankLine();
    } else if (how == 3) {
        m_dropped += qint64(m_scrollback.size());
        m_scrollback.clear();
    }
    touch();
}

void Screen::eraseChars(int n) {
    Line &l = m_lines[m_cy];
    for (int i = m_cx; i < std::min(m_cols, m_cx + std::max(1, n)); i++) l.cells[i] = blankCell();
    m_pendingWrap = false;
    touch();
}

void Screen::insertChars(int n) {
    Line &l = m_lines[m_cy];
    n = std::clamp(n, 1, m_cols - m_cx);
    for (int i = m_cols - 1; i >= m_cx + n; i--) l.cells[i] = l.cells[i - n];
    for (int i = m_cx; i < m_cx + n; i++) l.cells[i] = blankCell();
    m_pendingWrap = false;
    touch();
}

void Screen::deleteChars(int n) {
    Line &l = m_lines[m_cy];
    n = std::clamp(n, 1, m_cols - m_cx);
    for (int i = m_cx; i < m_cols - n; i++) l.cells[i] = l.cells[i + n];
    for (int i = m_cols - n; i < m_cols; i++) l.cells[i] = blankCell();
    m_pendingWrap = false;
    touch();
}

void Screen::scrollRegionUp(int top, int bottom, int n) {
    n = std::clamp(n, 1, bottom - top + 1);
    for (int i = 0; i < n; i++) {
        Line l = m_lines.takeAt(top);
        // Only lines leaving the whole screen's top go into the history, never a margin's.
        if (top == 0) pushScrollback(std::move(l));
        m_lines.insert(bottom, blankLine());
    }
    touch();
}

void Screen::scrollRegionDown(int top, int bottom, int n) {
    n = std::clamp(n, 1, bottom - top + 1);
    for (int i = 0; i < n; i++) {
        m_lines.removeAt(bottom);
        m_lines.insert(top, blankLine());
    }
    touch();
}

void Screen::scrollUp(int n) { scrollRegionUp(m_top, m_bottom, n); }
void Screen::scrollDown(int n) { scrollRegionDown(m_top, m_bottom, n); }

void Screen::insertLines(int n) {
    if (m_cy < m_top || m_cy > m_bottom) return;
    scrollRegionDown(m_cy, m_bottom, n);
    m_cx = 0;
}

void Screen::deleteLines(int n) {
    if (m_cy < m_top || m_cy > m_bottom) return;
    n = std::clamp(n, 1, m_bottom - m_cy + 1);
    for (int i = 0; i < n; i++) { m_lines.removeAt(m_cy); m_lines.insert(m_bottom, blankLine()); }
    m_cx = 0;
    touch();
}

void Screen::setMargins(int top, int bottom) {
    if (top < 0) top = 0;
    if (bottom < 0 || bottom >= m_rows) bottom = m_rows - 1;
    if (top >= bottom) return;
    m_top = top; m_bottom = bottom;
    moveTo(0, 0);
}

void Screen::saveCursor() {
    m_saved.cx = m_cx; m_saved.cy = m_cy; m_saved.pen = m_pen; m_saved.originMode = m_originMode;
    m_saved.pendingWrap = m_pendingWrap; m_saved.charset[0] = m_charset[0]; m_saved.charset[1] = m_charset[1]; m_saved.gl = m_gl;
}

void Screen::restoreCursor() {
    m_cx = m_saved.cx; m_cy = m_saved.cy; m_pen = m_saved.pen; m_originMode = m_saved.originMode;
    m_pendingWrap = m_saved.pendingWrap; m_charset[0] = m_saved.charset[0]; m_charset[1] = m_saved.charset[1]; m_gl = m_saved.gl;
    clampCursor();
    touch();
}

void Screen::setAltScreen(bool on, bool save, bool clear) {
    if (on == m_alt) return;
    if (on) {
        if (save) saveCursor();
        m_altSaved = m_saved;
        m_saveLines = m_lines;
        m_alt = true;
        m_lines.fill(blankLine(), m_rows);
        Q_UNUSED(clear);
    } else {
        m_alt = false;
        if (m_saveLines.size() == m_rows) m_lines = m_saveLines;
        else m_lines.fill(blankLine(), m_rows);
        m_saveLines.clear();
        m_saved = m_altSaved;
        if (save) restoreCursor();
    }
    m_top = 0; m_bottom = m_rows - 1;
    clampCursor();
    touch();
}

void Screen::reset() {
    bool alt = m_alt;
    if (alt) setAltScreen(false, false, false);
    m_pen = Cell();
    m_lines.fill(blankLine(), m_rows);
    m_cx = m_cy = 0; m_top = 0; m_bottom = m_rows - 1;
    m_pendingWrap = false; m_originMode = false;
    autoWrap = true; insertMode = false; cursorVisible = true; appCursorKeys = false; appKeypad = false;
    bracketedPaste = false; focusEvents = false; reverseVideo = false; newlineMode = false; mouse = MouseOff; mouseSgr = false;
    cursorShape = 0; syncOutput = false;
    m_charset[0] = m_charset[1] = 'B'; m_gl = 0;
    resetTabs();
    touch();
}

void Screen::alignmentTest() {
    for (Line &l : m_lines) for (Cell &c : l.cells) { c = Cell(); c.ch = U'E'; }
    moveTo(0, 0);
}

QString Screen::lineText(int i, int from, int to) const {
    if (i < 0 || i >= totalLines()) return {};
    const Line &l = lineAt(i);
    if (to < 0 || to > l.cells.size()) to = l.cells.size();
    QString s;
    int lastInk = -1;
    for (int x = from; x < to; x++) {
        const Cell &c = l.cells[x];
        if (c.width == 0) continue;
        char32_t cp[2] = {c.ch, c.mark};
        s += QString::fromUcs4(cp, c.mark ? 2 : 1);
        // Where the ink ends, counted after the character went in: one outside the BMP is two UTF-16 units.
        if (c.ch != U' ') lastInk = s.size();
    }
    s.truncate(lastInk < 0 ? 0 : lastInk);
    return s;
}

QString Screen::text(int fromLine, int fromCol, int toLine, int toCol) const {
    QString out;
    for (int i = fromLine; i <= toLine && i < totalLines(); i++) {
        if (i < 0) continue;
        int a = i == fromLine ? fromCol : 0;
        int b = i == toLine ? toCol : -1;
        out += lineText(i, a, b);
        if (i != toLine && !lineAt(i).wrapped) out += QLatin1Char('\n');
    }
    return out;
}

// The marks shell integration makes (docs/terminal.md): A as the prompt starts, B as the command line starts, C as
// its output starts, D when it ended, with its status.
void Screen::markPrompt() {
    if (m_alt) return;
    if (!blocks.isEmpty() && blocks.last().running()) markEnd(-1);
    Block b;
    b.prompt = absoluteOfRow(m_cy);
    blocks.append(b);
    if (blocks.size() > 2000) blocks.removeFirst();
    if (onBlocksChanged) onBlocksChanged();
}

void Screen::markInput() {
    if (m_alt || blocks.isEmpty()) return;
    blocks.last().input = absoluteOfRow(m_cy);
    blocks.last().inputCol = m_cx;
}

void Screen::markOutput() {
    if (m_alt || blocks.isEmpty()) return;
    Block &b = blocks.last();
    if (b.input >= 0) {
        int from = indexOfAbsolute(b.input);
        int to = indexOfAbsolute(absoluteOfRow(m_cy));
        // The command line as typed: from where B left the cursor to where C finds it, wrapped lines joined.
        b.command = text(from, b.inputCol, std::max(from, to - (m_cx == 0 ? 1 : 0)), -1).trimmed();
    }
    b.output = absoluteOfRow(m_cy);
    b.started = QDateTime::currentDateTimeUtc();
    if (onBlocksChanged) onBlocksChanged();
}

void Screen::markEnd(int exitCode) {
    if (blocks.isEmpty()) return;
    Block &b = blocks.last();
    if (b.output < 0 || b.finished.isValid()) return;
    b.end = absoluteOfRow(m_cx == 0 ? std::max(0, m_cy - 1) : m_cy);
    b.finished = QDateTime::currentDateTimeUtc();
    b.exit = exitCode;
    if (onBlocksChanged) onBlocksChanged();
}

}  // namespace takumi
