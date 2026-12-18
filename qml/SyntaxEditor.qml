import QtQuick
import QtQuick.Controls
import CppAcademy

Rectangle {
    id: root
    property alias text: editor.text
    property alias readOnly: editor.readOnly
    property alias cursorPosition: editor.cursorPosition
    property int highlightLine: 0
    property int fontSize: AppSettings.editorFontSize
    signal textEdited()

    color: "transparent"

    function lineStartOffset(line) {
        if (line <= 1)
            return 0
        var remaining = line - 1
        var index = -1
        var source = editor.text
        while (remaining > 0) {
            index = source.indexOf("\n", index + 1)
            if (index < 0)
                return source.length
            remaining -= 1
        }
        return index + 1
    }

    function highlightRect() {
        if (highlightLine <= 0)
            return Qt.rect(0, 0, 0, 0)
        // Reference content size so this re-evaluates when text or width changes.
        var stamp = editor.contentWidth + editor.contentHeight
        if (stamp < 0)
            return Qt.rect(0, 0, 0, 0)
        return editor.positionToRectangle(lineStartOffset(highlightLine))
    }

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.margins: 1
        contentWidth: Math.max(width, editor.x + editor.width + 16)
        contentHeight: Math.max(height, editor.y + editor.height + 16)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        ScrollBar.horizontal: ScrollBar { policy: ScrollBar.AsNeeded }

        Rectangle {
            id: lineHighlight
            visible: root.highlightLine > 0
            x: 0
            width: flick.contentWidth
            color: Theme.accentSofter
            property rect target: root.highlightRect()
            y: editor.y + target.y
            height: Math.max(target.height, editor.font.pixelSize * 1.4)
            Rectangle {
                anchors.left: parent.left
                width: 3
                height: parent.height
                color: Theme.accent
            }
        }

        TextArea {
            id: editor
            x: 14
            y: 10
            width: Math.max(flick.width - 28, contentWidth + 4)
            textFormat: TextEdit.PlainText
            wrapMode: TextEdit.NoWrap
            selectByMouse: true
            persistentSelection: true
            color: Theme.text
            selectionColor: Theme.accent
            selectedTextColor: "#0A0D13"
            font.family: Theme.mono
            font.pixelSize: root.fontSize
            leftPadding: 0
            rightPadding: 0
            topPadding: 0
            bottomPadding: 0
            background: null
            cursorVisible: !readOnly && activeFocus
            onTextChanged: if (!readOnly) root.textEdited()
            Component.onCompleted: Editor.attach(textDocument)
            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Tab && !readOnly) {
                    insert(cursorPosition, "    ")
                    event.accepted = true
                }
            }
        }
    }
}
