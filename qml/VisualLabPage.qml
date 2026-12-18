import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import CppAcademy

Item {
    id: root
    property var app
    property int mode: 0
    property int selectedIndex: 0
    property int stepIndex: 0
    property bool playing: false

    property var stepCells: []
    property var stepFrames: []
    property var stepVars: []
    property string stepCondition: ""
    property var stepBits: []

    readonly property var items: mode === 0 ? Content.demos : Content.memoryPrograms
    readonly property var currentModel: (items !== undefined && items !== null && items.length > 0
                                         && selectedIndex >= 0 && selectedIndex < items.length)
                                        ? items[selectedIndex] : ({})
    readonly property string currentKind: currentModel && currentModel.kind ? currentModel.kind : "cells"
    readonly property var steps: (currentModel !== undefined && currentModel !== null && currentModel.steps !== undefined)
                                 ? currentModel.steps : []
    readonly property var currentStep: (steps !== undefined && steps !== null && steps.length > 0
                                        && stepIndex >= 0 && stepIndex < steps.length)
                                       ? steps[stepIndex] : ({})
    readonly property int stepCount: (steps !== undefined && steps !== null) ? steps.length : 0

    function kindTone(kind) {
        if (kind === "callstack") return Theme.accent
        if (kind === "loop") return Theme.success
        if (kind === "bits") return Theme.warning
        return Theme.info
    }

    function applyStep() {
        var st = root.currentStep
        if (st === undefined || st === null)
            st = {}
        stepCells = st.cells !== undefined ? st.cells : []
        stepFrames = st.frames !== undefined ? st.frames : []
        stepVars = st.vars !== undefined ? st.vars : []
        stepCondition = st.condition !== undefined ? st.condition : ""
        stepBits = st.bits !== undefined ? st.bits : []
    }

    function autoStart() {
        stepIndex = 0
        applyStep()
        playing = !AppSettings.reduceMotion && stepCount > 1
    }

    function switchMode(newMode) {
        if (root.mode === newMode)
            return
        root.playing = false
        root.mode = newMode
        root.selectedIndex = 0
        root.stepIndex = 0
        root.applyStep()
        root.autoStart()
    }

    function selectItem(index) {
        root.playing = false
        if (root.selectedIndex === index) {
            root.stepIndex = 0
            root.applyStep()
            root.autoStart()
        } else {
            root.selectedIndex = index
        }
    }

    function advance() {
        if (stepCount === 0 || stepIndex >= stepCount - 1) {
            playing = false
            return
        }
        stepIndex += 1
    }

    function togglePlay() {
        if (playing) {
            playing = false
            return
        }
        if (stepCount <= 1)
            return
        if (stepIndex >= stepCount - 1) {
            stepIndex = 0
            applyStep()
        }
        playing = true
    }

    function nextStep() {
        playing = false
        if (stepIndex < stepCount - 1)
            stepIndex += 1
    }

    function prevStep() {
        playing = false
        if (stepIndex > 0)
            stepIndex -= 1
    }

    function restart() {
        playing = false
        stepIndex = 0
        applyStep()
    }

    function setPlaybackSpeed(speed) {
        var parsed = Number(speed)
        if (isNaN(parsed))
            return
        AppSettings.animationSpeed = Math.max(0.5, Math.min(3.0, parsed))
    }

    function vizHeight() {
        if (root.currentKind === "cells") return cellsViz.implicitHeight
        if (root.currentKind === "callstack") return framesViz.implicitHeight
        if (root.currentKind === "loop") return loopViz.implicitHeight
        return bitsViz.implicitHeight
    }

    onCurrentModelChanged: {
        root.playing = false
        root.stepIndex = 0
        root.applyStep()
        root.autoStart()
    }

    onStepIndexChanged: applyStep()

    Connections {
        target: AppSettings
        function onReduceMotionChanged() {
            if (AppSettings.reduceMotion)
                root.playing = false
        }
    }

    Timer {
        id: playTimer
        interval: Math.max(250, Math.round(1600 / AppSettings.animationSpeed))
        repeat: true
        running: root.playing
        onTriggered: root.advance()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.pageMargin
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            ColumnLayout {
                spacing: 3
                Text {
                    text: "Visual Lab"
                    color: Theme.text
                    font.family: Theme.sans
                    font.pixelSize: 26
                    font.weight: Font.DemiBold
                }
                Text {
                    text: "Step through memory cells, call stacks, loop variables and bit patterns."
                    color: Theme.textMuted
                    font.family: Theme.sans
                    font.pixelSize: 14
                }
            }
            Item { Layout.fillWidth: true }
            AppButton {
                text: "Demos"
                variant: "ghost"
                active: root.mode === 0
                onClicked: root.switchMode(0)
            }
            AppButton {
                text: "Memory Programs"
                variant: "ghost"
                active: root.mode === 1
                onClicked: root.switchMode(1)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 14

            Surface {
                Layout.preferredWidth: 278
                Layout.fillHeight: true
                padding: 12

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8

                    Text {
                        text: root.mode === 0 ? "Concept demos" : "Memory programs"
                        color: Theme.textMuted
                        font.family: Theme.sans
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.4
                    }

                    ListView {
                        id: itemList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 6
                        model: root.items
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            id: itemCard
                            readonly property bool selected: root.selectedIndex === index
                            width: ListView.view.width - 10
                            height: 74
                            radius: Theme.radiusSmall
                            color: selected ? Theme.accentSoft : itemMouse.containsMouse ? Theme.cardAlt : "transparent"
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
                                        color: itemCard.selected ? Theme.text : Theme.textMuted
                                        font.family: Theme.sans
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }
                                    Badge {
                                        text: modelData.kind || ""
                                        tone: root.kindTone(modelData.kind)
                                    }
                                }
                                Text {
                                    width: parent.width
                                    text: modelData.description || ""
                                    color: Theme.textFaint
                                    font.family: Theme.sans
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: itemMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectItem(index)
                            }
                        }
                    }

                    Text {
                        visible: (root.items || []).length === 0
                        Layout.fillWidth: true
                        text: "No visualisations available."
                        color: Theme.textFaint
                        font.family: Theme.sans
                        font.pixelSize: 12
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 12

                    CodeBlock {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 0.9
                        title: root.currentModel && root.currentModel.title ? root.currentModel.title : "demo.cpp"
                        code: root.currentModel && root.currentModel.code ? root.currentModel.code : ""
                        runnable: false
                        maxCodeHeight: 100000
                        highlightLine: root.currentStep.line !== undefined ? root.currentStep.line : 0
                        onOpenRequested: function(autoRun) {
                            var model = root.currentModel || {}
                            root.app.openInPlayground(model.code || "", (model.title || "demo") + " (Visual Lab)", autoRun)
                        }
                    }

                    Surface {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1.1
                        padding: 14

                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 10

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                Text {
                                    text: "Visualisation"
                                    color: Theme.textMuted
                                    font.family: Theme.sans
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    font.letterSpacing: 0.4
                                }
                                Item { Layout.fillWidth: true }
                                Badge {
                                    text: root.stepCount > 0
                                          ? "Step " + (root.stepIndex + 1) + " / " + root.stepCount
                                          : "No steps"
                                    tone: Theme.accent
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: Theme.radiusSmall
                                color: Theme.bgAlt
                                border.width: 1
                                border.color: Theme.borderSoft
                                clip: true

                                Text {
                                    visible: root.stepCount === 0
                                    anchors.centerIn: parent
                                    text: "Select an item to begin."
                                    color: Theme.textFaint
                                    font.family: Theme.sans
                                    font.pixelSize: 13
                                }

                                Flickable {
                                    id: vizFlick
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    contentWidth: width
                                    contentHeight: Math.max(height, root.vizHeight() + 8)
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds
                                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                                    Item {
                                        width: vizFlick.width
                                        height: vizFlick.contentHeight

                                        CellsRenderer {
                                            id: cellsViz
                                            width: parent.width
                                            visible: root.currentKind === "cells"
                                            cells: root.stepCells
                                        }
                                        CallstackRenderer {
                                            id: framesViz
                                            width: parent.width
                                            visible: root.currentKind === "callstack"
                                            frames: root.stepFrames
                                        }
                                        LoopRenderer {
                                            id: loopViz
                                            width: parent.width
                                            visible: root.currentKind === "loop"
                                            vars: root.stepVars
                                            condition: root.stepCondition
                                        }
                                        BitsRenderer {
                                            id: bitsViz
                                            width: parent.width
                                            visible: root.currentKind === "bits"
                                            bits: root.stepBits
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: captionCol.implicitHeight + 26
                    radius: 12
                    color: Theme.card
                    border.width: 1
                    border.color: Theme.borderSoft

                    ColumnLayout {
                        id: captionCol
                        x: 16
                        y: 13
                        width: parent.width - 32
                        spacing: 5

                        Text {
                            Layout.fillWidth: true
                            visible: root.currentModel && root.currentModel.description !== undefined && root.currentModel.description.length > 0
                            text: root.currentModel && root.currentModel.description ? root.currentModel.description : ""
                            color: Theme.textMuted
                            font.family: Theme.sans
                            font.pixelSize: 12
                            wrapMode: Text.Wrap
                            lineHeight: 1.35
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.currentStep.caption || ""
                            color: Theme.text
                            font.family: Theme.sans
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                            wrapMode: Text.Wrap
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: root.currentStep.detail !== undefined && root.currentStep.detail.length > 0
                            text: root.currentStep.detail || ""
                            color: Theme.textMuted
                            font.family: Theme.sans
                            font.pixelSize: 13
                            wrapMode: Text.Wrap
                            lineHeight: 1.38
                        }
                        Rectangle {
                            visible: root.currentStep.output !== undefined && root.currentStep.output !== ""
                            Layout.fillWidth: true
                            implicitHeight: outText.implicitHeight + 14
                            radius: 8
                            color: Theme.codeBg
                            border.width: 1
                            border.color: Theme.codeBorder
                            Text {
                                id: outText
                                x: 10
                                y: 7
                                width: parent.width - 20
                                text: root.currentStep.output !== undefined ? String(root.currentStep.output) : ""
                                color: Theme.success
                                font.family: Theme.mono
                                font.pixelSize: 12
                                wrapMode: Text.WrapAnywhere
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "Playback speed"
                        color: Theme.textFaint
                        font.family: Theme.sans
                        font.pixelSize: 12
                    }
                    Slider {
                        id: speedSlider
                        objectName: "visualSpeedSlider"
                        Layout.preferredWidth: 150
                        from: 0.5
                        to: 3.0
                        stepSize: 0.25
                        snapMode: Slider.SnapAlways
                        value: AppSettings.animationSpeed
                        onMoved: root.setPlaybackSpeed(value)
                    }
                    Text {
                        text: AppSettings.animationSpeed.toFixed(2) + "×"
                        color: Theme.text
                        font.family: Theme.mono
                        font.pixelSize: 12
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "One step every "
                              + Math.max(250, Math.round(1600 / AppSettings.animationSpeed)) + " ms"
                        color: Theme.textFaint
                        font.family: Theme.sans
                        font.pixelSize: 12
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    AppButton {
                        small: true
                        text: "◀ Prev"
                        enabled: root.stepIndex > 0
                        onClicked: root.prevStep()
                    }
                    AppButton {
                        small: true
                        variant: "primary"
                        text: root.playing ? "❚❚ Pause" : "▶ Play"
                        enabled: root.stepCount > 1
                        onClicked: root.togglePlay()
                    }
                    AppButton {
                        small: true
                        text: "Next ▶"
                        enabled: root.stepIndex < root.stepCount - 1
                        onClicked: root.nextStep()
                    }
                    AppButton {
                        small: true
                        variant: "ghost"
                        text: "↺ Restart"
                        enabled: root.stepCount > 0
                        onClicked: root.restart()
                    }
                    Item { Layout.fillWidth: true }
                    Meter {
                        Layout.preferredWidth: 170
                        thickness: 6
                        value: root.stepCount > 1 ? root.stepIndex / (root.stepCount - 1) : (root.stepCount === 1 ? 1 : 0)
                    }
                    Text {
                        text: root.stepCount > 0 ? (root.stepIndex + 1) + " / " + root.stepCount : "0 / 0"
                        color: Theme.textFaint
                        font.family: Theme.mono
                        font.pixelSize: 12
                    }
                }
            }
        }
    }
}
