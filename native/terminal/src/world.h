// A project as a world, for the Workshop (docs/workshop.md): its folders are the land, what an agent changed is a light on
// it, the agents fly over it, and what they left outside circles it. Given to the graphics card as coloured triangles in
// one draw, so a world that turns costs an old laptop next to nothing; without one, the same triangles are filled here.
// Every colour and every size comes from QML. Positions on the ground are asked back (place, orbitPlace) for its words.
#pragma once

#include <QColor>
#include <QImage>
#include <QPointF>
#include <QQuickItem>
#include <QVariantList>
#include <QVector3D>
#include <QVector>

namespace takumi {

struct WorldVertex { float x, y; uchar r, g, b, a; };   // the colour times its own alpha; no alpha at all adds light

// The triangles, and what draws with them: every edge is softened by a pixel of its own, no multisampling needed.
class WorldPaint {
public:
    QVector<WorldVertex> v;
    float feather = 1;                                    // a screen pixel, in ours
    bool light = false;                                   // adds light instead of covering
    void disc(QPointF c, qreal r, const QColor &in, const QColor &out);
    void ring(QPointF c, qreal r, qreal w, const QColor &top, const QColor &bottom);
    void glow(QPointF c, qreal r, const QColor &k, qreal a, qreal from = 0);
    void line(QPointF a, QPointF b, qreal w, const QColor &ka, const QColor &kb);
    void cone(QPointF tip, QPointF foot, qreal w, const QColor &k, qreal a);
    void dot(QPointF c, qreal s, const QColor &k);
    void rock(QPointF c, qreal r, int seed, const QColor &k, qreal a);
private:
    void tri(QPointF a, const QColor &ka, QPointF b, const QColor &kb, QPointF c, const QColor &kc);
    WorldVertex at(QPointF p, const QColor &k) const;
};
void worldFill(QImage &on, const QVector<WorldVertex> &v, qreal ratio);   // the triangles filled by the processor

class World : public QQuickItem {
    Q_OBJECT
    Q_PROPERTY(QVariantList land READ land WRITE setLand NOTIFY landChanged)          // [[folder, share of the files]…], the largest first
    Q_PROPERTY(QVariantList marks MEMBER m_marks NOTIFY sceneChanged)                 // {folder, name, height, light, kind, now}
    Q_PROPERTY(QVariantList fliers MEMBER m_fliers NOTIFY sceneChanged)               // {folder, name, fromFolder, fromName, way, trail, kind, rest, bright, apart: -1 to 1}
    Q_PROPERTY(QVariantList around MEMBER m_around NOTIFY sceneChanged)               // {app, index, of, size, gone}
    Q_PROPERTY(qreal radius MEMBER m_radius NOTIFY sceneChanged)
    Q_PROPERTY(qreal centreX MEMBER m_cx NOTIFY sceneChanged)
    Q_PROPERTY(qreal centreY MEMBER m_cy NOTIFY sceneChanged)
    Q_PROPERTY(qreal yaw MEMBER m_yaw NOTIFY sceneChanged)
    Q_PROPERTY(qreal pitch MEMBER m_pitch NOTIFY sceneChanged)
    Q_PROPERTY(int points MEMBER m_points WRITE setPoints NOTIFY landChanged)         // over the whole sphere
    Q_PROPERTY(bool dark MEMBER m_dark NOTIFY sceneChanged)
    Q_PROPERTY(qreal quiet MEMBER m_quiet NOTIFY sceneChanged)                        // the air's strength, 0 to 1
    Q_PROPERTY(QColor air MEMBER m_air NOTIFY sceneChanged)
    Q_PROPERTY(QColor ink MEMBER m_ink NOTIFY sceneChanged)
    Q_PROPERTY(QColor accent MEMBER m_accent NOTIFY sceneChanged)
    Q_PROPERTY(QColor waiting MEMBER m_waiting NOTIFY sceneChanged)
    Q_PROPERTY(QColor danger MEMBER m_danger NOTIFY sceneChanged)
    Q_PROPERTY(QColor ground MEMBER m_ground NOTIFY sceneChanged)
    Q_PROPERTY(QColor lit MEMBER m_lit NOTIFY sceneChanged)
public:
    explicit World(QQuickItem *parent = nullptr);
    QVariantList land() const { return m_land; }
    void setLand(const QVariantList &l);
    void setPoints(int n) { if (n != m_points && n >= 0) { m_points = n; build(); emit landChanged(); } }

    // Where a file is on the screen: {x, y, z} with z how much it faces you (under 0: round the back). above: over the ground, in radii.
    Q_INVOKABLE QVariantMap place(const QString &folder, const QString &name, qreal above = 0);
    Q_INVOKABLE QVariantMap flierPlace(int index);
    Q_INVOKABLE QPointF orbitPlace(bool app, int index, int of) const;
    // The turn that brings the middle of these files to face you: {yaw, pitch}, yaw the nearest way round from here.
    Q_INVOKABLE QVariantMap facing(const QVariantList &files);
    QVector<WorldVertex> paint(qreal ratio);              // all of it (the item draws this; the checks fill it)

signals:
    void landChanged();
    void sceneChanged();
protected:
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    void itemChange(ItemChange change, const ItemChangeData &data) override;
private:
    struct Folder { QString name; QVector3D c; float r; QVector<QVector3D> p; };
    void build();
    const Folder *folderOf(const QString &name) const;
    QVector3D spot(const QString &folder, const QString &name);
    QVector3D turned(const QVector3D &p) const;
    QPointF on(const QVector3D &t, qreal above = 0) const { return {m_cx + t.x() * m_radius * (1 + above), m_cy - t.y() * m_radius * (1 + above)}; }
    QColor kind(const QString &k) const;
    QVector3D flown(const QVariantMap &f, qreal k, qreal *above);

    QVariantList m_land, m_marks, m_fliers, m_around;
    QVector<Folder> m_folders;
    QVector<QVector3D> m_dots;
    QHash<QString, QVector3D> m_spots;
    qreal m_radius = 100, m_cx = 0, m_cy = 0, m_yaw = 0, m_pitch = .2, m_quiet = 1;
    int m_points = 9800;
    bool m_dark = true;
    QColor m_air, m_ink, m_accent, m_waiting, m_danger, m_ground, m_lit;
};

}  // namespace takumi
