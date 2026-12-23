#include "world.h"

#include <QHash>
#include <QQuickWindow>
#include <QSGGeometryNode>
#include <QSGImageNode>
#include <QSGRendererInterface>
#include <QSGVertexColorMaterial>
#include <algorithm>
#include <cmath>

namespace takumi {

static QColor faded(QColor k, qreal a) { k.setAlphaF(float(qBound(0.0, a, 1.0))); return k; }
static qreal rad(qreal d) { return d * M_PI / 180; }

// ---- the triangles ----
WorldVertex WorldPaint::at(QPointF p, const QColor &k) const {
    const float a = k.alphaF();
    const auto c = [a](float x) { return uchar(qBound(0, qRound(x * a * 255), 255)); };
    return {float(p.x()), float(p.y()), c(k.redF()), c(k.greenF()), c(k.blueF()), light ? uchar(0) : uchar(qRound(a * 255))};
}
void WorldPaint::tri(QPointF a, const QColor &ka, QPointF b, const QColor &kb, QPointF c, const QColor &kc) { v << at(a, ka) << at(b, kb) << at(c, kc); }

static int sides(qreal r) { return qBound(12, int(std::sqrt(std::max(1.0, r)) * 7), 160); }
void WorldPaint::disc(QPointF c, qreal r, const QColor &in, const QColor &out) {
    const int n = sides(r);
    const QColor none = faded(out, 0);
    QPointF p(1, 0);
    for (int i = 1; i <= n; ++i) {
        const qreal t = i * 2 * M_PI / n;
        const QPointF q(std::cos(t), std::sin(t));
        tri(c, in, c + p * (r - feather / 2), out, c + q * (r - feather / 2), out);
        tri(c + p * (r - feather / 2), out, c + p * (r + feather / 2), none, c + q * (r + feather / 2), none);
        tri(c + p * (r - feather / 2), out, c + q * (r + feather / 2), none, c + q * (r - feather / 2), out);
        p = q;
    }
}
void WorldPaint::ring(QPointF c, qreal r, qreal w, const QColor &top, const QColor &bottom) {
    const int n = sides(r);
    const auto shade = [&](qreal y) {
        const float k = float(qBound(0.0, (y + 1) / 1.7, 1.0));
        return QColor::fromRgbF(top.redF() * (1 - k) + bottom.redF() * k, top.greenF() * (1 - k) + bottom.greenF() * k, top.blueF() * (1 - k) + bottom.blueF() * k, top.alphaF() * (1 - k) + bottom.alphaF() * k);
    };
    QPointF p(1, 0);
    for (int i = 1; i <= n; ++i) {
        const qreal t = i * 2 * M_PI / n;
        const QPointF q(std::cos(t), std::sin(t));
        line(c + p * r, c + q * r, w, shade(p.y()), shade(q.y()));
        p = q;
    }
}
// Light that falls off as it does in the drawing: strong to a third of the way, then out softly.
void WorldPaint::glow(QPointF c, qreal r, const QColor &k, qreal a, qreal from) {
    static const qreal stop[] = {0, .12, .35, .65, 1}, keep[] = {1, .72, .32, .1, 0};
    const int n = sides(r);
    QPointF p(1, 0);
    for (int i = 1; i <= n; ++i) {
        const qreal t = i * 2 * M_PI / n;
        const QPointF q(std::cos(t), std::sin(t));
        for (int s = 0; s < 4; ++s) {
            const qreal ra = from + (r - from) * stop[s], rb = from + (r - from) * stop[s + 1];
            const QColor ka = faded(k, a * keep[s]), kb = faded(k, a * keep[s + 1]);
            if (ra > 0) tri(c + p * ra, ka, c + q * rb, kb, c + q * ra, ka);
            tri(c + p * ra, ka, c + p * rb, kb, c + q * rb, kb);
        }
        p = q;
    }
}
void WorldPaint::line(QPointF a, QPointF b, qreal w, const QColor &ka, const QColor &kb) {
    const QPointF d = b - a;
    const qreal l = std::hypot(d.x(), d.y());
    if (l < .001) return;
    const QPointF n(-d.y() / l, d.x() / l);
    const qreal in = std::max(0.0, w / 2 - feather / 2), out = w / 2 + feather / 2;
    const QColor za = faded(ka, 0), zb = faded(kb, 0);
    if (in > 0) { tri(a + n * in, ka, b + n * in, kb, b - n * in, kb); tri(a + n * in, ka, b - n * in, kb, a - n * in, ka); }
    for (const qreal s : {1.0, -1.0}) {
        tri(a + n * in * s, ka, a + n * out * s, za, b + n * out * s, zb);
        tri(a + n * in * s, ka, b + n * out * s, zb, b + n * in * s, kb);
    }
}
void WorldPaint::cone(QPointF tip, QPointF foot, qreal w, const QColor &k, qreal a) {
    const QColor on = faded(k, a), off = faded(k, a * .06), none = faded(k, 0);
    tri(tip, on, foot, off, foot - QPointF(w, 0), none);
    tri(tip, on, foot + QPointF(w, 0), none, foot, off);
}
void WorldPaint::dot(QPointF c, qreal s, const QColor &k) {
    const qreal h = s / 2;
    const QPointF a = c + QPointF(-h, -h), b = c + QPointF(h, -h), d = c + QPointF(h, h), e = c + QPointF(-h, h);
    tri(a, k, b, k, d, k); tri(a, k, d, k, e, k);
}
void WorldPaint::rock(QPointF c, qreal r, int seed, const QColor &k, qreal a) {
    QPointF p[7], o[7];
    QColor q[7];
    for (int i = 0; i < 7; ++i) {
        const qreal t = i / 7.0 * 2 * M_PI + seed, s = r * (.84 + .16 * std::sin(seed * 5 + i * 2.4));
        const QPointF d(std::cos(t), std::sin(t));
        p[i] = c + d * std::max(.5, s - feather / 2);
        o[i] = c + d * (s + feather / 2);
        q[i] = faded(k, a * (.69 - .31 * (d.x() + d.y()) / 1.42));       // the light comes from the upper left
    }
    for (int i = 0; i < 7; ++i) {
        const int j = (i + 1) % 7;
        tri(c, faded(k, a * .69), p[i], q[i], p[j], q[j]);
        tri(p[i], q[i], o[i], faded(q[i], 0), o[j], faded(q[j], 0));
        tri(p[i], q[i], o[j], faded(q[j], 0), p[j], q[j]);
    }
}

void worldFill(QImage &on, const QVector<WorldVertex> &v, qreal ratio) {
    const int W = on.width(), H = on.height();
    for (int i = 0; i + 2 < v.size(); i += 3) {
        const WorldVertex &a = v[i], &b = v[i + 1], &c = v[i + 2];
        const float ax = float(a.x * ratio), ay = float(a.y * ratio), bx = float(b.x * ratio), by = float(b.y * ratio), cx = float(c.x * ratio), cy = float(c.y * ratio);
        const float area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay);
        if (std::abs(area) < 1e-6f) continue;
        const int x0 = std::max(0, int(std::floor(std::min({ax, bx, cx})))), x1 = std::min(W - 1, int(std::ceil(std::max({ax, bx, cx}))));
        const int y0 = std::max(0, int(std::floor(std::min({ay, by, cy})))), y1 = std::min(H - 1, int(std::ceil(std::max({ay, by, cy}))));
        const float inv = 1 / area;
        for (int y = y0; y <= y1; ++y) {
            QRgb *row = reinterpret_cast<QRgb *>(on.scanLine(y));
            const float py = y + .5f;
            for (int x = x0; x <= x1; ++x) {
                const float px = x + .5f;
                const float wb = ((px - ax) * (cy - ay) - (cx - ax) * (py - ay)) * inv, wc = ((bx - ax) * (py - ay) - (px - ax) * (by - ay)) * inv, wa = 1 - wb - wc;
                if (wa < 0 || wb < 0 || wc < 0) continue;
                const float A = (wa * a.a + wb * b.a + wc * c.a) / 255, R = wa * a.r + wb * b.r + wc * c.r, G = wa * a.g + wb * b.g + wc * c.g, B = wa * a.b + wb * b.b + wc * c.b;
                const QRgb o = row[x];
                const auto mix = [A](int was, float add) { return std::min(255, int(was * (1 - A) + add + .5f)); };
                row[x] = qRgba(mix(qRed(o), R), mix(qGreen(o), G), mix(qBlue(o), B), std::min(255, int(qAlpha(o) * (1 - A) + std::max({A * 255, 0.f}) + .5f)));
            }
        }
    }
}

// ---- the world ----
World::World(QQuickItem *parent) : QQuickItem(parent) {
    setFlag(ItemHasContents);
    connect(this, &World::sceneChanged, this, &QQuickItem::update);
    connect(this, &World::landChanged, this, &QQuickItem::update);
}
void World::itemChange(ItemChange change, const ItemChangeData &data) {
    if (change == ItemDevicePixelRatioHasChanged || change == ItemSceneChange) update();
    QQuickItem::itemChange(change, data);
}
void World::setLand(const QVariantList &l) {
    if (l == m_land) return;
    m_land = l; build(); emit landChanged();
}
// The largest folder faces you as the world begins, each next one where there is room, near the ones before: land that
// belongs together lies together, and the same project always makes the same world.
void World::build() {
    m_folders.clear(); m_dots.clear(); m_spots.clear();
    qreal all = 0;
    for (const QVariant &f : std::as_const(m_land)) all += f.toList().value(1).toDouble();
    if (all <= 0) return;
    const auto point = [](int i, int n) { const double y = 1 - 2 * (i + .5) / n, r = std::sqrt(1 - y * y), a = i * 2.399963; return QVector3D(float(std::cos(a) * r), float(y), float(std::sin(a) * r)); };
    for (const QVariant &row : std::as_const(m_land)) {
        const QVariantList f = row.toList();
        Folder n;
        n.name = f.value(0).toString();
        n.r = float(qBound(.24, .8 * std::sqrt(f.value(1).toDouble() / all) + .1, .66));
        if (m_folders.isEmpty()) n.c = QVector3D(0, .24f, 1).normalized();
        else {
            float best = -1e9f;
            for (int i = 0; i < 500; ++i) {
                const QVector3D p = point(i, 500);
                if (std::abs(p.y()) > .86f) continue;
                float gap = 9, near = 9;
                for (const Folder &o : std::as_const(m_folders)) {
                    const float d = std::acos(qBound(-1.f, QVector3D::dotProduct(p, o.c), 1.f));
                    gap = std::min(gap, d - o.r - n.r); near = std::min(near, d);
                }
                const float score = -std::abs(gap - .09f) * 4 - (gap < .02f ? 6 : 0) - near * .15f - std::acos(qBound(-1.f, p.z(), 1.f)) * .35f - std::abs(p.y()) * .5f;
                if (score > best) { best = score; n.c = p; }
            }
        }
        m_folders << n;
    }
    for (int i = 0; i < m_points; ++i) {
        const QVector3D p = point(i, m_points);
        Folder *best = nullptr; float m = 0;
        for (Folder &f : m_folders) {
            const float d = std::acos(qBound(-1.f, QVector3D::dotProduct(p, f.c), 1.f)) - f.r - .07f * (std::sin(9 * p.x() + 2 * f.r) + std::sin(11 * p.y() + 1) + std::sin(8 * p.z() + 3));
            if (d < m) { m = d; best = &f; }
        }
        if (best) { best->p << p; m_dots << p; }
    }
}
const World::Folder *World::folderOf(const QString &name) const {
    // The land a path is on: its own folder's, or the nearest one above it that has land.
    QString n = name;
    for (;;) {
        for (const Folder &f : m_folders) if (f.name == n) return &f;
        if (n.isEmpty()) break;
        n = n.contains(QLatin1Char('/')) ? n.section(QLatin1Char('/'), 0, -2) : QString();
    }
    return m_folders.isEmpty() ? nullptr : &m_folders.first();
}
// A file's own place in its folder's land: from its name, so it is the same tomorrow, and off the ones placed already.
QVector3D World::spot(const QString &folder, const QString &name) {
    const QString key = folder + QLatin1Char('/') + name;
    const auto it = m_spots.constFind(key);
    if (it != m_spots.constEnd()) return *it;
    const Folder *f = folderOf(folder);
    if (!f || f->p.isEmpty()) return {0, 0, 1};
    QVector<QVector3D> ok;
    for (const QVector3D &p : f->p) if (std::acos(qBound(-1.f, QVector3D::dotProduct(p, f->c), 1.f)) < f->r * .82f) ok << p;
    if (ok.isEmpty()) ok = f->p;
    quint32 h = 7;
    for (const QChar c : key) h = h * 31 + c.unicode();
    QVector3D best = ok.first(); float far = -1;
    for (int i = 0; i < 14; ++i) {
        const QVector3D p = ok[int((h + quint32(i) * 97) % quint32(ok.size()))];
        float d = .5f;
        for (const QVector3D &u : std::as_const(m_spots)) d = std::min(d, 1 - QVector3D::dotProduct(u, p));
        if (d > far) { far = d; best = p; }
    }
    m_spots.insert(key, best);
    return best;
}
QVector3D World::turned(const QVector3D &p) const {
    const float cy = float(std::cos(m_yaw)), sy = float(std::sin(m_yaw)), cp = float(std::cos(m_pitch)), sp = float(std::sin(m_pitch));
    const float x = p.x() * cy + p.z() * sy, z = -p.x() * sy + p.z() * cy;
    return {x, p.y() * cp + z * sp, -p.y() * sp + z * cp};
}
QVariantMap World::place(const QString &folder, const QString &name, qreal above) {
    const QVector3D t = turned(spot(folder, name));
    const QPointF p = on(t, above);
    return {{QStringLiteral("x"), p.x()}, {QStringLiteral("y"), p.y()}, {QStringLiteral("z"), t.z()}};
}
QVector3D World::flown(const QVariantMap &f, qreal k, qreal *above) {
    const QVector3D to = spot(f.value(QStringLiteral("folder")).toString(), f.value(QStringLiteral("name")).toString());
    const QString fn = f.value(QStringLiteral("fromName")).toString();
    const QVector3D from = fn.isEmpty() ? to : spot(f.value(QStringLiteral("fromFolder")).toString(), fn);
    QVector3D p = from * float(1 - k) + to * float(k);
    if (p.lengthSquared() < 1e-6f) p = to;                // from the very other side
    *above = .3 + (from == to ? 0 : .34 * std::sin(M_PI * k));
    QVector3D t = turned(p.normalized());
    t.setX(t.x() + float(f.value(QStringLiteral("apart")).toDouble()) * .15f);        // two in one file stand side by side
    return t;
}
QVariantMap World::flierPlace(int index) {
    if (index < 0 || index >= m_fliers.size()) return {};
    const QVariantMap f = m_fliers[index].toMap();
    const qreal w = qBound(0.0, f.value(QStringLiteral("way"), 1).toDouble(), 1.0);
    qreal up = 0;
    const QVector3D t = flown(f, w * w * (3 - 2 * w), &up);
    const QPointF p = on(t, up);
    return {{QStringLiteral("x"), p.x()}, {QStringLiteral("y"), p.y()}, {QStringLiteral("z"), t.z()}};
}
static QPointF orbit(qreal degrees) {
    const qreal x = std::cos(rad(degrees)) * 1.56, y = std::sin(rad(degrees)) * .86;
    return {x * .985 + y * .17, y * .985 - x * .17};
}
QPointF World::orbitPlace(bool app, int index, int of) const {
    const QPointF c(m_cx, m_cy);
    if (app) {
        const qreal step = of > 1 ? std::min(32.0, 96.0 / (of - 1)) : 0, a = rad((of > 1 ? -74 : -48) + index * step);
        return c + QPointF(std::cos(a) * 1.3, std::sin(a) * 1.26) * m_radius;
    }
    return c + orbit(152 - (of > 1 ? index * (124.0 / (of - 1)) : 62)) * m_radius;
}
QVariantMap World::facing(const QVariantList &files) {
    QVector3D f;
    for (const QVariant &v : files) { const QVariantMap m = v.toMap(); f += spot(m.value(QStringLiteral("folder")).toString(), m.value(QStringLiteral("name")).toString()); }
    if (f.lengthSquared() < 1e-6f) return {{QStringLiteral("yaw"), m_yaw}, {QStringLiteral("pitch"), m_pitch}};
    f.normalize();
    qreal d = -std::atan2(f.x(), f.z()) - m_yaw;
    d -= std::round(d / (2 * M_PI)) * 2 * M_PI;
    return {{QStringLiteral("yaw"), m_yaw + d}, {QStringLiteral("pitch"), .36 - std::asin(qBound(-1.f, f.y(), 1.f))}};
}
QColor World::kind(const QString &k) const {
    return k == QLatin1String("accent") ? m_accent : k == QLatin1String("waiting") ? m_waiting : k == QLatin1String("danger") ? m_danger : m_ink;
}

QVector<WorldVertex> World::paint(qreal ratio) {
    WorldPaint p;
    p.feather = float(1 / std::max(1.0, ratio));
    const qreal R = m_radius;
    if (R < 2) return p.v;
    const QPointF c(m_cx, m_cy);
    p.v.reserve(m_dots.size() * 4 + 20000);
    const auto path = [&](qreal from, qreal to, qreal a) {
        QPointF was = c + orbit(from) * R;
        const int n = 72;
        for (int i = 1; i <= n; ++i) { const QPointF q = c + orbit(from + (to - from) * i / n) * R; p.line(was, q, 1, faded(m_ink, a), faded(m_ink, a)); was = q; }
    };
    path(180, 360, .1);                                                              // the far half of the orbit
    p.glow(c, R * 1.36, m_air, (m_dark ? .42 : .26) * m_quiet, R * .97);             // the air round it: working, waiting, failed, at rest
    p.disc(c, R, m_lit, m_ground);
    p.ring(c, R, R > 90 ? 1.6 : 1.2, faded(m_air, .85 * m_quiet), faded(m_air, .06));
    const qreal s = qBound(1.2, R / 112, 2.7);
    for (const QVector3D &d : std::as_const(m_dots)) {
        const QVector3D t = turned(d);
        if (t.z() < .02f) continue;
        const qreal z = std::min(1.0, qreal(t.z()) * 1.15);
        p.dot(on(t), s * (.75 + z * .42), faded(m_ink, (m_dark ? .18 : .24) + z * .42));
    }
    for (const QVariant &row : std::as_const(m_marks)) {                              // what was changed: taller for more, dimmer with age
        const QVariantMap m = row.toMap();
        const QVector3D t = turned(spot(m.value(QStringLiteral("folder")).toString(), m.value(QStringLiteral("name")).toString()));
        if (t.z() < .04f) continue;
        const qreal h = m.value(QStringLiteral("height")).toDouble(), f = m.value(QStringLiteral("light"), 1).toDouble();
        const QColor k = kind(m.value(QStringLiteral("kind")).toString());
        const QPointF b = on(t), e = on(t, h);
        p.light = m_dark;
        p.glow(b, R * (.1 + h * .55) * (m.value(QStringLiteral("now")).toBool() ? 1.5 : 1), k, (m_dark ? .72 : .34) * f);
        p.light = false;
        p.line(b, e, std::max(1.5, R / 80), faded(k, f), faded(k, .12 * f));
        p.disc(b, std::max(1.6, R / 90), faded(k, std::min(1.0, f + .2)), faded(k, std::min(1.0, f + .2)));
    }
    for (int i = 0; i < m_fliers.size(); ++i) {
        const QVariantMap m = m_fliers[i].toMap();
        const qreal w = qBound(0.0, m.value(QStringLiteral("way"), 1).toDouble(), 1.0), e = w * w * (3 - 2 * w), trail = m.value(QStringLiteral("trail")).toDouble();
        const bool rest = m.value(QStringLiteral("rest")).toBool();
        const QColor k = kind(m.value(QStringLiteral("kind")).toString());
        qreal up = 0;
        if (trail > 0)
            for (int j = 1; j < 30; ++j) {
                const qreal u = e - j * .026;
                if (u < 0) break;
                const QVector3D t = flown(m, u, &up);
                if (t.z() < -.25f) continue;
                const QColor q = faded(k, .8 * (1 - j / 30.0) * trail);
                p.disc(on(t, up), std::max(1.0, R / 85 * (1 - j / 34.0)), q, q);
            }
        const QVector3D t = flown(m, e, &up);
        const QPointF at = on(t, up), foot = on(turned(spot(m.value(QStringLiteral("folder")).toString(), m.value(QStringLiteral("name")).toString())));
        if (w >= 1 && !rest) p.cone(at, foot, R * .05, k, .55);
        p.light = m_dark;
        p.glow(at, R * (R > 90 ? .17 : .24), k, .75 * m.value(QStringLiteral("bright"), 1).toDouble());
        p.light = false;
        const QColor body = rest ? faded(m_ink, .8) : m_dark && k == m_accent ? QColor(Qt::white) : k;
        p.disc(at, R > 90 ? std::max(4.0, R / 48) : 3.2, body, body);
    }
    path(0, 180, .16);                                                               // and the near half, over all of it
    const qreal scale = R > 90 ? qBound(.8, R / 221, 1.9) : .72;
    int seed = 0;
    for (const QVariant &row : std::as_const(m_around)) {
        const QVariantMap m = row.toMap();
        const bool app = m.value(QStringLiteral("app")).toBool();
        const qreal gone = qBound(0.0, m.value(QStringLiteral("gone")).toDouble(), 1.0), size = m.value(QStringLiteral("size"), 5).toDouble();
        const QPointF at = orbitPlace(app, m.value(QStringLiteral("index")).toInt(), m.value(QStringLiteral("of"), 1).toInt());
        const QPointF now = at + (c - at) * gone * gone * .5;
        ++seed;
        if (gone >= 1) continue;
        if (gone > 0) p.line(at, now, 3, faded(m_accent, 0), faded(m_accent, .9 * (1 - gone)));      // cleared: it falls, burning
        if (app) {
            const QColor k = faded(m_ink, .85 * (1 - gone));
            p.disc(now, 6 * scale, m_ground, m_ground);
            p.ring(now, 6 * scale, 2, k, k);
            p.disc(now, 2 * scale, k, k);
        } else p.rock(now, size * scale * (1 - gone * .6), seed, gone > 0 ? m_accent : m_ink, .8 * (1 - gone));
    }
    return p.v;
}

QSGNode *World::updatePaintNode(QSGNode *old, UpdatePaintNodeData *) {
    if (width() < 1 || height() < 1 || !window()) { delete old; return nullptr; }
    const qreal ratio = window()->effectiveDevicePixelRatio();
    const QVector<WorldVertex> v = paint(ratio);
    if (window()->rendererInterface()->graphicsApi() == QSGRendererInterface::Software) {
        // No graphics card, and Qt fills only plain boxes by itself: the triangles are filled here, into a picture.
        QImage image((size() * ratio).toSize().expandedTo(QSize(1, 1)), QImage::Format_ARGB32_Premultiplied);
        image.fill(Qt::transparent);
        worldFill(image, v, ratio);
        auto *node = static_cast<QSGImageNode *>(old);
        if (!node) { node = window()->createImageNode(); node->setOwnsTexture(true); }
        node->setTexture(window()->createTextureFromImage(image));
        node->setRect(boundingRect());
        return node;
    }
    auto *node = static_cast<QSGGeometryNode *>(old);
    if (!node) {
        node = new QSGGeometryNode;
        auto *g = new QSGGeometry(QSGGeometry::defaultAttributes_ColoredPoint2D(), 0);
        g->setDrawingMode(QSGGeometry::DrawTriangles);
        g->setVertexDataPattern(QSGGeometry::StreamPattern);
        node->setGeometry(g); node->setFlag(QSGNode::OwnsGeometry);
        auto *m = new QSGVertexColorMaterial;
        m->setFlag(QSGMaterial::Blending);
        node->setMaterial(m); node->setFlag(QSGNode::OwnsMaterial);
    }
    static_assert(sizeof(WorldVertex) == sizeof(QSGGeometry::ColoredPoint2D));
    node->geometry()->allocate(int(v.size()));
    memcpy(node->geometry()->vertexData(), v.constData(), size_t(v.size()) * sizeof(WorldVertex));
    node->markDirty(QSGNode::DirtyGeometry);
    return node;
}

}  // namespace takumi
