import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import CppAcademy

Item {
    id: root
    property var app
    property var compilerModel: []
    property int compilerIndex: -1

    readonly property var accents: [
        { name: "indigo", label: "Indigo", color: "#6C8CFF" },
        { name: "teal", label: "Teal", color: "#2DD4BF" },
        { name: "amber", label: "Amber", color: "#F5B84D" },
        { name: "rose", label: "Rose", color: "#FB7185" }
    ]

    function refreshCompilerModel() {
        var list = []
        var source = Compiler.compilers || []
        var idx = -1
        for (var i = 0; i < source.length; ++i) {
            list.push({
                text: source[i].name + "  (" + (source[i].version || "unknown") + ")",
                path: source[i].path
            })
            if (source[i].path === Compiler.compilerPath)
                idx = i
        }
        compilerModel = list
        compilerIndex = idx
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
        target: Compiler
        function onCompilerChanged() { root.refreshCompilerModel() }
        function onReadyChanged() { root.refreshCompilerModel() }
    }

    Component.onCompleted: refreshCompilerModel()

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
            width: Math.min(flick.width - 56, 920)
            spacing: 14

            ColumnLayout {
                width: parent.width
                spacing: 3
                Text {
                    text: "Settings"
                    color: Theme.text
                    font.family: Theme.sans
                    font.pixelSize: 26
                    font.weight: Font.DemiBold
                }
                Text {
                    text: "Appearance, compiler selection and local progress data."
                    color: Theme.textMuted
                    font.family: Theme.sans
                    font.pixelSize: 14
                }
            }

            Surface {
                width: pageCol.width
                padding: 20
                implicitHeight: appearanceCol.implicitHeight + 40

                ColumnLayout {
                    id: appearanceCol
                    anchors.fill: parent
                    spacing: 14

                    Text {
                        text: "Appearance"
                        color: Theme.text
                        font.family: Theme.sans
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text {
                            text: "Accent colour"
                            color: Theme.textMuted
                            font.family: Theme.sans
                            font.pixelSize: 12
                        }
                        Row {
                            spacing: 16
                            Repeater {
                                model: root.accents
                                delegate: Column {
                                    spacing: 5
                                    Rectangle {
                                        width: 40
                                        height: 40
                                        radius: 20
                                        color: modelData.color
                                        border.width: AppSettings.accent === modelData.name ? 2 : 0
                                        border.color: Theme.text
                                        Text {
                                            anchors.centerIn: parent
                                            visible: AppSettings.accent === modelData.name
                                            text: "✓"
                                            color: "#0A0D13"
                                            font.family: Theme.sans
                                            font.pixelSize: 16
                                            font.weight: Font.Bold
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: AppSettings.accent = modelData.name
                                        }
                                    }
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: modelData.label
                                        color: AppSettings.accent === modelData.name ? Theme.text : Theme.textFaint
                                        font.family: Theme.sans
                                        font.pixelSize: 11
                                    }
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            Text {
                                Layout.fillWidth: true
                                text: "Editor font size"
                                color: Theme.textMuted
                                font.family: Theme.sans
                                font.pixelSize: 12
                            }
                            Text {
                                text: AppSettings.editorFontSize + " px"
                                color: Theme.text
                                font.family: Theme.mono
                                font.pixelSize: 12
                            }
                            Slider {
                                Layout.preferredWidth: 230
                                from: 10
                                to: 24
                                stepSize: 1
                                snapMode: Slider.SnapAlways
                                value: AppSettings.editorFontSize
                                onMoved: AppSettings.editorFontSize = Math.round(value)
                            }
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: previewText.implicitHeight + 20
                            radius: 9
                            color: Theme.codeBg
                            border.width: 1
                            border.color: Theme.codeBorder
                            Text {
                                id: previewText
                                x: 12
                                y: 10
                                width: parent.width - 24
                                text: "int main() { return 0; }  // preview at " + AppSettings.editorFontSize + " px"
                                color: Theme.text
                                font.family: Theme.mono
                                font.pixelSize: AppSettings.editorFontSize
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            Text {
                                Layout.fillWidth: true
                                text: "Animation speed"
                                color: Theme.textMuted
                                font.family: Theme.sans
                                font.pixelSize: 12
                            }
                            Text {
                                text: AppSettings.animationSpeed.toFixed(2) + "×"
                                color: Theme.text
                                font.family: Theme.mono
                                font.pixelSize: 12
                            }
                            Slider {
                                Layout.preferredWidth: 230
                                from: 0.5
                                to: 3.0
                                stepSize: 0.25
                                snapMode: Slider.SnapAlways
                                value: AppSettings.animationSpeed
                                onMoved: AppSettings.animationSpeed = value
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            text: "Controls Visual Lab auto-play: one step every "
                                  + Math.max(250, Math.round(1600 / AppSettings.animationSpeed))
                                  + " ms. Playback starts paused when Reduce motion is on."
                            color: Theme.textFaint
                            font.family: Theme.sans
                            font.pixelSize: 12
                            wrapMode: Text.Wrap
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                text: "Reduce motion"
                                color: Theme.textMuted
                                font.family: Theme.sans
                                font.pixelSize: 12
                            }
                            Text {
                                Layout.fillWidth: true
                                text: "Disables automatic animation playback and shortens UI transitions."
                                color: Theme.textFaint
                                font.family: Theme.sans
                                font.pixelSize: 12
                                wrapMode: Text.Wrap
                            }
                        }
                        Switch {
                            checked: AppSettings.reduceMotion
                            onToggled: AppSettings.reduceMotion = checked
                        }
                    }
                }
            }

            Surface {
                width: pageCol.width
                padding: 20
                implicitHeight: compilerCol.implicitHeight + 40

                ColumnLayout {
                    id: compilerCol
                    anchors.fill: parent
                    spacing: 12

                    Text {
                        text: "Compiler"
                        color: Theme.text
                        font.family: Theme.sans
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        RowLayout {
                            spacing: 8
                            Text {
                                text: Compiler.ready && Compiler.compilerName.length > 0
                                      ? Compiler.compilerName + "  —  " + Compiler.compilerVersion
                                      : (Compiler.ready ? "No C++ compiler found" : "Detecting compilers…")
                                color: Theme.text
                                font.family: Theme.sans
                                font.pixelSize: 14
                                font.weight: Font.Medium
                            }
                        }
                        Text {
                            visible: Compiler.compilerPath.length > 0
                            Layout.fillWidth: true
                            text: Compiler.compilerPath
                            color: Theme.textFaint
                            font.family: Theme.mono
                            font.pixelSize: 12
                            wrapMode: Text.WrapAnywhere
                        }
                        RowLayout {
                            spacing: 7
                            Badge {
                                visible: Compiler.ready && Compiler.compilerPath.length > 0
                                text: Compiler.cpp23Supported ? "C++23 verified" : "C++23 probe failed"
                                tone: Compiler.cpp23Supported ? Theme.success : Theme.danger
                            }
                            Badge {
                                visible: Compiler.ready
                                text: Compiler.sandboxAvailable ? "Sandbox: " + Compiler.sandboxBackend : "Sandbox unavailable (" + Compiler.sandboxBackend + ")"
                                tone: Compiler.sandboxAvailable ? Theme.success : Theme.danger
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Compilers are detected from g++, clang++ and c++ on PATH. C++23 support is verified with a small feature probe. Programs run only when bubblewrap can isolate them and prlimit can apply memory, CPU-time, process-count and stack limits. The sandbox exposes read-only system paths and no network access. If either tool is missing or the isolation check fails, Run and tests stay disabled; compilation remains available."
                        color: Theme.textMuted
                        font.family: Theme.sans
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                        lineHeight: 1.4
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        ComboBox {
                            id: compilerBox
                            Layout.fillWidth: true
                            Layout.maximumWidth: 420
                            model: root.compilerModel
                            textRole: "text"
                            currentIndex: root.compilerIndex
                            palette.base: Theme.card
                            palette.text: Theme.text
                            palette.window: Theme.card
                            palette.windowText: Theme.text
                            palette.button: Theme.cardAlt
                            palette.buttonText: Theme.text
                            palette.highlight: Theme.accent
                            palette.highlightedText: "#0A0D13"
                            onActivated: function(index) {
                                var c = root.compilerModel[index]
                                if (!c)
                                    return
                                Compiler.selectCompiler(c.path)
                                AppSettings.compilerPath = c.path
                                root.compilerIndex = index
                                if (root.app)
                                    root.app.showToast("Active compiler: " + c.text, "info")
                            }
                        }
                        AppButton {
                            text: "Rescan compilers"
                            enabled: !Compiler.busy
                            onClicked: {
                                Compiler.detect()
                                if (root.app)
                                    root.app.showToast("Rescanning compilers and sandbox…", "info")
                            }
                        }
                    }

                    Text {
                        visible: Compiler.ready && !Compiler.sandboxAvailable
                        Layout.fillWidth: true
                        text: "Without a working bubblewrap + prlimit sandbox, programs cannot be run from the Playground or graded in coding exercises. Compile-only checks remain available."
                        color: Theme.danger
                        font.family: Theme.sans
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                    }
                }
            }

            Surface {
                width: pageCol.width
                padding: 20
                implicitHeight: dataCol.implicitHeight + 40

                ColumnLayout {
                    id: dataCol
                    anchors.fill: parent
                    spacing: 10

                    Text {
                        text: "Progress data"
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
                    Text {
                        Layout.fillWidth: true
                        text: "Progress is stored locally in SQLite. Export writes a portable JSON snapshot (cpp-academy-progress, version 1); backup uses SQLite VACUUM INTO; import replaces the current progress tables from a valid export file."
                        color: Theme.textMuted
                        font.family: Theme.sans
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                        lineHeight: 1.4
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

            Surface {
                width: pageCol.width
                padding: 20
                implicitHeight: aboutCol.implicitHeight + 40

                ColumnLayout {
                    id: aboutCol
                    anchors.fill: parent
                    spacing: 8

                    Text {
                        text: "About C++ Academy"
                        color: Theme.text
                        font.family: Theme.sans
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "An offline C++23 learning workstation that takes you from your first program to operating-system preparation. Version 1.0.0."
                        color: Theme.textMuted
                        font.family: Theme.sans
                        font.pixelSize: 13
                        wrapMode: Text.Wrap
                        lineHeight: 1.4
                    }
                    Text {
                        Layout.fillWidth: true
                        text: Content.lessonCount + " lessons across " + (Content.stages || []).length + " stages  •  "
                              + Content.exerciseCount + " exercises  •  " + (Content.projects || []).length + " projects  •  "
                              + Content.demos.length + " demos  •  " + Content.memoryPrograms.length + " memory programs  •  "
                              + Content.examples.length + " playground examples"
                        color: Theme.textFaint
                        font.family: Theme.sans
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Built with C++23, Qt 6.4, QML and SQLite. Runs completely offline: no network access, no telemetry, no external services. Shortcuts: F5 or Ctrl+Return runs code in the Playground; Tab inserts four spaces in the editor."
                        color: Theme.textFaint
                        font.family: Theme.sans
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                        lineHeight: 1.4
                    }
                }
            }
        }
    }
}
