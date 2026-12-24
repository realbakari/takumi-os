// Runs inside the real Kata window. test/kata edits the declaration while
// there is an unsubmitted value in the field. All input is local to the fixture.
import QtQuick
import "Look"

Timer {
    required property var frame
    required property var store
    property int phase: 0
    property Item editing: null
    interval: 100
    repeat: true
    running: true

    function find(parent, name) {
        if (parent.objectName === name && parent.visible) return parent;
        for (const child of parent.children) {
            const match = find(child, name);
            if (match) return match;
        }
        return null;
    }
    function control(name) { return find(frame.contentItem, name); }
    function cell(line) { return control("entry-" + line); }
    function point(item) { return item.mapToItem(frame.contentItem, 0, 0); }
    function beside(a, b) {
        return point(a).y === point(b).y && point(a).x + a.width <= point(b).x;
    }
    function above(a, b) { return point(a).y + a.height <= point(b).y; }
    function fits(item) {
        return item.width > 0 && item.height > 0 && point(item).x >= 0 && point(item).x + item.width <= frame.width;
    }
    function named(item, role, name) {
        return !!item && item.Accessible.role === role && item.Accessible.name === name;
    }
    onTriggered: {
        if (!store.shown || store.busy >= 0 || store.waiting.length) return;
        if (!store.shown.ok) {
            console.log("T invalid", JSON.stringify(store.shown.errors));
            Qt.quit();
            return;
        }
        const advance = control("button-8"), metric = control("metric-7");
        if (phase === 0) {
            Style.appReduceMotion = true;
            frame.minimumSize = Qt.size(360, 360);
            frame.width = 1000;
            phase++;
        } else if (phase === 1 && frame.width >= 700 && cell(13)?.height > 0) {
            const field = control("field-4");
            console.log("T layout", beside(cell(7), cell(8)), beside(cell(11), cell(12)),
                        above(cell(11), cell(13)) && above(cell(12), cell(13)), above(cell(4), cell(5)));
            console.log("T labels", named(control("section-3"), Accessible.Heading, "Reading"),
                        named(metric, Accessible.StaticText, "Page 1"),
                        named(field.input, Accessible.EditableText, "Page"), named(advance, Accessible.Button, "Advance"));
            editing = field;
            field.take();
            field.text = "7";
            Style.fontBase = 17;
            frame.width = 360;
            phase++;
        } else if (phase === 2 && frame.width <= Style.space(400) && above(cell(7), cell(8))) {
            const field = control("field-4");
            console.log("T compact", above(cell(11), cell(12)) && above(cell(12), cell(13)),
                        [field, advance, metric, cell(11), cell(12), cell(13)].every(fits),
                        field.focus && field.input.activeFocusOnTab && advance.activeFocusOnTab, field.text);
            phase++;
        } else if (phase === 3 && control("field-5")) {
            const field = control("field-5");
            console.log("T moved", field === editing && field.focus, field.text, store.held("pages"));
            field.input.accepted();
            phase++;
        } else if (phase === 4 && store.held("pages") === "7") {
            console.log("T saved", metric.text, named(metric, Accessible.StaticText, "Page 7"));
            advance.forceActiveFocus(Qt.TabFocusReason);
            advance.clicked();
            phase++;
        } else if (phase === 5 && store.held("pages") === "8") {
            frame.width = 1000;
            phase++;
        } else if (phase === 6 && frame.width >= 700 && beside(cell(11), cell(12))) {
            console.log("T advanced", metric.text, control("field-5").text, beside(cell(7), cell(8)), !store.failed);
            Qt.quit();
        }
    }
}
