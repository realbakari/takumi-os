# Takumi's one native QML module, Takumi.Terminal: the terminal's engine (docs/terminal.md), and the Workshop's world
# (src/world.cpp, docs/workshop.md) and the window switcher's ear for held keys (src/held.cpp, docs/the-strip.md),
# which share it so that one build serves all. Built with Qt's own qmake:
#   qmake6 && make        (takumi terminal build does it, and the package build)
# and installed with its qmldir into a folder named Takumi/Terminal on QML's import path.
TEMPLATE = lib
TARGET = takumiterminal
CONFIG += plugin c++17 release warn_on
QT += quick
LIBS += -lutil -lwayland-client
DESTDIR = Takumi/Terminal
SOURCES = src/screen.cpp src/parser.cpp src/keys.cpp src/session.cpp src/boxes.cpp src/view.cpp src/world.cpp src/held.cpp src/plugin.cpp
HEADERS = src/screen.h src/parser.h src/keys.h src/session.h src/boxes.h src/view.h src/world.h src/held.h
OTHER_FILES = qmldir
QMAKE_POST_LINK = cp $$PWD/qmldir $$OUT_PWD/Takumi/Terminal/qmldir
OBJECTS_DIR = build
MOC_DIR = build
