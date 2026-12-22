# Takumi's terminal engine as the QML module Takumi.Terminal (docs/terminal.md). Built with Qt's own qmake:
#   qmake6 && make        (takumi terminal build does it, and the package build)
# and installed with its qmldir into a folder named Takumi/Terminal on QML's import path.
TEMPLATE = lib
TARGET = takumiterminal
CONFIG += plugin c++17 release warn_on
QT += quick
LIBS += -lutil
DESTDIR = Takumi/Terminal
SOURCES = src/screen.cpp src/parser.cpp src/keys.cpp src/session.cpp src/boxes.cpp src/view.cpp src/plugin.cpp
HEADERS = src/screen.h src/parser.h src/keys.h src/session.h src/boxes.h src/view.h
OTHER_FILES = qmldir
QMAKE_POST_LINK = cp $$PWD/qmldir $$OUT_PWD/Takumi/Terminal/qmldir
OBJECTS_DIR = build
MOC_DIR = build
