#include "boxes.h"

#include <QPainter>
#include <QPainterPath>

namespace takumi {

namespace {

// Every line's arms from the middle of its cell, from U+2500: left, up, right, down. 0 none, 1 light, 2 heavy,
// 3 double. test/terminal reads them against the names Unicode gives the characters.
const char arms[] =
    "1010" "2020" "0101" "0202" "1010" "2020" "0101" "0202"   // 2500
    "1010" "2020" "0101" "0202" "0011" "0021" "0012" "0022"
    "1001" "2001" "1002" "2002" "0110" "0120" "0210" "0220"   // 2510
    "1100" "2100" "1200" "2200" "0111" "0121" "0211" "0112"
    "0212" "0221" "0122" "0222" "1101" "2101" "1201" "1102"   // 2520
    "1202" "2201" "2102" "2202" "1011" "2011" "1021" "2021"
    "1012" "2012" "1022" "2022" "1110" "2110" "1120" "2120"   // 2530
    "1210" "2210" "1220" "2220" "1111" "2111" "1121" "2121"
    "1211" "1112" "1212" "2211" "1221" "2112" "1122" "2221"   // 2540
    "2122" "2212" "1222" "2222" "1010" "2020" "0101" "0202"
    "3030" "0303" "0031" "0013" "0033" "3001" "1003" "3003"   // 2550
    "0130" "0310" "0330" "3100" "1300" "3300" "0131" "0313"
    "0333" "3101" "1303" "3303" "3031" "1013" "3033" "3130"   // 2560
    "1310" "3330" "3131" "1313" "3333" "0011" "1001" "1100"
    "0110" "0000" "0000" "0000" "1000" "0100" "0010" "0001"   // 2570
    "2000" "0200" "0020" "0002" "1020" "0102" "2010" "0201";

struct Cell2 {                 // a cell being drawn in, in pixels of the screen
    QPainter *p;
    int w, h, light;
    QColor ink;
    void bar(bool down, int from, int to, int at, int thick) const {
        if (to > from) p->fillRect(down ? QRect(at, from, thick, to - from) : QRect(from, at, to - from, thick), ink);
    }
};

// How far past the middle an arm begins, away from it (or, less than 0, on the far side of it), so corners close and a
// line stops at the first of a double line's two. <before> and <after> are the arms across it on its two sides,
// <opposite> the one that goes on from it. <side>: which of its own two lines, for a double one (-1, 1), else 0.
int start(int side, int before, int after, int opposite, int light, int heavy, int away) {
    if (side != 0) {
        const int here = side < 0 ? before : after, there = side < 0 ? after : before;
        return here == 3 ? away : here == 0 && there == 3 ? -away : 0;
    }
    if (opposite != 0) return 0;
    if (before == 3 && after == 3) return away;
    if (before == 3 || after == 3) return -away;
    return before == 2 || after == 2 ? -(heavy - light) / 2 : 0;
}

void lines(const Cell2 &c, const char *a, int dashes) {
    const int light = c.light, heavy = light + 2 * ((light + 1) / 2);
    const int cx = (c.w - light) / 2, cy = (c.h - light) / 2;           // where a light line begins, across and down
    const int away = qBound(light, qMin(cx, cy) - light, 2 * light);    // from there to each of a double's two
    for (const bool down : {false, true}) {
        const int length = down ? c.h : c.w, mid = down ? cy : cx, across = down ? cx : cy;
        const int first = a[down ? 1 : 0] - '0', second = a[down ? 3 : 2] - '0';
        const int before = a[down ? 0 : 1] - '0', after = a[down ? 2 : 3] - '0';
        for (const bool far : {false, true}) {
            const int kind = far ? second : first, opposite = far ? first : second;
            if (kind == 0) continue;
            const int thick = kind == 2 ? heavy : light;
            for (const int side : {-1, 0, 1}) {
                if ((kind == 3) != (side != 0)) continue;
                const int at = across + side * away - (thick - light) / 2;
                const int o = start(side, before, after, opposite, light, heavy, away);
                const int from = far ? mid + o : 0, to = far ? length : mid + light - o;
                if (dashes == 0) { c.bar(down, from, to, at, thick); continue; }
                if (!far) continue;                                     // a dashed line is one, from edge to edge
                for (int i = 0; i < dashes; i++) {
                    const int d0 = length * i / dashes, d1 = length * (i + 1) / dashes;
                    c.bar(down, d0, d1 - qMax(1, (d1 - d0 + 1) / 4), at, thick);
                }
            }
        }
    }
}

// A corner as a quarter turn, which leaves its cell on the pixels a straight line does.
void turn(const Cell2 &c, const char *a) {
    const int cx = (c.w - c.light) / 2, cy = (c.h - c.light) / 2;
    const qreal x = cx + c.light / 2.0, y = cy + c.light / 2.0;
    const qreal r = qMin(qMin(x, c.w - x), qMin(y, c.h - y)) - c.light / 2.0, k = r * 0.4477;   // a circle's quarter, as a curve
    const int sx = a[2] == '0' ? -1 : 1, sy = a[3] == '0' ? -1 : 1;
    QPainterPath path(QPointF(sx > 0 ? c.w : 0, y));
    path.lineTo(x + sx * r, y);
    path.cubicTo(x + sx * k, y, x, y + sy * k, x, y + sy * r);
    path.lineTo(x, sy > 0 ? c.h : 0);
    c.p->setPen(QPen(c.ink, c.light, Qt::SolidLine, Qt::FlatCap));
    c.p->setBrush(Qt::NoBrush);
    c.p->drawPath(path);
    c.bar(false, sx > 0 ? c.w - 1 : 0, sx > 0 ? c.w : 1, cy, c.light);
    c.bar(true, sy > 0 ? c.h - 1 : 0, sy > 0 ? c.h : 1, cx, c.light);
}

void blocks(const Cell2 &c, char32_t ch) {
    // Eighths of the cell, from its foot and from its left: one place for each, so two halves are always the whole.
    const auto up = [&](int n) { return c.h - (c.h * n + 4) / 8; };
    const auto in = [&](int n) { return (c.w * n + 4) / 8; };
    const auto fill = [&](int x0, int y0, int x1, int y1) { c.p->fillRect(QRect(x0, y0, x1 - x0, y1 - y0), c.ink); };
    if (ch == 0x2580) fill(0, 0, c.w, up(4));
    else if (ch <= 0x2588) fill(0, up(int(ch - 0x2580)), c.w, c.h);
    else if (ch <= 0x258F) fill(0, 0, qMax(1, in(int(0x2590 - ch))), c.h);
    else if (ch == 0x2590) fill(in(4), 0, c.w, c.h);
    else if (ch <= 0x2593) {
        QColor shade = c.ink;
        shade.setAlphaF(0.25 * (ch - 0x2590));
        c.p->fillRect(QRect(0, 0, c.w, c.h), shade);
    }
    else if (ch == 0x2594) fill(0, 0, c.w, qMax(1, up(7)));
    else if (ch == 0x2595) fill(qMin(c.w - 1, in(7)), 0, c.w, c.h);
    else {
        // The quarters: 1 upper left, 2 upper right, 4 lower left, 8 lower right
        static const int quarters[] = {4, 8, 1, 13, 9, 7, 11, 2, 6, 14};
        const int q = quarters[ch - 0x2596];
        if (q & 1) fill(0, 0, in(4), up(4));
        if (q & 2) fill(in(4), 0, c.w, up(4));
        if (q & 4) fill(0, up(4), in(4), c.h);
        if (q & 8) fill(in(4), up(4), c.w, c.h);
    }
}

// Two across and four down, evenly spaced over the whole cell, so a graph of them has no seams.
void dots(const Cell2 &c, int bits) {
    static const int column[] = {0, 0, 0, 1, 1, 1, 0, 1}, row[] = {0, 1, 2, 0, 1, 2, 3, 3};
    const int size = qMax(1, qRound(qMin(c.w / 2.0, c.h / 4.0) * 0.6));
    for (int i = 0; i < 8; i++) {
        if (!(bits & (1 << i))) continue;
        c.p->fillRect(QRect(qRound((column[i] + 0.5) * c.w / 2.0 - size / 2.0), qRound((row[i] + 0.5) * c.h / 4.0 - size / 2.0), size, size), c.ink);
    }
}

void ends(const Cell2 &c, char32_t ch) {
    const int kind = int(ch - 0xE0B0);
    const bool left = kind & 2, thin = kind & 1;                        // pointing left; a line in place of a shape
    QPainterPath path(QPointF(0, 0));
    if (kind < 4) { path.lineTo(thin ? c.w - c.light / 2.0 : c.w, c.h / 2.0); path.lineTo(0, c.h); }
    else path.arcTo(QRectF(-c.w, 0, 2 * c.w - (thin ? c.light / 2.0 : 0), c.h), 90, -180);
    c.p->save();
    c.p->setClipRect(QRect(0, 0, c.w, c.h), Qt::IntersectClip);
    if (left) { c.p->translate(c.w, 0); c.p->scale(-1, 1); }
    if (thin) { c.p->setPen(QPen(c.ink, c.light)); c.p->setBrush(Qt::NoBrush); c.p->drawPath(path); }
    else c.p->fillPath(path, c.ink);
    c.p->restore();
}

}

bool drawsItself(char32_t ch) {
    return (ch >= 0x2500 && ch <= 0x259F) || (ch >= 0x2800 && ch <= 0x28FF) || (ch >= 0xE0B0 && ch <= 0xE0B7);
}

void drawItself(QPainter *p, char32_t ch, int w, int h, int light, const QColor &ink) {
    const Cell2 c{p, w, h, light, ink};
    if (ch >= 0xE0B0) ends(c, ch);
    else if (ch >= 0x2800) dots(c, int(ch - 0x2800));
    else if (ch >= 0x2580) blocks(c, ch);
    else if (ch >= 0x2571 && ch <= 0x2573) {
        p->save();
        p->setClipRect(QRect(0, 0, w, h), Qt::IntersectClip);
        p->setPen(QPen(ink, light, Qt::SolidLine, Qt::SquareCap));      // past the corner, so two of them join there
        if (ch != 0x2572) p->drawLine(QPointF(0, h), QPointF(w, 0));
        if (ch != 0x2571) p->drawLine(QPointF(0, 0), QPointF(w, h));
        p->restore();
    }
    else {
        const char *a = arms + (ch - 0x2500) * 4;
        if (ch >= 0x256D && ch <= 0x2570) turn(c, a);
        else lines(c, a, ch >= 0x2504 && ch <= 0x2507 ? 3 : ch >= 0x2508 && ch <= 0x250B ? 4 : ch >= 0x254C && ch <= 0x254F ? 2 : 0);
    }
}

}
