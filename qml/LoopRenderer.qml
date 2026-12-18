import QtQuick
import QtQuick.Layouts
import CppAcademy

Item {
    id: root
    property var vars: []
    property string condition: ""
    implicitHeight: column.implicitHeight

    function valueColor(state) {
        if (state === "changed") return Theme.accent
        if (state === "active") return Theme.warning
        if (state === "new") return Theme.info
        return Theme.text
    }

    function fillColor(state) {
        if (state === "changed") return Theme.alpha(Theme.accent, 0.12)
        if (state === "active") return Theme.alpha(Theme.warning, 0.09)
        if (state === "new") return Theme.alpha(Theme.info, 0.10)
        return Theme.card
    }

    function borderColor(state) {
        if (state === "changed") return Theme.accentBorder
        if (state === "active") return Theme.alpha(Theme.warning, 0.5)
        if (state === "new") return Theme.alpha(Theme.info, 0.45)
        return Theme.border
    }

    Column {
        id: column
        width: parent.width
        spacing: 14

        Flow {
            width: parent.width
            spacing: 10
            Repeater {
                model: root.vars
                delegate: Rectangle {
                    width: 150
                    height: varCol.implicitHeight + 22
                    radius: 12
                    color: root.fillColor(modelData.state)
                    border.width: 1
                    border.color: root.borderColor(modelData.state)

                    Column {
                        id: varCol
                        x: 14
                        y: 11
                        width: parent.width - 28
                        spacing: 2
                        Text {
                            text: modelData.name
                            color: Theme.textMuted
                            font.family: Theme.mono
                            font.pixelSize: 12
                        }
                        Text {
                            text: String(modelData.value)
                            color: root.valueColor(modelData.state)
                            font.family: Theme.mono
                            font.pixelSize: 22
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }
        }

        Rectangle {
            visible: root.condition.length > 0
            width: parent.width
            height: condText.implicitHeight + 20
            radius: Theme.radiusSmall
            color: Theme.codeBg
            border.width: 1
            border.color: root.condition.indexOf("false") >= 0 || root.condition.indexOf("finished") >= 0
                         ? Theme.alpha(Theme.danger, 0.45)
                         : Theme.alpha(Theme.info, 0.35)
            Text {
                id: condText
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                text: root.condition
                color: Theme.text
                font.family: Theme.mono
                font.pixelSize: 13
                wrapMode: Text.Wrap
            }
        }
    }
}
