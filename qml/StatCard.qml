import QtQuick
import QtQuick.Layouts
import CppAcademy

Surface {
    id: root
    property string label: ""
    property string value: ""
    property string hint: ""
    property color tone: Theme.accent

    implicitHeight: 112

    ColumnLayout {
        anchors.fill: parent
        spacing: 3
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text {
                Layout.fillWidth: true
                text: root.label
                color: Theme.textMuted
                font.family: Theme.sans
                font.pixelSize: 12
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
            Rectangle {
                width: 8
                height: 8
                radius: 4
                color: root.tone
            }
        }
        Text {
            text: root.value
            color: Theme.text
            font.family: Theme.sans
            font.pixelSize: 27
            font.weight: Font.DemiBold
        }
        Text {
            Layout.fillWidth: true
            text: root.hint
            color: Theme.textFaint
            font.family: Theme.sans
            font.pixelSize: 12
            elide: Text.ElideRight
        }
    }
}
