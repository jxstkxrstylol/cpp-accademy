import QtQuick
import QtQuick.Layouts
import CppAcademy

Item {
    id: root
    property var frames: []
    readonly property var ordered: frames ? frames.slice().reverse() : []
    implicitHeight: column.implicitHeight

    function toneFor(state) {
        if (state === "active") return Theme.accent
        if (state === "returning") return Theme.success
        return Theme.textFaint
    }

    function fillFor(state) {
        if (state === "active") return Theme.alpha(Theme.accent, 0.10)
        if (state === "returning") return Theme.alpha(Theme.success, 0.10)
        return Theme.cardAlt
    }

    function chipsFor(frame) {
        var out = []
        var args = frame.args || []
        for (var i = 0; i < args.length; ++i)
            out.push({ name: args[i].name, value: args[i].value })
        var locals = frame.locals || []
        for (var j = 0; j < locals.length; ++j)
            out.push({ name: locals[j].name, value: locals[j].value })
        return out
    }

    Column {
        id: column
        width: parent.width
        spacing: 10

        Text {
            visible: root.ordered.length === 0
            width: parent.width
            text: "No active stack frames."
            color: Theme.textFaint
            font.family: Theme.sans
            font.pixelSize: 13
            horizontalAlignment: Text.AlignHCenter
        }

        Repeater {
            model: root.ordered
            delegate: Rectangle {
                id: frameCard
                width: column.width
                height: frameCol.implicitHeight + 24
                radius: 12
                color: root.fillFor(modelData.state)
                border.width: 1
                border.color: modelData.state === "waiting" ? Theme.borderSoft : root.toneFor(modelData.state)
                opacity: modelData.state === "waiting" ? 0.76 : 1.0

                Rectangle {
                    x: 0
                    y: 8
                    width: 3
                    height: parent.height - 16
                    radius: 1.5
                    color: root.toneFor(modelData.state)
                }

                ColumnLayout {
                    id: frameCol
                    x: 16
                    y: 12
                    width: parent.width - 30
                    spacing: 7
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text {
                            text: modelData.name + "()"
                            color: Theme.text
                            font.family: Theme.mono
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }
                        Badge {
                            text: modelData.state
                            tone: root.toneFor(modelData.state)
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            visible: modelData.returns !== undefined
                            text: modelData.returns !== undefined ? "returns " + modelData.returns : ""
                            color: Theme.success
                            font.family: Theme.mono
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 8
                        Repeater {
                            model: root.chipsFor(modelData)
                            delegate: Rectangle {
                                width: chipRow.implicitWidth + 16
                                height: 24
                                radius: 6
                                color: Theme.codeBg
                                border.width: 1
                                border.color: Theme.codeBorder
                                Row {
                                    id: chipRow
                                    anchors.centerIn: parent
                                    spacing: 5
                                    Text {
                                        text: modelData.name
                                        color: Theme.textMuted
                                        font.family: Theme.mono
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        text: "="
                                        color: Theme.textFaint
                                        font.family: Theme.mono
                                        font.pixelSize: 12
                                    }
                                    Text {
                                        text: String(modelData.value)
                                        color: Theme.text
                                        font.family: Theme.mono
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
