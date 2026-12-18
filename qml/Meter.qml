import QtQuick
import CppAcademy

Item {
    id: root
    property real value: 0
    property color color: Theme.accent
    property real thickness: 8

    implicitHeight: thickness

    Rectangle {
        anchors.fill: parent
        radius: root.thickness / 2
        color: Theme.alpha(Theme.textFaint, 0.22)
    }

    Rectangle {
        width: Math.min(parent.width, Math.max(0, Math.min(1, root.value)) * parent.width)
        height: parent.height
        radius: root.thickness / 2
        color: root.color
        visible: width > 0.5
        Behavior on width { NumberAnimation { duration: AppSettings.reduceMotion ? 0 : 240; easing.type: Easing.OutCubic } }
    }
}
