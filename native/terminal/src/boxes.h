// The characters a program draws with rather than writes with: lines and boxes (U+2500 to U+257F), blocks and shades
// (U+2580 to U+259F), the dots graphs are made of (U+2800 to U+28FF), and the ends of a prompt's coloured parts
// (U+E0B0 to U+E0B7). A font's own are as tall as its letters, so in lines with room between them a box comes apart at
// every row; drawn here they fill their cell exactly, on whole pixels, and always meet the next.
#pragma once

#include <QColor>

class QPainter;

namespace takumi {

bool drawsItself(char32_t ch);
// Into the cell at 0, 0, <w> by <h> pixels of the screen; a light line is <light> of them thick. The ink is opaque.
void drawItself(QPainter *p, char32_t ch, int w, int h, int light, const QColor &ink);

}
