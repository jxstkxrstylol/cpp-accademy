import QtQuick
import CppAcademy

Rectangle {
    id: root
    property string message: ""
    property color tone: Theme.info

    width: Math.min(560, Math.max(220, root.message.length * 7.2 + 80))
    height: Math.max(44, label.implicitHeight + 24)
    radius: Theme.radiusSmall
    color: Theme.cardHover
    border.width: 1
    border.color: Theme.alpha(tone, 0.55)
    opacity: 0
    visible: opacity > 0.001

    function show(msg, kind) {
        message = msg
        if (kind === "success")
            tone = Theme.success
        else if (kind === "danger")
            tone = Theme.danger
        else if (kind === "warning")
            tone = Theme.warning
        else
            tone = Theme.info
        opacity = 1.0
        hideTimer.restart()
    }

    Behavior on opacity { NumberAnimation { duration: AppSettings.reduceMotion ? 0 : 180 } }

    Timer {
        id: hideTimer
        interval: 3400
        onTriggered: root.opacity = 0
    }

    Row {
        anchors.fill: parent
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        spacing: 11
        Rectangle {
            width: 8
            height: 8
            radius: 4
            color: root.tone
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            id: label
            width: root.width - 60
            anchors.verticalCenter: parent.verticalCenter
            text: root.message
            color: Theme.text
            font.family: Theme.sans
            font.pixelSize: 13
            font.weight: Font.Medium
            wrapMode: Text.Wrap
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.opacity = 0
    }
}
