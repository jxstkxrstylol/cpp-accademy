import QtQuick
import CppAcademy

Rectangle {
    id: root
    default property alias content: contentItem.data
    property int padding: 18
    property color fill: Theme.card
    property color stroke: Theme.border

    color: fill
    border.width: 1
    border.color: stroke
    radius: Theme.radius

    Item {
        id: contentItem
        anchors.fill: parent
        anchors.margins: root.padding
    }
}
