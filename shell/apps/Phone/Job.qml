// One takumi command the window runs for its work, made for the call and gone after it: what it printed, line by
// line, handed to `then(code, out, err)`. PhoneState makes these (Phone/PhoneState.qml, run()).
import QtQuick
import Quickshell.Io

Process {
    id: job
    property var then: null
    property var lines: []
    property var errs: []
    stdout: SplitParser { onRead: line => job.lines.push(line) }
    stderr: SplitParser { onRead: line => job.errs.push(line) }
    onExited: (code, status) => {
        const t = job.then;
        job.then = null;
        if (t) t(code, job.lines, job.errs);
        job.destroy();
    }
}
