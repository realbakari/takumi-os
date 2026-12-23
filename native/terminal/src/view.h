// A session's screen drawn in a window: what QML places as a TerminalView. It draws the cells in the theme's
// colours, the cursor, the selection and what a search found; it takes keys, typing (input methods included),
// the pointer and the wheel; it scrolls the history; and it tells QML where each marked command sits, so the
// window can draw its own marks beside them. Every colour and size comes from QML (the shell's Theme and Style).
#pragma once

#include "session.h"

#include <QColor>
#include <QFont>
#include <QPointer>
#include <QQuickPaintedItem>
#include <QVariantList>

namespace takumi {

class View : public QQuickPaintedItem {
    Q_OBJECT
    Q_PROPERTY(takumi::Session *session READ session WRITE setSession NOTIFY sessionChanged)
    Q_PROPERTY(QString fontFamily READ fontFamily WRITE setFontFamily NOTIFY fontChanged)
    Q_PROPERTY(qreal fontSize READ fontSize WRITE setFontSize NOTIFY fontChanged)          // pixels
    Q_PROPERTY(qreal lineHeight READ lineHeight WRITE setLineHeight NOTIFY fontChanged)    // times the font's own
    Q_PROPERTY(QColor foreground MEMBER m_fg WRITE setForeground NOTIFY coloursChanged)
    Q_PROPERTY(QColor background MEMBER m_bg WRITE setBackground NOTIFY coloursChanged)
    Q_PROPERTY(QColor cursorColor MEMBER m_cursor NOTIFY coloursChanged)
    Q_PROPERTY(QColor selectionColor MEMBER m_selection NOTIFY coloursChanged)
    Q_PROPERTY(QColor foundColor MEMBER m_found NOTIFY coloursChanged)
    Q_PROPERTY(QVariantList colours READ colours WRITE setColours NOTIFY coloursChanged)  // the sixteen colours programs ask for
    Q_PROPERTY(qreal padding READ padding WRITE setPadding NOTIFY geometryReadout)
    Q_PROPERTY(qreal cellWidth READ cellWidth NOTIFY geometryReadout)
    Q_PROPERTY(qreal cellHeight READ cellHeight NOTIFY geometryReadout)
    Q_PROPERTY(qreal pixelRatio READ pixelRatio NOTIFY geometryReadout)    // the screen's pixels to one of ours
    Q_PROPERTY(int scrolledBack READ scrolledBack NOTIFY viewMoved)         // lines above the live screen
    Q_PROPERTY(int topLine READ topLine NOTIFY viewMoved)                   // the first line shown, into the history
    Q_PROPERTY(bool hasSelection READ hasSelection NOTIFY selectionChanged)
    Q_PROPERTY(QVariantList marks READ marks NOTIFY viewMoved)             // blocks in sight: {index, y, height, …}
    Q_PROPERTY(int found READ found NOTIFY searchChanged)                   // matches for the search
    Q_PROPERTY(int foundAt READ foundAt NOTIFY searchChanged)               // the one shown, 1-based; 0 none
    Q_PROPERTY(QString search READ search WRITE setSearch NOTIFY searchChanged)
    Q_PROPERTY(bool checksPastes MEMBER m_checksPastes NOTIFY searchChanged)   // a paste goes to QML first (pasteAsked)

public:
    explicit View(QQuickItem *parent = nullptr);

    Session *session() const { return m_session; }
    void setSession(Session *s);
    QString fontFamily() const { return m_family; }
    void setFontFamily(const QString &f) { if (f != m_family) { m_family = f; updateFont(); } }
    qreal fontSize() const { return m_size; }
    void setFontSize(qreal s) { if (s > 0 && s != m_size) { m_size = s; updateFont(); } }
    qreal lineHeight() const { return m_lineHeight; }
    void setLineHeight(qreal l) { if (l > 0 && l != m_lineHeight) { m_lineHeight = l; updateFont(); } }
    void setForeground(const QColor &c) { m_fg = c; emit coloursChanged(); update(); }
    void setBackground(const QColor &c) { m_bg = c; setFillColor(c); emit coloursChanged(); update(); }
    QVariantList colours() const;
    void setColours(const QVariantList &p);
    qreal padding() const { return m_pad; }
    void setPadding(qreal p) { if (p != m_pad) { m_pad = p; relayout(); } }
    qreal cellWidth() const { return m_cw; }
    qreal cellHeight() const { return m_ch; }
    qreal pixelRatio() const { return m_dpr; }
    int scrolledBack() const { return m_back; }
    int topLine() const;
    bool hasSelection() const { return m_selActive && m_selA != m_selB; }
    QVariantList marks() const;
    int found() const { return int(m_hits.size()); }
    int foundAt() const { return m_hit + 1; }
    QString search() const { return m_search; }
    void setSearch(const QString &s);

    Q_INVOKABLE void copy();
    Q_INVOKABLE void copyText(const QString &text);   // any text to the clipboard (a command, from QML)
    Q_INVOKABLE void pasteClipboard();
    Q_INVOKABLE void selectAll();
    Q_INVOKABLE void clearSelection();
    Q_INVOKABLE void scrollBy(int lines);
    Q_INVOKABLE void scrollToBottom() { setBack(0); }
    Q_INVOKABLE void scrollToBlock(int index);                // its prompt at the top of the view
    Q_INVOKABLE int blockNear(int direction) const;          // the block before (-1) or after (1) the view's top
    Q_INVOKABLE void selectBlock(int index);                  // a command's output, selected
    Q_INVOKABLE void findNext(int direction);
    Q_INVOKABLE QString linkAt(qreal x, qreal y) const;
    Q_INVOKABLE void zoom(int steps) { setFontSize(qBound(6.0, m_size + steps, 48.0)); }

    void paint(QPainter *p) override;

signals:
    void sessionChanged();
    void fontChanged();
    void coloursChanged();
    void geometryReadout();
    void viewMoved();
    void selectionChanged();
    void searchChanged();
    void openLink(const QString &url);       // Ctrl+click on a link
    void menuAsked(qreal x, qreal y);        // a right click no program took, the Menu key, a finger's selection made
    void tapped(qreal x, qreal y);           // a finger's tap that no program took
    void copied(const QString &text);
    void pasteAsked(const QString &text);    // with checksPastes: QML looks at it, then calls session.paste

protected:
    void geometryChange(const QRectF &n, const QRectF &o) override;
    void itemChange(ItemChange change, const ItemChangeData &data) override;
    void keyPressEvent(QKeyEvent *e) override;
    void inputMethodEvent(QInputMethodEvent *e) override;
    QVariant inputMethodQuery(Qt::InputMethodQuery q) const override;
    void mousePressEvent(QMouseEvent *e) override;
    void mouseMoveEvent(QMouseEvent *e) override;
    void mouseReleaseEvent(QMouseEvent *e) override;
    void mouseDoubleClickEvent(QMouseEvent *e) override;
    void wheelEvent(QWheelEvent *e) override;
    void touchEvent(QTouchEvent *e) override;
    void hoverMoveEvent(QHoverEvent *e) override;
    void focusInEvent(QFocusEvent *e) override;
    void focusOutEvent(QFocusEvent *e) override;

private:
    struct Pos { int line = 0; int col = 0;   // line: absolute (Screen::absoluteOfRow), so it holds as lines scroll
        bool operator==(const Pos &o) const { return line == o.line && col == o.col; } bool operator!=(const Pos &o) const { return !(*this == o); } bool operator<(const Pos &o) const { return line < o.line || (line == o.line && col < o.col); } };
    qreal whole(qreal v) const { return qRound(v * m_dpr) / m_dpr; }     // on a whole pixel of the screen
    qreal pad() const { return whole(m_pad); }                           // from the edge to the first cell
    void updateFont();
    void relayout();
    void setBack(int back);
    QColor colourOf(const Color &c, bool fg, quint16 attr) const;
    Pos cellAt(qreal x, qreal y) const;                      // the absolute line and the column under a point
    Pos cellUnder(qreal x, qreal y) const;                   // the same, on the character itself
    void selectTo(QPointF to);
    void dragBy(qreal pixels);
    void wheelLines(int lines, QPointF at, Qt::KeyboardModifiers mods);
    bool inSelection(int line, int col) const;
    QString selectedText() const;
    bool sendMouse(QMouseEvent *e, int button, bool press, bool motion);
    void contentChanged();
    void runSearch(bool keepPlace);
    Pos wordStart(Pos p) const;
    Pos wordEnd(Pos p) const;

    QPointer<Session> m_session;
    QString m_family = QStringLiteral("monospace");
    qreal m_size = 14, m_lineHeight = 1.2, m_pad = 12, m_cw = 8, m_ch = 16, m_ascent = 12, m_dpr = 1;
    QFont m_font, m_bold, m_italic, m_boldItalic;
    QColor m_fg = Qt::white, m_bg = Qt::black, m_cursor = Qt::white, m_selection = QColor(255, 255, 255, 60), m_found = QColor(255, 200, 0, 90);
    QVector<QColor> m_palette;
    int m_back = 0;                // lines scrolled up from the live screen
    bool m_selActive = false, m_selecting = false, m_selWords = false, m_selLines = false;
    Pos m_selA, m_selB, m_selOrigin;
    QString m_search;
    struct Hit { qint64 line; int col; int len; };
    QVector<Hit> m_hits;
    int m_hit = -1;
    bool m_focused = false;
    int m_mouseButton = -1;
    QString m_preedit;
    quint64 m_lastClickMs = 0;
    qint64 m_seen = 0;             // lines the screen ever pushed into its history, to keep a scrolled view still
    qreal m_wheel = 0;
    int m_clicks = 0;
    QString m_hoverLink;
    bool m_checksPastes = false;
    bool m_settling = false;       // a resize is being taken in: its lines are not new output
    QPoint m_caret{-1, -1};
    Pos m_told{-1, -1};
    QTimer m_searchSoon, m_edge, m_glide, m_hold;
    int m_edgeStep = 0;
    QPointF m_pointer, m_touchStart;
    enum { TouchNone, TouchDown, TouchScroll, TouchSelect } m_touch = TouchNone;
    qreal m_dragged = 0, m_speed = 0;   // lines not yet whole; pixels a millisecond
    quint64 m_touchMs = 0;
    void pasteText(const QString &t);
};

}  // namespace takumi
