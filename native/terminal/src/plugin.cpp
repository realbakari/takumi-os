// The QML module Takumi.Terminal: TerminalSession (a shell and its screen) and TerminalView (it drawn), and
// WorkshopWorld (a project as a world, for the Workshop). Types are
// registered as the module is imported (QQmlExtensionPlugin::registerTypes), which a hand-written qmldir needs.
#include "session.h"
#include "view.h"
#include "world.h"

#include <QQmlExtensionPlugin>
#include <QtQml>

class TakumiTerminalPlugin : public QQmlExtensionPlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)
public:
    void registerTypes(const char *uri) override {
        qmlRegisterType<takumi::Session>(uri, 1, 0, "TerminalSession");
        qmlRegisterType<takumi::View>(uri, 1, 0, "TerminalView");
        qmlRegisterType<takumi::World>(uri, 1, 0, "WorkshopWorld");
        qmlRegisterModule(uri, 1, 0);
    }
};

#include "plugin.moc"
