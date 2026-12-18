import QtQuick
import CppAcademy

Item {
    id: root
    property var bits: []
    implicitHeight: column.implicitHeight

    function toDecimal(value) {
        if (!/^[01]+$/.test(value))
            return ""
        return parseInt(value, 2).toString(10)
    }

    Column {
        id: column
        width: parent.width
        spacing: 18

        Repeater {
            model: root.bits
            delegate: Column {
                id: bitRow
                readonly property string bitString: modelData.value || ""
                readonly property var changed: modelData.changed || []
                width: column.width
                spacing: 7

                Row {
                    spacing: 8
                    Text {
                        text: modelData.label
                        color: Theme.text
                        font.family: Theme.mono
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }
                    Text {
                        text: root.toDecimal(bitRow.bitString).length > 0 ? "= " + root.toDecimal(bitRow.bitString) + " (decimal)" : ""
                        color: Theme.textFaint
                        font.family: Theme.mono
                        font.pixelSize: 12
                    }
                }

                Row {
                    spacing: 6
                    Repeater {
                        model: bitRow.bitString.length
                        delegate: Column {
                            readonly property bool changedBit: bitRow.changed.indexOf(index) >= 0
                            readonly property string bitValue: bitRow.bitString.charAt(index)
                            spacing: 3
                            Rectangle {
                                width: 36
                                height: 42
                                radius: 9
                                color: changedBit ? Theme.accentSoft : Theme.card
                                border.width: 1
                                border.color: changedBit ? Theme.accent : Theme.border
                                Text {
                                    anchors.centerIn: parent
                                    text: bitValue
                                    color: changedBit ? Theme.accent : (bitValue === "1" ? Theme.text : Theme.textFaint)
                                    font.family: Theme.mono
                                    font.pixelSize: 18
                                    font.weight: Font.DemiBold
                                }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: index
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
