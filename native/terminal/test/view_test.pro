# The view and its shell, on Qt's offscreen platform: qmake6 && make, then QT_QPA_PLATFORM=offscreen ./view_test
# (test/terminal does both).
TEMPLATE = app
TARGET = view_test
QT = core gui qml quick testlib
CONFIG += c++17 console
CONFIG -= app_bundle
OBJECTS_DIR = view-obj
MOC_DIR = view-obj
SOURCES = view_test.cpp ../src/screen.cpp ../src/parser.cpp ../src/keys.cpp ../src/boxes.cpp ../src/session.cpp ../src/view.cpp ../src/held.cpp
HEADERS = ../src/screen.h ../src/parser.h ../src/keys.h ../src/boxes.h ../src/session.h ../src/view.h ../src/held.h
LIBS += -lutil -lwayland-client
