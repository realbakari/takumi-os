#include "parser.h"

#include <QSysInfo>
#include <QUrl>
#include <algorithm>

namespace takumi {

void Parser::clear() {
    m_params.clear(); m_sub.clear(); m_inter.clear(); m_private = 0; m_paramStarted = false;
}

int Parser::param(int i, int def) const {
    if (i >= m_params.size() || m_params[i] < 0) return def;
    return m_params[i] == 0 && def > 0 ? def : m_params[i];
}

void Parser::feed(const char *data, qsizetype n) {
    for (qsizetype k = 0; k < n; k++) {
        unsigned char c = static_cast<unsigned char>(data[k]);

        // Inside a string (OSC, DCS and the like) only its end matters: BEL or ESC \, or CAN / SUB to abandon it.
        if (m_state == Osc) {
            if (c == 0x07) { oscDispatch(); m_state = Ground; }
            else if (c == 0x1b) m_state = OscEsc;
            else if (c == 0x18 || c == 0x1a) m_state = Ground;
            else if (m_osc.size() < 1 << 20) m_osc.append(char(c));
            continue;
        }
        if (m_state == OscEsc) {
            if (c == '\\') { oscDispatch(); m_state = Ground; continue; }
            oscDispatch(); m_state = Escape; clear();
        }
        if (m_state == Dcs && c != 0x1b && c != 0x18 && c != 0x1a && m_osc.size() < 4096) m_osc.append(char(c));
        if (m_state == Dcs || m_state == Ignore) {
            if (c == 0x1b) m_state = m_state == Dcs ? DcsEsc : IgnoreEsc;
            else if (c == 0x07 && m_state == Ignore) m_state = Ground;
            else if (c == 0x18 || c == 0x1a) m_state = Ground;
            continue;
        }
        if (m_state == DcsEsc || m_state == IgnoreEsc) {
            if (c == '\\') { if (m_state == DcsEsc) dcsDispatch(); m_state = Ground; continue; }
            m_state = Escape; clear();
        }

        // A sequence broken by a control byte (ESC most often: a colour after output cut short) is U+FFFD, and the
        // control byte is then read as one, below.
        if (m_state == Ground && m_need && c < 0x20) { m_need = 0; m_screen->print(U'\uFFFD'); }
        // Text: UTF-8 is put together here; a broken sequence prints U+FFFD and the byte is read again.
        if (m_state == Ground && (c >= 0x20 || m_need)) {
            if (m_need) {
                if ((c & 0xc0) == 0x80) {
                    m_cp = (m_cp << 6) | (c & 0x3f);
                    if (--m_need == 0) m_screen->print(m_cp > 0x10ffff || (m_cp >= 0xd800 && m_cp <= 0xdfff) ? U'\uFFFD' : m_cp);
                    continue;
                }
                m_need = 0;
                m_screen->print(U'\uFFFD');
            }
            if (c < 0x80) { if (c != 0x7f) m_screen->print(c); }
            else if ((c & 0xe0) == 0xc0) { m_cp = c & 0x1f; m_need = 1; }
            else if ((c & 0xf0) == 0xe0) { m_cp = c & 0x0f; m_need = 2; }
            else if ((c & 0xf8) == 0xf0) { m_cp = c & 0x07; m_need = 3; }
            else m_screen->print(U'\uFFFD');
            continue;
        }

        // Control characters act anywhere, except ESC, CAN and SUB, which also end what was being read.
        if (c < 0x20) {
            if (c == 0x1b) { m_state = Escape; clear(); }
            else if (c == 0x18 || c == 0x1a) m_state = Ground;
            else execute(c);
            continue;
        }
        if (c == 0x7f) continue;

        switch (m_state) {
        case Escape:
            if (c == '[') { m_state = CsiEntry; clear(); }
            else if (c == ']') { m_state = Osc; m_osc.clear(); }
            else if (c == 'P') { m_state = Dcs; m_osc.clear(); }
            else if (c == 'X' || c == '^' || c == '_') m_state = Ignore;
            else if (c >= 0x20 && c <= 0x2f) { m_inter.append(char(c)); m_state = EscapeInter; }
            else { escDispatch(c); m_state = Ground; }
            break;
        case EscapeInter:
            if (c >= 0x20 && c <= 0x2f) m_inter.append(char(c));
            else { escDispatch(c); m_state = Ground; }
            break;
        case CsiEntry:
        case CsiParam:
            if (c >= '0' && c <= '9') {
                if (!m_paramStarted) { m_params.append(0); m_sub.append(false); m_paramStarted = true; }
                if (m_params.last() < 0) m_params.last() = 0;
                m_params.last() = std::min(m_params.last() * 10 + (c - '0'), 65535);
                m_state = CsiParam;
            } else if (c == ';' || c == ':') {
                if (!m_paramStarted) { m_params.append(-1); m_sub.append(false); }
                m_params.append(-1); m_sub.append(c == ':');
                m_paramStarted = true;
                m_state = CsiParam;
            } else if (c >= 0x3c && c <= 0x3f) {
                if (m_state == CsiEntry) m_private = char(c); else m_state = CsiIgnore;
            } else if (c >= 0x20 && c <= 0x2f) { m_inter.append(char(c)); m_state = CsiInter; }
            else if (c >= 0x40 && c <= 0x7e) { csiDispatch(c); m_state = Ground; }
            break;
        case CsiInter:
            if (c >= 0x20 && c <= 0x2f) m_inter.append(char(c));
            else if (c >= 0x40 && c <= 0x7e) { csiDispatch(c); m_state = Ground; }
            else m_state = CsiIgnore;
            break;
        case CsiIgnore:
            if (c >= 0x40 && c <= 0x7e) m_state = Ground;
            break;
        default:
            m_state = Ground;
            break;
        }
    }
}

void Parser::execute(unsigned char c) {
    switch (c) {
    case 0x07: m_screen->bell(); break;
    case 0x08: m_screen->backspace(); break;
    case 0x09: m_screen->tab(); break;
    case 0x0a: case 0x0b: case 0x0c: m_screen->lineFeed(); break;
    case 0x0d: m_screen->carriageReturn(); break;
    case 0x0e: m_screen->shift(1); break;
    case 0x0f: m_screen->shift(0); break;
    default: break;
    }
}

void Parser::escDispatch(unsigned char f) {
    if (!m_inter.isEmpty()) {
        char i = m_inter[0];
        if (i == '(' || i == ')') m_screen->designate(i == '(' ? 0 : 1, char(f));
        else if (i == '#' && f == '8') m_screen->alignmentTest();
        return;
    }
    switch (f) {
    case '7': m_screen->saveCursor(); break;
    case '8': m_screen->restoreCursor(); break;
    case 'D': m_screen->lineFeed(); break;
    case 'E': m_screen->nextLine(); break;
    case 'M': m_screen->reverseIndex(); break;
    case 'H': m_screen->setTabStop(); break;
    case 'c': m_screen->reset(); break;
    case '=': m_screen->appKeypad = true; break;
    case '>': m_screen->appKeypad = false; break;
    default: break;
    }
}

void Parser::setMode(bool on) {
    Screen &s = *m_screen;
    for (int i = 0; i < std::max<qsizetype>(1, m_params.size()); i++) {
        int m = param(i, 0);
        if (m_private == '?') {
            switch (m) {
            case 1: s.appCursorKeys = on; break;
            case 5: s.reverseVideo = on; break;
            case 6: s.setOriginMode(on); break;
            case 7: s.autoWrap = on; break;
            case 25: s.cursorVisible = on; break;
            case 47: case 1047: s.setAltScreen(on, false, true); break;
            case 1048: on ? s.saveCursor() : s.restoreCursor(); break;
            case 1049: s.setAltScreen(on, true, true); break;
            case 1000: case 1002: case 1003: s.mouse = on ? Screen::Mouse(m) : Screen::MouseOff; break;
            case 1004: s.focusEvents = on; break;
            case 1006: s.mouseSgr = on; break;
            case 2004: s.bracketedPaste = on; break;
            case 2026: s.syncOutput = on; break;   // synchronized output: draw once the program says the frame is whole
            default: break;
            }
        } else if (m_private == 0) {
            if (m == 4) s.insertMode = on;
            else if (m == 20) s.newlineMode = on;
        }
    }
}

// DECRQM: is a mode on (1), off (2), or not one this terminal has (0)? Programs ask before they use one.
void Parser::modeAsked(int m, bool priv) {
    const Screen &s = *m_screen;
    int v = 0;
    const auto is = [&](bool on) { v = on ? 1 : 2; };
    if (priv) switch (m) {
        case 1: is(s.appCursorKeys); break;
        case 5: is(s.reverseVideo); break;
        case 6: is(s.originMode()); break;
        case 7: is(s.autoWrap); break;
        case 25: is(s.cursorVisible); break;
        case 47: case 1047: case 1049: is(s.altScreen()); break;
        case 1000: case 1002: case 1003: is(int(s.mouse) == m); break;
        case 1004: is(s.focusEvents); break;
        case 1006: is(s.mouseSgr); break;
        case 2004: is(s.bracketedPaste); break;
        case 2026: is(s.syncOutput); break;
        default: break;
    } else if (m == 4) is(s.insertMode);
    else if (m == 20) is(s.newlineMode);
    say(QByteArray("\033[") + (priv ? "?" : "") + QByteArray::number(m) + ';' + QByteArray::number(v) + "$y");
}

// DCS: two questions are answered "no" rather than with silence, so a program asking does not wait for its time-out.
void Parser::dcsDispatch() {
    if (m_osc.startsWith("$q")) say("\033P0$r\033\\");        // DECRQSS: a setting read back
    else if (m_osc.startsWith("+q")) say("\033P0+r\033\\");   // XTGETTCAP: a terminfo entry
}

void Parser::csiDispatch(unsigned char f) {
    Screen &s = *m_screen;
    const QByteArray inter = m_inter;
    if (m_private == '?' && (f == 'h' || f == 'l')) { setMode(f == 'h'); return; }
    if (m_private == '>' && f == 'c') { say("\033[>1;10;0c"); return; }
    if (m_private == '>' && f == 'q') { say("\033P>|takumi 1\033\\"); return; }   // XTVERSION: which terminal this is
    if (m_private == '=' && f == 'c') { say("\033P!|00000000\033\\"); return; }   // DA3: no unit number is given away
    if (f == 'u' && m_private) {
        // kitty's keyboard protocol: asked, pushed, popped, set (Screen::KeysDisambiguate).
        if (m_private == '?') say("\033[?" + QByteArray::number(s.keyFlags()) + 'u');
        else if (m_private == '>') s.pushKeys(param(0, 0));
        else if (m_private == '<') s.popKeys(param(0, 1));
        else if (m_private == '=') s.setKeys(param(0, 0), param(1, 1));
        return;
    }
    if (inter == "$" && f == 'p') { modeAsked(param(0, 0), m_private == '?'); return; }
    if (m_private == '>' || m_private == '=' || m_private == '<') return;
    if (inter == " " && f == 'q') { s.cursorShape = param(0, 0); return; }
    if (inter == "!" && f == 'p') { s.softReset(); return; }
    if (!inter.isEmpty()) return;
    if (m_private == '?') {
        if (f == 'J') s.eraseInDisplay(param(0, 0));
        else if (f == 'K') s.eraseInLine(param(0, 0));
        else if (f == 'n' && param(0, 0) == 6)
            say("\033[?" + QByteArray::number(s.cursorRow() + 1) + ';' + QByteArray::number(s.cursorCol() + 1) + 'R');
        return;
    }
    switch (f) {
    case '@': s.insertChars(param(0, 1)); break;
    case 'A': s.moveBy(-param(0, 1), 0); break;
    case 'B': case 'e': s.moveBy(param(0, 1), 0); break;
    case 'C': case 'a': s.moveBy(0, param(0, 1)); break;
    case 'D': s.moveBy(0, -param(0, 1)); break;
    case 'E': s.moveBy(param(0, 1), 0); s.carriageReturn(); break;
    case 'F': s.moveBy(-param(0, 1), 0); s.carriageReturn(); break;
    case 'G': case '`': s.setColumn(param(0, 1) - 1); break;
    case 'H': case 'f': s.moveTo(param(0, 1) - 1, param(1, 1) - 1); break;
    case 'I': s.tab(param(0, 1)); break;
    case 'J': s.eraseInDisplay(param(0, 0)); break;
    case 'K': s.eraseInLine(param(0, 0)); break;
    case 'L': s.insertLines(param(0, 1)); break;
    case 'M': s.deleteLines(param(0, 1)); break;
    case 'P': s.deleteChars(param(0, 1)); break;
    case 'S': s.scrollUp(param(0, 1)); break;
    case 'T': s.scrollDown(param(0, 1)); break;
    case 'X': s.eraseChars(param(0, 1)); break;
    case 'Z': s.backTab(param(0, 1)); break;
    case 'b': s.repeatLast(param(0, 1)); break;
    case 'c': if (param(0, 0) == 0) say("\033[?62;22c"); break;
    case 'd': s.setRow(param(0, 1) - 1); break;
    case 'g': s.clearTabStop(param(0, 0)); break;
    case 'h': setMode(true); break;
    case 'l': setMode(false); break;
    case 'm': sgr(); break;
    case 'n':
        if (param(0, 0) == 5) say("\033[0n");
        else if (param(0, 0) == 6) {
            int row = s.cursorRow() + 1, col = s.cursorCol() + 1;
            say(QByteArray("\033[") + QByteArray::number(row) + ';' + QByteArray::number(col) + 'R');
        }
        break;
    case 'r': s.setMargins(param(0, 1) - 1, param(1, s.rows()) - 1); break;
    case 's': s.saveCursor(); break;
    case 'u': s.restoreCursor(); break;
    case 't':
        // Only the size is answered, in characters; nothing moves or resizes the window from inside it.
        if (param(0, 0) == 18) say(QByteArray("\033[8;") + QByteArray::number(s.rows()) + ';' + QByteArray::number(s.cols()) + 't');
        break;
    default: break;
    }
}

void Parser::sgr() {
    Cell &p = m_screen->pen();
    if (m_params.isEmpty()) { m_screen->resetPen(); return; }
    for (int i = 0; i < m_params.size(); i++) {
        int v = m_params[i] < 0 ? 0 : m_params[i];
        // 38 and 48 (and 58, the underline's colour, read and left alone): ;5;n or ;2;r;g;b, or with colons.
        if (v == 38 || v == 48 || v == 58) {
            Color c;
            int mode = i + 1 < m_params.size() ? m_params[i + 1] : -1;
            if (mode == 5 && i + 2 < m_params.size()) { c = Color::indexed(std::max(0, m_params[i + 2])); i += 2; }
            else if (mode == 2) {
                // The colon form may carry a colour space id first: 38:2::r:g:b.
                int start = i + 2;
                bool colon = i + 1 < m_sub.size() && m_sub[i + 1];
                if (colon && i + 5 < m_params.size() && m_sub.value(i + 5)) start = i + 3;
                if (start + 2 < m_params.size()) {
                    c = Color::rgb(std::max(0, m_params[start]), std::max(0, m_params[start + 1]), std::max(0, m_params[start + 2]));
                    i = start + 2;
                } else i = m_params.size();
            } else { i++; continue; }
            if (v == 38) p.fg = c; else if (v == 48) p.bg = c;
            continue;
        }
        if (m_sub.value(i) && v != 4) continue;
        switch (v) {
        case 0: m_screen->resetPen(); break;
        case 1: p.attr |= Bold; break;
        case 2: p.attr |= Dim; break;
        case 3: p.attr |= Italic; break;
        case 4: {
            // 4:3 is a curly underline, 4:0 none.
            int style = i + 1 < m_params.size() && m_sub.value(i + 1) ? m_params[++i] : 1;
            p.attr &= ~(Underline | DoubleUnderline | CurlyUnderline);
            if (style == 2) p.attr |= DoubleUnderline; else if (style == 3) p.attr |= CurlyUnderline; else if (style != 0) p.attr |= Underline;
            break;
        }
        case 5: case 6: p.attr |= Blink; break;
        case 7: p.attr |= Inverse; break;
        case 8: p.attr |= Hidden; break;
        case 9: p.attr |= Strike; break;
        case 21: p.attr |= DoubleUnderline; break;
        case 22: p.attr &= ~(Bold | Dim); break;
        case 23: p.attr &= ~Italic; break;
        case 24: p.attr &= ~(Underline | DoubleUnderline | CurlyUnderline); break;
        case 25: p.attr &= ~Blink; break;
        case 27: p.attr &= ~Inverse; break;
        case 28: p.attr &= ~Hidden; break;
        case 29: p.attr &= ~Strike; break;
        case 39: p.fg = Color(); break;
        case 49: p.bg = Color(); break;
        case 53: p.attr |= Overline; break;
        case 55: p.attr &= ~Overline; break;
        case 59: break;
        default:
            if (v >= 30 && v <= 37) p.fg = Color::indexed(v - 30);
            else if (v >= 40 && v <= 47) p.bg = Color::indexed(v - 40);
            else if (v >= 90 && v <= 97) p.fg = Color::indexed(v - 90 + 8);
            else if (v >= 100 && v <= 107) p.bg = Color::indexed(v - 100 + 8);
            break;
        }
    }
}

void Parser::oscDispatch() {
    const QByteArray s = m_osc;
    int semi = s.indexOf(';');
    const QByteArray num = semi < 0 ? s : s.left(semi);
    const QByteArray rest = semi < 0 ? QByteArray() : s.mid(semi + 1);
    bool ok = false;
    int n = num.toInt(&ok);
    if (!ok) return;
    Screen &sc = *m_screen;
    auto end = [](const QByteArray &) { return QByteArray("\033\\"); };
    // A title is one line of plain words, whatever was sent.
    const auto said = [&rest]() {
        QString t = QString::fromUtf8(rest.left(2048)).left(512);
        for (QChar &c : t) if (c.category() == QChar::Other_Control || c == QChar::LineSeparator || c == QChar::ParagraphSeparator) c = QLatin1Char(' ');
        return t.simplified();
    };
    switch (n) {
    case 0: sc.title = sc.iconTitle = said(); break;
    case 1: sc.iconTitle = said(); break;
    case 2: sc.title = said(); break;
    case 7: {
        // file://host/path: where the shell is. Only a path on this computer is kept: a shell over ssh says its own.
        QUrl u(QString::fromUtf8(rest));
        const QString host = u.host();
        if (!host.isEmpty() && host != QLatin1String("localhost") && !QSysInfo::machineHostName().startsWith(host.section(QLatin1Char('.'), 0, 0), Qt::CaseInsensitive)) break;
        if (u.scheme() == QLatin1String("file") && u.path().startsWith(QLatin1Char('/'))) sc.cwd = u.path();
        break;
    }
    case 8: {
        // params;URI: a link over what prints next; an empty URI ends it.
        int j = rest.indexOf(';');
        QString uri = j < 0 ? QString() : QString::fromUtf8(rest.mid(j + 1));
        if (uri.isEmpty()) { sc.pen().link = 0; break; }
        int idx = int(sc.links.indexOf(uri));
        // Cells hold a link by its number, so the table only grows: past 60,000 links a new one is plain text.
        if (idx < 0 && sc.links.size() < 60000) { sc.links.append(uri); idx = int(sc.links.size()) - 1; }
        sc.pen().link = idx < 0 ? 0 : quint16(idx + 1);
        break;
    }
    case 9: if (notify && !rest.startsWith("4;")) notify(QString::fromUtf8(rest)); break;
    case 777: if (notify && rest.startsWith("notify;")) notify(QString::fromUtf8(rest.mid(7)).replace(QLatin1Char(';'), QStringLiteral(": "))); break;
    case 10: case 11: case 12:
        if (rest == "?" && colourOf) {
            QString hex = colourOf(n == 11 ? -2 : -1);   // #rrggbb, said back as rgb:rrrr/gggg/bbbb
            if (hex.size() != 7) break;
            QByteArray r = hex.mid(1, 2).toLatin1(), g = hex.mid(3, 2).toLatin1(), b = hex.mid(5, 2).toLatin1();
            say("\033]" + num + ";rgb:" + r + r + '/' + g + g + '/' + b + b + end(num));
        }
        break;
    case 4: {
        if (!colourOf) break;
        QList<QByteArray> parts = rest.split(';');
        for (int i = 0; i + 1 < parts.size(); i += 2) {
            if (parts[i + 1] != "?") continue;
            // Only a number 0–255 is answered, said back as a number: nothing the program sent is echoed.
            bool isIdx = false;
            const int idx = parts[i].toInt(&isIdx);
            if (!isIdx || idx < 0 || idx > 255) continue;
            QString hex = colourOf(idx);
            if (hex.size() != 7) continue;
            QByteArray r = hex.mid(1, 2).toLatin1(), g = hex.mid(3, 2).toLatin1(), b = hex.mid(5, 2).toLatin1();
            say("\033]4;" + QByteArray::number(idx) + ";rgb:" + r + r + '/' + g + g + '/' + b + b + "\033\\");
        }
        break;
    }
    case 52: {
        // Writing the clipboard is allowed (a program over ssh copies this way); reading it never is.
        int j = rest.indexOf(';');
        QByteArray data = j < 0 ? QByteArray() : rest.mid(j + 1);
        if (data != "?" && clipboardWrite) clipboardWrite(QString::fromUtf8(QByteArray::fromBase64(data)));
        break;
    }
    case 133: {
        char k = rest.isEmpty() ? 0 : rest[0];
        if (k == 'A') sc.markPrompt();
        else if (k == 'B') sc.markInput();
        else if (k == 'C') sc.markOutput();
        else if (k == 'D') {
            QList<QByteArray> parts = rest.split(';');
            bool okExit = false;
            int code = parts.size() > 1 ? parts[1].toInt(&okExit) : -1;
            sc.markEnd(okExit ? code : -1);
        }
        break;
    }
    default: break;
    }
}

}  // namespace takumi
