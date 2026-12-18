import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import CppAcademy

Item {
    id: root
    property var app
    property int statsVersion: 0
    property var heatmap: []
    readonly property var currentStage: {
        var tick = root.statsVersion
        if (tick < 0)
            return ({})
        var list = Content.allLessons || []
        for (var i = 0; i < list.length; ++i) {
            if (!Progress.isLessonComplete(list[i].id))
                return Content.stage(list[i].stageId || "") || ({})
        }
        return ({})
    }

    function currentStageLabel() {
        var stage = root.currentStage
        if (!stage || stage.id === undefined)
            return ""
        return "Current stage: " + (stage.number !== undefined ? stage.number + " — " : "") + (stage.title || "")
    }

    function refresh() {
        heatmap = Progress.activityHeatmap(84)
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

    function heatItem(index) {
        var list = root.heatmap
        if (list && index >= 0 && index < list.length)
            return list[index]
        return { day: "", count: 0 }
    }

    function heatCount(index) {
        var it = heatItem(index)
        return it.count || 0
    }

    function heatColor(index) {
        var c = heatCount(index)
        if (c <= 0) return Theme.cardAlt
        if (c === 1) return Theme.alpha(Theme.accent, 0.30)
        if (c <= 3) return Theme.alpha(Theme.accent, 0.55)
        if (c <= 6) return Theme.alpha(Theme.accent, 0.78)
        return Theme.accent
    }

    function activeDayCount() {
        var count = 0
        var days = root.heatmap || []
        for (var i = 0; i < days.length; ++i) {
            if ((days[i].count || 0) > 0)
                ++count
        }
        return count
    }

    function kindColor(kind) {
        if (kind === "lesson") return Theme.accent
        if (kind === "exercise") return Theme.success
        if (kind === "project") return Theme.warning
        if (kind === "check") return Theme.info
        return Theme.textMuted
    }

    function folderUrl() {
        var path = Progress.databasePath || ""
        var slash = path.lastIndexOf("/")
        var dir = slash > 0 ? path.substring(0, slash) : path
        return "file://" + dir
    }

    function handleResult(error, okMessage) {
        if (error === undefined || error === null || String(error).length === 0)
            root.app.showToast(okMessage, "success")
        else
            root.app.showToast(String(error), "danger")
    }

    function performReset() {
        var err = Progress.resetProgress()
        handleResult(err, "All progress has been reset.")
    }

    Connections {
        target: Progress
        function onStatsChanged() {
            root.statsVersion += 1
            root.refresh()
        }
    }

    Component.onCompleted: refresh()

    FileDialog {
        id: exportDialog
        title: "Export progress as JSON"
        fileMode: FileDialog.SaveFile
        nameFilters: ["JSON files (*.json)"]
        defaultSuffix: "json"
        currentFolder: root.folderUrl()
        onAccepted: root.handleResult(Progress.exportJson(selectedFile), "Progress exported.")
    }

    FileDialog {
        id: backupDialog
        title: "Back up progress database"
        fileMode: FileDialog.SaveFile
        nameFilters: ["SQLite database (*.db *.sqlite)"]
        defaultSuffix: "db"
        currentFolder: root.folderUrl()
        onAccepted: root.handleResult(Progress.backupDatabase(selectedFile), "Database backup created.")
    }

    FileDialog {
        id: importDialog
        title: "Import progress from JSON"
        fileMode: FileDialog.OpenFile
        nameFilters: ["JSON files (*.json)"]
        currentFolder: root.folderUrl()
        onAccepted: root.handleResult(Progress.importJson(selectedFile), "Progress imported.")
    }

    Dialog {
        id: resetDialog
        title: "Reset all progress?"
        modal: true
        anchors.centerIn: parent
        width: 440
        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: root.performReset()
        Text {
            width: 380
            text: "This permanently deletes lesson completions, knowledge-check answers, exercise attempts, completed projects and activity history. Saved snippets are kept. Consider exporting a backup first."
            color: Theme.text
            font.family: Theme.sans
            font.pixelSize: 14
            wrapMode: Text.Wrap
            lineHeight: 1.4
        }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: pageCol.height + 48
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
            id: pageCol
            x: Math.max(28, (flick.width - width) / 2)
            y: 24
            width: Math.min(flick.width - 56, 1000)
            spacing: 14

            RowLayout {
                width: parent.width
                ColumnLayout {
                    spacing: 3
                    Text {
                        text: "Progress"
                        color: Theme.text
                        font.family: Theme.sans
                        font.pixelSize: 26
                        font.weight: Font.DemiBold
                    }
                    Text {
                        text: "Everything you have completed is stored locally in SQLite on this machine."
                        color: Theme.textMuted
                        font.family: Theme.sans
                        font.pixelSize: 14
                    }
                }
                Item { Layout.fillWidth: true }
            }

            RowLayout {
                width: pageCol.width
                spacing: 14
                StatCard {
                    Layout.fillWidth: true
                    label: "Lessons completed"
                    value: Progress.lessonsCompleted + " / " + Content.lessonCount
                    hint: Math.round(Content.lessonCount > 0 ? 100 * Progress.lessonsCompleted / Content.lessonCount : 0) + "% of the course"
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
                    hint: "From small games to kernel prep"
                    tone: Theme.warning
                }
                StatCard {
                    Layout.fillWidth: true
                    label: "Current streak"
                    value: Progress.streakDays + (Progress.streakDays === 1 ? " day" : " days")
                    hint: Progress.totalAttempts > 0
                          ? (Progress.totalAttempts - Progress.totalMistakes) + " correct exercise answers"
                          : "Answer questions or solve exercises daily"
                    tone: Theme.info
                }
            }

            Surface {
                width: pageCol.width
                padding: 20
                implicitHeight: stageInner.implicitHeight + 40

                ColumnLayout {
                    id: stageInner
                    anchors.fill: parent
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text {
                            text: "Stage progress"
                            color: Theme.text
                            font.family: Theme.sans
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                        }
                        Item { Layout.fillWidth: true }
                        Badge {
                            objectName: "progressCurrentStageBadge"
                            visible: root.currentStage && root.currentStage.id !== undefined
                            text: root.currentStageLabel()
                            tone: root.currentStage && root.currentStage.color ? root.currentStage.color : Theme.accent
                        }
                        Badge {
                            visible: !(root.currentStage && root.currentStage.id !== undefined)
                            text: "All stages complete"
                            tone: Theme.success
                        }
                    }

                    Repeater {
                        model: Content.stages
                        delegate: RowLayout {
                            Layout.fillWidth: true
                            spacing: 12
                            Text {
                                Layout.preferredWidth: 28
                                text: String(modelData.number || "")
                                color: modelData.color ? modelData.color : Theme.accent
                                font.family: Theme.mono
                                font.pixelSize: 12
                                font.weight: Font.Bold
                            }
                            Text {
                                Layout.preferredWidth: 230
                                text: modelData.title || ""
                                color: Theme.text
                                font.family: Theme.sans
                                font.pixelSize: 14
                                elide: Text.ElideRight
                            }
                            Meter {
                                Layout.fillWidth: true
                                thickness: 7
                                value: modelData.lessons && modelData.lessons.length > 0
                                       ? root.stageDoneCount(modelData) / modelData.lessons.length : 0
                                color: modelData.color ? modelData.color : Theme.accent
                            }
                            Text {
                                Layout.preferredWidth: 90
                                horizontalAlignment: Text.AlignRight
                                text: root.stageDoneCount(modelData) + " / " + (modelData.lessonCount || 0)
                                color: Theme.textFaint
                                font.family: Theme.mono
                                font.pixelSize: 12
                            }
                        }
                    }
                }
            }

            Surface {
                width: pageCol.width
                padding: 20
                implicitHeight: heatInner.implicitHeight + 40

                ColumnLayout {
                    id: heatInner
                    anchors.fill: parent
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text {
                            text: "Activity — last 12 weeks"
                            color: Theme.text
                            font.family: Theme.sans
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: root.activeDayCount() + " active " + (root.activeDayCount() === 1 ? "day" : "days")
                            color: Theme.textFaint
                            font.family: Theme.sans
                            font.pixelSize: 12
                        }
                    }

                    Row {
                        spacing: 4
                        Repeater {
                            model: 12
                            delegate: Column {
                                id: weekColumn
                                property int week: index
                                spacing: 4
                                Repeater {
                                    model: 7
                                    delegate: Rectangle {
                                        id: heatCell
                                        readonly property int dayIndex: weekColumn.week * 7 + index
                                        readonly property var dayInfo: root.heatItem(dayIndex)
                                        width: 18
                                        height: 18
                                        radius: 4
                                        color: root.heatColor(dayIndex)
                                        border.width: dayInfo.isToday === true ? 1 : 0
                                        border.color: Theme.text

                                        MouseArea {
                                            id: heatMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                        }
                                        ToolTip.visible: heatMouse.containsMouse
                                        ToolTip.delay: 200
                                        ToolTip.text: (heatCell.dayInfo.day || "") + ": "
                                                      + (heatCell.dayInfo.count || 0)
                                                      + ((heatCell.dayInfo.count || 0) === 1 ? " activity" : " activities")
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        spacing: 5
                        Text {
                            text: "Less"
                            color: Theme.textFaint
                            font.family: Theme.sans
                            font.pixelSize: 11
                        }
                        Repeater {
                            model: [Theme.cardAlt, Theme.alpha(Theme.accent, 0.30), Theme.alpha(Theme.accent, 0.55),
                                    Theme.alpha(Theme.accent, 0.78), Theme.accent]
                            delegate: Rectangle {
                                width: 13
                                height: 13
                                radius: 3
                                color: modelData
                            }
                        }
                        Text {
                            text: "More"
                            color: Theme.textFaint
                            font.family: Theme.sans
                            font.pixelSize: 11
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: "Each square is one day, oldest on the left."
                            color: Theme.textFaint
                            font.family: Theme.sans
                            font.pixelSize: 11
                        }
                    }
                }
            }

            Surface {
                width: pageCol.width
                padding: 20
                implicitHeight: recentInner.implicitHeight + 40

                ColumnLayout {
                    id: recentInner
                    anchors.fill: parent
                    spacing: 8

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
                        text: "No activity recorded yet."
                        color: Theme.textFaint
                        font.family: Theme.sans
                        font.pixelSize: 12
                    }

                    Repeater {
                        model: Progress.recentActivity
                        delegate: RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            Rectangle {
                                width: 8
                                height: 8
                                radius: 4
                                color: root.kindColor(modelData.kind)
                            }
                            Text {
                                text: modelData.detail || modelData.kind || ""
                                color: Theme.text
                                font.family: Theme.sans
                                font.pixelSize: 13
                            }
                            Text {
                                Layout.fillWidth: true
                                text: (modelData.kind || "") + (modelData.ref ? "  •  " + modelData.ref : "")
                                color: Theme.textFaint
                                font.family: Theme.mono
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                            Text {
                                text: modelData.ts ? String(modelData.ts).substring(0, 16).replace("T", " ") : ""
                                color: Theme.textFaint
                                font.family: Theme.mono
                                font.pixelSize: 11
                            }
                        }
                    }
                }
            }

            Surface {
                width: pageCol.width
                padding: 20
                implicitHeight: dataInner.implicitHeight + 40

                ColumnLayout {
                    id: dataInner
                    anchors.fill: parent
                    spacing: 10

                    Text {
                        text: "Your data"
                        color: Theme.text
                        font.family: Theme.sans
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Database: " + (Progress.databasePath || "unavailable")
                        color: Theme.textFaint
                        font.family: Theme.mono
                        font.pixelSize: 12
                        wrapMode: Text.WrapAnywhere
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 8
                        AppButton {
                            text: "Export JSON…"
                            onClicked: exportDialog.open()
                        }
                        AppButton {
                            text: "Backup database…"
                            onClicked: backupDialog.open()
                        }
                        AppButton {
                            text: "Import JSON…"
                            onClicked: importDialog.open()
                        }
                        AppButton {
                            text: "Open data folder"
                            variant: "ghost"
                            onClicked: Progress.openDataFolder()
                        }
                        AppButton {
                            text: "Reset progress…"
                            variant: "danger"
                            onClicked: resetDialog.open()
                        }
                    }
                }
            }
        }
    }
}
