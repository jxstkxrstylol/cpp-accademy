import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import CppAcademy

Rectangle {
    id: root
    property bool compact: false
    property int currentIndex: 0
    readonly property int lessonsDone: Progress.lessonsCompleted
    readonly property int lessonsTotal: Content.lessonCount
    readonly property var items: [
        { label: "Dashboard", icon: "qrc:/assets/icons/dashboard.svg" },
        { label: "Courses", icon: "qrc:/assets/icons/courses.svg" },
        { label: "Code Playground", icon: "qrc:/assets/icons/playground.svg" },
        { label: "Visual Lab", icon: "qrc:/assets/icons/visual.svg" },
        { label: "Exercises", icon: "qrc:/assets/icons/exercises.svg" },
        { label: "Projects", icon: "qrc:/assets/icons/projects.svg" },
        { label: "Progress", icon: "qrc:/assets/icons/progress.svg" },
        { label: "Settings", icon: "qrc:/assets/icons/settings.svg" }
    ]
    signal navigate(int index)

    implicitWidth: compact ? 78 : 236
    color: Theme.sidebar

    Rectangle {
        anchors.right: parent.right
        width: 1
        height: parent.height
        color: Theme.borderSoft
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 86
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: root.compact ? 0 : 18
                anchors.rightMargin: root.compact ? 0 : 14
                spacing: 11
                Image {
                    source: "qrc:/assets/icons/logo.svg"
                    sourceSize.width: 38
                    sourceSize.height: 38
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 38
                    Layout.alignment: Qt.AlignVCenter | (root.compact ? Qt.AlignHCenter : Qt.AlignLeft)
                    smooth: true
                }
                ColumnLayout {
                    visible: !root.compact
                    spacing: 0
                    Text {
                        text: "C++ Academy"
                        color: Theme.text
                        font.family: Theme.sans
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                    }
                    Text {
                        text: "From first program to kernel"
                        color: Theme.textFaint
                        font.family: Theme.sans
                        font.pixelSize: 10
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.leftMargin: root.compact ? 10 : 12
            Layout.rightMargin: root.compact ? 10 : 12
            spacing: 4
            Repeater {
                model: root.items
                delegate: Rectangle {
                    id: navItem
                    readonly property bool active: root.currentIndex === index
                    readonly property bool hovered: navMouse.containsMouse
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    radius: Theme.radiusSmall
                    color: active ? Theme.accentSoft : hovered ? Theme.cardAlt : "transparent"
                    border.width: active ? 1 : 0
                    border.color: Theme.accentBorder

                    Rectangle {
                        visible: navItem.active
                        x: root.compact ? -10 : -12
                        width: 3
                        height: 22
                        radius: 1.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.accent
                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        x: root.compact ? (parent.width - 20) / 2 : 14
                        spacing: 12
                        Image {
                            source: modelData.icon
                            sourceSize.width: 20
                            sourceSize.height: 20
                            width: 20
                            height: 20
                            opacity: navItem.active ? 1.0 : 0.72
                            anchors.verticalCenter: parent.verticalCenter
                            smooth: true
                        }
                        Text {
                            visible: !root.compact
                            text: modelData.label
                            color: navItem.active ? Theme.text : Theme.textMuted
                            font.family: Theme.sans
                            font.pixelSize: 14
                            font.weight: navItem.active ? Font.DemiBold : Font.Medium
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: navMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.navigate(index)
                    }

                    ToolTip.visible: root.compact && navMouse.containsMouse
                    ToolTip.text: modelData.label
                    ToolTip.delay: 350
                }
            }
        }

        Item { Layout.fillHeight: true }

        Rectangle {
            visible: !root.compact
            Layout.fillWidth: true
            Layout.leftMargin: 14
            Layout.rightMargin: 14
            Layout.bottomMargin: 16
            Layout.preferredHeight: 96
            radius: Theme.radiusSmall
            color: Theme.card
            border.width: 1
            border.color: Theme.borderSoft
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Text {
                        Layout.fillWidth: true
                        text: "Course progress"
                        color: Theme.textMuted
                        font.family: Theme.sans
                        font.pixelSize: 12
                    }
                    Text {
                        text: Math.round(root.lessonsTotal > 0 ? 100 * root.lessonsDone / root.lessonsTotal : 0) + "%"
                        color: Theme.accent
                        font.family: Theme.sans
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                }
                Meter {
                    Layout.fillWidth: true
                    thickness: 6
                    value: root.lessonsTotal > 0 ? root.lessonsDone / root.lessonsTotal : 0
                }
                Text {
                    text: root.lessonsDone + " of " + root.lessonsTotal + " lessons complete"
                    color: Theme.textFaint
                    font.family: Theme.sans
                    font.pixelSize: 10
                }
            }
        }
    }
}
