# The Workshop's world, on Qt's offscreen platform: qmake6 && make, then QT_QPA_PLATFORM=offscreen ./world_test
# (test/workshop does both).
TEMPLATE = app
TARGET = world_test
QT = core gui qml quick
CONFIG += c++17 console
CONFIG -= app_bundle
OBJECTS_DIR = world-obj
MOC_DIR = world-obj
SOURCES = world_test.cpp ../src/world.cpp
HEADERS = ../src/world.h
