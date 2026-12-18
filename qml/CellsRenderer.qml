import QtQuick
import QtQuick.Layouts
import CppAcademy

Item {
    id: root
    property var cells: []
    readonly property var groups: buildGroups(cells)
    implicitHeight: column.implicitHeight

    function buildGroups(list) {
        var result = []
        if (!list)
            return result
        for (var i = 0; i < list.length; ++i) {
            var c = list[i]
            var g = (c.group !== undefined && c.group !== null && c.group !== "") ? c.group : "Memory"
            var found = null
            for (var j = 0; j < result.length; ++j) {
                if (result[j].name === g) {
                    found = result[j]
                    break
                }
            }
            if (!found) {
                found = { name: g, cells: [] }
                result.push(found)
            }
            found.cells.push(c)
        }
        return result
    }

    function toneFor(state) {
        if (state === "new") return Theme.info
        if (state === "changed") return Theme.accent
        if (state === "active") return Theme.warning
        if (state === "freed" || state === "dangling") return Theme.danger
        return Theme.textFaint
    }

    function fillFor(state) {
        if (state === "new") return Theme.alpha(Theme.info, 0.10)
        if (state === "changed") return Theme.alpha(Theme.accent, 0.11)
        if (state === "active") return Theme.alpha(Theme.warning, 0.09)
        if (state === "freed" || state === "dangling") return Theme.alpha(Theme.danger, 0.09)
        return Theme.cardAlt
    }

    function borderFor(state) {
        if (state === undefined || state === null || state === "" || state === "normal")
            return Theme.borderSoft
        return Theme.alpha(toneFor(state), 0.55)
    }

    function valueFor(state) {
        if (state === "freed" || state === "dangling") return Theme.danger
        if (state === "changed") return Theme.accent
        if (state === "new") return Theme.info
        if (state === "active") return Theme.warning
        return Theme.text
    }

    Column {
        id: column
        width: parent.width
        spacing: 12

        Text {
            visible: root.groups.length === 0
            width: parent.width
            text: "No memory cells in this step."
            color: Theme.textFaint
            font.family: Theme.sans
            font.pixelSize: 13
            horizontalAlignment: Text.AlignHCenter
        }

        Repeater {
            model: root.groups
            delegate: Rectangle {
                width: column.width
                height: inner.implicitHeight + 28
                radius: 12
                color: Theme.card
                border.width: 1
                border.color: Theme.borderSoft

                ColumnLayout {
                    id: inner
                    x: 14
                    y: 12
                    width: parent.width - 28
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 7
                        Rectangle {
                            width: 4
                            height: 12
                            radius: 2
                            color: Theme.accent
                        }
                        Text {
                            text: modelData.name
                            color: Theme.textMuted
                            font.family: Theme.sans
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.4
                        }
                        Text {
                            Layout.fillWidth: true
                            text: (modelData.cells || []).length === 1 ? "1 object" : (modelData.cells || []).length + " objects"
                            color: Theme.textFaint
                            font.family: Theme.sans
                            font.pixelSize: 10
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: 10
                        Repeater {
                            model: modelData.cells
                            delegate: Rectangle {
                                id: cellCard
                                readonly property string stateName: modelData.state || "normal"
                                readonly property bool dead: stateName === "freed" || stateName === "dangling"
                                width: 166
                                height: cellCol.implicitHeight + 22
                                radius: Theme.radiusSmall
                                color: root.fillFor(stateName)
                                border.width: 1
                                border.color: root.borderFor(stateName)
                                opacity: dead ? 0.84 : 1.0

                                ColumnLayout {
                                    id: cellCol
                                    x: 11
                                    y: 10
                                    width: parent.width - 22
                                    spacing: 3
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.name || ""
                                            color: Theme.text
                                            font.family: Theme.mono
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            Layout.maximumWidth: 68
                                            text: modelData.type || ""
                                            color: Theme.textFaint
                                            font.family: Theme.mono
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
                                        }
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.value !== undefined ? String(modelData.value) : ""
                                        color: root.valueFor(cellCard.stateName)
                                        font.family: Theme.mono
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        wrapMode: Text.WrapAnywhere
                                        lineHeight: 1.2
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.address || ""
                                        color: Theme.textFaint
                                        font.family: Theme.mono
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                    }
                                    Rectangle {
                                        visible: modelData.pointsTo !== undefined && modelData.pointsTo !== null && modelData.pointsTo !== ""
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 20
                                        radius: 6
                                        color: Theme.alpha(Theme.info, 0.12)
                                        border.width: 1
                                        border.color: Theme.alpha(Theme.info, 0.35)
                                        Text {
                                            anchors.centerIn: parent
                                            width: parent.width - 12
                                            horizontalAlignment: Text.AlignHCenter
                                            elide: Text.ElideRight
                                            text: "→ " + (modelData.pointsTo || "")
                                            color: Theme.info
                                            font.family: Theme.mono
                                            font.pixelSize: 10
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
}
