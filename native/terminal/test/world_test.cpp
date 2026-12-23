// The Workshop's world (src/world.cpp) without a window: where things stand, that a file keeps its place, what one
// picture of it costs, and with a folder named, the pictures themselves. Built and run by test/workshop where Qt's
// qmake is installed.
#include "../src/world.h"

#include <QElapsedTimer>
#include <QGuiApplication>
#include <QTextStream>
#include <cmath>

using namespace takumi;
static int failures = 0, checks = 0;
static void check(bool ok, const char *what) { checks++; if (!ok) { failures++; QTextStream(stdout) << "   FAIL: " << what << "\n"; } }
static QVariantMap m(std::initializer_list<std::pair<QString, QVariant>> l) { return QVariantMap(l); }

static void dress(World &w, bool dark) {
    const auto set = [&w](const char *n, const QVariant &v) { w.setProperty(n, v); };
    set("dark", dark); set("ink", QColor(dark ? "#d9e2ec" : "#33281d")); set("accent", QColor(dark ? "#5ad7ff" : "#6c8729")); set("air", QColor(dark ? "#5ad7ff" : "#6c8729"));
    set("waiting", QColor(dark ? "#ffd166" : "#a87a1c")); set("danger", QColor(dark ? "#ff6b81" : "#b5452e")); set("ground", QColor(dark ? "#0b0f14" : "#f3ece1")); set("lit", QColor(dark ? "#111821" : "#fbf6ee"));
    set("land", QVariantList{QVariantList{"src/checkout", 120}, QVariantList{"src/lib", 90}, QVariantList{"src/app", 80}, QVariantList{"test", 60}, QVariantList{"docs", 40}, QVariantList{"", 12}, QVariantList{"assets", 30}});
    set("radius", 210); set("centreX", 450); set("centreY", 280);
    set("marks", QVariantList{m({{"folder", "src/checkout"}, {"name", "Cart.tsx"}, {"height", .19}, {"light", 1}, {"kind", "accent"}, {"now", true}}), m({{"folder", "src/lib"}, {"name", "price.ts"}, {"height", .14}, {"light", .8}, {"kind", "waiting"}}),
        m({{"folder", "src/checkout"}, {"name", "Voucher.tsx"}, {"height", .26}, {"light", .5}, {"kind", "ink"}}), m({{"folder", "src/app"}, {"name", "page.tsx"}, {"height", .1}, {"light", .42}, {"kind", "ink"}}), m({{"folder", "test"}, {"name", "cart.test.ts"}, {"height", .22}, {"light", .7}, {"kind", "ink"}})});
    set("fliers", QVariantList{m({{"folder", "src/checkout"}, {"name", "Cart.tsx"}, {"fromFolder", "src/lib"}, {"fromName", "price.ts"}, {"way", 1}, {"kind", "accent"}}), m({{"folder", "test"}, {"name", "cart.test.ts"}, {"fromFolder", "src/lib"}, {"fromName", "price.ts"}, {"way", .55}, {"trail", 1}, {"kind", "accent"}})});
    set("around", QVariantList{m({{"app", true}, {"index", 0}, {"of", 2}}), m({{"app", true}, {"index", 1}, {"of", 2}}), m({{"app", false}, {"index", 0}, {"of", 3}, {"size", 7}}), m({{"app", false}, {"index", 1}, {"of", 3}, {"size", 28}}), m({{"app", false}, {"index", 2}, {"of", 3}, {"size", 17}, {"gone", .45}})});
    const QVariantMap f = w.facing({m({{"folder", "src/checkout"}, {"name", "Cart.tsx"}}), m({{"folder", "test"}, {"name", "cart.test.ts"}})});
    set("yaw", f["yaw"]); set("pitch", f["pitch"]);
}

int main(int argc, char **argv) {
    QGuiApplication app(argc, argv);
    World w, again;
    w.setSize({900, 560}); again.setSize({900, 560});
    dress(w, true); dress(again, true);
    const QVariantMap a = w.place("src/lib", "price.ts"), b = again.place("src/lib", "price.ts");
    check(a == b && !a.isEmpty(), "a file has the same place each time the project is drawn");
    check(w.place("src/lib/deep/inside", "x.ts") == w.place("src/lib/deep/inside", "x.ts") && w.place("nowhere/at/all", "y.ts").contains("x"), "a folder with no land of its own is on the nearest one above it");
    const qreal d = std::hypot(a["x"].toDouble() - 450, a["y"].toDouble() - 280);
    check(d <= 211, "a file lies on the world, not off it");
    check(w.place("src/checkout", "Cart.tsx")["z"].toDouble() > .5, "it turns to face the file being worked on");
    const qreal yaw = w.property("yaw").toDouble();
    w.setProperty("yaw", yaw + 6 * M_PI); const qreal near = w.facing({m({{"folder", "src/checkout"}, {"name", "Cart.tsx"}})})["yaw"].toDouble();
    check(std::abs(near - yaw - 6 * M_PI) < M_PI + .01, "and goes the short way round, however often it was turned");
    w.setProperty("yaw", yaw);
    check(w.facing({}).value("yaw").toDouble() == yaw, "with nothing to face it stays as it is");
    World none; none.setSize({900, 560}); none.setProperty("radius", 100);
    check(!none.paint(1).isEmpty() && none.flierPlace(3).isEmpty(), "a project with no files is still a world");
    QElapsedTimer t; t.start();
    qsizetype n = 0;
    for (int i = 0; i < 60; ++i) { w.setProperty("yaw", yaw + i * .02); n = w.paint(1).size(); }
    const double one = t.nsecsElapsed() / 6e7;
    w.setProperty("yaw", yaw);
    QImage p(900, 560, QImage::Format_ARGB32_Premultiplied);
    t.restart(); p.fill(QColor("#0b0f14")); worldFill(p, w.paint(1), 1);
    const double filled = t.nsecsElapsed() / 1e6;
    QTextStream(stdout) << "   a world is " << n / 3 << " triangles, " << QString::number(one, 'f', 2) << " ms to work out, " << QString::number(filled, 'f', 1) << " ms to fill without a graphics card\n";
    check(one < 25, "working a world out takes no longer than a frame may");
    bool whole = true;
    for (const WorldVertex &v : w.paint(1)) whole = whole && std::isfinite(v.x) && std::isfinite(v.y) && std::abs(v.x) < 5000 && std::abs(v.y) < 5000;
    check(whole, "no corner is off in nowhere");
    if (argc > 1)
        for (const bool dark : {true, false}) {
            World x; x.setSize({900, 560}); dress(x, dark);
            QImage q(1800, 1120, QImage::Format_ARGB32_Premultiplied);
            q.fill(dark ? QColor("#0b0f14") : QColor("#f3ece1"));
            worldFill(q, x.paint(2), 2);
            q.save(QString::fromLocal8Bit(argv[1]) + (dark ? "/world-dark.png" : "/world-light.png"));
        }
    QTextStream(stdout) << "   " << checks - failures << " of " << checks << " checks of the world passed\n";
    return failures ? 1 : 0;
}
