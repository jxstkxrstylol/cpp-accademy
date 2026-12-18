import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import CppAcademy

Item {
    id: root
    property var app
    property var exampleModel: []
    property var compilerModel: []
    property int compilerIndex: -1
    property string lastMode: "run"
    property string baselineCode: ""
    property string baselineTitle: "hello.cpp"
    property string baselineStdin: ""

    function defaultCode() {
        return [
            "#include <iostream>",
            "#include <string>",
            "#include <vector>",
            "",
            "int main()",
            "{",
            '    std::vector<std::string> tools{"C++23", "Qt 6", "SQLite"};',
            "    for (const auto &tool : tools)",
            '        std::cout << "Hello from " << tool << "!\\n";',
            "    return 0;",
            "}"
        ].join("\n")
    }

    function normalizedStdin() {
        return stdinField.text.replace(/\\n/g, "\n")
    }

    function buildExampleModel() {
        var list = []
        var source = Content.examples || []
        for (var i = 0; i < source.length; ++i) {
            list.push({
                text: source[i].name || source[i].id,
                title: source[i].name || "example.cpp",
                code: source[i].code || "",
                stdin: source[i].stdin || ""
            })
        }
        exampleModel = list
    }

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

    function run() {
        if (Compiler.busy)
            return
        lastMode = "run"
        Compiler.run(codeEditor.text, normalizedStdin())
        saveTimer.restart()
    }

    function compileOnly() {
        if (Compiler.busy)
            return
        lastMode = "compile"
        Compiler.compile(codeEditor.text)
        saveTimer.restart()
    }

    function stop() {
        if (Compiler.busy)
            Compiler.cancel()
    }

    function setBaseline(code, title, input) {
        baselineCode = code || ""
        baselineTitle = title && title.length > 0 ? title : "hello.cpp"
        baselineStdin = input || ""
    }

    function resetCode() {
        if (Compiler.busy)
            Compiler.cancel()
        codeEditor.text = baselineCode.length > 0 ? baselineCode : defaultCode()
        titleField.text = baselineTitle.length > 0 ? baselineTitle : "hello.cpp"
        stdinField.text = baselineStdin
        saveTimer.restart()
        if (root.app)
            root.app.showToast("Code reset.", "info")
    }

    function loadCode(code, title, autoRun) {
        if (code === undefined || code === null)
            return
        codeEditor.text = code
        titleField.text = title || ""
        stdinField.text = ""
        setBaseline(code, title || "program.cpp", "")
        saveTimer.restart()
        if (autoRun === true) {
            if (!Compiler.sandboxAvailable) {
                root.app.showToast("Sandbox unavailable: open the program in the playground and compile it, or press Run to see the details.", "warning")
            } else if (!Compiler.cpp23Supported) {
                root.app.showToast("The selected compiler does not support the verified C++23 feature set.", "warning")
            } else {
                Qt.callLater(root.run)
            }
        }
    }

    function saveSnippet() {
        if (codeEditor.text.trim().length === 0) {
            root.app.showToast("The editor is empty, so there is nothing to save.", "warning")
            return
        }
        var id = Progress.saveSnippet(titleField.text.length > 0 ? titleField.text : "Untitled snippet", codeEditor.text)
        if (id > 0)
            root.app.showToast("Snippet saved.", "success")
        else
            root.app.showToast("Could not save the snippet.", "danger")
    }

    function outputText() {
        if (!Compiler.ready)
            return "Detecting available compilers…"
        if (Compiler.busy)
            return Compiler.statusMessage.length > 0 ? Compiler.statusMessage : "Working…"
        var parts = []
        if (root.lastMode === "compile") {
            if (Compiler.diagnostics.length > 0)
                parts.push(Compiler.diagnostics)
        } else {
            if (Compiler.programOutput.length > 0)
                parts.push(Compiler.programOutput)
            if (Compiler.diagnostics.length > 0) {
                if (Compiler.programOutput.length === 0)
                    parts.push(Compiler.diagnostics)
                else
                    parts.push("Compiler messages:\n" + Compiler.diagnostics)
            }
        }
        if (parts.length === 0)
            parts.push(Compiler.statusMessage.length > 0 ? Compiler.statusMessage
                                                         : "Run (F5) to compile and execute, or Compile to check for errors.")
        else if (Compiler.statusMessage.length > 0)
            parts.push("— " + Compiler.statusMessage)
        return parts.join("\n\n")
    }

    function statusTone() {
        if (!Compiler.ready)
            return Theme.textMuted
        if (Compiler.busy)
            return Theme.info
        var s = Compiler.statusMessage.toLowerCase()
        if (s.indexOf("failed") >= 0 || s.indexOf("timed out") >= 0 || s.indexOf("unavailable") >= 0
                || s.indexOf("cancelled") >= 0 || s.indexOf("nothing") >= 0 || s.indexOf("empty") >= 0)
            return Theme.danger
        if (s.indexOf("successfully") >= 0 || s.indexOf("exited with code 0") >= 0)
            return Theme.success
        return Theme.textMuted
    }

    function phaseLabel() {
        if (!Compiler.ready)
            return "starting"
        if (Compiler.phase === "compiling")
            return "compiling"
        if (Compiler.phase === "running")
            return "running"
        return "ready"
    }

    Timer {
        id: saveTimer
        interval: 800
        onTriggered: {
            AppSettings.lastCodeTitle = titleField.text
            AppSettings.lastCode = codeEditor.text
        }
    }

    Connections {
        target: Compiler
        function onCompilerChanged() { root.refreshCompilerModel() }
        function onReadyChanged() { root.refreshCompilerModel() }
        function onRunFinished(success) {
            if (success)
                root.app.showToast("Program finished (exit code 0).", "success")
            else if (Compiler.statusMessage.length > 0)
                root.app.showToast(Compiler.statusMessage, "danger")
        }
        function onCompileFinished(success) {
            if (success)
                root.app.showToast("Compiled successfully with -std=c++23.", "success")
            else
                root.app.showToast(Compiler.statusMessage.length > 0 ? Compiler.statusMessage : "Compilation failed.", "danger")
        }
    }

    Component.onCompleted: {
        buildExampleModel()
        refreshCompilerModel()
        baselineCode = defaultCode()
        baselineTitle = "hello.cpp"
        baselineStdin = ""
        if (AppSettings.lastCode.length > 0) {
            codeEditor.text = AppSettings.lastCode
            titleField.text = AppSettings.lastCodeTitle.length > 0 ? AppSettings.lastCodeTitle : "Untitled"
        } else {
            codeEditor.text = defaultCode()
            titleField.text = "hello.cpp"
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.pageMargin
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            ColumnLayout {
                spacing: 3
                Text {
                    text: "Code Playground"
                    color: Theme.text
                    font.family: Theme.sans
                    font.pixelSize: 26
                    font.weight: Font.DemiBold
                }
                Text {
                    text: "Write, compile and run C++23 in a sandboxed environment."
                    color: Theme.textMuted
                    font.family: Theme.sans
                    font.pixelSize: 14
                }
            }
            Item { Layout.fillWidth: true }
            ComboBox {
                id: exampleBox
                implicitWidth: 220
                model: root.exampleModel
                textRole: "text"
                currentIndex: -1
                displayText: currentIndex < 0 ? "Load example…" : currentText
                palette.base: Theme.card
                palette.text: Theme.text
                palette.window: Theme.card
                palette.windowText: Theme.text
                palette.button: Theme.cardAlt
                palette.buttonText: Theme.text
                palette.highlight: Theme.accent
                palette.highlightedText: "#0A0D13"
                onActivated: function(index) {
                    var e = root.exampleModel[index]
                    if (!e)
                        return
                    codeEditor.text = e.code
                    titleField.text = e.title
                    stdinField.text = e.stdin
                    root.setBaseline(e.code, e.title, e.stdin)
                    currentIndex = index
                    saveTimer.restart()
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            AppButton {
                text: "▶ Run"
                variant: "primary"
                enabled: Compiler.ready && !Compiler.busy && Compiler.cpp23Supported && Compiler.sandboxAvailable
                onClicked: root.run()
            }
            AppButton {
                text: "Compile"
                enabled: Compiler.ready && !Compiler.busy && Compiler.cpp23Supported
                onClicked: root.compileOnly()
            }
            AppButton {
                text: "Reset code"
                variant: "ghost"
                onClicked: root.resetCode()
            }
            AppButton {
                visible: Compiler.busy
                text: "■ Stop"
                variant: "danger"
                onClicked: root.stop()
            }
            Text {
                text: "stdin:"
                color: Theme.textFaint
                font.family: Theme.sans
                font.pixelSize: 12
            }
            TextField {
                id: stdinField
                Layout.fillWidth: true
                Layout.maximumWidth: 300
                placeholderText: "optional input (use \\n for new lines)"
                color: Theme.text
                placeholderTextColor: Theme.textFaint
                font.family: Theme.mono
                font.pixelSize: 12
                selectByMouse: true
                leftPadding: 10
                rightPadding: 10
                topPadding: 7
                bottomPadding: 7
                background: Rectangle {
                    color: Theme.card
                    radius: 9
                    border.width: 1
                    border.color: stdinField.activeFocus ? Theme.accentBorder : Theme.border
                }
            }
            Item { Layout.fillWidth: true }
            Text {
                text: "Compiler:"
                color: Theme.textFaint
                font.family: Theme.sans
                font.pixelSize: 12
            }
            ComboBox {
                id: compilerBox
                implicitWidth: 240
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
                }
            }
        }

        Rectangle {
            visible: Compiler.ready && !Compiler.sandboxAvailable
            Layout.fillWidth: true
            implicitHeight: sandboxNote.implicitHeight + 20
            radius: Theme.radiusSmall
            color: Theme.alpha(Theme.danger, 0.10)
            border.width: 1
            border.color: Theme.alpha(Theme.danger, 0.42)
            Text {
                id: sandboxNote
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                text: "Execution is disabled because the bubblewrap sandbox is unavailable (" + Compiler.sandboxBackend
                      + "). You can still compile, and lessons and exercises remain available."
                color: Theme.text
                font.family: Theme.sans
                font.pixelSize: 12
                wrapMode: Text.Wrap
            }
        }

        Rectangle {
            visible: Compiler.ready && Compiler.compilerPath.length > 0 && !Compiler.cpp23Supported
            Layout.fillWidth: true
            implicitHeight: cppNote.implicitHeight + 20
            radius: Theme.radiusSmall
            color: Theme.alpha(Theme.warning, 0.10)
            border.width: 1
            border.color: Theme.alpha(Theme.warning, 0.42)
            Text {
                id: cppNote
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                text: "The selected compiler failed the C++23 feature probe. Pick another compiler in the toolbar or Settings."
                color: Theme.text
                font.family: Theme.sans
                font.pixelSize: 12
                wrapMode: Text.Wrap
            }
        }

        Text {
            visible: Compiler.ready && Compiler.compilerPath.length === 0
            Layout.fillWidth: true
            text: "No C++ compiler was found. Install g++ or clang++ and rescan in Settings."
            color: Theme.danger
            font.family: Theme.sans
            font.pixelSize: 13
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 14

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10

                TextField {
                    id: titleField
                    Layout.fillWidth: true
                    placeholderText: "Program title"
                    color: Theme.text
                    placeholderTextColor: Theme.textFaint
                    font.family: Theme.sans
                    font.pixelSize: 14
                    selectByMouse: true
                    leftPadding: 12
                    rightPadding: 12
                    topPadding: 8
                    bottomPadding: 8
                    background: Rectangle {
                        color: Theme.card
                        radius: Theme.radiusSmall
                        border.width: 1
                        border.color: titleField.activeFocus ? Theme.accentBorder : Theme.border
                    }
                    onTextEdited: saveTimer.restart()
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 200
                    color: Theme.codeBg
                    radius: Theme.radiusSmall
                    border.width: 1
                    border.color: Theme.codeBorder
                    clip: true

                    SyntaxEditor {
                        id: codeEditor
                        objectName: "playgroundEditor"
                        anchors.fill: parent
                        anchors.margins: 4
                        highlightLine: 0
                        onTextEdited: saveTimer.restart()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 180
                    color: Theme.codeBg
                    radius: Theme.radiusSmall
                    border.width: 1
                    border.color: Theme.codeBorder

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 0

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 14
                            Layout.rightMargin: 10
                            Layout.topMargin: 8
                            Layout.bottomMargin: 4
                            spacing: 8
                            Text {
                                text: "Output"
                                color: Theme.textMuted
                                font.family: Theme.mono
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                            Badge {
                                text: root.phaseLabel()
                                tone: root.statusTone()
                            }
                            Text {
                                Layout.fillWidth: true
                                text: Compiler.ready ? Compiler.statusMessage : ""
                                color: Theme.textFaint
                                font.family: Theme.sans
                                font.pixelSize: 12
                                elide: Text.ElideMiddle
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.codeBorder
                        }

                        Flickable {
                            id: outputFlick
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            contentWidth: width
                            contentHeight: Math.max(height, outputLabel.implicitHeight + 20)
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                            Text {
                                id: outputLabel
                                x: 14
                                y: 10
                                width: outputFlick.width - 28
                                text: root.outputText()
                                textFormat: Text.PlainText
                                color: root.statusTone() === Theme.danger && !Compiler.busy ? Theme.danger : Theme.text
                                font.family: Theme.mono
                                font.pixelSize: 12
                                lineHeight: 1.3
                                wrapMode: Text.WrapAnywhere
                            }
                        }
                    }
                }
            }

            Surface {
                Layout.preferredWidth: 250
                Layout.fillHeight: true
                padding: 14

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Snippets"
                            color: Theme.text
                            font.family: Theme.sans
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }
                        Item { Layout.fillWidth: true }
                        AppButton {
                            small: true
                            variant: "primary"
                            text: "Save"
                            onClicked: root.saveSnippet()
                        }
                    }

                    Text {
                        visible: (Progress.snippets || []).length === 0
                        Layout.fillWidth: true
                        text: "No saved snippets yet. Click Save to keep the current program."
                        color: Theme.textFaint
                        font.family: Theme.sans
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                        lineHeight: 1.35
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 7
                        model: Progress.snippets
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            width: ListView.view.width - 10
                            height: 52
                            radius: 9
                            color: rowMouse.containsMouse ? Theme.cardHover : Theme.cardAlt
                            border.width: 1
                            border.color: Theme.borderSoft

                            Column {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 11
                                anchors.rightMargin: 34
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2
                                Text {
                                    width: parent.width
                                    text: modelData.title || "Untitled"
                                    color: Theme.text
                                    font.family: Theme.sans
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    text: modelData.updatedAt ? String(modelData.updatedAt).substring(0, 10) : ""
                                    color: Theme.textFaint
                                    font.family: Theme.sans
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    var snippetTitle = modelData.title || "Untitled snippet"
                                    codeEditor.text = modelData.code || ""
                                    titleField.text = snippetTitle
                                    stdinField.text = ""
                                    root.setBaseline(modelData.code || "", snippetTitle, "")
                                    saveTimer.restart()
                                    root.app.showToast("Loaded snippet: " + snippetTitle, "info")
                                }
                            }

                            AppButton {
                                anchors.right: parent.right
                                anchors.rightMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                small: true
                                variant: "ghost"
                                text: "×"
                                onClicked: {
                                    if (Progress.deleteSnippet(modelData.id))
                                        root.app.showToast("Snippet deleted.", "info")
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Shortcut {
        sequence: "F5"
        enabled: root.visible
        onActivated: root.run()
    }
    Shortcut {
        sequence: "Ctrl+Return"
        enabled: root.visible
        onActivated: root.run()
    }
}
