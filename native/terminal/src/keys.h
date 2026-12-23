// A key pressed, as the bytes a program reads for it: xterm's encoding
// (https://invisible-island.net/xterm/ctlseqs/ctlseqs.html#h2-PC-Style-Function-Keys), with the modifiers as
// 1 + Shift 1 + Alt 2 + Ctrl 4, and the cursor keys in application mode when the program asked for it. With `full`
// (a program that asked for kitty's keyboard protocol, its first step), Escape and every key with Ctrl or Alt, and
// Enter, Tab and Backspace with any modifier, are said as ESC [ code ; modifiers u, so none can be taken for another.
#pragma once

#include <QByteArray>
#include <QString>

namespace takumi {

QByteArray encodeKey(int key, Qt::KeyboardModifiers mods, const QString &text, bool appCursorKeys, bool appKeypad, bool full = false);

}  // namespace takumi
