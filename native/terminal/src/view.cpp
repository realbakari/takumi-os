#include "view.h"
#include "boxes.h"

#include <QClipboard>
#include <QCursor>
#include <QFocusEvent>
#include <QHoverEvent>
#include <QKeyEvent>
#include <QMouseEvent>
#include <QRegularExpression>
#include <QWheelEvent>
#include <QDateTime>
#include <QFontMetricsF>
#include <QGuiApplication>
#include <QInputMethodEvent>
#include <QPainter>
#include <QPainterPath>
#include <QQuickWindow>
#include <QTouchEvent>
#include <QtMath>

namespace takumi {

View::View(QQuickItem *parent) : QQuickPaintedItem(parent) {
    setFlag(ItemHasContents, true);
    setFlag(ItemAcceptsInputMethod, true);
    setFlag(ItemIsFocusScope, false);
    setAcceptedMouseButtons(Qt::AllButtons);
    setAcceptHoverEvents(true);
    setActiveFocusOnTab(true);
    setOpaquePainting(true);
    setFillColor(m_bg);
    setAntialiasing(true);
    setCursor(Qt::IBeamCursor);
    // The theme's sixteen until QML gives its own: the ink colours of a quiet dark ground.
    const char *def[] = {"#1c1f26", "#e06c75", "#98c379", "#e5c07b", "#61afef", "#c678dd", "#56b6c2", "#c8ccd4",
                         "#5c6370", "#ef7a84", "#a9d38a", "#f0cd8c", "#74bcf7", "#d38be8", "#67c5d1", "#ffffff"};
    for (const char *c : def) m_palette << QColor(QLatin1String(c));
    m_searchSoon.setSingleShot(true);
    m_searchSoon.setInterval(200);
    connect(&m_searchSoon, &QTimer::timeout, this, [this]() { runSearch(true); });
    // Held past an edge while selecting, the view goes on into the history.
    m_edge.setInterval(40);
    connect(&m_edge, &QTimer::timeout, this, [this]() { scrollBy(m_edgeStep); selectTo(m_pointer); });
    // A finger let go while moving: the lines run on and slow down.
    m_glide.setInterval(16);
    connect(&m_glide, &QTimer::timeout, this, [this]() {
        const int before = m_back;
        dragBy(m_speed * 16);
        m_speed *= 0.95;
        if (qAbs(m_speed) < 0.03 || (qAbs(m_speed * 16) > m_ch && before == m_back)) m_glide.stop();
    });
    m_hold.setSingleShot(true);
    m_hold.setInterval(500);
    connect(&m_hold, &QTimer::timeout, this, [this]() {
        // Held still: the word under the finger, and moving on takes more.
        m_touch = TouchSelect;
        m_selWords = true; m_selLines = false;
        m_selOrigin = cellUnder(m_pointer.x(), m_pointer.y());
        m_selA = wordStart(m_selOrigin); m_selB = wordEnd(m_selOrigin); m_selActive = true;
        emit selectionChanged();
        update();
    });
    setAcceptTouchEvents(true);
    updateFont();
}

void View::setSession(Session *s) {
    if (s == m_session) return;
    if (m_session) { disconnect(m_session, nullptr, this, nullptr); m_session->setColourLookup(nullptr); }
    m_session = s;
    if (s) {
        // A program asking for a colour (OSC 4, 10, 11) is told this view's, as it draws them.
        s->setColourLookup([v = QPointer<View>(this)](int i) -> QString {
            if (!v) return {};
            Color c = i == -1 || i == -2 ? Color() : Color::indexed(quint8(i));
            return v->colourOf(c, i != -2, 0).name(QColor::HexRgb);
        });
        connect(s, &Session::contentChanged, this, &View::contentChanged);
        connect(s, &Session::blocksChanged, this, &View::viewMoved);
        m_seen = s->screen().firstKept() + s->screen().scrollbackCount();
        relayout();
    }
    m_back = 0;
    emit sessionChanged();
    update();
}

void View::updateFont() {
    m_font = QFont(m_family);
    m_font.setPixelSize(qMax(1, qRound(m_size)));
    m_font.setStyleHint(QFont::Monospace, QFont::PreferDefault);
    m_font.setFixedPitch(true);
    m_font.setKerning(false);
    // Ligatures off: a terminal's columns are its grammar.
    m_font.setFeature(QFont::Tag("liga"), 0);
    m_font.setFeature(QFont::Tag("calt"), 0);
    m_font.setLetterSpacing(QFont::AbsoluteSpacing, 0);
    m_bold = m_font; m_bold.setWeight(QFont::Bold);
    m_italic = m_font; m_italic.setItalic(true);
    m_boldItalic = m_bold; m_boldItalic.setItalic(true);
    QFontMetricsF fm(m_font);
    // A cell is a whole number of the screen's pixels: a letter has the same shape wherever it stands, and what is
    // drawn cell by cell (grounds, lines, the cursor) has no soft edge and no seam.
    m_cw = qMax(qreal(1), whole(fm.horizontalAdvance(QLatin1Char('M'))));
    m_ch = qCeil(fm.height() * m_lineHeight * m_dpr) / m_dpr;
    // The text sits in the middle of its taller line.
    m_ascent = whole(fm.ascent() + (m_ch - fm.height()) / 2);
    for (QFont *f : {&m_font, &m_bold, &m_italic, &m_boldItalic})
        f->setLetterSpacing(QFont::AbsoluteSpacing, m_cw - QFontMetricsF(*f).horizontalAdvance(QLatin1Char('M')));
    emit fontChanged();
    relayout();
}

void View::itemChange(ItemChange change, const ItemChangeData &data) {
    QQuickPaintedItem::itemChange(change, data);
    if (change != ItemSceneChange && change != ItemDevicePixelRatioHasChanged) return;
    const qreal dpr = window() ? window()->effectiveDevicePixelRatio() : 1;
    if (dpr <= 0 || dpr == m_dpr) return;
    m_dpr = dpr;
    updateFont();
}

void View::relayout() {
    emit geometryReadout();
    if (!m_session || m_cw <= 0 || m_ch <= 0) { update(); return; }
    int cols = qMax(2, int((width() - 2 * pad()) / m_cw));
    int rows = qMax(1, int((height() - 2 * pad()) / m_ch));
    if (width() > 0 && height() > 0 && (cols != m_session->cols() || rows != m_session->rows())) {
        // Lines are joined and broken anew: a selection's columns would name other characters, and a view scrolled
        // back stays at the line it was at.
        Screen &s = m_session->screen();
        const int oldCols = s.cols();
        s.follow = m_back > 0 ? s.firstKept() + topLine() : -1;
        m_settling = true;
        m_session->resize(cols, rows);
        m_settling = false;
        if (m_back > 0) m_back = qBound(0, s.scrollbackCount() - s.indexOfAbsolute(s.follow), s.scrollbackCount());
        s.follow = -1;
        m_seen = s.firstKept() + s.scrollbackCount();
        if (oldCols != s.cols() && m_selActive) clearSelection();
        emit viewMoved();
    }
    update();
}

void View::geometryChange(const QRectF &n, const QRectF &o) {
    QQuickPaintedItem::geometryChange(n, o);
    if (n.size() != o.size()) relayout();
}

QVariantList View::colours() const {
    QVariantList out;
    for (const QColor &c : m_palette) out << c;
    return out;
}

void View::setColours(const QVariantList &p) {
    for (int i = 0; i < p.size() && i < 16; i++) m_palette[i] = p[i].value<QColor>();
    emit coloursChanged();
    update();
}

QColor View::colourOf(const Color &c, bool fg, quint16 attr) const {
    QColor out;
    switch (c.kind()) {
    case Color::Default: out = fg ? m_fg : m_bg; break;
    case Color::Rgb: out = QColor(QRgb(c.rgb24())); break;
    case Color::Indexed: {
        int i = c.index();
        if (i < 16) out = m_palette[i];
        else if (i < 232) {
            static const int steps[] = {0, 95, 135, 175, 215, 255};
            int k = i - 16;
            out = QColor(steps[k / 36], steps[(k / 6) % 6], steps[k % 6]);
        } else { int v = 8 + (i - 232) * 10; out = QColor(v, v, v); }
        break;
    }
    }
    if (fg && (attr & Dim)) out.setAlphaF(out.alphaF() * 0.6);
    return out;
}

// An ink with some of its ground showing through, as the one colour that is.
static QColor over(const QColor &ink, const QColor &ground) {
    const qreal a = ink.alphaF(), b = 1 - a;
    return QColor::fromRgbF(ink.redF() * a + ground.redF() * b, ink.greenF() * a + ground.greenF() * b, ink.blueF() * a + ground.blueF() * b);
}

int View::topLine() const {
    if (!m_session) return 0;
    return m_session->screen().scrollbackCount() - m_back;
}

void View::setBack(int back) {
    if (!m_session) return;
    back = qBound(0, back, m_session->screen().scrollbackCount());
    if (back == m_back) return;
    m_back = back;
    emit viewMoved();
    update();
}

void View::scrollBy(int lines) { setBack(m_back - lines); }

void View::contentChanged() {
    if (!m_session) return;
    const Screen &s = m_session->screen();
    // Lines that went into the history while the view is scrolled back push it along, so what is read stays still.
    qint64 seen = s.firstKept() + s.scrollbackCount();
    if (m_back > 0 && seen > m_seen && !m_settling) m_back = qMin(s.scrollbackCount(), m_back + int(seen - m_seen));
    if (m_back > s.scrollbackCount()) m_back = s.scrollbackCount();
    m_seen = seen;
    // A search is looked for again a moment after the output, not at every frame of it: it reads the whole history.
    if (!m_search.isEmpty() && !m_searchSoon.isActive()) m_searchSoon.start();
    // The list of an input method's words opens at the cursor.
    const QPoint caret(s.cursorCol(), s.cursorRow());
    if (m_focused && caret != m_caret) { m_caret = caret; updateInputMethod(Qt::ImCursorRectangle); }
    emit viewMoved();
    update();
}

View::Pos View::cellAt(qreal x, qreal y) const {
    Pos p;
    if (!m_session) return p;
    const Screen &s = m_session->screen();
    int r = qBound(0, int(qFloor((y - pad()) / m_ch)), s.rows() - 1);
    // A point nearer a cell's right half selects up to the next column, as text editors do.
    int c = qBound(0, int((x - pad()) / m_cw + 0.5), s.cols());
    p.line = int(s.firstKept() + topLine() + r);
    p.col = c;
    return p;
}

// The character a point stands on, for what acts on a character: a link, a word, a program that follows the pointer.
View::Pos View::cellUnder(qreal x, qreal y) const {
    Pos p = cellAt(x, y);
    if (m_session) p.col = qBound(0, int(qFloor((x - pad()) / m_cw)), m_session->screen().cols() - 1);
    return p;
}

bool View::inSelection(int line, int col) const {
    if (!hasSelection()) return false;
    Pos a = m_selA, b = m_selB;
    if (b < a) std::swap(a, b);
    Pos p{line, col};
    return !(p < a) && p < b;
}

QString View::selectedText() const {
    if (!hasSelection() || !m_session) return {};
    const Screen &s = m_session->screen();
    Pos a = m_selA, b = m_selB;
    if (b < a) std::swap(a, b);
    int la = s.indexOfAbsolute(a.line), lb = s.indexOfAbsolute(b.line);
    return s.text(qMax(0, la), la < 0 ? 0 : a.col, lb, b.col);
}

void View::paint(QPainter *p) {
    if (!m_session) return;
    const Screen &s = m_session->screen();
    const int rows = s.rows(), cols = s.cols();
    const int top = topLine();
    const qint64 first = s.firstKept();
    p->setRenderHint(QPainter::TextAntialiasing, true);
    QFontMetricsF fm(m_font);
    const qreal inset = pad();
    const int light = qMax(1, qRound(m_size * m_dpr / 14));
    // A character that is drawn, not written, into its own cell (boxes.h)
    const auto drawn = [&](char32_t ch, qreal x, qreal y, const QColor &ink) {
        p->save();
        p->translate(x, y);
        p->scale(1 / m_dpr, 1 / m_dpr);
        drawItself(p, ch, qRound(m_cw * m_dpr), qRound(m_ch * m_dpr), light, ink);
        p->restore();
    };

    for (int r = 0; r < rows; r++) {
        const int idx = top + r;
        if (idx < 0 || idx >= s.totalLines()) continue;
        const Line &line = s.lineAt(idx);
        const qreal y = inset + r * m_ch;
        const int abs = int(first + idx);

        // Grounds: runs of the same colour that is not the window's own.
        int runStart = -1; QColor runColour;
        auto flushBg = [&](int end) {
            if (runStart >= 0 && runColour.isValid()) p->fillRect(QRectF(inset + runStart * m_cw, y, (end - runStart) * m_cw, m_ch), runColour);
            runStart = -1;
        };
        for (int x = 0; x < cols && x < line.cells.size(); x++) {
            const Cell &c = line.cells[x];
            bool inv = bool(c.attr & Inverse) != s.reverseVideo;
            QColor bg;
            if (inv) bg = colourOf(c.fg, true, 0);
            else if (c.bg.kind() != Color::Default) bg = colourOf(c.bg, false, 0);
            if (bg != runColour || runStart < 0) { flushBg(x); runStart = x; runColour = bg; }
        }
        flushBg(qMin(cols, int(line.cells.size())));

        // What a search found, then the selection, as washes over the ground.
        for (const Hit &h : m_hits) {
            if (h.line != abs) continue;
            QColor c = m_found;
            if (&h == &m_hits[qMax(0, m_hit)] && m_hit >= 0) c.setAlphaF(qMin(1.0, c.alphaF() * 2.2));
            p->fillRect(QRectF(inset + h.col * m_cw, y, h.len * m_cw, m_ch), c);
        }
        if (hasSelection()) {
            Pos a = m_selA, b = m_selB;
            if (b < a) std::swap(a, b);
            if (abs >= a.line && abs <= b.line) {
                int from = abs == a.line ? a.col : 0, to = abs == b.line ? b.col : cols;
                if (to > from) p->fillRect(QRectF(inset + from * m_cw, y, (to - from) * m_cw, m_ch), m_selection);
            }
        }

        // Ink: runs of plain characters drawn at once, wide and unusual ones in their own cells.
        QString run; int runX = 0; QColor runInk; const QFont *runFont = nullptr; quint16 runAttr = 0;
        auto flushText = [&]() {
            if (run.isEmpty()) return;
            p->setFont(*runFont);
            p->setPen(runInk);
            p->drawText(QPointF(inset + runX * m_cw, y + m_ascent), run);
            run.clear();
        };
        auto decorate = [&](int x, int w, const QColor &ink, quint16 attr) {
            qreal x0 = inset + x * m_cw, x1 = x0 + w * m_cw;
            qreal base = y + m_ascent;
            const qreal t = light / m_dpr, under = whole(base + fm.underlinePos());
            if (attr & (Underline | DoubleUnderline)) {
                p->fillRect(QRectF(x0, under, x1 - x0, t), ink);
                if (attr & DoubleUnderline) p->fillRect(QRectF(x0, under + 2 * t, x1 - x0, t), ink);
            }
            if (attr & CurlyUnderline) {
                QPainterPath path; qreal yy = base + fm.underlinePos() + t;
                path.moveTo(x0, yy);
                for (qreal xx = x0; xx < x1; xx += m_cw / 2) path.quadTo(xx + m_cw / 4, yy + ((int((xx - x0) / (m_cw / 2)) % 2) ? 2 * t : -2 * t), xx + m_cw / 2, yy);
                p->setPen(QPen(ink, t)); p->setBrush(Qt::NoBrush); p->drawPath(path);
            }
            if (attr & Strike) p->fillRect(QRectF(x0, whole(base - fm.strikeOutPos()), x1 - x0, t), ink);
            if (attr & Overline) p->fillRect(QRectF(x0, y + t, x1 - x0, t), ink);
        };
        for (int x = 0; x < cols && x < line.cells.size(); x++) {
            const Cell &c = line.cells[x];
            if (c.width == 0) continue;
            bool inv = bool(c.attr & Inverse) != s.reverseVideo;
            QColor ink = inv ? (c.bg.kind() == Color::Default ? m_bg : colourOf(c.bg, false, 0)) : colourOf(c.fg, true, c.attr);
            if (inv && (c.attr & Dim)) ink.setAlphaF(ink.alphaF() * 0.6);
            const QFont *font = (c.attr & Bold) ? ((c.attr & Italic) ? &m_boldItalic : &m_bold) : ((c.attr & Italic) ? &m_italic : &m_font);
            if (c.attr & (Underline | DoubleUnderline | CurlyUnderline | Strike | Overline)) decorate(x, c.width, ink, c.attr);
            if (c.link && QString::number(c.link) == m_hoverLink) decorate(x, 1, ink, Underline);
            if (c.ch == U' ' || (c.attr & Hidden) || c.ch == 0) { flushText(); continue; }
            bool plain = c.ch < 0x7f && c.width == 1 && !c.mark;
            if (plain && !run.isEmpty() && ink == runInk && font == runFont && runAttr == c.attr && runX + run.size() == x) {
                run += QChar(char16_t(c.ch));
                continue;
            }
            flushText();
            if (plain) { run = QChar(char16_t(c.ch)); runX = x; runInk = ink; runFont = font; runAttr = c.attr; continue; }
            if (drawsItself(c.ch)) {
                // Its strokes cross, so a dimmed ink is worked out over the cell's ground first
                QColor ground = inv ? colourOf(c.fg, true, 0) : c.bg.kind() == Color::Default ? m_bg : colourOf(c.bg, false, 0);
                drawn(c.ch, inset + x * m_cw, y, over(ink, ground));
                continue;
            }
            const QString g = s.glyph(c);
            p->setFont(*font);
            p->setPen(ink);
            // A glyph from a fallback font is centred in its cells rather than left to drift.
            qreal adv = QFontMetricsF(*font).horizontalAdvance(g) - font->letterSpacing();
            qreal cell = c.width * m_cw;
            p->drawText(QPointF(whole(inset + x * m_cw + qMax(0.0, (cell - adv) / 2)), y + m_ascent), g);
        }
        flushText();
    }

    // The cursor: only on the live screen, filled while the window has the keys, an outline while it does not.
    if (m_back == 0 && s.cursorVisible && m_session->alive()) {
        const int cx = s.cursorCol(), cy = s.cursorRow();
        const Cell &c = s.row(cy).cells[cx];
        const qreal x = inset + cx * m_cw, y = inset + cy * m_ch;
        const qreal w = (c.width == 2 ? 2 : 1) * m_cw;
        const int shape = s.cursorShape;
        const qreal t = qMax(whole(m_size / 9), 2 / m_dpr), edge = light / m_dpr;
        // As tall as the letters, not as the line: the room between two lines stays empty.
        const qreal tall = qMin(m_ch, whole(fm.height())), top = whole(y + (m_ch - tall) / 2);
        if (!m_preedit.isEmpty()) {
            p->setFont(m_font); p->setPen(m_fg);
            p->drawText(QPointF(x, y + m_ascent), m_preedit);
            p->fillRect(QRectF(x, top + tall - t, QFontMetricsF(m_font).horizontalAdvance(m_preedit), t), m_cursor);
        } else if (!m_focused) {
            p->fillRect(QRectF(x, top, w, edge), m_cursor);
            p->fillRect(QRectF(x, top + tall - edge, w, edge), m_cursor);
            p->fillRect(QRectF(x, top, edge, tall), m_cursor);
            p->fillRect(QRectF(x + w - edge, top, edge, tall), m_cursor);
        } else if (shape == 5 || shape == 6) {
            p->fillRect(QRectF(x, top, t, tall), m_cursor);
        } else if (shape == 3 || shape == 4) {
            p->fillRect(QRectF(x, top + tall - t, w, t), m_cursor);
        } else {
            const QRectF block(x, top, w, tall);
            p->fillRect(block, m_cursor);
            if (c.ch != U' ' && c.ch != 0) {
                p->save();
                p->setClipRect(block, Qt::IntersectClip);   // a line drawn past the letters keeps its own colour there
                if (drawsItself(c.ch)) drawn(c.ch, x, y, m_bg);
                else {
                    p->setFont((c.attr & Bold) ? m_bold : m_font);
                    p->setPen(m_bg);
                    p->drawText(QPointF(x, y + m_ascent), s.glyph(c));
                }
                p->restore();
            }
        }
    }
}

// --- Keys and typing ---

void View::keyPressEvent(QKeyEvent *e) {
    if (!m_session) { e->ignore(); return; }
    const auto mods = e->modifiers();
    const bool shift = mods & Qt::ShiftModifier, ctrl = mods & Qt::ControlModifier;
    // The history from the keys, as terminals do: Shift with Page Up/Down, Home and End.
    if (shift && !ctrl && !m_session->fullScreen()) {
        int page = qMax(1, m_session->screen().rows() - 1);
        if (e->key() == Qt::Key_PageUp) { scrollBy(-page); return; }
        if (e->key() == Qt::Key_PageDown) { scrollBy(page); return; }
        if (e->key() == Qt::Key_Home) { setBack(m_session->screen().scrollbackCount()); return; }
        if (e->key() == Qt::Key_End) { setBack(0); return; }
    }
    // Copy and paste: Ctrl+Shift+C/V, and the Copy and Paste keys Harmony sends for Super+C/V (docs/harmony-keys.md).
    if (e->key() == Qt::Key_Copy || (ctrl && shift && e->key() == Qt::Key_C)) { copy(); return; }
    if (e->key() == Qt::Key_Menu) {
        const Screen &s = m_session->screen();
        emit menuAsked(pad() + s.cursorCol() * m_cw, pad() + (s.cursorRow() + 1) * m_ch);
        return;
    }
    if (e->key() == Qt::Key_Paste || (ctrl && shift && e->key() == Qt::Key_V) || (shift && e->key() == Qt::Key_Insert)) { pasteClipboard(); return; }
    if (e->key() == Qt::Key_Shift || e->key() == Qt::Key_Control || e->key() == Qt::Key_Alt || e->key() == Qt::Key_Meta
        || e->key() == Qt::Key_Super_L || e->key() == Qt::Key_Super_R || e->key() == Qt::Key_CapsLock) { e->ignore(); return; }
    if (mods & Qt::MetaModifier) { e->ignore(); return; }   // Super belongs to the desktop
    if (m_session->key(e->key(), int(mods), e->text())) {
        if (m_back) setBack(0);
        if (hasSelection()) clearSelection();
        e->accept();
        return;
    }
    e->ignore();
}

void View::inputMethodEvent(QInputMethodEvent *e) {
    if (!m_session) return;
    if (!e->commitString().isEmpty()) { m_session->type(e->commitString()); if (m_back) setBack(0); }
    m_preedit = e->preeditString();
    update();
    e->accept();
}

QVariant View::inputMethodQuery(Qt::InputMethodQuery q) const {
    if (!m_session) return QQuickPaintedItem::inputMethodQuery(q);
    const Screen &s = m_session->screen();
    switch (q) {
    case Qt::ImEnabled: return true;
    case Qt::ImCursorRectangle: return QRectF(pad() + s.cursorCol() * m_cw, pad() + s.cursorRow() * m_ch, m_cw, m_ch);
    case Qt::ImHints: return int(Qt::ImhNoPredictiveText | Qt::ImhNoAutoUppercase | Qt::ImhPreferLatin);
    case Qt::ImFont: return m_font;
    default: return QQuickPaintedItem::inputMethodQuery(q);
    }
}

void View::focusInEvent(QFocusEvent *e) {
    m_focused = true;
    if (m_session) m_session->focusChanged(true);
    update();
    QQuickPaintedItem::focusInEvent(e);
}

void View::focusOutEvent(QFocusEvent *e) {
    m_focused = false;
    if (m_session) m_session->focusChanged(false);
    update();
    QQuickPaintedItem::focusOutEvent(e);
}

// --- The pointer ---

bool View::sendMouse(QMouseEvent *e, int button, bool press, bool motion) {
    if (!m_session) return false;
    const Screen &s = m_session->screen();
    if (s.mouse == Screen::MouseOff || (e && (e->modifiers() & Qt::ShiftModifier))) return false;
    if (motion && s.mouse == Screen::MouseClick) return true;
    if (motion && s.mouse == Screen::MouseDrag && m_mouseButton < 0) return true;
    QPointF pt = e ? e->position() : QPointF();
    int col = qBound(1, int((pt.x() - pad()) / m_cw) + 1, s.cols());
    int row = qBound(1, int((pt.y() - pad()) / m_ch) + 1, s.rows());
    int b = button;
    if (motion) b = (m_mouseButton < 0 ? 3 : m_mouseButton) + 32;
    if (e) {
        if (e->modifiers() & Qt::AltModifier) b += 8;
        if (e->modifiers() & Qt::ControlModifier) b += 16;
    }
    QByteArray out;
    if (s.mouseSgr) out = "\033[<" + QByteArray::number(b) + ';' + QByteArray::number(col) + ';' + QByteArray::number(row) + (press ? 'M' : 'm');
    else {
        int code = press || motion ? b : 3;
        if (col > 223 || row > 223) return true;
        out = QByteArray("\033[M") + char(32 + code) + char(32 + col) + char(32 + row);
    }
    m_session->write(out);
    return true;
}

static int buttonCode(Qt::MouseButton b) { return b == Qt::LeftButton ? 0 : b == Qt::MiddleButton ? 1 : b == Qt::RightButton ? 2 : -1; }

void View::mousePressEvent(QMouseEvent *e) {
    forceActiveFocus(Qt::MouseFocusReason);
    int code = buttonCode(e->button());
    if (code >= 0 && sendMouse(e, code, true, false)) { m_mouseButton = code; e->accept(); return; }
    if (e->button() == Qt::MiddleButton) {
        pasteText(QGuiApplication::clipboard()->text(QClipboard::Selection));
        e->accept(); return;
    }
    if (e->button() == Qt::RightButton) { emit menuAsked(e->position().x(), e->position().y()); e->accept(); return; }
    if (e->button() != Qt::LeftButton) { e->ignore(); return; }
    if ((e->modifiers() & Qt::ControlModifier)) {
        QString url = linkAt(e->position().x(), e->position().y());
        if (!url.isEmpty()) { emit openLink(url); e->accept(); return; }
    }
    quint64 now = quint64(QDateTime::currentMSecsSinceEpoch());
    m_clicks = (now - m_lastClickMs < 400) ? m_clicks + 1 : 1;
    m_lastClickMs = now;
    Pos at = cellAt(e->position().x(), e->position().y());
    m_selWords = m_clicks == 2; m_selLines = m_clicks >= 3;
    if (m_selWords) at = cellUnder(e->position().x(), e->position().y());
    m_selOrigin = at;
    if (m_selLines) { m_selA = {at.line, 0}; m_selB = {at.line + 1, 0}; m_selActive = true; }
    else if (m_selWords) { m_selA = wordStart(at); m_selB = wordEnd(at); m_selActive = true; }
    else if (e->modifiers() & Qt::ShiftModifier && m_selActive) m_selB = at;
    else { m_selA = m_selB = at; m_selActive = true; }
    m_selecting = true;
    emit selectionChanged();
    update();
    e->accept();
}

void View::mouseDoubleClickEvent(QMouseEvent *e) { mousePressEvent(e); }

void View::mouseMoveEvent(QMouseEvent *e) {
    if (m_mouseButton >= 0) { sendMouse(e, m_mouseButton, true, true); return; }
    if (!m_selecting) return;
    // Past the top or bottom edge, the view follows the pointer into the history, and goes on while it is held there.
    m_pointer = e->position();
    m_edgeStep = m_pointer.y() < pad() ? -1 : m_pointer.y() > height() - pad() ? 1 : 0;
    if (m_edgeStep && !m_edge.isActive()) { scrollBy(m_edgeStep); m_edge.start(); }
    else if (!m_edgeStep) m_edge.stop();
    selectTo(m_pointer);
}

void View::selectTo(QPointF to) {
    const Pos at = m_selWords ? cellUnder(to.x(), to.y()) : cellAt(to.x(), to.y());
    if (m_selLines) {
        if (at < m_selOrigin) { m_selA = {at.line, 0}; m_selB = {m_selOrigin.line + 1, 0}; }
        else { m_selA = {m_selOrigin.line, 0}; m_selB = {at.line + 1, 0}; }
    } else if (m_selWords) {
        if (at < m_selOrigin) { m_selA = wordStart(at); m_selB = wordEnd(m_selOrigin); }
        else { m_selA = wordStart(m_selOrigin); m_selB = wordEnd(at); }
    } else m_selB = at;
    emit selectionChanged();
    update();
}

// Pixels up or down, by a finger: whole lines of the history, or what the wheel does to a program that takes it.
void View::dragBy(qreal pixels) {
    m_dragged += pixels / m_ch;
    const int n = int(m_dragged);
    if (!n || !m_session) return;
    m_dragged -= n;
    wheelLines(n, m_pointer, Qt::NoModifier);
}

// One finger moves the lines, as on every touch screen; held still first, it selects; a tap gives the keys, and is a
// click to a program that reads the pointer. Two fingers and more belong to the desktop.
void View::touchEvent(QTouchEvent *e) {
    if (!m_session || e->points().size() != 1) { m_hold.stop(); m_touch = TouchNone; e->accept(); return; }
    const QPointF at = e->points().first().position();
    switch (e->type()) {
    case QEvent::TouchBegin:
        m_glide.stop();
        m_touch = TouchDown; m_touchStart = m_pointer = at; m_dragged = 0; m_speed = 0;
        m_touchMs = e->timestamp();
        m_hold.start();
        break;
    case QEvent::TouchUpdate: {
        const qreal dy = at.y() - m_pointer.y();
        if (m_touch == TouchDown && (at - m_touchStart).manhattanLength() > 10) { m_touch = TouchScroll; m_hold.stop(); }
        if (m_touch == TouchScroll) {
            const qreal ms = qMax<qreal>(1, e->timestamp() - m_touchMs);
            m_speed = m_speed * 0.4 + dy / ms * 0.6;
            m_pointer = at;
            dragBy(dy);
        } else if (m_touch == TouchSelect) {
            m_pointer = at;
            m_edgeStep = at.y() < pad() ? -1 : at.y() > height() - pad() ? 1 : 0;
            if (m_edgeStep && !m_edge.isActive()) m_edge.start(); else if (!m_edgeStep) m_edge.stop();
            selectTo(at);
        }
        m_touchMs = e->timestamp();
        break;
    }
    case QEvent::TouchEnd:
        m_hold.stop(); m_edge.stop();
        if (m_touch == TouchDown) {
            forceActiveFocus(Qt::MouseFocusReason);
            if (hasSelection()) clearSelection();
            QMouseEvent me(QEvent::MouseButtonPress, at, mapToGlobal(at), Qt::LeftButton, Qt::LeftButton, Qt::NoModifier);
            if (sendMouse(&me, 0, true, false)) sendMouse(&me, 0, false, false);
            else emit tapped(at.x(), at.y());
        } else if (m_touch == TouchScroll && qreal(e->timestamp() - m_touchMs) < 60 && qAbs(m_speed) > 0.2) m_glide.start();
        else if (m_touch == TouchSelect) emit menuAsked(at.x(), at.y());   // what to do with what was selected
        m_touch = TouchNone;
        break;
    default:   // taken away (a swipe the desktop claimed)
        m_hold.stop(); m_edge.stop();
        m_touch = TouchNone;
    }
    e->accept();
}

void View::mouseReleaseEvent(QMouseEvent *e) {
    if (m_mouseButton >= 0) { sendMouse(e, m_mouseButton, false, false); m_mouseButton = -1; return; }
    m_selecting = false;
    m_edge.stop();
    // What is selected is also the primary selection, for a middle click anywhere.
    if (hasSelection()) {
        QClipboard *cb = QGuiApplication::clipboard();
        if (cb->supportsSelection()) cb->setText(selectedText(), QClipboard::Selection);
    } else if (m_selActive) { m_selActive = false; emit selectionChanged(); }
}

void View::hoverMoveEvent(QHoverEvent *e) {
    if (!m_session) return;
    Pos at = cellUnder(e->position().x(), e->position().y());
    const Screen &s = m_session->screen();
    // A program that asked for every movement (mode 1003) hears of it once a cell, with no button held.
    if (s.mouse == Screen::MouseMotion && m_mouseButton < 0 && !(at == m_told)) {
        m_told = at;
        QMouseEvent me(QEvent::MouseMove, e->position(), e->globalPosition(), Qt::NoButton, Qt::NoButton, e->modifiers());
        sendMouse(&me, 0, true, true);
    }
    int idx = s.indexOfAbsolute(at.line);
    QString hover;
    if (idx >= 0 && idx < s.totalLines() && at.col < s.lineAt(idx).cells.size()) {
        quint16 link = s.lineAt(idx).cells[at.col].link;
        if (link) hover = QString::number(link);
    }
    if (hover != m_hoverLink) { m_hoverLink = hover; setCursor(hover.isEmpty() ? Qt::IBeamCursor : Qt::PointingHandCursor); update(); }
}

void View::wheelEvent(QWheelEvent *e) {
    if (!m_session) return;
    m_glide.stop();
    // Touchpads give pixels, wheels give eighths of a degree; either way it comes to lines.
    qreal lines = !e->pixelDelta().isNull() ? e->pixelDelta().y() / m_ch : e->angleDelta().y() / 120.0 * 3;
    m_wheel += lines;
    int n = int(m_wheel);
    if (n == 0) { e->accept(); return; }
    m_wheel -= n;
    wheelLines(n, e->position(), e->modifiers());
    e->accept();
}

// n lines up (or down, below 0): of the history, or as the program in front takes them.
void View::wheelLines(int n, QPointF at, Qt::KeyboardModifiers mods) {
    const Screen &s = m_session->screen();
    if (s.mouse != Screen::MouseOff && !(mods & Qt::ShiftModifier)) {
        QMouseEvent me(QEvent::MouseMove, at, mapToGlobal(at), Qt::NoButton, Qt::NoButton, mods);
        for (int i = 0; i < qAbs(n); i++) sendMouse(&me, n > 0 ? 64 : 65, true, false);
    } else if (s.altScreen()) {
        // A full-screen program without the mouse (less, man) scrolls with the arrow keys.
        for (int i = 0; i < qAbs(n); i++) m_session->key(n > 0 ? Qt::Key_Up : Qt::Key_Down, 0, QString());
    } else scrollBy(-n);
}

QString View::linkAt(qreal x, qreal y) const {
    if (!m_session) return {};
    const Pos at = cellUnder(x, y);
    const Screen &s = m_session->screen();
    const int idx = s.indexOfAbsolute(at.line);
    if (idx < 0 || idx >= s.totalLines() || at.col >= s.lineAt(idx).cells.size()) return {};
    const quint16 link = s.lineAt(idx).cells[at.col].link;
    if (link) return s.links.value(link - 1);
    // A plain address in the text is a link too, read over every line it was broken on, with where each character
    // of it stands: an emoji or a wide letter before it does not move it.
    int first = idx, last = idx;
    while (first > 0 && idx - first < 100 && s.lineAt(first - 1).wrapped) first--;
    while (last + 1 < s.totalLines() && last - idx < 100 && s.lineAt(last).wrapped) last++;
    QString text;
    int here = -1;
    for (int i = first; i <= last; i++) {
        const Line &l = s.lineAt(i);
        for (int c = 0; c < l.cells.size(); c++) {
            if (i == idx && c == at.col) here = int(text.size()) - (l.cells[c].width == 0 ? 1 : 0);
            if (l.cells[c].width == 0 || (l.cells[c].attr & Pad)) continue;
            text += s.glyph(l.cells[c]);
        }
    }
    static const QRegularExpression re(QStringLiteral("(https?://|file://)[^\\s<>\"'`]+"));
    static const QRegularExpression tail(QStringLiteral("[.,;:)\\]]+$"));
    auto it = re.globalMatch(text);
    while (it.hasNext()) {
        auto m = it.next();
        if (here >= m.capturedStart() && here < m.capturedEnd()) return m.captured().remove(tail);
    }
    return {};
}

View::Pos View::wordStart(Pos p) const {
    if (!m_session) return p;
    const Screen &s = m_session->screen();
    int idx = s.indexOfAbsolute(p.line);
    if (idx < 0 || idx >= s.totalLines()) return p;
    const Line &l = s.lineAt(idx);
    auto word = [&](int x) { if (x < 0 || x >= l.cells.size()) return false; char32_t c = l.cells[x].ch; return c != U' ' && c != 0 && QString(" \t()[]{}<>\"'`|,;").indexOf(QChar(char16_t(c < 0x10000 ? c : 0))) < 0; };
    int x = qMin(p.col, int(l.cells.size()) - 1);
    if (!word(x)) return {p.line, x};
    while (x > 0 && word(x - 1)) x--;
    return {p.line, x};
}

View::Pos View::wordEnd(Pos p) const {
    if (!m_session) return p;
    const Screen &s = m_session->screen();
    int idx = s.indexOfAbsolute(p.line);
    if (idx < 0 || idx >= s.totalLines()) return p;
    const Line &l = s.lineAt(idx);
    auto word = [&](int x) { if (x < 0 || x >= l.cells.size()) return false; char32_t c = l.cells[x].ch; return c != U' ' && c != 0 && QString(" \t()[]{}<>\"'`|,;").indexOf(QChar(char16_t(c < 0x10000 ? c : 0))) < 0; };
    int x = qMin(p.col, int(l.cells.size()) - 1);
    if (!word(x)) return {p.line, x + 1};
    while (x + 1 < l.cells.size() && (word(x + 1) || l.cells[x + 1].width == 0)) x++;
    return {p.line, x + 1};
}

// --- Selection, copying, the history ---

void View::copy() {
    QString t = selectedText();
    if (t.isEmpty()) return;
    QGuiApplication::clipboard()->setText(t);
    emit copied(t);
}

void View::copyText(const QString &text) {
    if (text.isEmpty()) return;
    QGuiApplication::clipboard()->setText(text);
    emit copied(text);
}

void View::pasteClipboard() {
    if (!m_session) return;
    pasteText(QGuiApplication::clipboard()->text());
}

void View::pasteText(const QString &t) {
    if (!m_session || t.isEmpty()) return;
    setBack(0);
    if (m_checksPastes) emit pasteAsked(t);
    else m_session->paste(t);
}

void View::selectAll() {
    if (!m_session) return;
    const Screen &s = m_session->screen();
    m_selA = {int(s.firstKept()), 0};
    m_selB = {int(s.firstKept() + s.totalLines() - 1), s.cols()};
    m_selActive = true;
    emit selectionChanged();
    update();
}

void View::clearSelection() {
    m_selActive = false;
    emit selectionChanged();
    update();
}

void View::scrollToBlock(int index) {
    if (!m_session || index < 0 || index >= m_session->screen().blocks.size()) return;
    const Screen &s = m_session->screen();
    int idx = s.indexOfAbsolute(s.blocks[index].prompt);
    setBack(s.scrollbackCount() - qMax(0, idx));
}

int View::blockNear(int direction) const {
    if (!m_session) return -1;
    const Screen &s = m_session->screen();
    qint64 top = s.firstKept() + topLine();
    const auto &bs = s.blocks;
    if (direction < 0) {
        for (int i = bs.size() - 1; i >= 0; i--) if (bs[i].prompt < top && bs[i].prompt >= s.firstKept()) return i;
    } else {
        for (int i = 0; i < bs.size(); i++) if (bs[i].prompt > top) return i;
    }
    return -1;
}

void View::selectBlock(int index) {
    if (!m_session || index < 0 || index >= m_session->screen().blocks.size()) return;
    const Screen &s = m_session->screen();
    const Block &b = s.blocks[index];
    if (b.output < 0) return;
    qint64 end = b.end >= 0 ? b.end : s.absoluteOfRow(s.cursorRow());
    m_selA = {int(b.output), 0};
    m_selB = {int(end), s.cols()};
    m_selActive = true;
    emit selectionChanged();
    update();
}

QVariantList View::marks() const {
    QVariantList out;
    if (!m_session) return out;
    const Screen &s = m_session->screen();
    const qint64 top = s.firstKept() + topLine(), bottom = top + s.rows() - 1;
    const auto &bs = s.blocks;
    for (int i = 0; i < bs.size(); i++) {
        const Block &b = bs[i];
        qint64 start = b.prompt;
        qint64 end = b.end >= 0 ? b.end : (i + 1 < bs.size() ? bs[i + 1].prompt - 1 : s.absoluteOfRow(s.cursorRow()));
        if (end < top || start > bottom || start < 0) continue;
        qreal y0 = pad() + (qMax(start, top) - top) * m_ch;
        qreal y1 = pad() + (qMin(end, bottom) - top + 1) * m_ch;
        QVariantMap m;
        m[QStringLiteral("index")] = i;
        m[QStringLiteral("y")] = y0;
        m[QStringLiteral("height")] = y1 - y0;
        m[QStringLiteral("promptY")] = start >= top ? pad() + (start - top) * m_ch : -1.0;
        m[QStringLiteral("command")] = b.command;
        m[QStringLiteral("exit")] = b.exit;
        m[QStringLiteral("running")] = b.running();
        m[QStringLiteral("hasOutput")] = b.output >= 0 && (b.end < 0 || b.end >= b.output);   // cd prints nothing
        m[QStringLiteral("started")] = b.started.isValid() ? b.started.toMSecsSinceEpoch() : 0;
        m[QStringLiteral("ms")] = b.finished.isValid() && b.started.isValid() ? b.started.msecsTo(b.finished) : -1;
        out << m;
    }
    return out;
}

// --- Search ---

void View::setSearch(const QString &s) {
    if (s == m_search) return;
    m_search = s;
    runSearch(false);
}

void View::runSearch(bool keepPlace) {
    Hit was = (m_hit >= 0 && m_hit < m_hits.size()) ? m_hits[m_hit] : Hit{-1, 0, 0};
    m_hits.clear();
    m_hit = -1;
    if (!m_session || m_search.isEmpty()) { emit searchChanged(); update(); return; }
    const Screen &s = m_session->screen();
    const bool caseless = m_search.toLower() == m_search;   // smart case: a capital asks for exact case
    for (int i = 0; i < s.totalLines(); i++) {
        const Line &l = s.lineAt(i);
        QString text; QVector<int> col;
        for (int x = 0; x < l.cells.size(); x++) {
            const Cell &c = l.cells[x];
            if (c.width == 0) continue;
            char32_t cp = c.ch ? c.ch : U' ';
            QString g = QString::fromUcs4(&cp, 1);
            for (int k = 0; k < g.size(); k++) { text += g[k]; col << x; }
        }
        int from = 0;
        while ((from = int(text.indexOf(m_search, from, caseless ? Qt::CaseInsensitive : Qt::CaseSensitive))) >= 0) {
            int endIdx = from + int(m_search.size()) - 1;
            int c0 = col[from], c1 = col[qMin(endIdx, int(col.size()) - 1)];
            m_hits.append({s.firstKept() + i, c0, c1 - c0 + 1});
            from += qMax(1, int(m_search.size()));
            if (m_hits.size() > 5000) break;
        }
    }
    if (!m_hits.isEmpty()) {
        m_hit = int(m_hits.size()) - 1;   // the newest first, as a terminal is read from the bottom
        if (keepPlace && was.line >= 0)
            for (int i = 0; i < m_hits.size(); i++) if (m_hits[i].line == was.line && m_hits[i].col == was.col) { m_hit = i; break; }
        if (!keepPlace) {
            int idx = s.indexOfAbsolute(m_hits[m_hit].line);
            if (idx < topLine() || idx >= topLine() + s.rows()) setBack(s.scrollbackCount() - qMax(0, idx - s.rows() / 2));
        }
    }
    emit searchChanged();
    update();
}

void View::findNext(int direction) {
    if (m_hits.isEmpty() || !m_session) return;
    m_hit = (m_hit + direction + int(m_hits.size())) % int(m_hits.size());
    const Screen &s = m_session->screen();
    int idx = s.indexOfAbsolute(m_hits[m_hit].line);
    if (idx < topLine() || idx >= topLine() + s.rows()) setBack(s.scrollbackCount() - qMax(0, idx - s.rows() / 2));
    emit searchChanged();
    update();
}

}  // namespace takumi
