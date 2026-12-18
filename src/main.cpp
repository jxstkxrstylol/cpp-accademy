// SPDX-License-Identifier: AGPL-3.0-only
#include "core/AppSettings.h"
#include "core/CompilerService.h"
#include "core/ContentRepository.h"
#include "core/EditorSupport.h"
#include "core/ProgressBackend.h"

#include <QDir>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QStandardPaths>
#include <QTimer>
#include <QUrl>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    QCoreApplication::setOrganizationName(QStringLiteral("cpp-academy"));
    QCoreApplication::setApplicationName(QStringLiteral("cpp-academy"));
    QCoreApplication::setApplicationVersion(QStringLiteral("1.0.0"));
    QGuiApplication::setApplicationDisplayName(QStringLiteral("C++ Academy"));
    QGuiApplication::setWindowIcon(QIcon(QStringLiteral(":/assets/icons/logo.svg")));
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    const bool uiCheck = qEnvironmentVariableIsSet("CPP_ACADEMY_UI_CHECK");
    const bool smokeTest = qEnvironmentVariableIsSet("CPP_ACADEMY_SMOKE_TEST");
    if (smokeTest || uiCheck)
        QStandardPaths::setTestModeEnabled(true);

    AppSettings settings;
    ProgressBackend progress;
    if (!progress.open()) {
        qWarning("Progress database could not be opened: %s", qPrintable(progress.lastError()));
    }

    ContentRepository content;

    CompilerService compiler;
    compiler.detect();
    if (!settings.compilerPath().isEmpty())
        compiler.selectCompiler(settings.compilerPath());

    EditorSupport editorSupport;

    qmlRegisterSingletonInstance("CppAcademy", 1, 0, "AppSettings", &settings);
    qmlRegisterSingletonInstance("CppAcademy", 1, 0, "Progress", &progress);
    qmlRegisterSingletonInstance("CppAcademy", 1, 0, "Content", &content);
    qmlRegisterSingletonInstance("CppAcademy", 1, 0, "Compiler", &compiler);
    qmlRegisterSingletonInstance("CppAcademy", 1, 0, "Editor", &editorSupport);

    static bool qmlErrorsInSmokeTest = false;
    if (smokeTest || uiCheck) {
        qInstallMessageHandler([](QtMsgType type, const QMessageLogContext &, const QString &message) {
            const bool isQmlProblem = message.contains(QStringLiteral(".qml"))
                || message.contains(QStringLiteral("QML"))
                || message.contains(QStringLiteral("TypeError"))
                || message.contains(QStringLiteral("ReferenceError"))
                || message.contains(QStringLiteral("is not defined"))
                || type == QtCriticalMsg || type == QtFatalMsg;
            if (isQmlProblem) {
                qmlErrorsInSmokeTest = true;
                fprintf(stderr, "SMOKE-ERROR: %s\n", qPrintable(message));
            }
        });
    }

    QQmlApplicationEngine engine;
    QObject::connect(
        &engine, &QQmlApplicationEngine::objectCreationFailed, &app,
        []() { QCoreApplication::exit(1); }, Qt::QueuedConnection);

    const QUrl mainUrl(QStringLiteral("qrc:/CppAcademy/Main.qml"));
    engine.load(mainUrl);
    if (engine.rootObjects().isEmpty())
        return 1;

    if (smokeTest) {
        QTimer::singleShot(2500, &app, [&app]() {
            fprintf(stderr, "SMOKE-RESULT: %s\n", qmlErrorsInSmokeTest ? "errors detected" : "ok");
            app.exit(qmlErrorsInSmokeTest ? 1 : 0);
        });
    }

    if (uiCheck) {
        QObject *root = engine.rootObjects().constFirst();
        auto invoke = [root](const char *method, const QVariant &arg) {
            const bool ok = QMetaObject::invokeMethod(root, method, Q_ARG(QVariant, arg));
            if (!ok) {
                qmlErrorsInSmokeTest = true;
                fprintf(stderr, "UI-INVOKE-FAIL: %s\n", method);
            }
        };
        auto invoke3 = [root](const char *method, const QVariant &a, const QVariant &b, const QVariant &c) {
            const bool ok = QMetaObject::invokeMethod(root, method, Q_ARG(QVariant, a), Q_ARG(QVariant, b), Q_ARG(QVariant, c));
            if (!ok) {
                qmlErrorsInSmokeTest = true;
                fprintf(stderr, "UI-INVOKE-FAIL: %s\n", method);
            }
        };
        auto callPage = [root](const char *name, const char *method) {
            QObject *page = root->findChild<QObject *>(QString::fromLatin1(name));
            if (!page) {
                qmlErrorsInSmokeTest = true;
                fprintf(stderr, "UI-PAGE-MISSING: %s\n", name);
                return;
            }
            if (!QMetaObject::invokeMethod(page, method)) {
                qmlErrorsInSmokeTest = true;
                fprintf(stderr, "UI-INVOKE-FAIL: %s::%s\n", name, method);
            }
        };
        auto setPageIndex = [root](const char *name, const char *prop, int value) {
            QObject *page = root->findChild<QObject *>(QString::fromLatin1(name));
            if (!page) {
                qmlErrorsInSmokeTest = true;
                fprintf(stderr, "UI-PAGE-MISSING: %s\n", name);
                return;
            }
            page->setProperty(prop, value);
        };
        const QString uiCode = QStringLiteral(
            "#include <iostream>\nint main() { std::cout << \"ui-ok\\n\"; return 0; }\n");
        QTimer::singleShot(100, [invoke]() { invoke("openLesson", QStringLiteral("s1-l1")); });
        QTimer::singleShot(600, [invoke3, uiCode]() {
            invoke3("openInPlayground", uiCode, QStringLiteral("ui.cpp"), true);
        });
        QTimer::singleShot(2300, [root, uiCode]() {
            QObject *page = root->findChild<QObject *>(QStringLiteral("playgroundPage"));
            QObject *editor = page ? page->findChild<QObject *>(QStringLiteral("playgroundEditor")) : nullptr;
            if (!page || !editor) {
                qmlErrorsInSmokeTest = true;
                fprintf(stderr, "UI-PAGE-MISSING: playground editor\n");
                return;
            }
            editor->setProperty("text", QStringLiteral("broken"));
            if (!QMetaObject::invokeMethod(page, "resetCode")) {
                qmlErrorsInSmokeTest = true;
                fprintf(stderr, "UI-INVOKE-FAIL: playgroundPage::resetCode\n");
                return;
            }
            if (editor->property("text").toString() != uiCode) {
                qmlErrorsInSmokeTest = true;
                fprintf(stderr, "UI-RESET-FAIL: code did not return to the loaded program\n");
            }
        });
        QTimer::singleShot(3000, [invoke]() { invoke("navigateTo", 3); });
        QTimer::singleShot(3050, [root, &settings]() {
            QObject *page = root->findChild<QObject *>(QStringLiteral("visualLabPage"));
            QObject *slider = page ? page->findChild<QObject *>(QStringLiteral("visualSpeedSlider")) : nullptr;
            if (!page || !slider) {
                qmlErrorsInSmokeTest = true;
                fprintf(stderr, "UI-PAGE-MISSING: visualLabPage speed slider\n");
                return;
            }
            if (!QMetaObject::invokeMethod(page, "setPlaybackSpeed", Q_ARG(QVariant, QVariant(1.25)))) {
                qmlErrorsInSmokeTest = true;
                fprintf(stderr, "UI-INVOKE-FAIL: visualLabPage::setPlaybackSpeed\n");
                return;
            }
            if (!qFuzzyCompare(settings.animationSpeed(), 1.25)) {
                qmlErrorsInSmokeTest = true;
                fprintf(stderr, "UI-SPEED-FAIL: playback speed did not update settings\n");
            }
        });
        QTimer::singleShot(3150, [root]() {
            QObject *page = root->findChild<QObject *>(QStringLiteral("visualLabPage"));
            QObject *slider = page ? page->findChild<QObject *>(QStringLiteral("visualSpeedSlider")) : nullptr;
            if (!slider || !qFuzzyCompare(slider->property("value").toDouble(), 1.25)) {
                qmlErrorsInSmokeTest = true;
                fprintf(stderr, "UI-SPEED-FAIL: local speed slider did not reflect the setting\n");
            }
        });
        const QList<int> demoIdx = {1, 2, 3, 4, 5, 6, 7};
        int delay = 3300;
        for (int d : demoIdx) {
            QTimer::singleShot(delay, [setPageIndex, d]() { setPageIndex("visualLabPage", "selectedIndex", d); });
            delay += 160;
            QTimer::singleShot(delay, [setPageIndex]() { setPageIndex("visualLabPage", "stepIndex", 1); });
            delay += 160;
            QTimer::singleShot(delay, [setPageIndex]() { setPageIndex("visualLabPage", "stepIndex", 2); });
            delay += 160;
        }
        const int exStart = delay + 160;
        QTimer::singleShot(exStart, [invoke]() { invoke("navigateTo", 4); });
        QTimer::singleShot(exStart + 200, [setPageIndex]() { setPageIndex("exercisesPage", "selectedIndex", 0); });
        QTimer::singleShot(exStart + 350, [setPageIndex]() { setPageIndex("exercisesPage", "selectedOption", 1); });
        QTimer::singleShot(exStart + 450, [callPage]() { callPage("exercisesPage", "submitChoice"); });
        QTimer::singleShot(exStart + 550, [root]() {
            QObject *page = root->findChild<QObject *>(QStringLiteral("exercisesPage"));
            if (!page || !QMetaObject::invokeMethod(page, "showNextHint")
                || page->property("hintsRevealed").toInt() != 1) {
                qmlErrorsInSmokeTest = true;
                fprintf(stderr, "UI-HINT-FAIL: first hint was not revealed progressively\n");
            }
        });
        QTimer::singleShot(exStart + 620, [root]() {
            QObject *page = root->findChild<QObject *>(QStringLiteral("exercisesPage"));
            if (!page || !QMetaObject::invokeMethod(page, "showNextHint")
                || page->property("hintsRevealed").toInt() != 2) {
                qmlErrorsInSmokeTest = true;
                fprintf(stderr, "UI-HINT-FAIL: second hint was not revealed progressively\n");
            }
        });
        QTimer::singleShot(exStart + 700, [setPageIndex]() { setPageIndex("exercisesPage", "selectedIndex", 3); });
        QTimer::singleShot(exStart + 900, [callPage]() { callPage("exercisesPage", "runTests"); });
        const int later = exStart + 3200;
        QTimer::singleShot(later, [invoke]() { invoke("navigateTo", 5); });
        QTimer::singleShot(later + 200, [setPageIndex]() { setPageIndex("projectsPage", "selectedIndex", 1); });
        QTimer::singleShot(later + 300, [setPageIndex]() { setPageIndex("projectsPage", "selectedIndex", 3); });
        QTimer::singleShot(later + 400, [invoke]() { invoke("navigateTo", 6); });
        QTimer::singleShot(later + 600, [invoke]() { invoke("navigateTo", 7); });
        QTimer::singleShot(later + 800, [invoke]() { invoke("navigateTo", 0); });
        QTimer::singleShot(later + 1100, [invoke]() { invoke("openLesson", QStringLiteral("s7-l5")); });
        QTimer::singleShot(later + 1800, &app, [&app]() {
            fprintf(stderr, "UI-CHECK-RESULT: %s\n", qmlErrorsInSmokeTest ? "errors detected" : "ok");
            app.exit(qmlErrorsInSmokeTest ? 1 : 0);
        });
    }

    return app.exec();
}
