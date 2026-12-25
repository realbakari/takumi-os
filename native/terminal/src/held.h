// Super or Alt held as the shell is given the keyboard, and let go, for the window switcher (docs/the-strip.md,
// "Switching windows"). Wayland names the keys already down in wl_keyboard.enter (https://wayland.app/protocols/wayland),
// which Qt reads past, and Qt drops a key let go before it has made its window the active one. Without this a quick tap
// of Super+Tab would leave the switcher open, waiting.
#pragma once

#include <QObject>
#include <QVector>

struct wl_array;
struct wl_keyboard;
struct wl_surface;

namespace takumi {

class HeldKeys : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool listening READ listening NOTIFY listeningChanged)
public:
    explicit HeldKeys(QObject *parent = nullptr);
    ~HeldKeys() override;
    bool listening() const { return m_keyboard != nullptr; }
    Q_INVOKABLE bool listen();                            // true once there is a keyboard to listen to; asked again, it goes on
    static bool modifier(const QVector<quint32> &keys);   // Super or Alt, either side, by the kernel's key codes

signals:
    void listeningChanged();
    void entered(bool held);                              // the keyboard came to us, with Super or Alt down or not
    void released();                                      // the last of them was let go

private:
    static void enter(void *me, wl_keyboard *, quint32 serial, wl_surface *, wl_array *keys);
    static void key(void *me, wl_keyboard *, quint32 serial, quint32 time, quint32 code, quint32 state);
    wl_keyboard *m_keyboard = nullptr;
    QVector<quint32> m_down;
};

}   // namespace takumi
