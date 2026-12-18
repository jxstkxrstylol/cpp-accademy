import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import CppAcademy

Item {
    id: root
    property var app

    property var stageModel: [{ text: "All stages" }]
    property int stageFilter: 0
    property int typeFilter: 0
    property int statusFilter: 0

    property var filteredItems: []
    property int selectedIndex: 0
    property string activeId: ""
    property var drafts: ({})
    property string resultExerciseId: ""
    property int statsVersion: 0

    property bool submitted: false
    property int selectedOption: -1
    property int hintsRevealed: 0
    property bool solutionRevealed: false
    property bool runningTests: false
    property var stats: ({ attempts: 0, mistakes: 0, completed: false, accuracy: 0 })

    readonly property var currentExercise: (filteredItems.length > 0 && selectedIndex >= 0 && selectedIndex < filteredItems.length)
                                           ? filteredItems[selectedIndex] : ({})
    readonly property bool isCode: currentExercise && currentExercise.id !== undefined && currentExercise.type === "code"
    readonly property int hintCount: currentExercise && currentExercise.hints ? currentExercise.hints.length : 0

    function typeForIndex(i) {
        if (i === 1) return "mcq"
        if (i === 2) return "predict"
        if (i === 3) return "bug"
        if (i === 4) return "code"
        return ""
    }

    function typeLabel(type) {
        if (type === "mcq") return "Multiple choice"
        if (type === "predict") return "Predict output"
        if (type === "bug") return "Find the bug"
        return "Code"
    }

    function typeTone(type) {
        if (type === "mcq") return Theme.accent
        if (type === "predict") return Theme.info
        if (type === "bug") return Theme.warning
        return Theme.success
    }

    function difficultyTone(d) {
        if (d === "easy") return Theme.success
        if (d === "medium") return Theme.warning
        return Theme.danger
    }

    function solvedFor(id) {
        var tick = root.statsVersion
        if (tick < 0)
            return false
        return Progress.exerciseStats(id).completed === true
    }

    function stageTitle(stageId) {
        var st = Content.stage(stageId || "")
        return st && st.title ? st.title : (stageId || "")
    }

    function stageColor(stageId) {
        var st = Content.stage(stageId || "")
        return st && st.color ? st.color : Theme.accent
    }

    function buildStageModel() {
        var out = [{ text: "All stages" }]
        var stages = Content.stages || []
        for (var i = 0; i < stages.length; ++i)
            out.push({ text: stages[i].title || stages[i].id })
        return out
    }

    function rebuild() {
        var tick = root.statsVersion
        if (tick < 0)
            return
        var list = []
        var source = Content.exercises || []
        var wantedType = root.typeForIndex(root.typeFilter)
        var stageId = ""
        if (root.stageFilter > 0 && root.stageFilter <= (Content.stages || []).length)
            stageId = Content.stages[root.stageFilter - 1].id
        for (var i = 0; i < source.length; ++i) {
            var e = source[i]
            if (stageId.length > 0 && e.stage !== stageId)
                continue
            if (wantedType.length > 0 && e.type !== wantedType)
                continue
            if (root.statusFilter !== 0) {
                var st = Progress.exerciseStats(e.id)
                if (root.statusFilter === 1 && st.completed)
                    continue
                if (root.statusFilter === 2 && !st.completed)
                    continue
            }
            list.push(e)
        }
        var previousId = root.activeId
        root.filteredItems = list
        var newIndex = -1
        for (var j = 0; j < list.length; ++j) {
            if (list[j].id === previousId) {
                newIndex = j
                break
            }
        }
        if (newIndex < 0 && list.length > 0)
            newIndex = 0
        root.selectedIndex = newIndex
        root.syncExercise()
    }

    function syncExercise() {
        var ex = root.currentExercise
        var id = ex && ex.id !== undefined ? ex.id : ""
        if (id === root.activeId)
            return
        root.activeId = id
        root.loadSelection()
    }

    function loadSelection() {
        submitted = false
        selectedOption = -1
        hintsRevealed = 0
        solutionRevealed = false
        var ex = root.currentExercise
        if (!ex || ex.id === undefined) {
            refreshStats()
            return
        }
        if (ex.type === "code") {
            var draft = root.drafts[ex.id]
            codeEditor.text = draft !== undefined ? draft : (ex.starter || "")
        }
        refreshStats()
    }

    function refreshStats() {
        var ex = root.currentExercise
        if (!ex || ex.id === undefined) {
            root.stats = { attempts: 0, mistakes: 0, completed: false, accuracy: 0 }
            return
        }
        var tick = root.statsVersion
        if (tick < 0)
            return
        root.stats = Progress.exerciseStats(ex.id)
    }

    function submitChoice() {
        var ex = root.currentExercise
        if (!ex || ex.id === undefined || root.submitted || root.selectedOption < 0)
            return
        root.submitted = true
        var ok = root.selectedOption === (ex.answerIndex !== undefined ? ex.answerIndex : -1)
        Progress.recordExercise(ex.id, ok, !ok)
        if (ok && root.app)
            root.app.showToast("Correct!", "success")
        root.refreshStats()
    }

    function retryChoice() {
        root.submitted = false
        root.selectedOption = -1
    }

    function runTests() {
        var ex = root.currentExercise
        if (!ex || ex.id === undefined || ex.type !== "code" || Compiler.busy)
            return
        root.drafts[ex.id] = codeEditor.text
        root.resultExerciseId = ex.id
        var tests = []
        var source = ex.tests || []
        for (var i = 0; i < source.length; ++i) {
            tests.push({
                name: source[i].name || ("Test " + (i + 1)),
                input: source[i].input || "",
                expected: source[i].expected || "",
                visible: source[i].visible !== false
            })
        }
        root.runningTests = true
        Compiler.runTests(codeEditor.text, tests)
    }

    function resetStarter() {
        var ex = root.currentExercise
        if (!ex || ex.id === undefined)
            return
        codeEditor.text = ex.starter || ""
        root.drafts[ex.id] = codeEditor.text
    }

    function showNextHint() {
        if (root.hintsRevealed < root.hintCount)
            root.hintsRevealed += 1
    }

    function visibleHints() {
        var list = root.currentExercise && root.currentExercise.hints ? root.currentExercise.hints : []
        var shown = Math.max(0, Math.min(root.hintsRevealed, list.length))
        return list.slice(0, shown)
    }

    function visibleResults() {
        if (!root.currentExercise || root.currentExercise.id === undefined)
            return []
        if (root.activeId !== root.resultExerciseId)
            return []
        return Compiler.testResults || []
    }

    function diagnosticsText() {
        if (root.activeId !== root.resultExerciseId)
            return ""
        if (Compiler.busy)
            return ""
        if ((Compiler.testResults || []).length > 0)
            return ""
        return Compiler.diagnostics || ""
    }

    function optionLetter(i) {
        return String.fromCharCode(65 + i)
    }

    Connections {
        target: Progress
        function onStatsChanged() {
            root.statsVersion += 1
            root.rebuild()
            root.refreshStats()
        }
    }

    Connections {
        target: Compiler
        function onTestsFinished(allPassed) {
            root.runningTests = false
            if (root.resultExerciseId.length === 0)
                return
            Progress.recordExercise(root.resultExerciseId, allPassed, !allPassed)
            if (root.app) {
                if (allPassed)
                    root.app.showToast("All tests passed!", "success")
                else
                    root.app.showToast(Compiler.statusMessage.length > 0 ? Compiler.statusMessage : "Some tests failed.", "danger")
            }
            root.refreshStats()
        }
    }

    onCurrentExerciseChanged: syncExercise()

    Component.onCompleted: {
        root.stageModel = buildStageModel()
        root.rebuild()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.pageMargin
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
                spacing: 3
                Text {
                    text: "Exercises"
                    color: Theme.text
                    font.family: Theme.sans
                    font.pixelSize: 26
                    font.weight: Font.DemiBold
                }
                Text {
                    text: Content.exerciseCount + " exercises across seven stages: multiple choice, output prediction, debugging and coding challenges."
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
                        id: stageBox
                        Layout.fillWidth: true
                        model: root.stageModel
                        textRole: "text"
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
                            root.stageFilter = index
                            root.rebuild()
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        ComboBox {
                            id: typeBox
                            Layout.fillWidth: true
                            model: ["All types", "Multiple choice", "Predict output", "Find the bug", "Code exercise"]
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
                                root.typeFilter = index
                                root.rebuild()
                            }
                        }
                        ComboBox {
                            id: statusBox
                            Layout.preferredWidth: 120
                            model: ["All statuses", "Unsolved", "Solved"]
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
                                root.statusFilter = index
                                root.rebuild()
                            }
                        }
                    }

                    Text {
                        text: root.filteredItems.length + (root.filteredItems.length === 1 ? " exercise" : " exercises")
                        color: Theme.textFaint
                        font.family: Theme.sans
                        font.pixelSize: 12
                    }

                    Text {
                        visible: root.filteredItems.length === 0
                        Layout.fillWidth: true
                        text: "No exercises match these filters."
                        color: Theme.textFaint
                        font.family: Theme.sans
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 6
                        model: root.filteredItems
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            id: exCard
                            readonly property bool selected: root.selectedIndex === index
                            readonly property bool solved: root.solvedFor(modelData.id)
                            width: ListView.view.width - 10
                            height: 68
                            radius: Theme.radiusSmall
                            color: selected ? Theme.accentSoft : exMouse.containsMouse ? Theme.cardAlt : "transparent"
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
                                        color: selected ? Theme.text : Theme.textMuted
                                        font.family: Theme.sans
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        visible: exCard.solved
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
                                        text: root.typeLabel(modelData.type)
                                        color: root.typeTone(modelData.type)
                                        font.family: Theme.sans
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: "•  " + root.stageTitle(modelData.stage)
                                        color: Theme.textFaint
                                        font.family: Theme.sans
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            MouseArea {
                                id: exMouse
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
                        visible: root.currentExercise.id === undefined
                        width: parent.width
                        text: "Select an exercise from the list, or adjust the filters to see more."
                        color: Theme.textFaint
                        font.family: Theme.sans
                        font.pixelSize: 14
                        horizontalAlignment: Text.AlignHCenter
                        topPadding: 40
                    }

                    Surface {
                        visible: root.currentExercise.id !== undefined
                        width: parent.width
                        padding: 20
                        implicitHeight: exHeader.implicitHeight + 40

                        ColumnLayout {
                            id: exHeader
                            anchors.fill: parent
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 7
                                Badge {
                                    text: root.typeLabel(root.currentExercise.type || "")
                                    tone: root.typeTone(root.currentExercise.type || "")
                                }
                                Badge {
                                    text: root.currentExercise.difficulty || "easy"
                                    tone: root.difficultyTone(root.currentExercise.difficulty || "easy")
                                }
                                Badge {
                                    text: root.stageTitle(root.currentExercise.stage || "")
                                    tone: root.stageColor(root.currentExercise.stage || "")
                                }
                                Item { Layout.fillWidth: true }
                                Badge {
                                    visible: root.stats.completed === true
                                    text: "Solved"
                                    tone: Theme.success
                                }
                                Badge {
                                    visible: root.stats.completed !== true
                                    text: "Attempts: " + (root.stats.attempts || 0)
                                    tone: Theme.textMuted
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.currentExercise.title || ""
                                color: Theme.text
                                font.family: Theme.sans
                                font.pixelSize: 20
                                font.weight: Font.DemiBold
                                wrapMode: Text.Wrap
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.currentExercise.prompt || ""
                                color: Theme.text
                                font.family: Theme.sans
                                font.pixelSize: 14
                                wrapMode: Text.Wrap
                                lineHeight: 1.42
                            }
                        }
                    }

                    CodeBlock {
                        visible: !root.isCode && root.currentExercise.id !== undefined && root.currentExercise.code !== undefined
                        width: parent.width
                        title: "exercise.cpp"
                        code: !root.isCode && root.currentExercise.code !== undefined ? root.currentExercise.code : ""
                        runnable: false
                        maxCodeHeight: 300
                        onOpenRequested: function(autoRun) {
                            root.app.openInPlayground(root.currentExercise.code || "", (root.currentExercise.title || "exercise") + ".cpp", autoRun)
                        }
                    }

                    Rectangle {
                        visible: !root.isCode && root.currentExercise.id !== undefined
                        width: parent.width
                        height: optionsCol.implicitHeight
                        color: "transparent"

                        Column {
                            id: optionsCol
                            width: parent.width
                            spacing: 8

                            Repeater {
                                model: !root.isCode && root.currentExercise.options !== undefined ? root.currentExercise.options : []
                                delegate: Rectangle {
                                    id: optionRow
                                    readonly property bool isSelected: root.selectedOption === index
                                    readonly property bool isAnswer: (root.currentExercise.answerIndex !== undefined ? root.currentExercise.answerIndex : -1) === index
                                    readonly property bool showCorrect: root.submitted && isAnswer
                                    readonly property bool showWrong: root.submitted && isSelected && !isAnswer

                                    width: optionsCol.width
                                    height: Math.max(48, optionText.implicitHeight + 22)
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
                                            width: 26
                                            height: 26
                                            radius: 13
                                            Layout.alignment: Qt.AlignTop
                                            Layout.topMargin: 2
                                            color: optionRow.showCorrect ? Theme.alpha(Theme.success, 0.2)
                                                 : optionRow.showWrong ? Theme.alpha(Theme.danger, 0.2)
                                                 : optionRow.isSelected ? Theme.accent
                                                 : Theme.cardHover
                                            border.width: optionRow.isSelected ? 0 : 1
                                            border.color: Theme.border
                                            Text {
                                                anchors.centerIn: parent
                                                text: root.optionLetter(index)
                                                color: optionRow.isSelected && !optionRow.showCorrect && !optionRow.showWrong ? "#0A0D13"
                                                     : optionRow.showCorrect ? Theme.success
                                                     : optionRow.showWrong ? Theme.danger
                                                     : Theme.textMuted
                                                font.family: Theme.sans
                                                font.pixelSize: 12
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
                                        enabled: !root.submitted
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.selectedOption = index
                                    }
                                }
                            }

                            RowLayout {
                                width: parent.width
                                spacing: 10
                                AppButton {
                                    visible: !root.submitted
                                    variant: "primary"
                                    text: "Submit answer"
                                    enabled: root.selectedOption >= 0
                                    onClicked: root.submitChoice()
                                }
                                Badge {
                                    visible: root.submitted && root.selectedOption === (root.currentExercise.answerIndex !== undefined ? root.currentExercise.answerIndex : -1)
                                    text: "Correct"
                                    tone: Theme.success
                                }
                                Badge {
                                    visible: root.submitted && root.selectedOption !== (root.currentExercise.answerIndex !== undefined ? root.currentExercise.answerIndex : -1)
                                    text: "Not quite"
                                    tone: Theme.danger
                                }
                                AppButton {
                                    visible: root.submitted
                                    variant: "secondary"
                                    small: true
                                    text: "Try again"
                                    onClicked: root.retryChoice()
                                }
                            }

                            Rectangle {
                                visible: root.submitted && root.currentExercise.explanation !== undefined
                                width: parent.width
                                height: explainText.implicitHeight + 24
                                radius: Theme.radiusSmall
                                color: Theme.cardAlt
                                border.width: 1
                                border.color: Theme.border
                                Text {
                                    id: explainText
                                    x: 14
                                    y: 12
                                    width: parent.width - 28
                                    text: root.currentExercise.explanation || ""
                                    color: Theme.textMuted
                                    font.family: Theme.sans
                                    font.pixelSize: 13
                                    wrapMode: Text.Wrap
                                    lineHeight: 1.38
                                }
                            }
                        }
                    }

                    Rectangle {
                        visible: root.isCode
                        width: parent.width
                        height: 310
                        radius: Theme.radiusSmall
                        color: Theme.codeBg
                        border.width: 1
                        border.color: Theme.codeBorder
                        clip: true

                        SyntaxEditor {
                            id: codeEditor
                            anchors.fill: parent
                            anchors.margins: 4
                            onTextEdited: {
                                if (root.currentExercise && root.currentExercise.id !== undefined)
                                    root.drafts[root.currentExercise.id] = codeEditor.text
                            }
                        }
                    }

                    RowLayout {
                        visible: root.isCode && root.currentExercise.id !== undefined
                        width: parent.width
                        spacing: 10

                        AppButton {
                            variant: "primary"
                            text: root.runningTests ? "Running tests…" : "▶ Run tests"
                            enabled: !Compiler.busy && Compiler.ready && Compiler.sandboxAvailable && Compiler.cpp23Supported
                            onClicked: root.runTests()
                        }
                        AppButton {
                            visible: Compiler.busy && root.runningTests
                            variant: "danger"
                            text: "■ Stop"
                            onClicked: Compiler.cancel()
                        }
                        AppButton {
                            variant: "secondary"
                            text: "Reset to starter"
                            enabled: !Compiler.busy
                            onClicked: root.resetStarter()
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            visible: Compiler.ready && !Compiler.sandboxAvailable
                            text: "Execution disabled: bubblewrap sandbox unavailable"
                            color: Theme.danger
                            font.family: Theme.sans
                            font.pixelSize: 12
                        }
                        Text {
                            visible: Compiler.ready && Compiler.sandboxAvailable && !Compiler.cpp23Supported
                            text: "Selected compiler failed the C++23 probe"
                            color: Theme.warning
                            font.family: Theme.sans
                            font.pixelSize: 12
                        }
                    }

                    Rectangle {
                        visible: root.isCode && root.diagnosticsText().length > 0
                        width: parent.width
                        height: diagText.implicitHeight + 24
                        radius: Theme.radiusSmall
                        color: Theme.alpha(Theme.danger, 0.08)
                        border.width: 1
                        border.color: Theme.alpha(Theme.danger, 0.4)
                        Text {
                            id: diagText
                            x: 14
                            y: 12
                            width: parent.width - 28
                            text: root.diagnosticsText()
                            color: Theme.danger
                            font.family: Theme.mono
                            font.pixelSize: 12
                            wrapMode: Text.WrapAnywhere
                            lineHeight: 1.3
                        }
                    }

                    Column {
                        visible: root.isCode && root.currentExercise.id !== undefined && root.visibleResults().length > 0
                        width: parent.width
                        spacing: 8

                        Text {
                            text: "Test results"
                            color: Theme.text
                            font.family: Theme.sans
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                        }

                        Repeater {
                            model: root.visibleResults()
                            delegate: Rectangle {
                                width: parent.width
                                height: resultCol.implicitHeight + 20
                                radius: Theme.radiusSmall
                                color: modelData.passed ? Theme.alpha(Theme.success, 0.07) : Theme.alpha(Theme.danger, 0.07)
                                border.width: 1
                                border.color: modelData.passed ? Theme.alpha(Theme.success, 0.38) : Theme.alpha(Theme.danger, 0.42)

                                ColumnLayout {
                                    id: resultCol
                                    x: 14
                                    y: 10
                                    width: parent.width - 28
                                    spacing: 5

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8
                                        Text {
                                            text: modelData.passed ? "✓" : "✗"
                                            color: modelData.passed ? Theme.success : Theme.danger
                                            font.family: Theme.sans
                                            font.pixelSize: 14
                                            font.weight: Font.Bold
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.visible === false ? "Hidden test" : (modelData.name || "")
                                            color: Theme.text
                                            font.family: Theme.sans
                                            font.pixelSize: 13
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            text: modelData.passed ? "passed" : (modelData.timedOut ? "timed out" : "failed")
                                            color: modelData.passed ? Theme.success : Theme.danger
                                            font.family: Theme.sans
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                        }
                                    }

                                    ColumnLayout {
                                        visible: !modelData.passed && modelData.visible !== false
                                        Layout.fillWidth: true
                                        spacing: 3
                                        Text {
                                            Layout.fillWidth: true
                                            text: "input:\n" + (modelData.input !== undefined && modelData.input.length > 0 ? String(modelData.input) : "(none)")
                                            color: Theme.textMuted
                                            font.family: Theme.mono
                                            font.pixelSize: 12
                                            wrapMode: Text.WrapAnywhere
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: "expected:\n" + String(modelData.expected !== undefined ? modelData.expected : "")
                                            color: Theme.success
                                            font.family: Theme.mono
                                            font.pixelSize: 12
                                            wrapMode: Text.WrapAnywhere
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: "actual:\n" + (modelData.actual !== undefined && String(modelData.actual).length > 0 ? String(modelData.actual) : "(no output)")
                                            color: Theme.danger
                                            font.family: Theme.mono
                                            font.pixelSize: 12
                                            wrapMode: Text.WrapAnywhere
                                        }
                                        Text {
                                            visible: modelData.stderr !== undefined && String(modelData.stderr).length > 0
                                            Layout.fillWidth: true
                                            text: "stderr:\n" + String(modelData.stderr !== undefined ? modelData.stderr : "")
                                            color: Theme.warning
                                            font.family: Theme.mono
                                            font.pixelSize: 12
                                            wrapMode: Text.WrapAnywhere
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        visible: !root.isCode && root.currentExercise.id !== undefined && root.stats.mistakes >= 2 && root.submitted
                        width: parent.width
                        height: statsNote.implicitHeight + 20
                        radius: Theme.radiusSmall
                        color: Theme.cardAlt
                        border.width: 1
                        border.color: Theme.border
                        Text {
                            id: statsNote
                            x: 14
                            y: 10
                            width: parent.width - 28
                            text: "You have missed this exercise " + (root.stats.mistakes || 0) + " times. Read the explanation carefully, then try again."
                            color: Theme.textMuted
                            font.family: Theme.sans
                            font.pixelSize: 12
                            wrapMode: Text.Wrap
                        }
                    }

                    RowLayout {
                        visible: root.isCode && root.currentExercise.id !== undefined
                        width: parent.width
                        spacing: 10
                        AppButton {
                            visible: !root.solutionRevealed
                            variant: "ghost"
                            small: true
                            text: "Reveal solution"
                            enabled: root.stats.mistakes >= 2 || root.stats.completed === true
                            onClicked: root.solutionRevealed = true
                        }
                        Text {
                            visible: !root.solutionRevealed && !(root.stats.mistakes >= 2 || root.stats.completed === true)
                            text: "The solution unlocks after two failed attempts or once you pass."
                            color: Theme.textFaint
                            font.family: Theme.sans
                            font.pixelSize: 12
                        }
                        Item { Layout.fillWidth: true }
                    }

                    CodeBlock {
                        visible: root.isCode && root.solutionRevealed && root.currentExercise.solution !== undefined
                        width: parent.width
                        title: "solution.cpp"
                        code: root.currentExercise.solution !== undefined ? root.currentExercise.solution : ""
                        runnable: false
                        maxCodeHeight: 380
                        onOpenRequested: function(autoRun) {
                            root.app.openInPlayground(root.currentExercise.solution || "", (root.currentExercise.title || "solution") + " solution.cpp", autoRun)
                        }
                    }

                    Rectangle {
                        visible: root.isCode && root.currentExercise.id !== undefined
                                && (root.solutionRevealed || root.stats.completed === true)
                                && root.currentExercise.explanation !== undefined
                        width: parent.width
                        height: codeExplain.implicitHeight + 24
                        radius: Theme.radiusSmall
                        color: Theme.cardAlt
                        border.width: 1
                        border.color: Theme.border
                        Text {
                            id: codeExplain
                            x: 14
                            y: 12
                            width: parent.width - 28
                            text: root.currentExercise.explanation || ""
                            color: Theme.textMuted
                            font.family: Theme.sans
                            font.pixelSize: 13
                            wrapMode: Text.Wrap
                            lineHeight: 1.38
                        }
                    }

                    Rectangle {
                        visible: root.currentExercise.id !== undefined && root.currentExercise.hints !== undefined
                                && root.currentExercise.hints.length > 0
                        width: parent.width
                        height: hintsCol.implicitHeight + 24
                        radius: Theme.radiusSmall
                        color: Theme.card
                        border.width: 1
                        border.color: Theme.borderSoft

                        ColumnLayout {
                            id: hintsCol
                            x: 14
                            y: 12
                            width: parent.width - 28
                            spacing: 7

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                Text {
                                    text: "Hints"
                                    color: Theme.text
                                    font.family: Theme.sans
                                    font.pixelSize: 14
                                    font.weight: Font.DemiBold
                                }
                                Badge {
                                    visible: root.hintsRevealed > 0
                                    text: root.hintsRevealed + " of " + root.hintCount
                                    tone: Theme.warning
                                }
                                Item { Layout.fillWidth: true }
                                AppButton {
                                    small: true
                                    variant: "ghost"
                                    text: root.hintsRevealed === 0
                                          ? "Show hint (1 of " + root.hintCount + ")"
                                          : (root.hintsRevealed < root.hintCount
                                             ? "Next hint (" + (root.hintsRevealed + 1) + " of " + root.hintCount + ")"
                                             : "Hide hints")
                                    onClicked: {
                                        if (root.hintsRevealed >= root.hintCount)
                                            root.hintsRevealed = 0
                                        else
                                            root.showNextHint()
                                    }
                                }
                            }

                            Repeater {
                                model: root.visibleHints()
                                delegate: RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    Text {
                                        text: "•"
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
                                        font.pixelSize: 13
                                        wrapMode: Text.Wrap
                                        lineHeight: 1.35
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
