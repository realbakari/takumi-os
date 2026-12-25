// One shell in a pseudo-terminal, and its screen: what QML holds as a TerminalSession. It starts the shell, reads
// what it writes into the parser, writes keys and pastes to it, keeps its size, and says what the shell said about
// itself (title, folder, the commands it marked) as properties a window can draw.
#pragma once

#include "parser.h"
#include "screen.h"

#include <QObject>
#include <QSocketNotifier>
#include <QTimer>
#include <QVariantList>
#include <functional>
#include <memory>

namespace takumi {

class Session : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString program READ program WRITE setProgram NOTIFY programChanged)
    Q_PROPERTY(QStringList arguments READ arguments WRITE setArguments NOTIFY programChanged)
    Q_PROPERTY(QString startIn READ startIn WRITE setStartIn NOTIFY programChanged)
    Q_PROPERTY(QString title READ title NOTIFY titleChanged)
    Q_PROPERTY(QString cwd READ cwd NOTIFY cwdChanged)
    Q_PROPERTY(bool alive READ alive NOTIFY aliveChanged)
    Q_PROPERTY(int exitCode READ exitCode NOTIFY aliveChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY blocksChanged)             // a marked command is running
    Q_PROPERTY(QString running READ running NOTIFY blocksChanged)    // that command, as typed
    Q_PROPERTY(QVariantList blocks READ blockList NOTIFY blocksChanged)
    Q_PROPERTY(bool marked READ marked NOTIFY blocksChanged)         // the shell marks its commands (OSC 133)
    Q_PROPERTY(bool fullScreen READ fullScreen NOTIFY contentChanged) // a program has the alternate screen
    Q_PROPERTY(int cols READ cols NOTIFY sizeChanged)
    Q_PROPERTY(int rows READ rows NOTIFY sizeChanged)
    Q_PROPERTY(int historyLines READ historyLines NOTIFY contentChanged)
    Q_PROPERTY(double firstLine READ firstLine NOTIFY contentChanged)   // the oldest kept line's number (blocks count from it)
    Q_PROPERTY(qint64 pid READ pid NOTIFY aliveChanged)
    Q_PROPERTY(double lastOutput READ lastOutput NOTIFY contentChanged)   // when the program last wrote (ms since 1970)
    Q_PROPERTY(int bells READ bellCount NOTIFY bell)
    // A sandbox's session: what its programs say never leaves the pane (no clipboard, no notices).
    Q_PROPERTY(bool confined READ confined WRITE setConfined NOTIFY programChanged)
    Q_PROPERTY(bool bracketedPaste READ bracketedPaste NOTIFY contentChanged)   // the program takes a paste as one (mode 2004)
    Q_PROPERTY(QString branch READ branch NOTIFY branchChanged)           // the git branch of the folder, if it is in a repository                      // bells and notices so far: something asked for you

public:
    explicit Session(QObject *parent = nullptr);
    ~Session() override;

    QString program() const { return m_program; }
    void setProgram(const QString &p) { if (p != m_program) { m_program = p; emit programChanged(); } }
    QStringList arguments() const { return m_args; }
    void setArguments(const QStringList &a) { if (a != m_args) { m_args = a; emit programChanged(); } }
    QString startIn() const { return m_startIn; }
    void setStartIn(const QString &d) { if (d != m_startIn) { m_startIn = d; emit programChanged(); } }
    QString title() const { return m_screen.title; }
    QString cwd() const { return m_screen.cwd; }
    bool alive() const { return m_pid > 0; }
    int exitCode() const { return m_exit; }
    bool busy() const { return !m_screen.blocks.isEmpty() && m_screen.blocks.last().running(); }
    QString running() const { return busy() ? m_screen.blocks.last().command : QString(); }
    QVariantList blockList() const;
    bool marked() const { return !m_screen.blocks.isEmpty(); }
    bool fullScreen() const { return m_screen.altScreen(); }
    int cols() const { return m_screen.cols(); }
    int rows() const { return m_screen.rows(); }
    int historyLines() const { return m_screen.scrollbackCount(); }
    double firstLine() const { return double(m_screen.firstKept()); }
    qint64 pid() const { return m_pid; }
    double lastOutput() const { return m_lastOutput; }
    int bellCount() const { return m_bellCount; }
    QString branch() const { return m_branch; }
    bool confined() const { return m_confined; }
    void setConfined(bool c) { if (c != m_confined) { m_confined = c; emit programChanged(); } }
    bool bracketedPaste() const { return m_screen.bracketedPaste; }
    // How a view answers a program asking for a colour (OSC 4, 10, 11): -1 ink, -2 ground, 0–255; #rrggbb.
    void setColourLookup(std::function<QString(int)> f) { m_parser.colourOf = std::move(f); }

    Screen &screen() { return m_screen; }
    const Screen &screen() const { return m_screen; }

    Q_INVOKABLE bool start();
    Q_INVOKABLE void write(const QByteArray &bytes);
    Q_INVOKABLE void type(const QString &text) { write(text.toUtf8()); }
    Q_INVOKABLE void paste(const QString &text);
    Q_INVOKABLE bool key(int key, int modifiers, const QString &text);
    Q_INVOKABLE void resize(int cols, int rows);
    Q_INVOKABLE void hangUp();                         // SIGHUP to the shell, as closing a terminal does
    Q_INVOKABLE void interrupt() { write(QByteArray(1, '\x03')); }
    Q_INVOKABLE QString blockOutput(int index) const;  // what a command printed, as text
    Q_INVOKABLE QString blockCommand(int index) const;
    Q_INVOKABLE QString typed() const { return m_screen.typed(); }   // what stands at the prompt, not yet run
    Q_INVOKABLE bool hasChildren() const;              // something runs under the shell (closing would stop it)
    // A scratch tab's folder: made empty under ~/.cache/takumi/terminal, removed with the tab. Folders left by a
    // terminal that is no longer running are removed as a new one is made.
    Q_INVOKABLE QString makeScratch();
    Q_INVOKABLE bool removeScratch(const QString &path);
    void focusChanged(bool in) { if (m_screen.focusEvents) write(in ? "\033[I" : "\033[O"); }

signals:
    void programChanged();
    void branchChanged();
    void titleChanged();
    void cwdChanged();
    void aliveChanged();
    void blocksChanged();
    void sizeChanged();
    void contentChanged();     // the screen changed: a view draws again (at most once a frame)
    void bell();
    void notified(const QString &text);
    void clipboardSet(const QString &text);
    void finished(int code);

private:
    void readable();
    void flushWrites();
    void ptyGone();
    void childGone();
    bool reapNow(bool wait);
    void finish();
    void readBranch();

    Screen m_screen;
    Parser m_parser;
    QString m_program, m_startIn;
    QStringList m_args;
    int m_fd = -1;
    qint64 m_pid = 0;
    int m_exit = -1;
    std::unique_ptr<QSocketNotifier> m_readN, m_writeN, m_childN;
    int m_pidfd = -1;          // the shell, watched for its end (pidfd_open): a job left holding the terminal no longer hides it
    bool m_isProgram = false;  // started with a command instead of a shell: it is itself what closing would stop
    bool m_reaped = false, m_finished = false, m_confined = false;
    QByteArray m_pending;
    QTimer m_frame;            // coalesces what the program writes into one change a frame
    QString m_lastTitle, m_lastCwd;
    quint64 m_lastBells = 0;
    double m_lastOutput = 0;
    int m_bellCount = 0;
    QString m_branch;
    qint64 m_syncSince = 0;    // a synchronized frame began (ms); drawn anyway after a limit
};

}  // namespace takumi
