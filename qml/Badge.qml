import QtQuick
import CppAcademy

Rectangle {
    id: root
    property string text: ""
    property color tone: Theme.accent

    implicitWidth: label.implicitWidth + 18
    implicitHeight: 22
    radius: height / 2
    color: Theme.alpha(tone, 0.13)
    border.width: 1
    border.color: Theme.alpha(tone, 0.36)

    Text {
        id: label
        anchors.centerIn: parent
        text: root.text
        color: root.tone
        font.family: Theme.sans
        font.pixelSize: 11
        font.weight: Font.DemiBold
    }
}
