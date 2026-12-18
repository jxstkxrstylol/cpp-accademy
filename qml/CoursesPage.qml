import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import CppAcademy

Item {
    id: root
    property var app
    property string currentLessonId: ""
    property int statsVersion: 0

    function openLesson(id) {
        if (id === undefined || id === null || String(id).length === 0)
            return
        currentLessonId = String(id)
    }

    function lessonDone(id) {
        var tick = root.statsVersion
        if (tick < 0)
            return false
        return Progress.isLessonComplete(id)
    }

    function stageDoneCount(stage) {
        var tick = root.statsVersion
        if (tick < 0 || !stage || !stage.lessons)
            return 0
        var done = 0
        for (var i = 0; i < stage.lessons.length; ++i) {
            if (Progress.isLessonComplete(stage.lessons[i].id))
                ++done
        }
        return done
    }

    function stageProgress(stage) {
        var total = stage && stage.lessons ? stage.lessons.length : 0
        return total > 0 ? stageDoneCount(stage) / total : 0
    }

    Connections {
        target: Progress
        function onStatsChanged() { root.statsVersion += 1 }
    }

    Item {
        anchors.fill: parent
        visible: root.currentLessonId.length === 0

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Theme.pageMargin
            spacing: 16

            RowLayout {
                Layout.fillWidth: true
                ColumnLayout {
                    spacing: 3
                    Text {
                        text: "Courses"
                        color: Theme.text
                        font.family: Theme.sans
                        font.pixelSize: 26
                        font.weight: Font.DemiBold
                    }
                    Text {
                        text: "Seven stages, " + Content.lessonCount + " lessons: from your first program to operating-system preparation."
                        color: Theme.textMuted
                        font.family: Theme.sans
                        font.pixelSize: 14
                    }
                }
                Item { Layout.fillWidth: true }
            }

            Flickable {
                id: catalogFlick
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: catalogCol.height + 24
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                Column {
                    id: catalogCol
                    x: Math.max(0, (catalogFlick.width - width) / 2)
                    width: Math.min(catalogFlick.width - 12, 1040)
                    spacing: 16

                    Repeater {
                        model: Content.stages
                        delegate: Surface {
                            id: stageCard
                            property var stageData: modelData
                            property color stageTone: modelData.color ? modelData.color : Theme.accent
                            width: catalogCol.width
                            height: stageRow.implicitHeight + 40
                            padding: 20

                            RowLayout {
                                id: stageRow
                                anchors.fill: parent
                                spacing: 22

                                ColumnLayout {
                                    Layout.preferredWidth: 260
                                    Layout.alignment: Qt.AlignTop
                                    spacing: 8

                                    RowLayout {
                                        spacing: 10
                                        Rectangle {
                                            width: 42
                                            height: 42
                                            radius: 12
                                            color: Theme.alpha(stageCard.stageTone, 0.14)
                                            border.width: 1
                                            border.color: Theme.alpha(stageCard.stageTone, 0.42)
                                            Text {
                                                anchors.centerIn: parent
                                                text: ("0" + (stageCard.stageData.number || 0)).slice(-2)
                                                color: stageCard.stageTone
                                                font.family: Theme.mono
                                                font.pixelSize: 15
                                                font.weight: Font.Bold
                                            }
                                        }
                                        ColumnLayout {
                                            spacing: 1
                                            Text {
                                                text: stageCard.stageData.title || ""
                                                color: Theme.text
                                                font.family: Theme.sans
                                                font.pixelSize: 16
                                                font.weight: Font.DemiBold
                                                wrapMode: Text.Wrap
                                            }
                                            Text {
                                                text: stageCard.stageData.subtitle || ""
                                                color: Theme.textFaint
                                                font.family: Theme.sans
                                                font.pixelSize: 12
                                                wrapMode: Text.Wrap
                                                Layout.fillWidth: true
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: stageCard.stageData.description || ""
                                        color: Theme.textMuted
                                        font.family: Theme.sans
                                        font.pixelSize: 12
                                        wrapMode: Text.Wrap
                                        lineHeight: 1.35
                                    }

                                    Meter {
                                        Layout.fillWidth: true
                                        thickness: 6
                                        value: root.stageProgress(stageCard.stageData)
                                        color: stageCard.stageTone
                                    }
                                    Text {
                                        text: root.stageDoneCount(stageCard.stageData) + " of "
                                              + (stageCard.stageData.lessonCount || 0) + " lessons complete"
                                        color: Theme.textFaint
                                        font.family: Theme.sans
                                        font.pixelSize: 12
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignTop
                                    spacing: 6

                                    Repeater {
                                        model: stageCard.stageData.lessons || []
                                        delegate: Rectangle {
                                            id: lessonRow
                                            property bool done: root.lessonDone(modelData.id)
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 56
                                            radius: Theme.radiusSmall
                                            color: lessonMouse.containsMouse ? Theme.cardHover : Theme.cardAlt
                                            border.width: 1
                                            border.color: Theme.borderSoft

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 12
                                                anchors.rightMargin: 12
                                                spacing: 10
                                                Rectangle {
                                                    width: 26
                                                    height: 26
                                                    radius: 13
                                                    color: lessonRow.done ? Theme.alpha(Theme.success, 0.18) : Theme.card
                                                    border.width: 1
                                                    border.color: lessonRow.done ? Theme.alpha(Theme.success, 0.5) : Theme.border
                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: lessonRow.done ? "✓" : String(modelData.lessonNumber !== undefined ? modelData.lessonNumber : index + 1)
                                                        color: lessonRow.done ? Theme.success : Theme.textMuted
                                                        font.family: lessonRow.done ? Theme.sans : Theme.mono
                                                        font.pixelSize: 12
                                                        font.weight: Font.DemiBold
                                                    }
                                                }
                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 1
                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: modelData.title || ""
                                                        color: Theme.text
                                                        font.family: Theme.sans
                                                        font.pixelSize: 14
                                                        font.weight: Font.Medium
                                                        elide: Text.ElideRight
                                                    }
                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: modelData.summary || ""
                                                        color: Theme.textFaint
                                                        font.family: Theme.sans
                                                        font.pixelSize: 12
                                                        elide: Text.ElideRight
                                                    }
                                                }
                                                Text {
                                                    text: (modelData.minutes || 10) + " min"
                                                    color: Theme.textFaint
                                                    font.family: Theme.sans
                                                    font.pixelSize: 12
                                                }
                                                Text {
                                                    text: "›"
                                                    color: Theme.textMuted
                                                    font.family: Theme.sans
                                                    font.pixelSize: 18
                                                }
                                            }

                                            MouseArea {
                                                id: lessonMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.openLesson(modelData.id)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    LessonView {
        anchors.fill: parent
        visible: root.currentLessonId.length > 0
        lesson: root.currentLessonId.length > 0 ? Content.lesson(root.currentLessonId) : ({})
        onBackRequested: root.currentLessonId = ""
        onOpenLessonRequested: function(id) { root.openLesson(id) }
        onOpenInPlayground: function(code, title, autoRun) {
            if (root.app)
                root.app.openInPlayground(code, title, autoRun)
        }
    }
}
