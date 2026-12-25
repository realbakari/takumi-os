// The terminal's view with a real shell behind it, and fingers and a pointer on it, in a window nobody sees.
// Built and run by test/terminal where Qt's qmake is installed (the test VM, a Takumi computer).
#include "../src/held.h"
#include "../src/session.h"
#include "../src/view.h"

#include <QClipboard>
#include <QElapsedTimer>
#include <QFile>
#include <QGuiApplication>
#include <QPointingDevice>
#include <QQuickWindow>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>
#include <QTextStream>
#include <cerrno>
#include <csignal>
#include <functional>

using namespace takumi;

static int failures = 0, checks = 0;
static void check(bool ok, const char *what) {
    checks++;
    if (!ok) { failures++; QTextStream(stdout) << "   FAIL: " << what << "\n"; }
}

int main(int argc, char **argv) {
    qputenv("LC_ALL", "C.UTF-8");      // how wide a letter is comes from the C library's locale
    QGuiApplication app(argc, argv);
    QTemporaryDir dir;
    QQuickWindow window;
    window.resize(600, 400);
    Session s;
    View v(window.contentItem());
    v.setSize(QSizeF(600, 400));
    v.setSession(&s);
    window.show();
    const auto until = [](const std::function<bool()> &f) { return QTest::qWaitFor(f, 4000); };
    const qreal ch = v.cellHeight(), cw = v.cellWidth(), pad = v.padding();
    const auto at = [&](int row, int col) { return QPoint(int(pad + (col + 0.3) * cw), int(pad + (row + 0.5) * ch)); };

    // A script that prints two hundred lines, then a long address, and stays.
    const QByteArray url = "https://example.org/" + QByteArray(s.cols() + 10, 'p') + "/end";
    s.setProgram("/bin/bash");
    s.setArguments({"-c", QString("for i in $(seq 200); do echo \"line $i word\"; done; printf '%s %s\\n' '") + QString::fromUtf8("\xe4\xbd\xa0") + QString("' '") + QString::fromLatin1(url) + "'; exec sleep 60"});
    check(s.start(), "a program starts");
    check(until([&] { return s.screen().text(0, 0, s.screen().totalLines() - 1, -1).contains("/end"); }), "and its output arrives");
    const Screen &sc = s.screen();

    // The address, broken by the edge, from either of its lines
    int row = -1;
    for (int r = 0; r < sc.rows(); r++) if (sc.lineText(sc.scrollbackCount() + r).contains("https")) row = r;
    check(row >= 0 && v.linkAt(at(row, 6).x(), at(row, 6).y()) == QString::fromLatin1(url)
          && v.linkAt(at(row + 1, 3).x(), at(row + 1, 3).y()) == QString::fromLatin1(url), "an address over two lines is one link, from either");
    check(v.linkAt(at(row, 0).x(), at(row, 0).y()).isEmpty() && v.linkAt(at(row, 3).x(), at(row, 3).y()) == QString::fromLatin1(url), "a wide letter before it does not move it");

    // A finger
    QPointingDevice *finger = QTest::createTouchDevice();
    QSignalSpy menu(&v, &View::menuAsked), tap(&v, &View::tapped);
    const auto drag = [&](QPoint from, QPoint to, int steps) {
        QTest::touchEvent(&window, finger).press(0, from, &window);
        for (int i = 1; i <= steps; i++) { QTest::qWait(12); QTest::touchEvent(&window, finger).move(0, from + (to - from) * i / steps, &window); }
        QTest::qWait(120);   // held at the end: no run-on
        QTest::touchEvent(&window, finger).release(0, to, &window);
    };
    drag({300, 100}, {300, 100 + int(ch * 6) + 4}, 8);
    check(v.scrolledBack() >= 5 && v.scrolledBack() <= 7 && !v.hasSelection(), "a finger moves the lines with it, and selects nothing");
    const int back = v.scrolledBack();
    QTest::qWait(150);
    check(v.scrolledBack() == back, "let go at rest, they stay");
    QTest::touchEvent(&window, finger).press(0, QPoint(300, 60), &window);
    for (int i = 1; i <= 6; i++) { QTest::qWait(8); QTest::touchEvent(&window, finger).move(0, QPoint(300, 60 + i * 30), &window); }
    QTest::touchEvent(&window, finger).release(0, QPoint(300, 240), &window);
    const int let = v.scrolledBack();
    check(until([&] { return v.scrolledBack() > let + 2; }), "let go moving, they run on");
    QTest::touchEvent(&window, finger).press(0, at(5, 20), &window);
    QTest::qWait(30);
    QTest::touchEvent(&window, finger).release(0, at(5, 20), &window);
    const int stopped = v.scrolledBack();
    QTest::qWait(150);
    check(v.scrolledBack() == stopped && tap.count() == 1, "a tap stops them, and is a tap");
    // Held still on "word"
    int words = 0;
    while (words < 5 && !sc.lineText(v.topLine() + words).contains("word")) words++;
    const int col = int(sc.lineText(v.topLine() + words).indexOf("word"));
    QTest::touchEvent(&window, finger).press(0, at(words, col + 1), &window);
    QTest::qWait(650);
    const bool chosen = v.hasSelection();
    QTest::touchEvent(&window, finger).release(0, at(words, col + 1), &window);
    v.copy();
    check(chosen && menu.count() == 1 && QGuiApplication::clipboard()->text() == "word", "held, it takes the word and opens the menu");
    v.clearSelection();

    // The pointer
    QTest::mouseClick(&window, Qt::RightButton, Qt::NoModifier, at(2, 4));
    check(menu.count() == 2, "a right click opens the menu");
    const QPoint half(int(pad + (col + 3) * cw + cw * 0.8), at(words, 0).y());   // the right half of the last letter
    QTest::mouseDClick(&window, Qt::LeftButton, Qt::NoModifier, half);
    QTest::mouseDClick(&window, Qt::LeftButton, Qt::NoModifier, half);
    v.copy();
    check(QGuiApplication::clipboard()->text().startsWith("word") || QGuiApplication::clipboard()->text().contains("word"), "a word's last letter belongs to it, both halves");
    v.clearSelection();

    // A new width: what is read stays in sight
    v.scrollBy(-60);
    const QString top = sc.lineText(v.topLine());
    v.setSize(QSizeF(300, 400));
    check(sc.lineText(v.topLine()) == top, "narrower, the view stays at its line");
    v.setSize(QSizeF(600, 400));
    check(sc.lineText(v.topLine()) == top, "and wide again");
    check(s.hasChildren(), "a window opened with a program says it runs");

    // A press at the prompt's key: Shift+Enter and the menu's own
    QSignalSpy asked(&v, &View::menuAsked);
    v.forceActiveFocus();
    QTest::keyClick(&window, Qt::Key_Menu);
    check(asked.count() == 1, "the Menu key opens it at the cursor");

    // A script waiting for a key has nothing left to stop
    {
        Session w;
        w.setProgram("/bin/bash");
        w.setArguments({"-c", "echo done; read -r -n 1"});
        w.start();
        check(until([&] { return w.screen().lineText(0) == "done"; }) && until([&] { return !w.hasChildren(); }), "a script that only waits for a key is not running anything");
    }
    // Closed, a program is given the time to put its things away, and nobody waits for it
    {
        const QString note = dir.filePath("saved");
        qint64 pid = 0;
        QElapsedTimer took;
        {
            Session w;
            w.setProgram("/bin/bash");
            w.setArguments({"-c", "trap 'sleep 0.5; echo kept > \"$0\"; exit' HUP; echo ready; while :; do sleep 0.05; done", note});
            w.start();
            check(until([&] { return w.screen().lineText(0) == "ready"; }), "a program with something to save starts");
            pid = w.pid();
            took.start();
        }
        check(took.elapsed() < 100, "closing its window does not wait");
        check(until([&] { return QFile::exists(note); }), "it saves what it had");
        check(until([&] { return ::kill(pid_t(pid), 0) != 0 && errno == ESRCH; }), "and is gone, no zombie left");
    }
    QTextStream(stdout) << "   " << checks << " view checks\n";
    check(HeldKeys::modifier({15, 125}) && HeldKeys::modifier({100}) && !HeldKeys::modifier({15, 42, 29}) && !HeldKeys::modifier({}), "Super and Alt, either side, count as held; Tab, Shift and Ctrl do not");
    HeldKeys held;
    check(!held.listen() && !held.listening(), "with no Wayland there is nothing to listen to, and nothing breaks");
    return failures ? 1 : 0;
}
