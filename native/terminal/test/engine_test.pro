# The engine's checks, without a window: qmake6 && make, then ./engine_test (test/terminal does both).
TEMPLATE = app
TARGET = engine_test
QT = core
CONFIG += c++17 console
CONFIG -= app_bundle
SOURCES = engine_test.cpp ../src/screen.cpp ../src/parser.cpp
HEADERS = ../src/screen.h ../src/parser.h
