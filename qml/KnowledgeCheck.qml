import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import CppAcademy

Surface {
    id: root
    property string lessonId: ""
    property int checkIndex: 0
    property string question: ""
    property var options: []
    property int answerIndex: 0
    property string why: ""
    property int selected: -1
    property bool submitted: false
    property bool lockedCorrect: false

    padding: 18
    implicitHeight: body.implicitHeight + 36

    function submit() {
        if (selected < 0 || submitted || lockedCorrect)
            return
        submitted = true
        var ok = selected === answerIndex
        lockedCorrect = ok
        Progress.recordCheck(lessonId, checkIndex, ok)
    }

    function retry() {
        if (lockedCorrect)
            return
        submitted = false
        selected = -1
    }

    Component.onCompleted: {
        var state = Progress.checkState(lessonId, checkIndex)
        if (state === 1) {
            selected = answerIndex
            submitted = true
            lockedCorrect = true
        }
    }

    ColumnLayout {
        id: body
        anchors.fill: parent
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Rectangle {
                width: 24
                height: 24
                radius: 12
                color: root.lockedCorrect ? Theme.alpha(Theme.success, 0.18) : Theme.accentSoft
                Text {
                    anchors.centerIn: parent
                    text: root.lockedCorrect ? "✓" : "?"
                    color: root.lockedCorrect ? Theme.success : Theme.accent
                    font.family: Theme.sans
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
            }
            Text {
                Layout.fillWidth: true
                text: root.question
                color: Theme.text
                font.family: Theme.sans
                font.pixelSize: 14
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
                lineHeight: 1.25
            }
        }

        Repeater {
            model: root.options
            delegate: Rectangle {
                id: optionRow
                readonly property bool isSelected: root.selected === index
                readonly property bool isAnswer: root.answerIndex === index
                readonly property bool showCorrect: root.submitted && isAnswer
                readonly property bool showWrong: root.submitted && isSelected && !isAnswer

                Layout.fillWidth: true
                implicitHeight: optionText.implicitHeight + 22
                radius: Theme.radiusSmall
                color: showCorrect ? Theme.alpha(Theme.success, 0.12)
                     : showWrong ? Theme.alpha(Theme.danger, 0.12)
                     : isSelected ? Theme.accentSofter
                     : Theme.cardAlt
                border.width: 1
                border.color: showCorrect ? Theme.alpha(Theme.success, 0.6)
                            : showWrong ? Theme.alpha(Theme.danger, 0.6)
                            : isSelected ? Theme.accentBorder
                            : Theme.border

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10
                    Rectangle {
                        width: 24
                        height: 24
                        radius: 12
                        Layout.alignment: Qt.AlignTop
                        color: optionRow.showCorrect ? Theme.alpha(Theme.success, 0.2)
                             : optionRow.showWrong ? Theme.alpha(Theme.danger, 0.2)
                             : optionRow.isSelected ? Theme.accent
                             : Theme.cardHover
                        border.width: optionRow.isSelected ? 0 : 1
                        border.color: Theme.border
                        Text {
                            anchors.centerIn: parent
                            text: String.fromCharCode(65 + index)
                            color: optionRow.isSelected && !optionRow.showCorrect && !optionRow.showWrong ? "#0A0D13"
                                 : optionRow.showCorrect ? Theme.success
                                 : optionRow.showWrong ? Theme.danger
                                 : Theme.textMuted
                            font.family: Theme.sans
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                        }
                    }
                    Text {
                        id: optionText
                        Layout.fillWidth: true
                        text: modelData
                        color: Theme.text
                        font.family: Theme.sans
                        font.pixelSize: 14
                        wrapMode: Text.Wrap
                        lineHeight: 1.3
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !root.submitted && !root.lockedCorrect
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selected = index
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            AppButton {
                visible: !root.submitted
                text: "Check answer"
                variant: "primary"
                small: true
                enabled: root.selected >= 0
                onClicked: root.submit()
            }
            Badge {
                visible: root.submitted && root.lockedCorrect
                text: "Correct"
                tone: Theme.success
            }
            Badge {
                visible: root.submitted && !root.lockedCorrect
                text: "Not quite"
                tone: Theme.danger
            }
            AppButton {
                visible: root.submitted && !root.lockedCorrect
                text: "Try again"
                variant: "secondary"
                small: true
                onClicked: root.retry()
            }
            Item { Layout.fillWidth: true }
        }

        Rectangle {
            visible: root.submitted && root.why.length > 0
            Layout.fillWidth: true
            implicitHeight: whyText.implicitHeight + 22
            radius: Theme.radiusSmall
            color: root.lockedCorrect ? Theme.alpha(Theme.success, 0.07) : Theme.cardAlt
            border.width: 1
            border.color: root.lockedCorrect ? Theme.alpha(Theme.success, 0.3) : Theme.border
            Text {
                id: whyText
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                text: root.why
                color: Theme.textMuted
                font.family: Theme.sans
                font.pixelSize: 13
                wrapMode: Text.Wrap
                lineHeight: 1.35
            }
        }
    }
}
