#include "keys.h"

#include <Qt>

namespace takumi {

static int modCode(Qt::KeyboardModifiers m) {
    int c = 1;
    if (m & Qt::ShiftModifier) c += 1;
    if (m & Qt::AltModifier) c += 2;
    if (m & Qt::ControlModifier) c += 4;
    return c;
}

// ESC [ 1 ; m X with modifiers, else ESC [ X (or ESC O X in application mode).
static QByteArray cursorKey(char x, Qt::KeyboardModifiers m, bool app) {
    int c = modCode(m);
    if (c > 1) return "\033[1;" + QByteArray::number(c) + x;
    return QByteArray(app ? "\033O" : "\033[") + x;
}

// ESC [ n ~, or ESC [ n ; m ~ with modifiers.
static QByteArray tildeKey(int n, Qt::KeyboardModifiers m) {
    int c = modCode(m);
    if (c > 1) return "\033[" + QByteArray::number(n) + ';' + QByteArray::number(c) + '~';
    return "\033[" + QByteArray::number(n) + '~';
}

QByteArray encodeKey(int key, Qt::KeyboardModifiers mods, const QString &text, bool appCursorKeys, bool appKeypad, bool full) {
    Q_UNUSED(appKeypad);
    const bool ctrl = mods & Qt::ControlModifier, alt = mods & Qt::AltModifier, shift = mods & Qt::ShiftModifier;
    const QByteArray altPrefix = alt ? QByteArray("\033") : QByteArray();
    if (full) {
        int code = 0;
        switch (key) {
        case Qt::Key_Escape: code = 27; break;
        case Qt::Key_Return: case Qt::Key_Enter: if (shift || ctrl || alt) code = 13; break;
        case Qt::Key_Tab: case Qt::Key_Backtab: if (shift || ctrl || alt) code = 9; break;
        case Qt::Key_Backspace: if (shift || ctrl || alt) code = 127; break;
        case Qt::Key_Space: if (ctrl || alt) code = 32; break;
        default:
            // The key without its Shift: letters are said small, the rest as the key gives them.
            if ((ctrl || alt) && key > 0x20 && key < 0x7f) code = key >= Qt::Key_A && key <= Qt::Key_Z ? key + 32 : key;
        }
        if (code) {
            const int c = key == Qt::Key_Backtab ? modCode(mods | Qt::ShiftModifier) : modCode(mods);
            return "\033[" + QByteArray::number(code) + (c > 1 ? ';' + QByteArray::number(c) : QByteArray()) + 'u';
        }
    }
    switch (key) {
    // Shift+Enter is ESC CR: a coding agent's prompt (Claude Code, Codex) takes it as a new line, not "send".
    case Qt::Key_Return: case Qt::Key_Enter: return (shift && !ctrl && !alt) ? QByteArray("\033\r") : altPrefix + "\r";
    case Qt::Key_Backspace: return altPrefix + (ctrl ? "\x08" : "\x7f");
    case Qt::Key_Tab: return shift ? QByteArray("\033[Z") : altPrefix + "\t";
    case Qt::Key_Backtab: return "\033[Z";
    case Qt::Key_Escape: return altPrefix + "\033";
    case Qt::Key_Up: return cursorKey('A', mods, appCursorKeys);
    case Qt::Key_Down: return cursorKey('B', mods, appCursorKeys);
    case Qt::Key_Right: return cursorKey('C', mods, appCursorKeys);
    case Qt::Key_Left: return cursorKey('D', mods, appCursorKeys);
    case Qt::Key_Home: return cursorKey('H', mods, appCursorKeys);
    case Qt::Key_End: return cursorKey('F', mods, appCursorKeys);
    case Qt::Key_Insert: return tildeKey(2, mods);
    case Qt::Key_Delete: return tildeKey(3, mods);
    case Qt::Key_PageUp: return tildeKey(5, mods);
    case Qt::Key_PageDown: return tildeKey(6, mods);
    case Qt::Key_F1: return modCode(mods) > 1 ? cursorKey('P', mods, false) : QByteArray("\033OP");
    case Qt::Key_F2: return modCode(mods) > 1 ? cursorKey('Q', mods, false) : QByteArray("\033OQ");
    case Qt::Key_F3: return modCode(mods) > 1 ? cursorKey('R', mods, false) : QByteArray("\033OR");
    case Qt::Key_F4: return modCode(mods) > 1 ? cursorKey('S', mods, false) : QByteArray("\033OS");
    case Qt::Key_F5: return tildeKey(15, mods);
    case Qt::Key_F6: return tildeKey(17, mods);
    case Qt::Key_F7: return tildeKey(18, mods);
    case Qt::Key_F8: return tildeKey(19, mods);
    case Qt::Key_F9: return tildeKey(20, mods);
    case Qt::Key_F10: return tildeKey(21, mods);
    case Qt::Key_F11: return tildeKey(23, mods);
    case Qt::Key_F12: return tildeKey(24, mods);
    default: break;
    }
    if (ctrl) {
        // Ctrl with a letter or one of @ [ \ ] ^ _ is the control character; Ctrl+Space is NUL, Ctrl+/ is ^_.
        if (key >= Qt::Key_A && key <= Qt::Key_Z) return altPrefix + QByteArray(1, char(key - Qt::Key_A + 1));
        switch (key) {
        case Qt::Key_Space: case Qt::Key_At: case Qt::Key_2: return altPrefix + QByteArray(1, '\0');
        case Qt::Key_BracketLeft: case Qt::Key_3: return altPrefix + "\033";
        case Qt::Key_Backslash: case Qt::Key_4: return altPrefix + "\x1c";
        case Qt::Key_BracketRight: case Qt::Key_5: return altPrefix + "\x1d";
        case Qt::Key_AsciiCircum: case Qt::Key_6: return altPrefix + "\x1e";
        case Qt::Key_Underscore: case Qt::Key_Slash: case Qt::Key_Minus: case Qt::Key_7: return altPrefix + "\x1f";
        case Qt::Key_8: return altPrefix + "\x7f";
        default: break;
        }
    }
    if (text.isEmpty()) return {};
    // Text: Alt puts ESC before it, as terminals have long done for Meta.
    QByteArray t = text.toUtf8();
    if (t.size() == 1 && uchar(t[0]) < 0x20 && !ctrl) return altPrefix + t;
    return altPrefix + t;
}

}  // namespace takumi
