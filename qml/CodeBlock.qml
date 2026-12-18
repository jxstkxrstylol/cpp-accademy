import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import CppAcademy

Rectangle {
    id: root
    property string title: ""
    property string code: ""
    property int highlightLine: 0
    property bool runnable: false
    property int maxCodeHeight: 360
    property alias codeFontSize: syntax.fontSize
    property bool copied: false
    signal openRequested(bool autoRun)

    readonly property int lineCount: Math.max(1, code.split("\n").length)
    readonly property int computedHeight: Math.min(maxCodeHeight, Math.ceil(lineCount * (syntax.fontSize * 1.56)) + 26)

    color: Theme.codeBg
    border.width: 1
    border.color: Theme.codeBorder
    radius: Theme.radiusSmall
    clip: true
    implicitHeight: header.height + computedHeight

    function copyCode() {
        clipHelper.selectAll()
        clipHelper.copy()
        copied = true
        copyReset.restart()
    }

    TextEdit {
        id: clipHelper
        visible: false
        text: root.code
    }

    Timer {
        id: copyReset
        interval: 1400
        onTriggered: root.copied = false
    }

    Rectangle {
        id: header
        x: 0
        y: 0
        width: parent.width
        height: 38
        color: "transparent"
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: Theme.codeBorder
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 8
            spacing: 6
            Rectangle {
                width: 8
                height: 8
                radius: 4
                color: Theme.accent
            }
            Text {
                Layout.fillWidth: true
                text: root.title.length > 0 ? root.title : "code"
                color: Theme.textMuted
                font.family: Theme.mono
                font.pixelSize: 12
                elide: Text.ElideRight
            }
            AppButton {
                small: true
                variant: "ghost"
                text: root.copied ? "Copied" : "Copy"
                onClicked: root.copyCode()
            }
            AppButton {
                visible: root.runnable
                small: true
                variant: "primary"
                text: "Run"
                icon: "▶"
                onClicked: root.openRequested(true)
            }
            AppButton {
                visible: !root.runnable
                small: true
                variant: "ghost"
                text: "Playground"
                onClicked: root.openRequested(false)
            }
        }
    }

    SyntaxEditor {
        id: syntax
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: header.bottom
        anchors.bottom: parent.bottom
        anchors.leftMargin: 2
        anchors.rightMargin: 2
        anchors.bottomMargin: 2
        readOnly: true
        text: root.code
        highlightLine: root.highlightLine
    }
}
