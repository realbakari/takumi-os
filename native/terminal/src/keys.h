// A key pressed, as the bytes a program reads for it: xterm's encoding
// (https://invisible-island.net/xterm/ctlseqs/ctlseqs.html#h2-PC-Style-Function-Keys), with the modifiers as
// 1 + Shift 1 + Alt 2 + Ctrl 4, and the cursor keys in application mode when the program asked for it.
#pragma once

#include <QByteArray>
#include <QString>

namespace takumi {

QByteArray encodeKey(int key, Qt::KeyboardModifiers mods, const QString &text, bool appCursorKeys, bool appKeypad);

}  // namespace takumi
