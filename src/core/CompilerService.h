// SPDX-License-Identifier: AGPL-3.0-only
#pragma once

#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantList>
#include <memory>

class QProcess;

class CompilerService : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool ready READ ready NOTIFY readyChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool cpp23Supported READ cpp23Supported NOTIFY compilerChanged)
    Q_PROPERTY(QString compilerPath READ compilerPath NOTIFY compilerChanged)
    Q_PROPERTY(QString compilerName READ compilerName NOTIFY compilerChanged)
    Q_PROPERTY(QString compilerVersion READ compilerVersion NOTIFY compilerChanged)
    Q_PROPERTY(QVariantList compilers READ compilers NOTIFY readyChanged)
    Q_PROPERTY(bool sandboxAvailable READ sandboxAvailable NOTIFY sandboxChanged)
    Q_PROPERTY(QString sandboxBackend READ sandboxBackend NOTIFY sandboxChanged)
    Q_PROPERTY(QString phase READ phase NOTIFY stateChanged)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY stateChanged)
    Q_PROPERTY(QString diagnostics READ diagnostics NOTIFY stateChanged)
    Q_PROPERTY(QString programOutput READ programOutput NOTIFY stateChanged)
    Q_PROPERTY(int lastExitCode READ lastExitCode NOTIFY stateChanged)
    Q_PROPERTY(QVariantList testResults READ testResults NOTIFY stateChanged)
    Q_PROPERTY(bool outputTruncated READ outputTruncated NOTIFY stateChanged)

public:
    explicit CompilerService(QObject *parent = nullptr);
    ~CompilerService() override;

    bool ready() const { return m_ready; }
    bool busy() const { return m_busy; }
    bool cpp23Supported() const { return m_cpp23Supported; }
    QString compilerPath() const { return m_compilerPath; }
    QString compilerName() const { return m_compilerName; }
    QString compilerVersion() const { return m_compilerVersion; }
    QVariantList compilers() const { return m_compilers; }
    bool sandboxAvailable() const { return m_sandboxAvailable; }
    QString sandboxBackend() const { return m_sandboxBackend; }
    QString phase() const { return m_phase; }
    QString statusMessage() const { return m_statusMessage; }
    QString diagnostics() const { return m_diagnostics; }
    QString programOutput() const { return m_programOutput; }
    int lastExitCode() const { return m_lastExitCode; }
    QVariantList testResults() const { return m_testResults; }
    bool outputTruncated() const { return m_outputTruncated; }

    Q_INVOKABLE void detect();
    Q_INVOKABLE void selectCompiler(const QString &path);
    Q_INVOKABLE void compile(const QString &code);
    Q_INVOKABLE void run(const QString &code, const QString &stdinText);
    Q_INVOKABLE void runTests(const QString &code, const QVariantList &tests);
    Q_INVOKABLE void cancel();

signals:
    void readyChanged();
    void busyChanged();
    void compilerChanged();
    void sandboxChanged();
    void stateChanged();
    void compileFinished(bool success);
    void runFinished(bool success);
    void testsFinished(bool allPassed);

private:
    struct Job;

    enum class Mode { CompileOnly, Run, Tests };
    enum class Phase { Compile, Run, Test };

    void startJob(Mode mode, const QString &code, const QString &stdinText, const QVariantList &tests);
    void startCompileProcess();
    void startRunProcess();
    void startTestProcess();
    void attachProcess(QProcess *process, int timeoutMs);
    void onReadyRead();
    void onProcessFinished(int exitCode);
    void onProcessError();
    void onTimeout();
    void cleanupJob();
    void finishJob(bool success);
    void failImmediately(Mode mode, const QString &message, bool compileDiagnostics = false);
    void setPhase(const QString &phase, const QString &status);
    QStringList buildSandboxArgs(const QString &workDir) const;
    bool detectSandbox();
    QString detectCompilerVersion(const QString &path) const;
    bool checkCpp23(const QString &path) const;
    static QString normalizeOutput(QString text);

    bool m_ready = false;
    bool m_busy = false;
    bool m_cpp23Supported = false;
    QString m_compilerPath;
    QString m_compilerName;
    QString m_compilerVersion;
    QVariantList m_compilers;
    bool m_sandboxAvailable = false;
    QString m_sandboxBackend;
    QString m_bwrapPath;
    QString m_prlimitPath;
    QString m_phase = QStringLiteral("idle");
    QString m_statusMessage;
    QString m_diagnostics;
    QString m_programOutput;
    int m_lastExitCode = 0;
    QVariantList m_testResults;
    bool m_outputTruncated = false;
    std::unique_ptr<Job> m_job;
};
