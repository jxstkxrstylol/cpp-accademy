import QtQuick
import QtQuick.Controls
import CppAcademy

Rectangle {
    id: root
    property string text: ""
    property string icon: ""
    property string variant: "secondary"
    property bool small: false
    property bool active: false
    signal clicked()

    readonly property bool hovered: mouseArea.containsMouse
    readonly property color toneColor: {
        if (variant === "primary") return Theme.accent
        if (variant === "danger") return Theme.danger
        if (variant === "success") return Theme.success
        if (variant === "warning") return Theme.warning
        return Theme.text
    }
    readonly property color fgColor: {
        if (!enabled) return Theme.textFaint
        if (variant === "primary") return "#0A0D13"
        if (variant === "danger") return Theme.danger
        if (variant === "success") return Theme.success
        if (variant === "warning") return Theme.warning
        if (variant === "ghost") return hovered || active ? Theme.text : Theme.textMuted
        return Theme.text
    }

    implicitWidth: contentRow.implicitWidth + (small ? 20 : 30)
    implicitHeight: small ? 30 : 38
    radius: Theme.radiusSmall
    opacity: enabled ? 1 : 0.42
    color: {
        if (variant === "primary") return hovered ? Qt.lighter(Theme.accent, 1.1) : Theme.accent
        if (variant === "danger") return Theme.alpha(Theme.danger, hovered ? 0.24 : 0.12)
        if (variant === "success") return Theme.alpha(Theme.success, hovered ? 0.24 : 0.13)
        if (variant === "warning") return Theme.alpha(Theme.warning, hovered ? 0.24 : 0.13)
        if (variant === "ghost") return hovered || active ? Theme.cardAlt : "transparent"
        if (active) return Theme.accentSoft
        return hovered ? Theme.cardHover : Theme.cardAlt
    }
    border.width: 1
    border.color: {
        if (variant === "primary") return hovered ? Qt.lighter(Theme.accent, 1.15) : Theme.accent
        if (variant === "danger") return Theme.alpha(Theme.danger, 0.42)
        if (variant === "success") return Theme.alpha(Theme.success, 0.45)
        if (variant === "warning") return Theme.alpha(Theme.warning, 0.45)
        if (variant === "ghost") return "transparent"
        if (active) return Theme.accentBorder
        return Theme.border
    }
    Behavior on color { ColorAnimation { duration: AppSettings.reduceMotion ? 0 : 110 } }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 7
        Text {
            visible: root.icon.length > 0
            text: root.icon
            color: root.fgColor
            font.family: Theme.sans
            font.pixelSize: root.small ? 12 : 14
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            text: root.text
            color: root.fgColor
            font.family: Theme.sans
            font.pixelSize: root.small ? 12 : 14
            font.weight: root.variant === "primary" ? Font.DemiBold : Font.Medium
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
