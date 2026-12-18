import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import CppAcademy

ApplicationWindow {
    id: root
    visible: true
    width: 1280
    height: 820
    minimumWidth: 980
    minimumHeight: 640
    color: Theme.bg
    title: "C++ Academy"

    readonly property bool compact: width < 1100
    property int currentPage: 0

    function navigateTo(index) {
        if (index < 0 || index > 7)
            return
        currentPage = index
    }

    function openLesson(id) {
        if (id === undefined || id === null || String(id).length === 0)
            return
        currentPage = 1
        coursesPage.openLesson(String(id))
    }

    function openInPlayground(code, title, autoRun) {
        currentPage = 2
        playgroundPage.loadCode(code, title, autoRun)
    }

    function showToast(message, kind) {
        toast.show(message, kind)
    }

    Binding {
        target: Theme
        property: "accent"
        value: AppSettings.accentColor
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        Sidebar {
            id: sidebar
            Layout.fillHeight: true
            Layout.preferredWidth: sidebar.implicitWidth
            compact: root.compact
            currentIndex: root.currentPage
            onNavigate: function(index) { root.navigateTo(index) }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            StackLayout {
                anchors.fill: parent
                currentIndex: root.currentPage

                DashboardPage { objectName: "dashboardPage"; app: root }
                CoursesPage {
                    id: coursesPage
                    objectName: "coursesPage"
                    app: root
                }
                PlaygroundPage {
                    id: playgroundPage
                    objectName: "playgroundPage"
                    app: root
                }
                VisualLabPage { objectName: "visualLabPage"; app: root }
                ExercisesPage { objectName: "exercisesPage"; app: root }
                ProjectsPage { objectName: "projectsPage"; app: root }
                ProgressPage { objectName: "progressPage"; app: root }
                SettingsPage { objectName: "settingsPage"; app: root }
            }
        }
    }

    Toast {
        id: toast
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 24
        anchors.bottomMargin: 24
        z: 100
    }
}
