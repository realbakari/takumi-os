#include "screen.h"

#include <algorithm>
#include <vector>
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
    // Joiners and variation selectors take no room, whatever the C library's locale says of them.
    if ((c >= 0xfe00 && c <= 0xfe0f) || (c >= 0x200b && c <= 0x200f) || (c >= 0x20d0 && c <= 0x20ff) || (c >= 0xe0020 && c <= 0xe01ef)) return 0;
    int w = ::wcwidth(wchar_t(c));
    if (w >= 0) return w;
    // The C library does not know it (a new emoji, or no UTF-8 locale): the emoji planes are wide.
    if ((c >= 0x1f300 && c <= 0x1faff) || (c >= 0x2600 && c <= 0x27bf)) return 2;
    return 1;
}

// The parts emoji are put together from (https://www.unicode.org/reports/tr51/).
static bool isPicture(char32_t c) { return c >= 0x1f000 || (c >= 0x2190 && c <= 0x2bff) || c == 0x3030 || c == 0x303d || c == 0x3297 || c == 0x3299 || c == 0x203c || c == 0x2049 || c == 0x2122 || c == 0x2139 || c == 0xa9 || c == 0xae; }
static bool isTone(char32_t c) { return c >= 0x1f3fb && c <= 0x1f3ff; }
static bool isFlagLetter(char32_t c) { return c >= 0x1f1e6 && c <= 0x1f1ff; }

static bool blankLook(const Cell &c) { return (c.ch == U' ' || c.ch == 0) && !c.mark && c.bg == Color() && !(c.attr & ~Pad) && !c.link; }

// A line of the history is kept without its empty end: most are short, and ten thousand of them full width is tens of
// megabytes.
static void trim(Line &l) {
    if (l.wrapped) return;
    qsizetype ink = l.cells.size();
    while (ink > 0 && l.cells[ink - 1].width == 1 && blankLook(l.cells[ink - 1])) ink--;
    if (ink < l.cells.size()) { l.cells.resize(ink); l.cells.squeeze(); }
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
    trim(l);
    m_scrollback.push_back(std::move(l));
    while (int(m_scrollback.size()) > m_limit) { m_scrollback.pop_front(); m_dropped++; }
}

// The main screen and its history at a new width: lines that were one are joined, then broken where the new edge is.
// Every mark (the commands', the cursor, the line a view follows) goes with the character it stood on. Lines from
// `held` on (absolute) are the command being typed: cut or widened, never broken, because the shell counts its own rows.
void Screen::reflow(QVector<Line> &lines, int &cx, int &cy, bool &pending, int cols, int rows, qint64 held) {
    const int history = int(m_scrollback.size()), oldRows = int(lines.size());
    const int total = history + oldRows, cursor = history + cy;
    const auto old = [&](int i) -> Line & { return i < history ? m_scrollback[size_t(i)] : lines[i - history]; };
    // What stands below the last thing written, and below the cursor, is only the empty end of the screen.
    int used = total;
    while (used - 1 > cursor && !old(used - 1).wrapped
           && std::all_of(old(used - 1).cells.cbegin(), old(used - 1).cells.cend(), blankLook)) used--;
    const int heldAt = held < 0 ? used : int(std::clamp<qint64>(held - m_dropped, 0, used));

    // The places to carry over, by the old line they are on.
    struct Place { int line, col; qint64 *to; int *toCol; };
    std::vector<Place> places;
    const auto carry = [&](qint64 &abs, int *col) {
        if (abs < m_dropped) return;
        places.push_back({int(std::min<qint64>(abs - m_dropped, used - 1)), col ? *col : 0, &abs, col});
    };
    for (Block &b : blocks) { carry(b.prompt, nullptr); carry(b.input, &b.inputCol); carry(b.output, nullptr); carry(b.end, nullptr); }
    if (follow >= 0) carry(follow, nullptr);
    qint64 top = m_dropped + history, at = m_dropped + cursor;
    int atCol = cx + (pending ? 1 : 0);
    carry(top, nullptr);
    carry(at, &atCol);
    std::stable_sort(places.begin(), places.end(), [](const Place &a, const Place &b) { return a.line < b.line; });

    std::deque<Line> out;
    size_t next = 0;
    int cursorCells = -1;   // how far into its line the cursor stands: that much of it is kept
    for (int i = 0; i < used;) {
        int last = i;
        if (i < heldAt) while (last + 1 < heldAt && old(last).wrapped) last++;
        Line &first = old(i);
        // Short, or the shell's own: it stays one line, as nearly every line does.
        if (last == i && (i >= heldAt || first.cells.size() <= cols) && !(i == cursor && atCol > cols && i < heldAt)) {
            const int to = int(out.size());
            if (cols != m_cols) first.wrapped = false;
            if (first.cells.size() > cols) {
                if (first.cells[cols - 1].width == 2) first.cells[cols - 1] = Cell();
                first.cells.resize(cols);
            }
            for (; next < places.size() && places[next].line == i; next++) {
                *places[next].to = m_dropped + to;
                if (places[next].toCol) *places[next].toCol = std::min(places[next].col, cols);
            }
            out.push_back(std::move(first));
            i++;
            continue;
        }
        // Joined: every cell anyone wrote, without the columns a wide character left empty.
        QVector<Cell> all;
        std::vector<int> starts;
        for (int k = i; k <= last; k++) {
            starts.push_back(int(all.size()));
            for (const Cell &c : old(k).cells) if (!(c.attr & Pad)) all.append(c);
        }
        cursorCells = cursor >= i && cursor <= last ? starts[size_t(cursor - i)] + atCol : 0;
        // Its empty end goes. A ground drawn to the edge stays a ground to the edge.
        const Cell fill = !all.isEmpty() && all.last().ch == U' ' && !all.last().mark && all.last().bg != Color() ? all.last() : Cell();
        int ink = int(all.size());
        while (ink > cursorCells && all[ink - 1].ch == U' ' && !all[ink - 1].mark && all[ink - 1].width == 1
               && (blankLook(all[ink - 1]) || (fill.bg != Color() && all[ink - 1] == fill))) ink--;
        if (cursorCells > int(all.size())) all.resize(cursorCells);
        ink = std::max(ink, cursorCells);
        const bool filled = fill.bg != Color() && ink < int(all.size());
        const int from = int(out.size());
        std::vector<int> breaks{0};
        int x = 0;
        while (x < ink) {
            int take = std::min(cols, ink - x);
            if (cols > 1 && x + take < int(all.size()) && take == cols && all[x + take - 1].width == 2) take--;
            Line l;
            l.cells = all.mid(x, take);
            if (take < cols && x + take < ink) { Cell gap; gap.attr = Pad; l.cells.append(gap); }
            x += take;
            l.wrapped = x < ink;
            if (l.wrapped) breaks.push_back(x);
            out.push_back(std::move(l));
        }
        if (int(out.size()) == from) out.push_back(Line());
        if (filled) while (out.back().cells.size() < cols) out.back().cells.append(fill);
        for (; next < places.size() && places[next].line <= last; next++) {
            const Place &p = places[next];
            const int offset = std::min(starts[size_t(p.line - i)] + p.col, std::max(ink, 0));
            size_t row = size_t(std::upper_bound(breaks.begin(), breaks.end(), offset) - breaks.begin()) - 1;
            *p.to = m_dropped + from + int(row);
            if (p.toCol) *p.toCol = offset - breaks[row];
        }
        i = last + 1;
    }

    // Which of them the screen shows. A screen that was full stays at the end of what was written; one that was not
    // (after `clear`) keeps its top where it was. A taller one shows more of the history. The cursor is always on it.
    const int count = int(out.size()), cursorAt = int(at - m_dropped);
    int start = int(top - m_dropped);
    if (used - history >= oldRows) start = count - rows;
    else if (rows > oldRows) start -= rows - oldRows;
    start = std::max(start, std::min(cursorAt, count - rows));
    start = std::clamp(start, std::max(0, cursorAt - rows + 1), cursorAt);
    lines.clear();
    for (int r = 0; r < rows; r++) {
        Line l = start + r < count ? std::move(out[size_t(start + r)]) : Line();
        l.cells.resize(cols);
        lines.append(std::move(l));
    }
    out.resize(size_t(start));
    for (Line &l : out) trim(l);
    m_scrollback = std::move(out);
    while (int(m_scrollback.size()) > m_limit) { m_scrollback.pop_front(); m_dropped++; }
    // Lines below a cursor near the top may not fit a shorter screen: a mark on one goes to the last that did.
    const qint64 lowest = m_dropped + qint64(m_scrollback.size()) + rows - 1;
    for (Block &b : blocks) for (qint64 *m : {&b.prompt, &b.input, &b.output, &b.end}) *m = std::min(*m, lowest);
    cy = std::clamp(cursorAt - start, 0, rows - 1);
    pending = atCol >= cols;
    cx = std::clamp(atCol, 0, cols - 1);
}

void Screen::resize(int cols, int rows) {
    cols = std::max(1, cols); rows = std::max(1, rows);
    if (cols == m_cols && rows == m_rows) return;
    // The command being typed starts here; -1 when something runs or the shell marks nothing.
    const qint64 held = !blocks.isEmpty() && blocks.last().output < 0 && blocks.last().prompt >= 0 ? blocks.last().prompt : -1;
    if (m_alt) {
        // The full-screen program draws itself again at its new size: its screen is only cut or widened. The main one
        // waiting under it is broken and joined as it would be in sight.
        while (m_lines.size() > rows) { if (m_cy >= rows) { m_lines.removeFirst(); m_cy--; } else m_lines.removeLast(); }
        for (Line &l : m_lines) {
            if (l.cells.size() > cols && l.cells[cols - 1].width == 2) l.cells[cols - 1] = Cell();
            l.cells.resize(cols);
        }
        reflow(m_saveLines, m_main.cx, m_main.cy, m_main.pending, cols, rows, held);
        if (m_altSavedCursor) { m_altSaved.cx = m_main.cx; m_altSaved.cy = m_main.cy; m_altSaved.pendingWrap = m_main.pending; }
    } else reflow(m_lines, m_cx, m_cy, m_pendingWrap, cols, rows, held);
    // Tab stops a program set stay; new columns get the usual ones.
    const int had = m_cols;
    m_cols = cols; m_rows = rows;
    while (m_lines.size() < rows) m_lines.append(blankLine());
    m_tabs.resize(cols);
    for (int i = had; i < cols; i++) m_tabs[i] = i % 8 == 0;
    m_top = 0; m_bottom = m_rows - 1;
    if (m_alt) m_pendingWrap = false;
    clampCursor();
    touch();
}

QString Screen::glyph(const Cell &c) const {
    QString s = QString::fromUcs4(&c.ch, 1);
    if (c.mark >= Clusters) s += m_clusters.value(int(c.mark - Clusters));
    else if (c.mark) s += QString::fromUcs4(&c.mark, 1);
    return s;
}

// One more mark on a character. The first is kept in the cell; more than one, in the table, by number.
void Screen::join(Cell &cell, char32_t c) {
    if (!cell.mark) { cell.mark = c; return; }
    QString s = glyph(cell).mid(cell.ch > 0xffff ? 2 : 1) + QString::fromUcs4(&c, 1);
    if (s.size() > 32) return;   // no writing system needs more; a program piling them on is stopped here
    auto it = m_clusterAt.constFind(s);
    if (it == m_clusterAt.constEnd()) {
        if (m_clusters.size() >= 60000) return;
        it = m_clusterAt.insert(s, int(m_clusters.size()));
        m_clusters.append(s);
    }
    cell.mark = Clusters + char32_t(it.value());
}

// The character before the cursor takes two columns after all (a heart asked to be a picture, a flag's second letter).
void Screen::widen(int x) {
    Line &line = m_lines[m_cy];
    if (line.cells[x].width != 1 || x + 1 >= m_cols) return;
    if (line.cells[x + 1].width == 2 && x + 2 < m_cols) line.cells[x + 2] = blankCell();
    line.cells[x].width = 2;
    Cell right = line.cells[x];
    right.ch = 0; right.mark = 0; right.width = 0;
    line.cells[x + 1] = right;
    if (x + 2 >= m_cols) { m_cx = m_cols - 1; m_pendingWrap = true; } else m_cx = x + 2;
}

// Does this belong to the character before it? A mark does; so do a skin tone, what a joiner ties on, and the second
// letter of a flag: programs count each of those as one character two columns wide.
bool Screen::joinsBefore(char32_t c, int w) {
    if (w != 0 && !isPicture(c)) return false;
    int x = m_pendingWrap ? m_cx : m_cx - 1;
    if (x > 0 && m_lines[m_cy].cells[x].width == 0) x--;
    if (x < 0) return w == 0;
    Cell &cell = m_lines[m_cy].cells[x];
    if (w != 0) {
        const QString now = cell.mark ? glyph(cell) : QString();
        const bool tied = !now.isEmpty() && now.back() == QChar(0x200d);
        const bool flag = isFlagLetter(c) && isFlagLetter(cell.ch) && !cell.mark;
        if (!tied && !flag && !(isTone(c) && isPicture(cell.ch) && cell.width == 2)) return false;
    }
    join(cell, c);
    const bool picture = isPicture(cell.ch) || (cell.ch >= U'0' && cell.ch <= U'9') || cell.ch == U'#' || cell.ch == U'*';
    if ((c == 0xfe0f && picture) || isFlagLetter(c)) widen(x);
    touch();
    return true;
}

void Screen::print(char32_t c) {
    if (m_charset[m_gl] == '0') c = lineDrawing(c);
    int w = widthOf(c);
    if (joinsBefore(c, w) || w == 0) return;
    if (m_pendingWrap) {
        if (autoWrap) { m_lines[m_cy].wrapped = true; carriageReturn(); lineFeed(); }
        m_pendingWrap = false;
    }
    if (w == 2 && m_cx == m_cols - 1) {
        // A wide character never splits: it goes to the next line, leaving the last column blank.
        if (m_cols < 2) return;
        if (autoWrap) { m_lines[m_cy].cells[m_cx] = blankCell(); m_lines[m_cy].cells[m_cx].attr = Pad; m_lines[m_cy].wrapped = true; carriageReturn(); lineFeed(); }
        else return;
    }
    if (!m_alt && !blocks.isEmpty() && absoluteOfRow(m_cy) < blocks.constLast().prompt && blocks.constLast().running()) claim(absoluteOfRow(m_cy));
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

// A stretch [from, to) is about to go or move: a wide character it cuts in two goes whole.
void Screen::clearHalves(Line &l, int from, int to) {
    if (from > 0 && from < m_cols && l.cells[from].width == 0) { l.cells[from - 1] = blankCell(); l.cells[from] = blankCell(); }
    if (to > 0 && to < m_cols && l.cells[to].width == 0) { l.cells[to] = blankCell(); l.cells[to - 1] = blankCell(); }
}

void Screen::eraseInLine(int how) {
    Line &l = m_lines[m_cy];
    int from = how == 0 ? m_cx : 0, to = how == 1 ? m_cx : m_cols - 1;
    if (how == 2) { from = 0; to = m_cols - 1; }
    clearHalves(l, from, to + 1);
    for (int i = from; i <= to && i < m_cols; i++) l.cells[i] = blankCell();
    if (how != 1) l.wrapped = false;
    m_pendingWrap = false;
    touch();
}

void Screen::eraseInDisplay(int how) {
    if (how == 0) {
        eraseInLine(0);
        for (int r = m_cy + 1; r < m_rows; r++) m_lines[r] = blankLine();
        if (m_cx == 0 && m_cy == 0) cleared();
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
        cleared();
    } else if (how == 3) {
        m_dropped += qint64(m_scrollback.size());
        m_scrollback.clear();
    }
    touch();
}

// The command that runs (top, say) writes on lines of the ones before it: from there down the lines are its own.
void Screen::claim(qint64 line) {
    for (int i = int(blocks.size()) - 2; i >= 0; i--) {
        Block &b = blocks[i];
        if (b.end >= 0 && b.end < line) break;
        if (b.prompt >= line) b.prompt = -1;
        b.end = line - 1;
        b.cut = true;
    }
    blocks.last().prompt = line;
    if (onBlocksChanged) onBlocksChanged();
}

// The screen was emptied: no command's lines are on it any more. The one that did it ends where its lines stopped, and a
// prompt cleared in place (Ctrl+L) is drawn again by its shell from the top, without being marked again.
void Screen::cleared() {
    if (m_alt || blocks.isEmpty()) return;
    const qint64 top = absoluteOfRow(0);
    bool changed = false;
    for (int i = int(blocks.size()) - 1; i >= 0; i--) {
        Block &b = blocks[i];
        const bool last = i == int(blocks.size()) - 1;
        if (last && b.output < 0) {
            changed = changed || b.prompt != top;
            if (b.input >= 0) b.input = top + (b.input - b.prompt);
            b.prompt = top;
            continue;
        }
        if (b.end >= 0 && b.end < top) break;
        if (b.prompt >= top) b.prompt = -1;
        b.end = top - 1;
        changed = changed || !b.cut;
        b.cut = true;
    }
    if (changed && onBlocksChanged) onBlocksChanged();
}

void Screen::eraseChars(int n) {
    Line &l = m_lines[m_cy];
    clearHalves(l, m_cx, std::min(m_cols, m_cx + std::max(1, n)));
    for (int i = m_cx; i < std::min(m_cols, m_cx + std::max(1, n)); i++) l.cells[i] = blankCell();
    m_pendingWrap = false;
    touch();
}

void Screen::insertChars(int n) {
    Line &l = m_lines[m_cy];
    n = std::clamp(n, 1, m_cols - m_cx);
    clearHalves(l, m_cx, m_cx);
    clearHalves(l, m_cols - n, m_cols);
    for (int i = m_cols - 1; i >= m_cx + n; i--) l.cells[i] = l.cells[i - n];
    for (int i = m_cx; i < m_cx + n; i++) l.cells[i] = blankCell();
    m_pendingWrap = false;
    touch();
}

void Screen::deleteChars(int n) {
    Line &l = m_lines[m_cy];
    n = std::clamp(n, 1, m_cols - m_cx);
    clearHalves(l, m_cx, m_cx + n);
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
        m_altSavedCursor = save;
        m_main.cx = m_cx; m_main.cy = m_cy; m_main.pending = m_pendingWrap;
        m_keys[1].clear();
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
    eraseInDisplay(2);   // what was on it goes into the history, and the commands' marks with it
    m_keys[0].clear(); m_keys[1].clear();
    m_cx = m_cy = 0; m_top = 0; m_bottom = m_rows - 1;
    m_pendingWrap = false; m_originMode = false;
    autoWrap = true; insertMode = false; cursorVisible = true; appCursorKeys = false; appKeypad = false;
    bracketedPaste = false; focusEvents = false; reverseVideo = false; newlineMode = false; mouse = MouseOff; mouseSgr = false;
    cursorShape = 0; syncOutput = false;
    m_charset[0] = m_charset[1] = 'B'; m_gl = 0;
    resetTabs();
    touch();
}

void Screen::softReset() {
    m_pen = Cell();
    m_pendingWrap = false; m_originMode = false;
    autoWrap = true; insertMode = false; cursorVisible = true; appCursorKeys = false; appKeypad = false;
    m_top = 0; m_bottom = m_rows - 1;
    m_charset[0] = m_charset[1] = 'B'; m_gl = 0;
    m_saved = Saved();
    m_keys[m_alt].clear();
    touch();
}

void Screen::setKeys(int flags, int how) {
    auto &k = m_keys[m_alt];
    flags &= KeysDisambiguate;
    if (k.isEmpty()) k.append(0);
    k.last() = how == 2 ? (k.last() | flags) : how == 3 ? (k.last() & ~flags) : flags;
}

void Screen::alignmentTest() {
    for (Line &l : m_lines) for (Cell &c : l.cells) { c = Cell(); c.ch = U'E'; }
    moveTo(0, 0);
}

QString Screen::lineText(int i, int from, int to, bool whole) const {
    if (i < 0 || i >= totalLines()) return {};
    const Line &l = lineAt(i);
    if (to < 0 || to > l.cells.size()) to = l.cells.size();
    QString s;
    int lastInk = -1;
    for (int x = from; x < to; x++) {
        const Cell &c = l.cells[x];
        if (c.width == 0 || (c.attr & Pad)) continue;
        s += glyph(c);
        // Where the ink ends, counted after the character went in: one outside the BMP is two UTF-16 units.
        if (c.ch != U' ') lastInk = s.size();
    }
    if (!whole) s.truncate(lastInk < 0 ? 0 : lastInk);
    return s;
}

QString Screen::text(int fromLine, int fromCol, int toLine, int toCol) const {
    QString out;
    for (int i = fromLine; i <= toLine && i < totalLines(); i++) {
        if (i < 0) continue;
        int a = i == fromLine ? fromCol : 0;
        int b = i == toLine ? toCol : -1;
        // A blank where a line was broken is a blank someone wrote: "echo a" and "b" are not "echo ab".
        const bool goesOn = i != toLine && lineAt(i).wrapped;
        out += lineText(i, a, b, goesOn);
        if (i != toLine && !goesOn) out += QLatin1Char('\n');
    }
    return out;
}

// Up to the last thing written, past the cursor too: it may stand in the middle of the line.
QString Screen::typed() const {
    if (m_alt || blocks.isEmpty() || blocks.constLast().output >= 0 || blocks.constLast().input < 0) return {};
    const Block &b = blocks.constLast();
    return text(indexOfAbsolute(b.input), b.inputCol, totalLines() - 1, -1).trimmed();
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
    if (!b.cut) b.end = absoluteOfRow(m_cx == 0 ? std::max(0, m_cy - 1) : m_cy);
    b.finished = QDateTime::currentDateTimeUtc();
    b.exit = exitCode;
    if (onBlocksChanged) onBlocksChanged();
}

}  // namespace takumi
