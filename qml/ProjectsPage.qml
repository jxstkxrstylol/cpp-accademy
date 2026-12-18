import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import CppAcademy

Item {
    id: root
    property var app
    property int levelFilter: 0
    property var filteredProjects: []
    property int selectedIndex: 0
    property int statsVersion: 0
    property bool hintsRevealed: false

    readonly property var currentProject: (filteredProjects.length > 0 && selectedIndex >= 0 && selectedIndex < filteredProjects.length)
                                          ? filteredProjects[selectedIndex] : ({})

    function levelTone(level) {
        if (level === "Beginner") return Theme.success
        if (level === "Intermediate") return Theme.info
        return Theme.warning
    }

    function stageTitle(stageId) {
        var st = Content.stage(stageId || "")
        return st && st.title ? st.title : (stageId || "")
    }

    function stageColor(stageId) {
        var st = Content.stage(stageId || "")
        return st && st.color ? st.color : Theme.accent
    }

    function isDone(id) {
        var tick = root.statsVersion
        if (tick < 0)
            return false
        return Progress.isProjectComplete(id)
    }

    function lessonTitle(id) {
        var l = Content.lesson(id)
        return l && l.title ? l.title : id
    }

    function rebuild() {
        var tick = root.statsVersion
        if (tick < 0)
            return
        var wanted = ""
        if (root.levelFilter === 1) wanted = "Beginner"
        else if (root.levelFilter === 2) wanted = "Intermediate"
        else if (root.levelFilter === 3) wanted = "Advanced"
        var list = []
        var source = Content.projects || []
        var previousId = root.currentProject && root.currentProject.id ? root.currentProject.id : ""
        for (var i = 0; i < source.length; ++i) {
            if (wanted.length === 0 || source[i].level === wanted)
                list.push(source[i])
        }
        var newIndex = 0
        for (var j = 0; j < list.length; ++j) {
            if (list[j].id === previousId) {
                newIndex = j
                break
            }
        }
        root.filteredProjects = list
        root.selectedIndex = list.length > 0 ? newIndex : -1
    }

    function toggleComplete() {
        var p = root.currentProject
        if (!p || p.id === undefined)
            return
        var now = !root.isDone(p.id)
        Progress.setProjectComplete(p.id, now)
        if (root.app)
            root.app.showToast(now ? "Project marked as complete." : "Project marked as not complete.", now ? "success" : "info")
    }

    Connections {
        target: Progress
        function onStatsChanged() {
            root.statsVersion += 1
            root.rebuild()
        }
    }

    onCurrentProjectChanged: hintsRevealed = false

    Component.onCompleted: rebuild()

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.pageMargin
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                spacing: 3
                Text {
                    text: "Projects"
                    color: Theme.text
                    font.family: Theme.sans
                    font.pixelSize: 26
                    font.weight: Font.DemiBold
                }
                Text {
                    text: "Thirteen guided builds that turn lessons into working programs, from a guessing game and array visualizer to a freestanding kernel hello."
                    color: Theme.textMuted
                    font.family: Theme.sans
                    font.pixelSize: 14
                }
            }
            Item { Layout.fillWidth: true }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 14

            Surface {
                Layout.preferredWidth: 330
                Layout.fillHeight: true
                padding: 12

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8

                    ComboBox {
                        Layout.fillWidth: true
                        model: ["All levels", "Beginner", "Intermediate", "Advanced"]
                        currentIndex: 0
                        palette.base: Theme.card
                        palette.text: Theme.text
                        palette.window: Theme.card
                        palette.windowText: Theme.text
                        palette.button: Theme.cardAlt
                        palette.buttonText: Theme.text
                        palette.highlight: Theme.accent
                        palette.highlightedText: "#0A0D13"
                        onActivated: function(index) {
                            root.levelFilter = index
                            root.rebuild()
                        }
                    }

                    Text {
                        text: root.filteredProjects.length + (root.filteredProjects.length === 1 ? " project" : " projects")
                        color: Theme.textFaint
                        font.family: Theme.sans
                        font.pixelSize: 12
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 6
                        model: root.filteredProjects
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            id: projCard
                            readonly property bool selected: root.selectedIndex === index
                            readonly property bool done: root.isDone(modelData.id)
                            width: ListView.view.width - 10
                            height: 72
                            radius: Theme.radiusSmall
                            color: selected ? Theme.accentSoft : projMouse.containsMouse ? Theme.cardAlt : "transparent"
                            border.width: 1
                            border.color: selected ? Theme.accentBorder : "transparent"

                            Column {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 12
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4

                                RowLayout {
                                    width: parent.width
                                    spacing: 6
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.title || ""
                                        color: projCard.selected ? Theme.text : Theme.textMuted
                                        font.family: Theme.sans
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        visible: projCard.done
                                        text: "✓"
                                        color: Theme.success
                                        font.family: Theme.sans
                                        font.pixelSize: 13
                                        font.weight: Font.Bold
                                    }
                                }
                                RowLayout {
                                    width: parent.width
                                    spacing: 6
                                    Text {
                                        text: modelData.level || ""
                                        color: root.levelTone(modelData.level || "")
                                        font.family: Theme.sans
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: "•  " + (modelData.estimatedTime || "")
                                        color: Theme.textFaint
                                        font.family: Theme.sans
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            MouseArea {
                                id: projMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectedIndex = index
                            }
                        }
                    }
                }
            }

            Flickable {
                id: detailFlick
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: detailCol.height + 20
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                Column {
                    id: detailCol
                    width: Math.min(detailFlick.width - 14, 880)
                    spacing: 12

                    Text {
                        visible: root.currentProject.id === undefined
                        width: parent.width
                        text: "No projects match this level filter."
                        color: Theme.textFaint
                        font.family: Theme.sans
                        font.pixelSize: 14
                        horizontalAlignment: Text.AlignHCenter
                        topPadding: 40
                    }

                    Surface {
                        visible: root.currentProject.id !== undefined
                        width: parent.width
                        padding: 20
                        implicitHeight: projHeader.implicitHeight + 40

                        ColumnLayout {
                            id: projHeader
                            anchors.fill: parent
                            spacing: 9

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 7
                                Badge {
                                    text: root.currentProject.level || ""
                                    tone: root.levelTone(root.currentProject.level || "")
                                }
                                Badge {
                                    text: root.stageTitle(root.currentProject.stage || "")
                                    tone: root.stageColor(root.currentProject.stage || "")
                                }
                                Badge {
                                    text: root.currentProject.estimatedTime || ""
                                    tone: Theme.textMuted
                                }
                                Item { Layout.fillWidth: true }
                                Badge {
                                    visible: root.isDone(root.currentProject.id || "")
                                    text: "Completed"
                                    tone: Theme.success
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.currentProject.title || ""
                                color: Theme.text
                                font.family: Theme.sans
                                font.pixelSize: 22
                                font.weight: Font.DemiBold
                                wrapMode: Text.Wrap
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.currentProject.summary || ""
                                color: Theme.accent
                                font.family: Theme.sans
                                font.pixelSize: 14
                                font.weight: Font.Medium
                                wrapMode: Text.Wrap
                                lineHeight: 1.35
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.currentProject.description || ""
                                color: Theme.textMuted
                                font.family: Theme.sans
                                font.pixelSize: 14
                                wrapMode: Text.Wrap
                                lineHeight: 1.42
                            }

                            RowLayout {
                                Layout.topMargin: 4
                                spacing: 10
                                AppButton {
                                    variant: root.isDone(root.currentProject.id || "") ? "success" : "primary"
                                    text: root.isDone(root.currentProject.id || "") ? "✓ Completed — undo" : "Mark project complete"
                                    onClicked: root.toggleComplete()
                                }
                            }
                        }
                    }

                    Surface {
                        visible: root.currentProject.id !== undefined
                        width: parent.width
                        padding: 18
                        implicitHeight: reqCol.implicitHeight + 36

                        ColumnLayout {
                            id: reqCol
                            anchors.fill: parent
                            spacing: 7
                            Text {
                                text: "Requirements"
                                color: Theme.text
                                font.family: Theme.sans
                                font.pixelSize: 15
                                font.weight: Font.DemiBold
                            }
                            Repeater {
                                model: root.currentProject.requirements || []
                                delegate: RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 9
                                    Text {
                                        text: "•"
                                        color: Theme.accent
                                        font.family: Theme.sans
                                        font.pixelSize: 14
                                        font.weight: Font.Bold
                                        Layout.alignment: Qt.AlignTop
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData
                                        color: Theme.textMuted
                                        font.family: Theme.sans
                                        font.pixelSize: 14
                                        wrapMode: Text.Wrap
                                        lineHeight: 1.35
                                    }
                                }
                            }
                        }
                    }

                    Surface {
                        visible: root.currentProject.id !== undefined
                        width: parent.width
                        padding: 18
                        implicitHeight: conCol.implicitHeight + 36

                        ColumnLayout {
                            id: conCol
                            anchors.fill: parent
                            spacing: 7
                            Text {
                                text: "Constraints"
                                color: Theme.text
                                font.family: Theme.sans
                                font.pixelSize: 15
                                font.weight: Font.DemiBold
                            }
                            Repeater {
                                model: root.currentProject.constraints || []
                                delegate: RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 9
                                    Text {
                                        text: "—"
                                        color: Theme.warning
                                        font.family: Theme.sans
                                        font.pixelSize: 13
                                        font.weight: Font.Bold
                                        Layout.alignment: Qt.AlignTop
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData
                                        color: Theme.textMuted
                                        font.family: Theme.sans
                                        font.pixelSize: 14
                                        wrapMode: Text.Wrap
                                        lineHeight: 1.35
                                    }
                                }
                            }
                        }
                    }

                    Surface {
                        visible: root.currentProject.id !== undefined
                        width: parent.width
                        padding: 18
                        implicitHeight: accCol.implicitHeight + 36

                        ColumnLayout {
                            id: accCol
                            anchors.fill: parent
                            spacing: 7
                            Text {
                                text: "Acceptance criteria"
                                color: Theme.text
                                font.family: Theme.sans
                                font.pixelSize: 15
                                font.weight: Font.DemiBold
                            }
                            Repeater {
                                model: root.currentProject.acceptance || []
                                delegate: RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 9
                                    Text {
                                        text: "☐"
                                        color: Theme.success
                                        font.family: Theme.sans
                                        font.pixelSize: 14
                                        Layout.alignment: Qt.AlignTop
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData
                                        color: Theme.textMuted
                                        font.family: Theme.sans
                                        font.pixelSize: 14
                                        wrapMode: Text.Wrap
                                        lineHeight: 1.35
                                    }
                                }
                            }
                        }
                    }

                    Surface {
                        visible: root.currentProject.id !== undefined && root.currentProject.hints !== undefined && root.currentProject.hints.length > 0
                        width: parent.width
                        padding: 18
                        implicitHeight: hintCol.implicitHeight + 36

                        ColumnLayout {
                            id: hintCol
                            anchors.fill: parent
                            spacing: 7
                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    Layout.fillWidth: true
                                    text: "Hints"
                                    color: Theme.text
                                    font.family: Theme.sans
                                    font.pixelSize: 15
                                    font.weight: Font.DemiBold
                                }
                                AppButton {
                                    small: true
                                    variant: "ghost"
                                    text: root.hintsRevealed ? "Hide hints" : "Show hints (" + ((root.currentProject.hints || []).length) + ")"
                                    onClicked: root.hintsRevealed = !root.hintsRevealed
                                }
                            }
                            Repeater {
                                model: root.hintsRevealed && root.currentProject.hints !== undefined ? root.currentProject.hints : []
                                delegate: RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 9
                                    Text {
                                        text: "•"
                                        color: Theme.warning
                                        font.family: Theme.sans
                                        font.pixelSize: 14
                                        font.weight: Font.Bold
                                        Layout.alignment: Qt.AlignTop
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData
                                        color: Theme.textMuted
                                        font.family: Theme.sans
                                        font.pixelSize: 14
                                        wrapMode: Text.Wrap
                                        lineHeight: 1.35
                                    }
                                }
                            }
                        }
                    }

                    Surface {
                        visible: root.currentProject.id !== undefined && root.currentProject.lessons !== undefined && root.currentProject.lessons.length > 0
                        width: parent.width
                        padding: 18
                        implicitHeight: lessonsCol.implicitHeight + 36

                        ColumnLayout {
                            id: lessonsCol
                            anchors.fill: parent
                            spacing: 8
                            Text {
                                text: "Related lessons"
                                color: Theme.text
                                font.family: Theme.sans
                                font.pixelSize: 15
                                font.weight: Font.DemiBold
                            }
                            Flow {
                                Layout.fillWidth: true
                                spacing: 8
                                Repeater {
                                    model: root.currentProject.lessons || []
                                    delegate: AppButton {
                                        small: true
                                        text: root.lessonTitle(modelData)
                                        onClicked: root.app.openLesson(modelData)
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        visible: root.currentProject.id !== undefined && root.currentProject.starter !== undefined && root.currentProject.starter.length > 0
                        width: parent.width
                        height: starterCol.implicitHeight
                        color: "transparent"

                        ColumnLayout {
                            id: starterCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            spacing: 8
                            Text {
                                text: "Starter code"
                                color: Theme.text
                                font.family: Theme.sans
                                font.pixelSize: 15
                                font.weight: Font.DemiBold
                            }
                            CodeBlock {
                                Layout.fillWidth: true
                                Layout.preferredHeight: implicitHeight
                                title: "starter.cpp"
                                code: root.currentProject.starter || ""
                                runnable: false
                                maxCodeHeight: 300
                                onOpenRequested: function(autoRun) {
                                    root.app.openInPlayground(root.currentProject.starter || "", (root.currentProject.title || "project") + " starter.cpp", autoRun)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
