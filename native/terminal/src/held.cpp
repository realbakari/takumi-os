#include "held.h"

#include <QGuiApplication>
#include <QtGui/qguiapplication_platform.h>

#include <unistd.h>
#include <wayland-client.h>

namespace takumi {

HeldKeys::HeldKeys(QObject *parent) : QObject(parent) {}

HeldKeys::~HeldKeys() {
    if (!m_keyboard) return;
    if (wl_keyboard_get_version(m_keyboard) >= WL_KEYBOARD_RELEASE_SINCE_VERSION) wl_keyboard_release(m_keyboard);
    else wl_keyboard_destroy(m_keyboard);
}

bool HeldKeys::modifier(const QVector<quint32> &keys) {
    for (quint32 k : keys) if (k == 56 || k == 100 || k == 125 || k == 126) return true;   // linux/input-event-codes.h: Alt, Super
    return false;
}

// A keyboard of our own beside Qt's: every one a program asks for is told the same. Only once Qt has one, for asking a
// seat without a keyboard is an error that ends the program.
bool HeldKeys::listen() {
    if (m_keyboard) return true;
    auto *app = qGuiApp ? qGuiApp->nativeInterface<QNativeInterface::QWaylandApplication>() : nullptr;
    if (!app || !app->seat() || !app->keyboard()) return false;
    static const wl_keyboard_listener listener = {
        [](void *, wl_keyboard *, uint32_t, int32_t fd, uint32_t) { close(fd); },
        &HeldKeys::enter,
        [](void *, wl_keyboard *, uint32_t, wl_surface *) {},
        &HeldKeys::key,
        [](void *, wl_keyboard *, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t) {},
        [](void *, wl_keyboard *, int32_t, int32_t) {},
    };
    m_keyboard = wl_seat_get_keyboard(app->seat());
    if (!m_keyboard) return false;
    wl_keyboard_add_listener(m_keyboard, &listener, this);
    emit listeningChanged();
    return true;
}

void HeldKeys::enter(void *me, wl_keyboard *, quint32, wl_surface *, wl_array *keys) {
    QVector<quint32> down;
    const auto *k = static_cast<const quint32 *>(keys->data);
    for (size_t i = 0; i < keys->size / sizeof(quint32); ++i) down.append(k[i]);
    auto *held = static_cast<HeldKeys *>(me);
    held->m_down = down;
    emit held->entered(modifier(down));
}

void HeldKeys::key(void *me, wl_keyboard *, quint32, quint32, quint32 code, quint32 state) {
    auto *held = static_cast<HeldKeys *>(me);
    const bool before = modifier(held->m_down);
    held->m_down.removeAll(code);
    if (state != WL_KEYBOARD_KEY_STATE_RELEASED) held->m_down.append(code);
    else if (before && !modifier(held->m_down)) emit held->released();
}

}   // namespace takumi
