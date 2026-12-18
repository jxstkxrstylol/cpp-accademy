// SPDX-License-Identifier: AGPL-3.0-only
#include "CompilerService.h"

#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QTimer>

namespace {
constexpr int kMaxOutputBytes = 64 * 1024;
constexpr int kCompileTimeoutMs = 25000;
constexpr int kRunTimeoutMs = 6000;
constexpr int kTestTimeoutMs = 4000;

const char *kProbeSource = R"cpp(
#include <bit>
#include <cstddef>
#include <expected>
#include <utility>

consteval int check(int value)
{
    if consteval {
        return value + 1;
    } else {
        return value;
    }
}

int main()
{
    std::expected<int, int> value{41};
    auto underlying = std::to_underlying(std::byte{1});
    auto swapped = std::byteswap(1u);
    return *value + static_cast<int>(underlying) + static_cast<int>(swapped) + check(0) - 46;
}
)cpp";
} // namespace

struct CompilerService::Job
{
    Mode mode = Mode::CompileOnly;
    Phase phase = Phase::Compile;
    QTemporaryDir dir;
    QString stdinText;
    QVariantList tests;
    int testIndex = 0;
    QVariantList results;
    QProcess *proc = nullptr;
    QTimer *timer = nullptr;
    QString compileBuffer;
    QString outBuffer;
    QString errBuffer;
    bool timedOut = false;
    bool cancelled = false;
    bool truncated = false;
    QElapsedTimer elapsed;
    int testExitCode = 0;
};

CompilerService::CompilerService(QObject *parent)
    : QObject(parent)
{
}

CompilerService::~CompilerService()
{
    cleanupJob();
}

QString CompilerService::detectCompilerVersion(const QString &path) const
{
    QProcess process;
    process.start(path, {QStringLiteral("--version")});
    if (!process.waitForFinished(2500)) {
        process.kill();
        process.waitForFinished(500);
        return QStringLiteral("unknown version");
    }
    const QString output = QString::fromLocal8Bit(process.readAllStandardOutput()).trimmed();
    const QString firstLine = output.section(QLatin1Char('\n'), 0, 0).trimmed();
    return firstLine.isEmpty() ? QStringLiteral("unknown version") : firstLine;
}

bool CompilerService::checkCpp23(const QString &path) const
{
    QTemporaryDir dir;
    if (!dir.isValid())
        return false;
    const QString source = dir.filePath(QStringLiteral("probe.cpp"));
    QFile file(source);
    if (!file.open(QIODevice::WriteOnly))
        return false;
    file.write(kProbeSource);
    file.close();

    QProcess process;
    process.start(path, {QStringLiteral("-std=c++23"), QStringLiteral("-fsyntax-only"), source});
    if (!process.waitForFinished(12000)) {
        process.kill();
        process.waitForFinished(500);
        return false;
    }
    return process.exitStatus() == QProcess::NormalExit && process.exitCode() == 0;
}

bool CompilerService::detectSandbox()
{
    m_bwrapPath = QStandardPaths::findExecutable(QStringLiteral("bwrap"));
    m_prlimitPath = QStandardPaths::findExecutable(QStringLiteral("prlimit"));
    if (!m_prlimitPath.isEmpty()) {
        const QString canonicalPath = QFileInfo(m_prlimitPath).canonicalFilePath();
        if (!canonicalPath.isEmpty())
            m_prlimitPath = canonicalPath;
    }

    m_sandboxAvailable = false;
    m_sandboxBackend = QStringLiteral("unavailable");

    QStringList missingTools;
    if (m_bwrapPath.isEmpty())
        missingTools.append(QStringLiteral("bubblewrap"));
    if (m_prlimitPath.isEmpty())
        missingTools.append(QStringLiteral("prlimit"));
    if (!missingTools.isEmpty()) {
        m_sandboxBackend = QStringLiteral("unavailable (%1 required)").arg(missingTools.join(QStringLiteral(" and ")));
        return false;
    }

    QString truePath = QStandardPaths::findExecutable(QStringLiteral("true"));
    if (!truePath.isEmpty()) {
        const QString canonicalPath = QFileInfo(truePath).canonicalFilePath();
        if (!canonicalPath.isEmpty())
            truePath = canonicalPath;
    }
    if (truePath.isEmpty()) {
        m_sandboxBackend = QStringLiteral("unavailable (true utility not found)");
        return false;
    }

    for (int attempt = 0; attempt < 2; ++attempt) {
        QProcess probe;
        QStringList args = {
            QStringLiteral("--die-with-parent"), QStringLiteral("--new-session"),
            QStringLiteral("--unshare-all"), QStringLiteral("--cap-drop"), QStringLiteral("ALL"),
            QStringLiteral("--ro-bind"), QStringLiteral("/usr"), QStringLiteral("/usr"),
            QStringLiteral("--ro-bind-try"), QStringLiteral("/lib"), QStringLiteral("/lib"),
            QStringLiteral("--ro-bind-try"), QStringLiteral("/lib64"), QStringLiteral("/lib64"),
            QStringLiteral("--ro-bind-try"), QStringLiteral("/etc/ld.so.cache"), QStringLiteral("/etc/ld.so.cache"),
            QStringLiteral("--tmpfs"), QStringLiteral("/tmp"),
            QStringLiteral("--proc"), QStringLiteral("/proc"),
            QStringLiteral("--dev"), QStringLiteral("/dev"),
            QStringLiteral("--dir"), QStringLiteral("/sandbox-tools"),
            QStringLiteral("--ro-bind"), m_prlimitPath, QStringLiteral("/sandbox-tools/prlimit"),
            QStringLiteral("--clearenv"), QStringLiteral("--setenv"), QStringLiteral("PATH"),
            QStringLiteral("/usr/bin:/bin"),
            QStringLiteral("--"), QStringLiteral("/sandbox-tools/prlimit"),
            QStringLiteral("--as=268435456"), QStringLiteral("--cpu=5"),
            QStringLiteral("--nproc=64"), QStringLiteral("--stack=16777216"),
            QStringLiteral("--"), truePath
        };
        probe.start(m_bwrapPath, args);
        if (!probe.waitForFinished(4000)) {
            probe.kill();
            probe.waitForFinished(500);
            continue;
        }
        if (probe.exitStatus() == QProcess::NormalExit && probe.exitCode() == 0) {
            m_sandboxAvailable = true;
            m_sandboxBackend = QStringLiteral("bubblewrap + prlimit");
            return true;
        }
    }

    m_sandboxBackend = QStringLiteral("bubblewrap + prlimit (namespace or limit probe failed)");
    return false;
}

void CompilerService::detect()
{
    if (m_busy)
        return;

    const QString previousPath = m_compilerPath;
    m_compilers.clear();

    QStringList candidates;
    for (const QString &name : {QStringLiteral("g++"), QStringLiteral("clang++"), QStringLiteral("c++")}) {
        const QString path = QStandardPaths::findExecutable(name);
        if (!path.isEmpty())
            candidates.append(path);
    }

    QStringList seen;
    for (const QString &candidate : std::as_const(candidates)) {
        const QString canonical = QFileInfo(candidate).canonicalFilePath();
        const QString key = canonical.isEmpty() ? candidate : canonical;
        if (seen.contains(key))
            continue;
        seen.append(key);

        QVariantMap info;
        info[QStringLiteral("path")] = candidate;
        info[QStringLiteral("name")] = QFileInfo(candidate).fileName();
        info[QStringLiteral("version")] = detectCompilerVersion(candidate);
        const bool supports = checkCpp23(candidate);
        info[QStringLiteral("cpp23")] = supports;
        info[QStringLiteral("verified")] =
            supports ? QStringLiteral("Verified with -std=c++23: std::expected, std::byteswap, std::to_underlying, if consteval")
                     : QStringLiteral("-std=c++23 probe failed");
        m_compilers.append(info);
    }

    QString selected;
    if (!previousPath.isEmpty()) {
        for (const QVariant &entry : std::as_const(m_compilers)) {
            if (entry.toMap().value(QStringLiteral("path")).toString() == previousPath) {
                selected = previousPath;
                break;
            }
        }
    }
    if (selected.isEmpty()) {
        for (const QVariant &entry : std::as_const(m_compilers)) {
            const QVariantMap info = entry.toMap();
            if (info.value(QStringLiteral("cpp23")).toBool()) {
                selected = info.value(QStringLiteral("path")).toString();
                break;
            }
        }
    }
    if (selected.isEmpty() && !m_compilers.isEmpty())
        selected = m_compilers.first().toMap().value(QStringLiteral("path")).toString();

    m_compilerPath.clear();
    m_compilerName.clear();
    m_compilerVersion.clear();
    m_cpp23Supported = false;
    if (!selected.isEmpty()) {
        for (const QVariant &entry : std::as_const(m_compilers)) {
            const QVariantMap info = entry.toMap();
            if (info.value(QStringLiteral("path")).toString() == selected) {
                m_compilerPath = selected;
                m_compilerName = info.value(QStringLiteral("name")).toString();
                m_compilerVersion = info.value(QStringLiteral("version")).toString();
                m_cpp23Supported = info.value(QStringLiteral("cpp23")).toBool();
                break;
            }
        }
    }

    detectSandbox();
    m_ready = true;
    emit readyChanged();
    emit compilerChanged();
    emit sandboxChanged();
}

void CompilerService::selectCompiler(const QString &path)
{
    for (const QVariant &entry : std::as_const(m_compilers)) {
        const QVariantMap info = entry.toMap();
        if (info.value(QStringLiteral("path")).toString() == path) {
            m_compilerPath = path;
            m_compilerName = info.value(QStringLiteral("name")).toString();
            m_compilerVersion = info.value(QStringLiteral("version")).toString();
            m_cpp23Supported = info.value(QStringLiteral("cpp23")).toBool();
            emit compilerChanged();
            return;
        }
    }
}

QString CompilerService::normalizeOutput(QString text)
{
    text.replace(QStringLiteral("\r\n"), QStringLiteral("\n"));
    QStringList lines = text.split(QLatin1Char('\n'));
    for (QString &line : lines) {
        while (line.endsWith(QLatin1Char(' ')) || line.endsWith(QLatin1Char('\t')))
            line.chop(1);
    }
    while (!lines.isEmpty() && lines.last().isEmpty())
        lines.removeLast();
    return lines.join(QLatin1Char('\n'));
}

void CompilerService::setPhase(const QString &phase, const QString &status)
{
    m_phase = phase;
    m_statusMessage = status;
    emit stateChanged();
}

void CompilerService::failImmediately(Mode mode, const QString &message, bool compileDiagnostics)
{
    m_phase = QStringLiteral("idle");
    m_statusMessage = message;
    if (compileDiagnostics)
        m_diagnostics = message;
    emit stateChanged();
    switch (mode) {
    case Mode::CompileOnly:
        emit compileFinished(false);
        break;
    case Mode::Run:
        emit runFinished(false);
        break;
    case Mode::Tests:
        emit testsFinished(false);
        break;
    }
}

void CompilerService::compile(const QString &code)
{
    startJob(Mode::CompileOnly, code, QString(), {});
}

void CompilerService::run(const QString &code, const QString &stdinText)
{
    startJob(Mode::Run, code, stdinText, {});
}

void CompilerService::runTests(const QString &code, const QVariantList &tests)
{
    startJob(Mode::Tests, code, QString(), tests);
}

void CompilerService::startJob(Mode mode, const QString &code, const QString &stdinText, const QVariantList &tests)
{
    if (m_busy)
        return;

    m_diagnostics.clear();
    m_programOutput.clear();
    m_testResults.clear();
    m_outputTruncated = false;
    m_lastExitCode = 0;

    if (!m_ready) {
        failImmediately(mode, QStringLiteral("Compiler detection has not finished yet."));
        return;
    }
    if (m_compilerPath.isEmpty()) {
        failImmediately(mode, QStringLiteral("No C++ compiler was found. Install g++ or clang++."));
        return;
    }
    if (!m_cpp23Supported) {
        failImmediately(mode, QStringLiteral("The selected compiler does not support the verified C++23 feature set. Select a C++23-capable compiler."));
        return;
    }
    if (code.trimmed().isEmpty()) {
        failImmediately(mode, QStringLiteral("Nothing to compile: the editor is empty."), true);
        return;
    }
    if (mode == Mode::Tests) {
        if (tests.isEmpty()) {
            failImmediately(mode, QStringLiteral("No test cases were provided."), true);
            return;
        }
        for (qsizetype index = 0; index < tests.size(); ++index) {
            const QVariantMap testCase = tests.at(index).toMap();
            if (testCase.isEmpty() || !testCase.contains(QStringLiteral("expected"))
                || !testCase.value(QStringLiteral("expected")).isValid()
                || testCase.value(QStringLiteral("expected")).isNull()) {
                failImmediately(mode,
                                QStringLiteral("Invalid test case %1: expected output is missing.").arg(index + 1),
                                true);
                return;
            }
        }
    }
    if (mode != Mode::CompileOnly && !m_sandboxAvailable) {
        failImmediately(mode, QStringLiteral("Sandbox unavailable: execution requires bubblewrap, prlimit, and a successful isolation probe."));
        return;
    }

    auto job = std::make_unique<Job>();
    job->mode = mode;
    job->phase = Phase::Compile;
    job->stdinText = stdinText;
    job->tests = tests;
    if (!job->dir.isValid()) {
        failImmediately(mode, QStringLiteral("Cannot create a temporary build directory."), true);
        return;
    }

    const QString sourcePath = job->dir.filePath(QStringLiteral("main.cpp"));
    QFile source(sourcePath);
    if (!source.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        failImmediately(mode, QStringLiteral("Cannot write source file: %1").arg(source.errorString()), true);
        return;
    }
    source.write(code.toUtf8());
    source.close();

    m_job = std::move(job);
    m_busy = true;
    emit busyChanged();
    m_diagnostics.clear();
    m_programOutput.clear();
    setPhase(QStringLiteral("compiling"), QStringLiteral("Compiling main.cpp with -std=c++23..."));
    startCompileProcess();
}

void CompilerService::attachProcess(QProcess *process, int timeoutMs)
{
    m_job->proc = process;
    process->setProcessChannelMode(QProcess::SeparateChannels);
    connect(process, &QProcess::readyReadStandardOutput, this, &CompilerService::onReadyRead);
    connect(process, &QProcess::readyReadStandardError, this, &CompilerService::onReadyRead);
    connect(process, &QProcess::finished, this, [this](int exitCode, QProcess::ExitStatus) {
        onProcessFinished(exitCode);
    });
    connect(process, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart)
            onProcessError();
    });

    auto *timer = new QTimer(this);
    timer->setSingleShot(true);
    connect(timer, &QTimer::timeout, this, &CompilerService::onTimeout);
    m_job->timer = timer;
    timer->start(timeoutMs);
}

void CompilerService::startCompileProcess()
{
    auto *process = new QProcess(this);
    process->setWorkingDirectory(m_job->dir.path());
    const QString sourcePath = m_job->dir.filePath(QStringLiteral("main.cpp"));
    const QString binaryPath = m_job->dir.filePath(QStringLiteral("program"));
    QStringList args = {QStringLiteral("-std=c++23"), QStringLiteral("-O0"), QStringLiteral("-Wall"),
                        QStringLiteral("-Wextra"), QStringLiteral("-fdiagnostics-color=never"),
                        QStringLiteral("-o"), binaryPath, sourcePath};
    m_job->elapsed.start();
    attachProcess(process, kCompileTimeoutMs);
    process->start(m_compilerPath, args);
}

QStringList CompilerService::buildSandboxArgs(const QString &workDir) const
{
    QStringList args;
    args << QStringLiteral("--die-with-parent") << QStringLiteral("--new-session")
         << QStringLiteral("--unshare-all") << QStringLiteral("--cap-drop") << QStringLiteral("ALL")
         << QStringLiteral("--ro-bind") << QStringLiteral("/usr") << QStringLiteral("/usr")
         << QStringLiteral("--ro-bind-try") << QStringLiteral("/lib") << QStringLiteral("/lib")
         << QStringLiteral("--ro-bind-try") << QStringLiteral("/lib64") << QStringLiteral("/lib64")
         << QStringLiteral("--ro-bind-try") << QStringLiteral("/etc/ld.so.cache") << QStringLiteral("/etc/ld.so.cache")
         << QStringLiteral("--tmpfs") << QStringLiteral("/tmp")
         << QStringLiteral("--proc") << QStringLiteral("/proc")
         << QStringLiteral("--dev") << QStringLiteral("/dev")
         << QStringLiteral("--dir") << QStringLiteral("/sandbox-tools")
         << QStringLiteral("--ro-bind") << m_prlimitPath << QStringLiteral("/sandbox-tools/prlimit")
         << QStringLiteral("--bind") << workDir << QStringLiteral("/work")
         << QStringLiteral("--chdir") << QStringLiteral("/work")
         << QStringLiteral("--clearenv")
         << QStringLiteral("--setenv") << QStringLiteral("PATH") << QStringLiteral("/usr/bin:/bin")
         << QStringLiteral("--setenv") << QStringLiteral("HOME") << QStringLiteral("/tmp")
         << QStringLiteral("--setenv") << QStringLiteral("LANG") << QStringLiteral("C.UTF-8")
         << QStringLiteral("--")
         << QStringLiteral("/sandbox-tools/prlimit") << QStringLiteral("--as=268435456")
         << QStringLiteral("--cpu=5") << QStringLiteral("--nproc=64")
         << QStringLiteral("--stack=16777216") << QStringLiteral("--")
         << QStringLiteral("/work/program");
    return args;
}

void CompilerService::startRunProcess()
{
    const Mode mode = m_job->mode;
    const bool isTest = mode == Mode::Tests;
    m_job->phase = isTest ? Phase::Test : Phase::Run;
    m_job->outBuffer.clear();
    m_job->errBuffer.clear();
    m_job->timedOut = false;
    m_job->truncated = false;

    QString stdinText = m_job->stdinText;
    QString label = QStringLiteral("Running in bubblewrap sandbox...");
    if (isTest) {
        const QVariantMap test = m_job->tests.at(m_job->testIndex).toMap();
        stdinText = test.value(QStringLiteral("input")).toString();
        label = QStringLiteral("Running test %1 of %2...").arg(m_job->testIndex + 1).arg(m_job->tests.size());
    } else {
        m_programOutput.clear();
    }
    setPhase(QStringLiteral("running"), label);

    auto *process = new QProcess(this);
    process->setWorkingDirectory(m_job->dir.path());
    attachProcess(process, isTest ? kTestTimeoutMs : kRunTimeoutMs);
    const QStringList args = buildSandboxArgs(m_job->dir.path());
    process->start(m_bwrapPath, args);
    if (!stdinText.isEmpty())
        process->write(stdinText.toUtf8());
    process->closeWriteChannel();
}

void CompilerService::startTestProcess()
{
    startRunProcess();
}

void CompilerService::onReadyRead()
{
    if (!m_job || !m_job->proc)
        return;
    QProcess *process = m_job->proc;
    const QByteArray outBytes = process->readAllStandardOutput();
    const QByteArray errBytes = process->readAllStandardError();

    auto appendCapped = [this](QString &dest, const QByteArray &bytes) {
        if (bytes.isEmpty())
            return;
        dest += QString::fromUtf8(bytes);
        if (dest.size() > kMaxOutputBytes) {
            dest.truncate(kMaxOutputBytes);
            m_job->truncated = true;
            if (m_job->proc)
                m_job->proc->kill();
        }
    };

    if (m_job->phase == Phase::Compile) {
        appendCapped(m_job->compileBuffer, outBytes);
        appendCapped(m_job->compileBuffer, errBytes);
    } else {
        appendCapped(m_job->outBuffer, outBytes);
        appendCapped(m_job->errBuffer, errBytes);
        if (m_job->mode == Mode::Run) {
            m_programOutput = m_job->outBuffer + m_job->errBuffer;
            emit stateChanged();
        }
    }
}

void CompilerService::onProcessError()
{
    if (!m_job)
        return;
    const Mode mode = m_job->mode;
    const QString message = QStringLiteral("Failed to start process: %1").arg(m_job->proc ? m_job->proc->errorString() : QStringLiteral("unknown error"));
    cleanupJob();
    m_busy = false;
    emit busyChanged();
    m_phase = QStringLiteral("idle");
    m_statusMessage = message;
    if (mode == Mode::CompileOnly)
        m_diagnostics = message;
    emit stateChanged();
    switch (mode) {
    case Mode::CompileOnly: emit compileFinished(false); break;
    case Mode::Run: emit runFinished(false); break;
    case Mode::Tests: emit testsFinished(false); break;
    }
}

void CompilerService::onTimeout()
{
    if (!m_job || !m_job->proc)
        return;
    m_job->timedOut = true;
    m_job->proc->kill();
}

void CompilerService::onProcessFinished(int exitCode)
{
    if (!m_job || !m_job->proc)
        return;

    if (m_job->timer) {
        m_job->timer->stop();
        m_job->timer->deleteLater();
        m_job->timer = nullptr;
    }

    QProcess *process = m_job->proc;
    m_job->proc = nullptr;
    const QByteArray restOut = process->readAllStandardOutput();
    const QByteArray restErr = process->readAllStandardError();
    process->deleteLater();

    auto appendBounded = [this](QString &dest, const QByteArray &bytes) {
        if (bytes.isEmpty())
            return;
        dest += QString::fromUtf8(bytes);
        if (dest.size() > kMaxOutputBytes) {
            dest.truncate(kMaxOutputBytes);
            m_job->truncated = true;
        }
    };

    if (m_job->phase == Phase::Compile) {
        appendBounded(m_job->compileBuffer, restOut);
        appendBounded(m_job->compileBuffer, restErr);
        m_diagnostics = m_job->compileBuffer.trimmed();
        const bool ok = !m_job->cancelled && !m_job->timedOut && !m_job->truncated && exitCode == 0;
        if (m_job->cancelled) {
            m_diagnostics = m_diagnostics.isEmpty() ? QStringLiteral("Compilation cancelled.") : m_diagnostics + QStringLiteral("\nCompilation cancelled.");
        } else if (m_job->timedOut) {
            m_diagnostics += (m_diagnostics.isEmpty() ? QString() : QStringLiteral("\n")) + QStringLiteral("Compilation timed out after 25 seconds.");
        } else if (m_job->truncated) {
            m_diagnostics += QStringLiteral("\nCompiler output truncated at 64 KB.");
        }
        if (!ok) {
            m_lastExitCode = exitCode;
            m_statusMessage = QStringLiteral("Compilation failed");
            finishJob(false);
            return;
        }

        if (m_job->mode == Mode::CompileOnly) {
            m_lastExitCode = 0;
            m_programOutput = QString();
            finishJob(true);
        } else {
            startRunProcess();
        }
        return;
    }

    appendBounded(m_job->outBuffer, restOut);
    appendBounded(m_job->errBuffer, restErr);

    if (m_job->phase == Phase::Run) {
        m_programOutput = m_job->outBuffer + m_job->errBuffer;
        if (m_job->timedOut) {
            m_programOutput += (m_programOutput.isEmpty() ? QString() : QStringLiteral("\n"))
                + QStringLiteral("[time limit exceeded: process killed after 6 seconds]");
        }
        if (m_job->truncated) {
            m_programOutput += (m_programOutput.isEmpty() ? QString() : QStringLiteral("\n"))
                + QStringLiteral("[output truncated at 64 KB: process killed]");
        }
        if (m_job->cancelled)
            m_programOutput += (m_programOutput.isEmpty() ? QString() : QStringLiteral("\n")) + QStringLiteral("[cancelled]");
        m_lastExitCode = exitCode;
        const bool ok = !m_job->cancelled && !m_job->timedOut && !m_job->truncated && exitCode == 0;
        if (!ok) {
            if (m_job->timedOut)
                m_statusMessage = QStringLiteral("Execution timed out (6 s limit)");
            else if (m_job->cancelled)
                m_statusMessage = QStringLiteral("Cancelled");
            else if (m_job->truncated)
                m_statusMessage = QStringLiteral("Output limit exceeded (64 KB)");
            else
                m_statusMessage = QStringLiteral("Exited with code %1").arg(exitCode);
        }
        finishJob(ok);
        return;
    }

    const QVariantMap test = m_job->tests.at(m_job->testIndex).toMap();
    const QString expected = test.value(QStringLiteral("expected")).toString();
    const QString actual = m_job->outBuffer;
    const bool passed = !m_job->cancelled && !m_job->timedOut && !m_job->truncated
        && exitCode == 0 && normalizeOutput(actual) == normalizeOutput(expected);

    QVariantMap result;
    result[QStringLiteral("index")] = m_job->testIndex;
    result[QStringLiteral("name")] = test.value(QStringLiteral("name"), QStringLiteral("Test %1").arg(m_job->testIndex + 1)).toString();
    result[QStringLiteral("input")] = test.value(QStringLiteral("input")).toString();
    result[QStringLiteral("expected")] = expected;
    result[QStringLiteral("actual")] = actual;
    result[QStringLiteral("stderr")] = m_job->errBuffer;
    result[QStringLiteral("visible")] = test.value(QStringLiteral("visible"), true).toBool();
    result[QStringLiteral("passed")] = passed;
    result[QStringLiteral("exitCode")] = exitCode;
    result[QStringLiteral("timedOut")] = m_job->timedOut;
    m_job->results.append(result);
    m_testResults = m_job->results;

    ++m_job->testIndex;
    if (m_job->testIndex < m_job->tests.size()) {
        startTestProcess();
        return;
    }

    bool allPassed = true;
    for (const QVariant &entry : std::as_const(m_testResults)) {
        if (!entry.toMap().value(QStringLiteral("passed")).toBool()) {
            allPassed = false;
            break;
        }
    }
    m_statusMessage = QStringLiteral("Tests: %1 of %2 passed").arg(
        [this]() {
            int count = 0;
            for (const QVariant &entry : std::as_const(m_testResults))
                if (entry.toMap().value(QStringLiteral("passed")).toBool())
                    ++count;
            return count;
        }(),
        m_testResults.size());
    finishJob(allPassed);
}

void CompilerService::cleanupJob()
{
    if (!m_job)
        return;
    if (m_job->timer) {
        m_job->timer->stop();
        m_job->timer->deleteLater();
        m_job->timer = nullptr;
    }
    if (m_job->proc) {
        QProcess *process = m_job->proc;
        m_job->proc = nullptr;
        process->disconnect(this);
        if (process->state() != QProcess::NotRunning) {
            process->kill();
        }
        process->deleteLater();
    }
    m_job.reset();
}

void CompilerService::finishJob(bool success)
{
    const Mode mode = m_job->mode;
    const bool truncated = m_job->truncated;
    cleanupJob();

    m_busy = false;
    m_outputTruncated = truncated;
    m_phase = QStringLiteral("idle");
    if (mode == Mode::CompileOnly) {
        if (success) {
            m_programOutput.clear();
            m_statusMessage = QStringLiteral("Compiled successfully with -std=c++23.");
        } else if (m_statusMessage.isEmpty() || m_statusMessage.startsWith(QStringLiteral("Compiling"))) {
            m_statusMessage = QStringLiteral("Compilation failed.");
        }
    } else if (mode == Mode::Run) {
        if (success) {
            m_statusMessage = QStringLiteral("Program exited with code 0.");
        } else if (m_statusMessage.startsWith(QStringLiteral("Running"))) {
            m_statusMessage = QStringLiteral("Program failed.");
        }
    }

    emit busyChanged();
    emit stateChanged();
    switch (mode) {
    case Mode::CompileOnly:
        emit compileFinished(success);
        break;
    case Mode::Run:
        emit runFinished(success);
        break;
    case Mode::Tests:
        emit testsFinished(success);
        break;
    }
}

void CompilerService::cancel()
{
    if (!m_job || !m_busy)
        return;
    m_job->cancelled = true;
    if (m_job->proc) {
        m_job->proc->kill();
    } else {
        m_statusMessage = QStringLiteral("Cancelled");
        finishJob(false);
    }
}
