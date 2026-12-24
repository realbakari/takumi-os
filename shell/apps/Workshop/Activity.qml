// Recent processor use for one session, sampled by the watcher. Keep missing
// samples empty. An agent can use more than one core.
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: meter
    required property var store
    required property string session
    readonly property var sample: store && !store.past ? store.usage[session] : null
    readonly property bool compact: width < Style.space(186)
    visible: !!sample
    spacing: Style.stepTight
    Label {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: Style.caption
        dim: Style.textDim
        text: Words.tr("Processor")
    }
    Label {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: meter.compact ? Style.subtitle : Style.space(34)
        font.weight: Font.DemiBold
        text: meter.sample?.cpu != null ? Words.percent(meter.sample.cpu) : "—"
    }
    Canvas {
        id: trace
        width: parent.width
        height: Style.space(meter.compact ? 25 : 48)
        readonly property var samples: meter.sample?.history ?? []
        readonly property color ink: Theme.accentText
        readonly property color line: Theme.tint(Style.lineHair)
        onInkChanged: requestPaint()
        onLineChanged: requestPaint()
        onSamplesChanged: if (visible) requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            const g = getContext("2d");
            g.reset();
            g.lineWidth = Style.hairline;
            g.strokeStyle = line;
            const h = height - 6;
            for (let i = 0; i <= 2; ++i) {
                const y = Math.round(3 + i * h / 2) + 0.5;
                g.beginPath(); g.moveTo(0, y); g.lineTo(width, y); g.stroke();
            }
            if (!samples.length) return;
            const peak = Math.max(10, ...samples);
            g.strokeStyle = ink;
            g.lineWidth = Style.space(2);
            g.lineJoin = "round";
            g.beginPath();
            let y = 0;
            for (let i = 0; i < samples.length; ++i) {
                const x = width - 3 - (samples.length - 1 - i) * (width - 6) / 29;
                y = 3 + h * (1 - samples[i] / peak);
                if (i === 0) g.moveTo(x, y);
                else g.lineTo(x, y);
            }
            g.stroke();
            g.fillStyle = ink;
            g.beginPath(); g.arc(width - 3, y, 3, 0, Math.PI * 2); g.fill();
        }
    }
    Label {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: Style.caption
        text: meter.sample ? Words.tr("Memory") + "  " + meter.store.size(meter.sample.memory) : ""
    }
}
