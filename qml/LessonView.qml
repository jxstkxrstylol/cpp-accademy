import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import CppAcademy

Item {
    id: root
    property var lesson: ({})
    property bool completedFlag: false
    property bool hintRevealed: false
    property bool checksExpanded: true

    signal backRequested()
    signal openInPlayground(string code, string title, bool autoRun)
    signal openLessonRequested(string id)

    readonly property var prevLesson: (root.lesson && root.lesson.id) ? Content.adjacentLesson(root.lesson.id, -1) : ({})
    readonly property var nextLesson: (root.lesson && root.lesson.id) ? Content.adjacentLesson(root.lesson.id, 1) : ({})
    readonly property color stageTone: (root.lesson && root.lesson.stageColor) ? root.lesson.stageColor : Theme.accent
    readonly property var practicalInfo: (root.lesson && root.lesson.practical) ? root.lesson.practical : ({})
    readonly property bool hasPractical: root.practicalInfo.title !== undefined || root.practicalInfo.task !== undefined

    function escapeHtml(s) {
        return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    }

    function accentHex() {
        function h(v) {
            var s = Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16)
            return s.length < 2 ? "0" + s : s
        }
        return "#" + h(Theme.accent.r) + h(Theme.accent.g) + h(Theme.accent.b)
    }

    function rich(text) {
        if (text === undefined || text === null)
            return ""
        var codes = []
        var s = String(text).replace(/<code>([\s\S]*?)<\/code>/g, function(m, inner) {
            codes.push(root.escapeHtml(inner))
            return "\u0001" + (codes.length - 1) + "\u0001"
        })
        s = s.replace(/&(?!(amp|lt|gt|quot|#\d+);)/g, "&amp;")
        s = s.replace(/<[^>]+>/g, function(tag) {
            if (/^<(\/?)(p|b|i|sup|ul|li|br)\s*\/?>$/.test(tag))
                return tag.toLowerCase()
            return root.escapeHtml(tag)
        })
        s = s.replace(/\n/g, "<br/>")
        var style = "font-family:'DejaVu Sans Mono'; color:" + root.accentHex() + ";"
        s = s.replace(/\u0001(\d+)\u0001/g, function(m, idx) {
            return '<span style="' + style + '">' + codes[Number(idx)] + "</span>"
        })
        return s
    }

    function shortTitle(t) {
        if (!t)
            return ""
        return t.length > 28 ? t.substring(0, 27) + "…" : t
    }

    function refreshCompletion() {
        completedFlag = root.lesson && root.lesson.id ? Progress.isLessonComplete(root.lesson.id) : false
    }

    function toggleComplete() {
        if (!root.lesson || !root.lesson.id)
            return
        Progress.setLessonComplete(root.lesson.id, !root.completedFlag)
        refreshCompletion()
    }

    onLessonChanged: {
        hintRevealed = false
        refreshCompletion()
    }

    Component.onCompleted: refreshCompletion()

    Connections {
        target: Progress
        function onStatsChanged() { root.refreshCompletion() }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: contentCol.height + 72
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
            id: contentCol
            x: Math.max(28, (flick.width - width) / 2)
            y: 24
            width: Math.min(flick.width - 56, 940)
            spacing: 18

            AppButton {
                text: "← All courses"
                variant: "ghost"
                small: true
                onClicked: root.backRequested()
            }

            Surface {
                width: parent.width
                padding: 22
                implicitHeight: headerCol.implicitHeight + 44

                ColumnLayout {
                    id: headerCol
                    anchors.fill: parent
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Badge {
                            text: root.lesson.stageTitle || ""
                            tone: root.stageTone
                        }
                        Badge {
                            text: "Lesson " + (root.lesson.lessonNumber !== undefined ? root.lesson.lessonNumber : "")
                            tone: Theme.textMuted
                        }
                        Badge {
                            text: (root.lesson.minutes || 10) + " min"
                            tone: Theme.info
                        }
                        Item { Layout.fillWidth: true }
                        Badge {
                            visible: root.completedFlag
                            text: "Completed"
                            tone: Theme.success
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.lesson.title || ""
                        color: Theme.text
                        font.family: Theme.sans
                        font.pixelSize: 26
                        font.weight: Font.DemiBold
                        wrapMode: Text.Wrap
                        lineHeight: 1.15
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.rich(root.lesson.summary || "")
                        textFormat: Text.RichText
                        color: Theme.textMuted
                        font.family: Theme.sans
                        font.pixelSize: 14
                        wrapMode: Text.Wrap
                        lineHeight: 1.4
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        AppButton {
                            text: root.completedFlag ? "✓ Completed" : "Mark as complete"
                            variant: root.completedFlag ? "success" : "primary"
                            onClicked: root.toggleComplete()
                        }
                        Item { Layout.fillWidth: true }
                    }
                }
            }

            Surface {
                width: parent.width
                padding: 18
                implicitHeight: objectivesCol.implicitHeight + 36

                ColumnLayout {
                    id: objectivesCol
                    anchors.fill: parent
                    spacing: 8

                    Text {
                        text: "What you will learn"
                        color: Theme.text
                        font.family: Theme.sans
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                    }

                    Repeater {
                        model: root.lesson.objectives || []
                        delegate: RowLayout {
                            Layout.fillWidth: true
                            spacing: 9
                            Rectangle {
                                width: 6
                                height: 6
                                radius: 3
                                color: Theme.accent
                                Layout.alignment: Qt.AlignTop
                                Layout.topMargin: 6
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

            Repeater {
                model: root.lesson.sections || []
                delegate: Rectangle {
                    width: contentCol.width
                    height: sectionCol.implicitHeight + 36
                    radius: Theme.radius
                    color: Theme.card
                    border.width: 1
                    border.color: Theme.borderSoft

                    ColumnLayout {
                        id: sectionCol
                        x: 20
                        y: 18
                        width: parent.width - 40
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            text: modelData.title || ""
                            color: Theme.text
                            font.family: Theme.sans
                            font.pixelSize: 17
                            font.weight: Font.DemiBold
                            wrapMode: Text.Wrap
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.rich(modelData.body || "")
                            textFormat: Text.RichText
                            color: Theme.textMuted
                            font.family: Theme.sans
                            font.pixelSize: 14
                            wrapMode: Text.Wrap
                            lineHeight: 1.45
                        }
                    }
                }
            }

            Rectangle {
                visible: root.lesson.code !== undefined && root.lesson.code.source !== undefined
                width: contentCol.width
                height: codeCol.implicitHeight
                color: "transparent"

                ColumnLayout {
                    id: codeCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: 8

                    Text {
                        text: "Example"
                        color: Theme.text
                        font.family: Theme.sans
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                    }
                    CodeBlock {
                        Layout.fillWidth: true
                        Layout.preferredHeight: implicitHeight
                        title: root.lesson.code && root.lesson.code.title ? root.lesson.code.title : "example.cpp"
                        code: root.lesson.code && root.lesson.code.source ? root.lesson.code.source : ""
                        runnable: !!(root.lesson.code && root.lesson.code.runnable)
                        maxCodeHeight: 440
                        onOpenRequested: function(autoRun) {
                            root.openInPlayground(root.lesson.code.source, root.lesson.code.title || "lesson.cpp", autoRun)
                        }
                    }
                }
            }

            Rectangle {
                visible: root.hasPractical
                width: contentCol.width
                height: practicalCol.implicitHeight + 36
                radius: Theme.radius
                color: Theme.card
                border.width: 1
                border.color: Theme.borderSoft

                ColumnLayout {
                    id: practicalCol
                    x: 20
                    y: 18
                    width: parent.width - 40
                    spacing: 9

                    RowLayout {
                        spacing: 8
                        Badge { text: "Practice"; tone: Theme.warning }
                        Text {
                            Layout.fillWidth: true
                            text: root.practicalInfo.title || ""
                            color: Theme.text
                            font.family: Theme.sans
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            wrapMode: Text.Wrap
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.rich(root.practicalInfo.body || "")
                        textFormat: Text.RichText
                        color: Theme.textMuted
                        font.family: Theme.sans
                        font.pixelSize: 14
                        wrapMode: Text.Wrap
                        lineHeight: 1.42
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: taskCol.implicitHeight + 24
                        radius: Theme.radiusSmall
                        color: Theme.cardAlt
                        border.width: 1
                        border.color: Theme.border

                        ColumnLayout {
                            id: taskCol
                            x: 14
                            y: 12
                            width: parent.width - 28
                            spacing: 5
                            Text {
                                text: "Your task"
                                color: Theme.accent
                                font.family: Theme.sans
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                            Text {
                                Layout.fillWidth: true
                                text: root.rich(root.practicalInfo.task || "")
                                textFormat: Text.RichText
                                color: Theme.text
                                font.family: Theme.sans
                                font.pixelSize: 14
                                wrapMode: Text.Wrap
                                lineHeight: 1.4
                            }
                        }
                    }
                    RowLayout {
                        spacing: 10
                        AppButton {
                            small: true
                            variant: "ghost"
                            text: root.hintRevealed ? "Hide hint" : "Show hint"
                            onClicked: root.hintRevealed = !root.hintRevealed
                        }
                        Text {
                            visible: root.hintRevealed
                            Layout.fillWidth: true
                            text: root.rich(root.practicalInfo.hint || "")
                            textFormat: Text.RichText
                            color: Theme.warning
                            font.family: Theme.sans
                            font.pixelSize: 13
                            wrapMode: Text.Wrap
                            lineHeight: 1.35
                        }
                    }
                }
            }

            Rectangle {
                visible: root.lesson.checks !== undefined && root.lesson.checks.length > 0
                width: contentCol.width
                height: checksCol.implicitHeight
                color: "transparent"

                ColumnLayout {
                    id: checksCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: 10

                    Text {
                        text: "Knowledge check"
                        color: Theme.text
                        font.family: Theme.sans
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                    }
                    Repeater {
                        model: root.lesson.checks || []
                        delegate: KnowledgeCheck {
                            Layout.fillWidth: true
                            Layout.preferredHeight: implicitHeight
                            lessonId: root.lesson.id || ""
                            checkIndex: index
                            question: modelData.q || ""
                            options: modelData.options || []
                            answerIndex: modelData.answer !== undefined ? modelData.answer : 0
                            why: modelData.why || ""
                        }
                    }
                }
            }

            Surface {
                visible: root.lesson.summaryPoints !== undefined && root.lesson.summaryPoints.length > 0
                width: parent.width
                padding: 20
                implicitHeight: summaryCol.implicitHeight + 40

                ColumnLayout {
                    id: summaryCol
                    anchors.fill: parent
                    spacing: 8

                    Text {
                        text: "Summary"
                        color: Theme.text
                        font.family: Theme.sans
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                    }
                    Repeater {
                        model: root.lesson.summaryPoints || []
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

            RowLayout {
                width: parent.width
                spacing: 12

                AppButton {
                    visible: root.prevLesson && root.prevLesson.id !== undefined && String(root.prevLesson.id).length > 0
                    text: "← " + root.shortTitle(root.prevLesson.title)
                    onClicked: root.openLessonRequested(root.prevLesson.id)
                }
                Item { Layout.fillWidth: true }
                AppButton {
                    visible: root.nextLesson && root.nextLesson.id !== undefined && String(root.nextLesson.id).length > 0
                    variant: "primary"
                    text: root.shortTitle(root.nextLesson.title) + " →"
                    onClicked: root.openLessonRequested(root.nextLesson.id)
                }
            }
        }
    }
}
