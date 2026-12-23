#include "session.h"
#include "keys.h"

#include <QClipboard>
#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QFileInfo>
#include <QDateTime>
#include <QStandardPaths>

#include <cerrno>
#include <csignal>
#include <cstdlib>
#include <fcntl.h>
#include <pty.h>
#include <thread>
#include <pwd.h>
#include <sys/ioctl.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <termios.h>
#include <unistd.h>

namespace takumi {

Session::Session(QObject *parent) : QObject(parent), m_screen(80, 24, 10000), m_parser(&m_screen) {
    m_parser.reply = [this](const QByteArray &b) { write(b); };
    // A program may set the clipboard (OSC 52, over ssh too); it can never read it.
    m_parser.clipboardWrite = [this](const QString &t) {
        if (m_confined) return;
        if (QGuiApplication::clipboard()) QGuiApplication::clipboard()->setText(t);
        emit clipboardSet(t);
    };
    m_parser.notify = [this](const QString &t) { m_bellCount++; emit bell(); if (!m_confined) emit notified(t); };
    // A command that ends may have changed the branch (git switch): it is read again then.
    m_screen.onBlocksChanged = [this]() {
        if (!m_screen.blocks.isEmpty() && m_screen.blocks.last().finished.isValid()) readBranch();
        emit blocksChanged();
    };
    m_frame.setSingleShot(true);
    m_frame.setInterval(8);
    connect(&m_frame, &QTimer::timeout, this, [this]() {
        // A program drawing a frame in pieces (DEC mode 2026) is drawn when it says the frame is whole, or after
        // 150 ms whatever it says, so a program that forgets to end one never freezes the window.
        const qint64 now = QDateTime::currentMSecsSinceEpoch();
        if (m_screen.syncOutput) {
            if (!m_syncSince) m_syncSince = now;
            if (now - m_syncSince < 150) { m_frame.start(); return; }
        }
        m_syncSince = 0;
        if (m_screen.title != m_lastTitle) { m_lastTitle = m_screen.title; emit titleChanged(); }
        if (m_screen.cwd != m_lastCwd) { m_lastCwd = m_screen.cwd; emit cwdChanged(); readBranch(); }
        if (m_screen.bells() != m_lastBells) { m_lastBells = m_screen.bells(); m_bellCount++; emit bell(); }
        emit contentChanged();
    });
}

Session::~Session() {
    hangUp();
    m_childN.reset();
    if (m_fd >= 0) { ::close(m_fd); m_fd = -1; }
    // A shell ends on its hang-up within moments, and an editor writes down what was not saved first. Each is given
    // five seconds, apart from the windows, which never wait for it; one still there then is ended. Reaped either way.
    if (m_pid > 0 && !m_reaped && !reapNow(false)) {
        std::thread([pid = pid_t(m_pid)]() {
            for (int i = 0; i < 100; i++) { ::usleep(50000); if (::waitpid(pid, nullptr, WNOHANG) != 0) return; }
            ::kill(pid, SIGKILL);
            ::waitpid(pid, nullptr, 0);
        }).detach();
    }
    if (m_pidfd >= 0) ::close(m_pidfd);
}

bool Session::start() {
    if (m_pid > 0) return true;
    QString prog = m_program;
    m_isProgram = !prog.isEmpty();
    if (prog.isEmpty()) {
        prog = QString::fromLocal8Bit(qgetenv("SHELL"));
        if (prog.isEmpty()) { struct passwd *pw = getpwuid(getuid()); if (pw && pw->pw_shell) prog = QString::fromLocal8Bit(pw->pw_shell); }
        if (prog.isEmpty()) prog = QStringLiteral("/bin/bash");
    }
    QString dir = m_startIn.isEmpty() ? QDir::homePath() : m_startIn;
    if (dir.startsWith(QLatin1String("~"))) dir = QDir::homePath() + dir.mid(1);
    if (!QFileInfo(dir).isDir()) dir = QDir::homePath();

    struct winsize ws{};
    ws.ws_col = ushort(m_screen.cols());
    ws.ws_row = ushort(m_screen.rows());
    // Everything the child needs is made before fork: after it, only async-signal-safe calls.
    QByteArray progB = prog.toLocal8Bit(), dirB = dir.toLocal8Bit();
    QList<QByteArray> argB;
    argB << progB;
    for (const QString &a : m_args) argB << a.toLocal8Bit();
    std::vector<char *> argv;
    for (QByteArray &a : argB) argv.push_back(a.data());
    argv.push_back(nullptr);
    // The environment: the window's own, less what describes another terminal, plus this one's.
    QList<QByteArray> envB;
    for (char **e = environ; e && *e; e++) {
        QByteArray kv(*e);
        const QByteArray k = kv.left(kv.indexOf('='));
        if (k == "TERM" || k == "COLORTERM" || k == "TERM_PROGRAM" || k == "TERM_PROGRAM_VERSION" || k == "COLUMNS"
            || k == "LINES" || k == "TAKUMI_TERMINAL" || k == "VTE_VERSION") continue;
        envB << kv;
    }
    envB << "TERM=xterm-256color" << "COLORTERM=truecolor" << "TERM_PROGRAM=takumi" << "TAKUMI_TERMINAL=1";
    std::vector<char *> envp;
    for (QByteArray &e : envB) envp.push_back(e.data());
    envp.push_back(nullptr);
    const QByteArray homeB = QDir::homePath().toLocal8Bit();

    int fd = -1;
    pid_t pid = forkpty(&fd, nullptr, nullptr, &ws);
    if (pid < 0) return false;
    if (pid == 0) {
        // The child: a fresh session with the terminal as its own, then the shell. Only async-signal-safe calls.
        if (::chdir(dirB.constData()) != 0 && ::chdir(homeB.constData()) != 0) {}
        struct sigaction sa{};
        sa.sa_handler = SIG_DFL;
        for (int s : {SIGINT, SIGQUIT, SIGTERM, SIGHUP, SIGCHLD, SIGPIPE, SIGTSTP, SIGTTIN, SIGTTOU}) ::sigaction(s, &sa, nullptr);
        sigset_t none; sigemptyset(&none); ::sigprocmask(SIG_SETMASK, &none, nullptr);
        ::execvpe(argv[0], argv.data(), envp.data());
        ::_exit(127);
    }
    m_fd = fd;
    m_pid = pid;
    ::fcntl(m_fd, F_SETFL, ::fcntl(m_fd, F_GETFL) | O_NONBLOCK);
    ::fcntl(m_fd, F_SETFD, FD_CLOEXEC);
    m_readN = std::make_unique<QSocketNotifier>(m_fd, QSocketNotifier::Read);
    connect(m_readN.get(), &QSocketNotifier::activated, this, &Session::readable);
    m_writeN = std::make_unique<QSocketNotifier>(m_fd, QSocketNotifier::Write);
    m_writeN->setEnabled(false);
    connect(m_writeN.get(), &QSocketNotifier::activated, this, &Session::flushWrites);
    m_reaped = m_finished = false;
#ifdef SYS_pidfd_open
    m_pidfd = int(::syscall(SYS_pidfd_open, pid, 0));
    if (m_pidfd >= 0) {
        ::fcntl(m_pidfd, F_SETFD, FD_CLOEXEC);
        m_childN = std::make_unique<QSocketNotifier>(m_pidfd, QSocketNotifier::Read);
        connect(m_childN.get(), &QSocketNotifier::activated, this, &Session::childGone);
    }
#endif
    emit aliveChanged();
    return true;
}

void Session::readable() {
    char buf[65536];
    // A burst is read in one go, up to a limit, so a flood of output never starves the window.
    for (int round = 0; round < 16; round++) {
        ssize_t n = ::read(m_fd, buf, sizeof buf);
        if (n > 0) { m_parser.feed(buf, n); m_lastOutput = double(QDateTime::currentMSecsSinceEpoch()); continue; }
        if (n < 0 && (errno == EAGAIN || errno == EINTR)) break;
        // 0 or EIO: everything holding the terminal is gone.
        ptyGone();
        break;
    }
    if (!m_frame.isActive()) m_frame.start();
}

// reapNow: the shell's end collected, if it has ended (or waited for, with wait); its exit code kept.
bool Session::reapNow(bool wait) {
    if (m_reaped) return true;
    if (m_pid <= 0) return false;
    int status = 0;
    pid_t r = ::waitpid(pid_t(m_pid), &status, wait ? 0 : WNOHANG);
    if (r != pid_t(m_pid)) return false;
    m_exit = WIFEXITED(status) ? WEXITSTATUS(status) : 128 + WTERMSIG(status);
    m_reaped = true;
    return true;
}

// The terminal closed by everything that held it. The shell has usually ended too; one still running with its
// terminal closed is finished by childGone when it ends, never waited for here (that would freeze the window).
void Session::ptyGone() {
    if (m_readN) m_readN->setEnabled(false);
    if (m_writeN) m_writeN->setEnabled(false);
    if (m_fd >= 0) { ::close(m_fd); m_fd = -1; }
    if (reapNow(false) || !m_childN) { reapNow(true); finish(); }
}

// The shell ended. A job it left behind may still hold the terminal: what is waiting is read, then the terminal is
// closed (the job hears its hang-up) and the tab knows the shell is gone.
void Session::childGone() {
    if (m_childN) m_childN->setEnabled(false);
    if (!reapNow(false)) { if (m_childN) m_childN->setEnabled(true); return; }
    if (m_fd >= 0) {
        char buf[65536];
        for (int round = 0; round < 16; round++) {
            ssize_t n = ::read(m_fd, buf, sizeof buf);
            if (n > 0) { m_parser.feed(buf, n); continue; }
            break;
        }
    }
    ptyGone();
}

void Session::finish() {
    if (m_finished) return;
    m_finished = true;
    m_childN.reset();
    if (m_pidfd >= 0) { ::close(m_pidfd); m_pidfd = -1; }
    m_pid = 0;
    if (!m_screen.blocks.isEmpty() && m_screen.blocks.last().running()) m_screen.markEnd(-1);
    emit aliveChanged();
    emit contentChanged();
    emit finished(m_exit);
}

void Session::write(const QByteArray &bytes) {
    if (m_fd < 0 || bytes.isEmpty()) return;
    m_pending += bytes;
    flushWrites();
}

void Session::flushWrites() {
    while (!m_pending.isEmpty() && m_fd >= 0) {
        ssize_t n = ::write(m_fd, m_pending.constData(), size_t(m_pending.size()));
        if (n > 0) { m_pending.remove(0, n); continue; }
        if (n < 0 && errno == EINTR) continue;
        break;   // EAGAIN: the rest goes when the terminal can take it
    }
    if (m_writeN) m_writeN->setEnabled(!m_pending.isEmpty());
}

void Session::paste(const QString &text) {
    QByteArray b = text.toUtf8();
    // A paste never runs by itself: line ends become CR, and with bracketed paste the program knows it is a
    // paste; the end marker inside it is taken out so the paste cannot end itself early.
    b.replace("\r\n", "\r").replace('\n', '\r');
    if (m_screen.bracketedPaste) {
        // No escape at all inside it: taking out only the end marker once would let "\e[20\e[201~1~" put it
        // back together.
        b.replace('\033', QByteArray());
        b = "\033[200~" + b + "\033[201~";
    }
    write(b);
}

bool Session::key(int key, int modifiers, const QString &text) {
    QByteArray b = encodeKey(key, Qt::KeyboardModifiers(modifiers), text, m_screen.appCursorKeys, m_screen.appKeypad, m_screen.keyFlags() & Screen::KeysDisambiguate);
    if (b.isEmpty()) return false;
    write(b);
    return true;
}

void Session::resize(int cols, int rows) {
    if (cols < 2 || rows < 1) return;
    if (cols == m_screen.cols() && rows == m_screen.rows()) return;
    m_screen.resize(cols, rows);
    if (m_fd >= 0) {
        struct winsize ws{};
        ws.ws_col = ushort(cols); ws.ws_row = ushort(rows);
        ::ioctl(m_fd, TIOCSWINSZ, &ws);
    }
    emit sizeChanged();
    // Said a moment later: this is called from the window's layout, and what it holds is laid out from these.
    QMetaObject::invokeMethod(this, [this]() { emit contentChanged(); if (!m_screen.blocks.isEmpty()) emit blocksChanged(); }, Qt::QueuedConnection);
}

void Session::hangUp() {
    if (m_pid > 0 && !m_reaped) ::kill(pid_t(m_pid), SIGHUP);
}

bool Session::hasChildren() const {
    if (m_fd < 0 || m_pid <= 0) return false;
    if (m_isProgram) {
        // A script that has done its work and waits for a key ("press Enter to close") has nothing left to stop.
        QFile comm(QStringLiteral("/proc/%1/comm").arg(m_pid)), kids(QStringLiteral("/proc/%1/task/%1/children").arg(m_pid));
        if (!comm.open(QIODevice::ReadOnly) || !kids.open(QIODevice::ReadOnly)) return true;
        const QByteArray name = comm.readAll().trimmed();
        return !(name == "bash" || name == "sh" || name == "zsh" || name == "fish" || name == "dash") || !kids.readAll().trimmed().isEmpty();
    }
    // The terminal's foreground process group is the shell's own when nothing else runs in it.
    pid_t fg = ::tcgetpgrp(m_fd);
    return fg > 0 && fg != pid_t(m_pid);
}

// The branch from the repository's HEAD, found by walking up from the folder; a worktree's .git file points at
// its own. A detached HEAD is its first seven hex digits. Read from the files: no git process is run.
void Session::readBranch() {
    QString found;
    QDir d(m_screen.cwd);
    for (int i = 0; i < 64 && !m_screen.cwd.isEmpty(); i++) {
        QFileInfo git(d.filePath(QStringLiteral(".git")));
        QString head;
        if (git.isDir()) head = d.filePath(QStringLiteral(".git/HEAD"));
        else if (git.isFile()) {
            QFile f(git.filePath());
            if (f.open(QIODevice::ReadOnly)) {
                QString line = QString::fromUtf8(f.readLine()).trimmed();
                if (line.startsWith(QLatin1String("gitdir: "))) head = QDir(d.absolutePath()).absoluteFilePath(line.mid(8)) + QStringLiteral("/HEAD");
            }
        }
        if (!head.isEmpty()) {
            QFile f(head);
            if (f.open(QIODevice::ReadOnly)) {
                QString ref = QString::fromUtf8(f.readLine()).trimmed();
                found = ref.startsWith(QLatin1String("ref: refs/heads/")) ? ref.mid(16) : ref.left(7);
            }
            break;
        }
        if (!d.cdUp()) break;
    }
    if (found != m_branch) { m_branch = found; emit branchChanged(); }
}

static QString scratchRoot() {
    QString cache = QString::fromLocal8Bit(qgetenv("XDG_CACHE_HOME"));
    if (cache.isEmpty() || !cache.startsWith('/')) cache = QDir::homePath() + QStringLiteral("/.cache");
    return cache + QStringLiteral("/takumi/terminal");
}

QString Session::makeScratch() {
    const QString root = scratchRoot();
    QDir().mkpath(root);
    // scratch-<pid>-<n>: a folder whose terminal is gone is left over from a crash, and goes now.
    for (const QFileInfo &fi : QDir(root).entryInfoList({QStringLiteral("scratch-*")}, QDir::Dirs | QDir::NoDotAndDotDot)) {
        const QStringList parts = fi.fileName().split('-');
        bool ok = false;
        const int pid = parts.size() >= 3 ? parts[1].toInt(&ok) : 0;
        if (ok && pid > 0 && pid != int(::getpid()) && ::kill(pid_t(pid), 0) != 0 && errno == ESRCH) QDir(fi.filePath()).removeRecursively();
    }
    static int made = 0;
    for (int tries = 0; tries < 100; tries++) {
        const QString path = root + QStringLiteral("/scratch-%1-%2").arg(::getpid()).arg(++made);
        if (QDir().mkdir(path)) return path;
    }
    return {};
}

bool Session::removeScratch(const QString &path) {
    // Only a folder this terminal made: under the root, named scratch-<this pid>-<n>, and not through a link.
    const QString root = scratchRoot();
    QFileInfo fi(path);
    const QString prefix = QStringLiteral("scratch-%1-").arg(::getpid());
    if (fi.isSymLink() || !fi.isDir() || fi.absolutePath() != root || !fi.fileName().startsWith(prefix)) return false;
    return QDir(fi.absoluteFilePath()).removeRecursively();
}

QVariantList Session::blockList() const {
    QVariantList out;
    const auto &bs = m_screen.blocks;
    for (int i = 0; i < bs.size(); i++) {
        const Block &b = bs[i];
        if (b.output < 0 && i != bs.size() - 1) continue;
        QVariantMap m;
        m[QStringLiteral("index")] = i;
        m[QStringLiteral("prompt")] = b.prompt;
        m[QStringLiteral("output")] = b.output;
        m[QStringLiteral("end")] = b.end;
        m[QStringLiteral("command")] = b.command;
        m[QStringLiteral("exit")] = b.exit;
        m[QStringLiteral("running")] = b.running();
        m[QStringLiteral("started")] = b.started.isValid() ? b.started.toMSecsSinceEpoch() : 0;
        m[QStringLiteral("ms")] = b.finished.isValid() && b.started.isValid() ? b.started.msecsTo(b.finished) : -1;
        out << m;
    }
    return out;
}

QString Session::blockCommand(int index) const {
    return index >= 0 && index < m_screen.blocks.size() ? m_screen.blocks[index].command : QString();
}

QString Session::blockOutput(int index) const {
    if (index < 0 || index >= m_screen.blocks.size()) return {};
    const Block &b = m_screen.blocks[index];
    if (b.output < 0) return {};
    qint64 endAbs = b.end >= 0 ? b.end : m_screen.absoluteOfRow(m_screen.cursorRow());
    int from = std::max(0, m_screen.indexOfAbsolute(b.output));
    int to = m_screen.indexOfAbsolute(endAbs);
    if (to < from) return {};
    return m_screen.text(from, 0, to, -1);
}

}  // namespace takumi
