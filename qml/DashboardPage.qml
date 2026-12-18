import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import CppAcademy

Item {
    id: root
    property var app
    property int statsVersion: 0
    property var nextLesson: ({})
    readonly property var currentStage: {
        var lesson = root.nextLesson
        if (lesson && lesson.id !== undefined && lesson.stageId !== undefined)
            return Content.stage(lesson.stageId) || ({})
        return ({})
    }

    function currentStageLabel() {
        var stage = root.currentStage
        if (!stage || stage.id === undefined)
            return ""
        return "Current stage: " + (stage.number !== undefined ? stage.number + " — " : "") + (stage.title || "")
    }

    function refreshNext() {
        var tick = root.statsVersion
        if (tick < 0)
            return
        var list = Content.allLessons || []
        for (var i = 0; i < list.length; ++i) {
            if (!Progress.isLessonComplete(list[i].id)) {
                root.nextLesson = list[i]
                return
            }
        }
        root.nextLesson = ({})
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

    function kindColor(kind) {
        if (kind === "lesson") return Theme.accent
        if (kind === "exercise") return Theme.success
        if (kind === "project") return Theme.warning
        if (kind === "check") return Theme.info
        return Theme.textMuted
    }

    Connections {
        target: Progress
        function onStatsChanged() {
            root.statsVersion += 1
            root.refreshNext()
        }
    }

    Component.onCompleted: refreshNext()

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.pageMargin
        spacing: 16

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            ColumnLayout {
                spacing: 3
                Text {
                    text: "Dashboard"
                    color: Theme.text
                    font.family: Theme.sans
                    font.pixelSize: 26
                    font.weight: Font.DemiBold
                }
                Text {
                    text: "Welcome back. Pick up where you left off, or explore the Visual Lab."
                    color: Theme.textMuted
                    font.family: Theme.sans
                    font.pixelSize: 14
                }
            }
            Item { Layout.fillWidth: true }
            AppButton {
                text: "Code Playground"
                onClicked: root.app.navigateTo(2)
            }
            AppButton {
                text: "Visual Lab"
                variant: "primary"
                onClicked: root.app.navigateTo(3)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 14

            StatCard {
                Layout.fillWidth: true
                label: "Lessons completed"
                value: Progress.lessonsCompleted + " / " + Content.lessonCount
                hint: ((Content.stages || []).length) + " stages from basics to OS prep"
                tone: Theme.accent
            }
            StatCard {
                Layout.fillWidth: true
                label: "Exercises solved"
                value: Progress.exercisesCompleted + " / " + Content.exerciseCount
                hint: Progress.totalAttempts + " attempts, " + Progress.totalMistakes + " mistakes"
                tone: Theme.success
            }
            StatCard {
                Layout.fillWidth: true
                label: "Projects finished"
                value: Progress.projectsCompleted + " / " + (Content.projects || []).length
                hint: "Hands-on builds to cement each stage"
                tone: Theme.warning
            }
            StatCard {
                Layout.fillWidth: true
                label: "Current streak"
                value: Progress.streakDays + (Progress.streakDays === 1 ? " day" : " days")
                hint: "Study a little every day"
                tone: Theme.info
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 14

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 14

                Surface {
                    Layout.fillWidth: true
                    padding: 20
                    implicitHeight: continueCol.implicitHeight + 40

                    ColumnLayout {
                        id: continueCol
                        anchors.fill: parent
                        spacing: 8

                        RowLayout {
                            spacing: 7
                            Badge {
                                text: root.nextLesson && root.nextLesson.id !== undefined ? "Continue learning" : "Course complete"
                                tone: Theme.accent
                            }
                            Badge {
                                objectName: "dashboardCurrentStageBadge"
                                visible: root.currentStage && root.currentStage.id !== undefined
                                text: root.currentStageLabel()
                                tone: root.currentStage && root.currentStage.color ? root.currentStage.color : Theme.info
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.nextLesson && root.nextLesson.id !== undefined
                                  ? root.nextLesson.title
                                  : "You have finished every lesson!"
                            color: Theme.text
                            font.family: Theme.sans
                            font.pixelSize: 20
                            font.weight: Font.DemiBold
                            wrapMode: Text.Wrap
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: root.nextLesson && root.nextLesson.id !== undefined
                            text: root.nextLesson && root.nextLesson.id !== undefined
                                  ? (root.nextLesson.stageTitle || "") + "  •  Lesson "
                                    + (root.nextLesson.lessonNumber || "") + "  •  "
                                    + (root.nextLesson.minutes || 10) + " min"
                                  : "Review any lesson, solve remaining exercises, or build a project."
                            color: Theme.textFaint
                            font.family: Theme.sans
                            font.pixelSize: 12
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: root.nextLesson && root.nextLesson.id !== undefined
                            text: root.nextLesson && root.nextLesson.id !== undefined ? (root.nextLesson.summary || "") : ""
                            color: Theme.textMuted
                            font.family: Theme.sans
                            font.pixelSize: 14
                            wrapMode: Text.Wrap
                            lineHeight: 1.38
                        }
                        RowLayout {
                            Layout.topMargin: 4
                            spacing: 10
                            AppButton {
                                visible: root.nextLesson && root.nextLesson.id !== undefined
                                variant: "primary"
                                text: "Open lesson →"
                                onClicked: root.app.openLesson(root.nextLesson.id)
                            }
                            AppButton {
                                text: "Browse courses"
                                onClicked: root.app.navigateTo(1)
                            }
                            AppButton {
                                variant: "ghost"
                                text: "Projects"
                                onClicked: root.app.navigateTo(5)
                            }
                        }
                    }
                }

                Surface {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    padding: 20

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 10

                        Text {
                            text: "Stage progress"
                            color: Theme.text
                            font.family: Theme.sans
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                        }

                        Flickable {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            contentWidth: width
                            contentHeight: stageCol.height
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                            Column {
                                id: stageCol
                                width: parent.width - 12
                                spacing: 12

                                Repeater {
                                    model: Content.stages
                                    delegate: RowLayout {
                                        width: stageCol.width
                                        spacing: 12
                                        Rectangle {
                                            width: 30
                                            height: 30
                                            radius: 9
                                            color: Theme.alpha(modelData.color ? modelData.color : Theme.accent, 0.14)
                                            Text {
                                                anchors.centerIn: parent
                                                text: String(modelData.number || "")
                                                color: modelData.color ? modelData.color : Theme.accent
                                                font.family: Theme.mono
                                                font.pixelSize: 12
                                                font.weight: Font.Bold
                                            }
                                        }
                                        ColumnLayout {
                                            Layout.preferredWidth: 190
                                            spacing: 0
                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.title || ""
                                                color: Theme.text
                                                font.family: Theme.sans
                                                font.pixelSize: 13
                                                font.weight: Font.Medium
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                text: modelData.subtitle || ""
                                                color: Theme.textFaint
                                                font.family: Theme.sans
                                                font.pixelSize: 10
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                        }
                                        Meter {
                                            Layout.fillWidth: true
                                            thickness: 7
                                            value: modelData.lessons && modelData.lessons.length > 0
                                                   ? root.stageDoneCount(modelData) / modelData.lessons.length : 0
                                            color: modelData.color ? modelData.color : Theme.accent
                                        }
                                        Text {
                                            Layout.preferredWidth: 44
                                            horizontalAlignment: Text.AlignRight
                                            text: root.stageDoneCount(modelData) + "/" + (modelData.lessonCount || (modelData.lessons ? modelData.lessons.length : 0))
                                            color: Theme.textFaint
                                            font.family: Theme.mono
                                            font.pixelSize: 12
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Surface {
                Layout.preferredWidth: 330
                Layout.fillHeight: true
                padding: 18

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 10

                    Text {
                        text: "Recent activity"
                        color: Theme.text
                        font.family: Theme.sans
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                    }

                    Text {
                        visible: (Progress.recentActivity || []).length === 0
                        Layout.fillWidth: true
                        text: "Nothing yet. Complete a lesson, pass a knowledge check or solve an exercise and it will show up here."
                        color: Theme.textFaint
                        font.family: Theme.sans
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                        lineHeight: 1.4
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 8
                        model: Progress.recentActivity
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: RowLayout {
                            width: ListView.view.width - 10
                            spacing: 10
                            Rectangle {
                                width: 8
                                height: 8
                                radius: 4
                                color: root.kindColor(modelData.kind)
                                Layout.alignment: Qt.AlignTop
                                Layout.topMargin: 5
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.detail || modelData.kind || ""
                                    color: Theme.text
                                    font.family: Theme.sans
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: (modelData.kind || "") + (modelData.ref ? "  •  " + modelData.ref : "")
                                    color: Theme.textFaint
                                    font.family: Theme.mono
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                            }
                            Text {
                                text: modelData.day ? String(modelData.day).substring(5) : ""
                                color: Theme.textFaint
                                font.family: Theme.mono
                                font.pixelSize: 10
                            }
                        }
                    }
                }
            }
        }
    }
}
