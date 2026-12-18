pragma Singleton
import QtQuick

QtObject {
    readonly property color bg: "#0A0D13"
    readonly property color bgAlt: "#0D1119"
    readonly property color sidebar: "#0B0F17"
    readonly property color card: "#121826"
    readonly property color cardAlt: "#161D2C"
    readonly property color cardHover: "#1B2335"
    readonly property color border: "#232C40"
    readonly property color borderSoft: "#192131"
    readonly property color text: "#E8ECF5"
    readonly property color textMuted: "#98A2B8"
    readonly property color textFaint: "#637089"
    readonly property color success: "#3ED6A3"
    readonly property color warning: "#F4B95F"
    readonly property color danger: "#FF6B7D"
    readonly property color info: "#63B3FF"
    readonly property color codeBg: "#0B0F17"
    readonly property color codeBorder: "#1D2536"

    property color accent: "#6C8CFF"
    readonly property color accentSoft: Qt.rgba(accent.r, accent.g, accent.b, 0.14)
    readonly property color accentSofter: Qt.rgba(accent.r, accent.g, accent.b, 0.08)
    readonly property color accentBorder: Qt.rgba(accent.r, accent.g, accent.b, 0.42)

    readonly property string sans: "Ubuntu"
    readonly property string mono: "DejaVu Sans Mono"

    readonly property int radius: 16
    readonly property int radiusSmall: 10
    readonly property int pageMargin: 28

    function alpha(color, a) {
        return Qt.rgba(color.r, color.g, color.b, a);
    }
}
