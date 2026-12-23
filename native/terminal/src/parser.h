// What a program writes, read byte by byte into what it means for the screen: UTF-8 text, control characters,
// and escape sequences, as the state machine in https://vt100.net/emu/dec_ansi_parser reads them, with xterm's
// sequences (https://invisible-island.net/xterm/ctlseqs/ctlseqs.html) for what each one does. Answers a program
// asks for (where the cursor is, what terminal this is) go back through reply.
#pragma once

#include "screen.h"

#include <QByteArray>
#include <functional>

namespace takumi {

class Parser {
public:
    explicit Parser(Screen *screen) : m_screen(screen) {}
    void feed(const char *data, qsizetype n);
    void feed(const QByteArray &b) { feed(b.constData(), b.size()); }

    std::function<void(const QByteArray &)> reply;            // to write back to the program
    std::function<void(const QString &)> clipboardWrite;      // OSC 52, only when allowed
    std::function<void(const QString &)> notify;              // OSC 9 / OSC 777: a program asks to be noticed
    // The theme's colours, as programs ask for them (OSC 10, 11, 4): #rrggbb.
    std::function<QString(int)> colourOf;                     // -1 ink, -2 ground, 0–255 indexed

private:
    enum State { Ground, Escape, EscapeInter, CsiEntry, CsiParam, CsiInter, CsiIgnore, Osc, OscEsc, Dcs, DcsEsc, Ignore, IgnoreEsc };
    void execute(unsigned char c);
    void escDispatch(unsigned char final);
    void csiDispatch(unsigned char final);
    void oscDispatch();
    void dcsDispatch();
    void modeAsked(int mode, bool priv);
    void sgr();
    void setMode(bool on);
    int param(int i, int def) const;
    void clear();
    void say(const QByteArray &b) { if (reply) reply(b); }

    Screen *m_screen;
    State m_state = Ground;
    // UTF-8 being put together.
    char32_t m_cp = 0;
    int m_need = 0;
    // The sequence being read.
    QVector<int> m_params;
    QVector<bool> m_sub;           // the parameter followed a colon (38:2:…)
    QByteArray m_inter, m_osc;
    char m_private = 0;            // ? > = < before a CSI's parameters
    bool m_paramStarted = false;
};

}  // namespace takumi
