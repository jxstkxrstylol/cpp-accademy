// SPDX-License-Identifier: AGPL-3.0-only
#include "core/CompilerService.h"
#include "core/ContentRepository.h"
#include "core/EditorSupport.h"
#include "core/ProgressBackend.h"

#include <QDir>
#include <QEventLoop>
#include <QFile>
#include <QGuiApplication>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QSet>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QTextBlock>
#include <QTextDocument>
#include <QTextLayout>
#include <QTimer>
#include <QUrl>
#include <QVariantList>
#include <QVariantMap>
#include <QXmlStreamReader>

#include <cstdio>
#include <functional>

namespace {

int gChecks = 0;
int gFailures = 0;

void reportFailure(const char *file, int line, const QString &message)
{
    ++gFailures;
    std::fprintf(stderr, "FAIL %s:%d: %s\n", file, line, qPrintable(message));
}

#define CHECK_TRUE(expr)                                                                                   \
    do {                                                                                                   \
        ++gChecks;                                                                                         \
        if (!(expr))                                                                                       \
            reportFailure(__FILE__, __LINE__, QStringLiteral("condition failed: %1").arg(QStringLiteral(#expr))); \
    } while (false)

#define CHECK_STR(actual, expected)                                                                        \
    do {                                                                                                   \
        ++gChecks;                                                                                         \
        const QString a_ = (actual);                                                                       \
        const QString e_ = (expected);                                                                     \
        if (a_ != e_)                                                                                      \
            reportFailure(__FILE__, __LINE__, QStringLiteral("%1: got '%2', expected '%3'")                 \
                                                 .arg(QStringLiteral(#actual), a_, e_));                       \
    } while (false)

#define CHECK_INT(actual, expected)                                                                        \
    do {                                                                                                   \
        ++gChecks;                                                                                         \
        const qlonglong a_ = static_cast<qlonglong>(actual);                                               \
        const qlonglong e_ = static_cast<qlonglong>(expected);                                             \
        if (a_ != e_)                                                                                      \
            reportFailure(__FILE__, __LINE__, QStringLiteral("%1: got %2, expected %3")                     \
                                                 .arg(QStringLiteral(#actual)).arg(a_).arg(e_));               \
    } while (false)

QStringList splitLines(const QString &text)
{
    return text.split(QLatin1Char('\n'));
}

QList<int> recurrence(const QVariant &value)
{
    const QVariantList list = value.toList();
    QList<int> out;
    out.reserve(list.size());
    for (const QVariant &entry : list)
        out.append(entry.toInt());
    return out;
}

bool validateCell(const QVariantMap &cell, const QString &where)
{
    const bool hasName = !cell.value(QStringLiteral("name")).toString().trimmed().isEmpty();
    const bool hasValue = cell.contains(QStringLiteral("value"));
    static const QSet<QString> states = {
        QStringLiteral("normal"), QStringLiteral("new"), QStringLiteral("changed"),
        QStringLiteral("active"), QStringLiteral("freed"), QStringLiteral("dangling")
    };
    const QString state = cell.value(QStringLiteral("state"), QStringLiteral("normal")).toString();
    if (!hasName || !hasValue || !states.contains(state)) {
        reportFailure(__FILE__, __LINE__, QStringLiteral("invalid cell in %1: %2").arg(where, state));
        return false;
    }
    return true;
}

bool validateSteps(const QVariantMap &entry, const QString &kind)
{
    const QString id = entry.value(QStringLiteral("id")).toString();
    const QString code = entry.value(QStringLiteral("code")).toString();
    const QStringList lines = splitLines(code);
    const QVariantList steps = entry.value(QStringLiteral("steps")).toList();
    ++gChecks;
    if (steps.isEmpty()) {
        reportFailure(__FILE__, __LINE__, QStringLiteral("%1 has no steps").arg(id));
        return false;
    }
    bool ok = true;
    for (const QVariant &stepValue : steps) {
        const QVariantMap step = stepValue.toMap();
        const int line = step.value(QStringLiteral("line")).toInt();
        if (line < 1 || line > lines.size()
            || step.value(QStringLiteral("caption")).toString().trimmed().isEmpty()) {
            reportFailure(__FILE__, __LINE__, QStringLiteral("%1 has invalid step line/caption").arg(id));
            ok = false;
        }
        if (kind == QStringLiteral("cells")) {
            const QVariantList cells = step.value(QStringLiteral("cells")).toList();
            if (cells.isEmpty()) {
                reportFailure(__FILE__, __LINE__, QStringLiteral("%1 has a step without cells").arg(id));
                ok = false;
            }
            for (const QVariant &cell : cells)
                ok = validateCell(cell.toMap(), id) && ok;
        } else if (kind == QStringLiteral("callstack")) {
            const QVariantList frames = step.value(QStringLiteral("frames")).toList();
            if (frames.isEmpty()) {
                reportFailure(__FILE__, __LINE__, QStringLiteral("%1 has a step without frames").arg(id));
                ok = false;
            }
            static const QSet<QString> frameStates = {
                QStringLiteral("active"), QStringLiteral("waiting"), QStringLiteral("returning")
            };
            for (const QVariant &frameValue : frames) {
                const QVariantMap frame = frameValue.toMap();
                if (frame.value(QStringLiteral("name")).toString().isEmpty()
                    || !frameStates.contains(frame.value(QStringLiteral("state")).toString())) {
                    reportFailure(__FILE__, __LINE__, QStringLiteral("%1 has an invalid frame").arg(id));
                    ok = false;
                }
            }
        } else if (kind == QStringLiteral("loop")) {
            if (step.value(QStringLiteral("vars")).toList().isEmpty()) {
                reportFailure(__FILE__, __LINE__, QStringLiteral("%1 has an invalid loop step").arg(id));
                ok = false;
            }
        } else if (kind == QStringLiteral("bits")) {
            const QVariantList bits = step.value(QStringLiteral("bits")).toList();
            if (bits.isEmpty()) {
                reportFailure(__FILE__, __LINE__, QStringLiteral("%1 has a step without bits").arg(id));
                ok = false;
            }
            for (const QVariant &bitValue : bits) {
                const QVariantMap bit = bitValue.toMap();
                const QString value = bit.value(QStringLiteral("value")).toString();
                if (bit.value(QStringLiteral("label")).toString().isEmpty() || value.isEmpty()
                    || value.count(QLatin1Char('0')) + value.count(QLatin1Char('1')) != value.size()) {
                    reportFailure(__FILE__, __LINE__, QStringLiteral("%1 has an invalid bit row").arg(id));
                    ok = false;
                }
                for (const int index : recurrence(bit.value(QStringLiteral("changed")))) {
                    if (index < 0 || index >= value.size()) {
                        reportFailure(__FILE__, __LINE__, QStringLiteral("%1 has an out-of-range bit index").arg(id));
                        ok = false;
                    }
                }
            }
        }
    }
    return ok;
}

template <typename Sender, typename Signal, typename Starter, typename Handler>
bool startAndAwait(Sender *sender, Signal signal, Starter starter, Handler handler, int timeoutMs)
{
    QEventLoop loop;
    QTimer timer;
    timer.setSingleShot(true);
    bool got = false;
    const QMetaObject::Connection connection = QObject::connect(sender, signal, &loop, [&](auto &&...args) {
        got = true;
        handler(args...);
        loop.quit();
    });
    QObject::connect(&timer, &QTimer::timeout, &loop, &QEventLoop::quit);
    timer.start(timeoutMs);
    starter();
    if (!got)
        loop.exec();
    QObject::disconnect(connection);
    return got;
}

bool compileCode(CompilerService &compiler, const QString &code, bool &success, int timeoutMs = 30000)
{
    return startAndAwait(&compiler, &CompilerService::compileFinished,
                         [&] { compiler.compile(code); },
                         [&](bool ok) { success = ok; }, timeoutMs);
}

void testIcons()
{
    const QStringList names = {
        QStringLiteral("courses"), QStringLiteral("dashboard"), QStringLiteral("exercises"),
        QStringLiteral("logo"), QStringLiteral("playground"), QStringLiteral("progress"),
        QStringLiteral("projects"), QStringLiteral("settings"), QStringLiteral("visual")
    };
    CHECK_INT(names.size(), 9);
    const QSet<QString> shapeNames = {
        QStringLiteral("path"), QStringLiteral("rect"), QStringLiteral("circle"),
        QStringLiteral("ellipse"), QStringLiteral("line"), QStringLiteral("polyline"),
        QStringLiteral("polygon")
    };
    for (const QString &name : names) {
        const QString path = QStringLiteral(":/assets/icons/%1.svg").arg(name);
        QFile file(path);
        const bool opened = file.open(QIODevice::ReadOnly);
        CHECK_TRUE(opened);
        if (!opened) {
            std::fprintf(stderr, "  missing SVG resource: %s\n", qPrintable(path));
            continue;
        }
        QXmlStreamReader xml(&file);
        QString rootName;
        QXmlStreamAttributes rootAttrs;
        bool hasShape = false;
        bool strayText = false;
        while (!xml.atEnd()) {
            xml.readNext();
            if (xml.isStartElement()) {
                const QString element = xml.name().toString();
                if (rootName.isEmpty()) {
                    rootName = element;
                    rootAttrs = xml.attributes();
                } else if (shapeNames.contains(element)) {
                    hasShape = true;
                }
            } else if (xml.isCharacters() && !xml.isWhitespace()) {
                strayText = true;
            }
        }
        CHECK_TRUE(!xml.hasError());
        if (xml.hasError())
            std::fprintf(stderr, "  SVG parse error in %s: %s\n", qPrintable(name), qPrintable(xml.errorString()));
        CHECK_STR(rootName, QStringLiteral("svg"));
        CHECK_TRUE(hasShape);
        CHECK_TRUE(!strayText);
        if (name == QStringLiteral("logo")) {
            CHECK_STR(rootAttrs.value(QStringLiteral("viewBox")).toString(), QStringLiteral("0 0 48 48"));
        } else {
            CHECK_STR(rootAttrs.value(QStringLiteral("viewBox")).toString(), QStringLiteral("0 0 24 24"));
            CHECK_STR(rootAttrs.value(QStringLiteral("fill")).toString(), QStringLiteral("none"));
            CHECK_STR(rootAttrs.value(QStringLiteral("stroke")).toString(), QStringLiteral("#E8ECF5"));
            CHECK_TRUE(!rootAttrs.value(QStringLiteral("stroke-width")).toString().isEmpty());
            CHECK_TRUE(!rootAttrs.value(QStringLiteral("stroke-linecap")).toString().isEmpty());
            CHECK_TRUE(!rootAttrs.value(QStringLiteral("stroke-linejoin")).toString().isEmpty());
        }
    }
}

void testContent(CompilerService &compiler)
{
    ContentRepository content;
    CHECK_TRUE(content.loaded());
    CHECK_INT(content.loadErrors().size(), 0);
    for (const QString &error : content.loadErrors())
        std::fprintf(stderr, "  content error: %s\n", qPrintable(error));

    const QVariantList stages = content.stages();
    CHECK_INT(stages.size(), 7);
    CHECK_INT(content.lessonCount(), 58);
    CHECK_INT(content.exerciseCount(), 28);
    CHECK_INT(content.demos().size(), 8);
    CHECK_INT(content.memoryPrograms().size(), 4);
    CHECK_INT(content.projects().size(), 13);
    CHECK_INT(content.examples().size(), 10);

    QSet<QString> lessonIds;
    QSet<QString> stageIds;
    QSet<QString> checkIds;
    QSet<QString> exerciseIds;
    QSet<QString> projectIds;
    QSet<QString> exampleIds;
    const QList<int> expectedLessonCounts = {8, 8, 8, 7, 9, 8, 10};
    int flatIndex = 0;

    for (int stageIndex = 0; stageIndex < stages.size(); ++stageIndex) {
        const QVariantMap stage = stages.at(stageIndex).toMap();
        const QString stageId = stage.value(QStringLiteral("id")).toString();
        CHECK_STR(stageId, QStringLiteral("stage%1").arg(stageIndex + 1));
        CHECK_TRUE(!stageIds.contains(stageId));
        stageIds.insert(stageId);
        CHECK_INT(stage.value(QStringLiteral("number")).toInt(), stageIndex + 1);
        CHECK_TRUE(!stage.value(QStringLiteral("title")).toString().isEmpty());
        CHECK_TRUE(!stage.value(QStringLiteral("subtitle")).toString().isEmpty());
        CHECK_TRUE(!stage.value(QStringLiteral("description")).toString().isEmpty());
        CHECK_TRUE(QColor(stage.value(QStringLiteral("color")).toString()).isValid());
        const QVariantList lessons = stage.value(QStringLiteral("lessons")).toList();
        CHECK_INT(lessons.size(), expectedLessonCounts.at(stageIndex));
        CHECK_INT(stage.value(QStringLiteral("lessonCount")).toInt(), lessons.size());
        CHECK_INT(content.lessonsForStage(stageId).size(), lessons.size());

        int localIndex = 0;
        for (const QVariant &lessonValue : lessons) {
            const QVariantMap lesson = lessonValue.toMap();
            const QString id = lesson.value(QStringLiteral("id")).toString();
            const QString where = QStringLiteral("lesson %1").arg(id);
            CHECK_TRUE(!id.isEmpty());
            CHECK_TRUE(!lessonIds.contains(id));
            lessonIds.insert(id);
            CHECK_STR(lesson.value(QStringLiteral("stageId")).toString(), stageId);
            CHECK_INT(lesson.value(QStringLiteral("localIndex")).toInt(), localIndex);
            CHECK_INT(lesson.value(QStringLiteral("lessonNumber")).toInt(), localIndex + 1);
            CHECK_INT(lesson.value(QStringLiteral("flatIndex")).toInt(), flatIndex);
            CHECK_TRUE(lesson.value(QStringLiteral("minutes")).toInt() >= 5);
            CHECK_TRUE(!lesson.value(QStringLiteral("title")).toString().isEmpty());
            CHECK_TRUE(!lesson.value(QStringLiteral("summary")).toString().isEmpty());
            CHECK_TRUE(lesson.value(QStringLiteral("objectives")).toList().size() >= 2);
            const QVariantList sections = lesson.value(QStringLiteral("sections")).toList();
            CHECK_TRUE(sections.size() >= 2);
            for (const QVariant &sectionValue : sections) {
                const QVariantMap section = sectionValue.toMap();
                CHECK_TRUE(!section.value(QStringLiteral("title")).toString().isEmpty());
                CHECK_TRUE(!section.value(QStringLiteral("body")).toString().isEmpty());
            }
            const QVariantMap code = lesson.value(QStringLiteral("code")).toMap();
            CHECK_TRUE(!code.value(QStringLiteral("title")).toString().isEmpty());
            CHECK_TRUE(!code.value(QStringLiteral("source")).toString().isEmpty());
            if (code.value(QStringLiteral("runnable")).toBool()) {
                if (code.value(QStringLiteral("source")).toString().trimmed().isEmpty())
                    reportFailure(__FILE__, __LINE__, where + QStringLiteral(" runnable code empty"));
            }
            const QVariantMap practical = lesson.value(QStringLiteral("practical")).toMap();
            CHECK_TRUE(!practical.value(QStringLiteral("title")).toString().isEmpty());
            CHECK_TRUE(!practical.value(QStringLiteral("body")).toString().isEmpty());
            CHECK_TRUE(!practical.value(QStringLiteral("task")).toString().isEmpty());
            CHECK_TRUE(!practical.value(QStringLiteral("hint")).toString().isEmpty());
            const QVariantList checks = lesson.value(QStringLiteral("checks")).toList();
            CHECK_TRUE(checks.size() >= 2);
            for (const QVariant &checkValue : checks) {
                const QVariantMap check = checkValue.toMap();
                const QVariantList options = check.value(QStringLiteral("options")).toList();
                const int answer = check.value(QStringLiteral("answer")).toInt();
                CHECK_TRUE(!check.value(QStringLiteral("q")).toString().isEmpty());
                CHECK_TRUE(options.size() >= 2);
                CHECK_TRUE(answer >= 0 && answer < options.size());
                CHECK_TRUE(!check.value(QStringLiteral("why")).toString().isEmpty());
                const QString key = id + QLatin1Char('#') + check.value(QStringLiteral("q")).toString();
                CHECK_TRUE(!checkIds.contains(key));
                checkIds.insert(key);
            }
            CHECK_TRUE(lesson.value(QStringLiteral("summaryPoints")).toList().size() >= 2);
            CHECK_TRUE(content.lesson(id).value(QStringLiteral("id")).toString() == id);
            ++localIndex;
            ++flatIndex;
        }
    }

    CHECK_INT(content.lesson(QStringLiteral("s1-l1")).value(QStringLiteral("flatIndex")).toInt(), 0);
    CHECK_INT(content.lessonIndex(QStringLiteral("s1-l2")), 1);
    const QVariantMap firstLesson = content.adjacentLesson(QStringLiteral("s1-l1"), -1);
    CHECK_TRUE(firstLesson.isEmpty());
    CHECK_STR(content.adjacentLesson(QStringLiteral("s1-l1"), 1).value(QStringLiteral("id")).toString(),
              QStringLiteral("s1-l2"));
    CHECK_STR(content.adjacentLesson(QStringLiteral("s7-l10"), -1).value(QStringLiteral("id")).toString(),
              QStringLiteral("s7-l9"));
    CHECK_TRUE(content.adjacentLesson(QStringLiteral("s7-l10"), 1).isEmpty());

    const QVariantList exercises = content.exercises();
    const QSet<QString> validTypes = {
        QStringLiteral("mcq"), QStringLiteral("predict"), QStringLiteral("bug"), QStringLiteral("code")
    };
    const QHash<QString, int> difficultyRanks = {
        {QStringLiteral("easy"), 0}, {QStringLiteral("medium"), 1}, {QStringLiteral("hard"), 2}
    };
    QHash<QString, int> lastDifficultyRank;
    for (const QVariant &exerciseValue : exercises) {
        const QVariantMap exercise = exerciseValue.toMap();
        const QString id = exercise.value(QStringLiteral("id")).toString();
        CHECK_TRUE(!id.isEmpty());
        CHECK_TRUE(!exerciseIds.contains(id));
        exerciseIds.insert(id);
        const QString exerciseStage = exercise.value(QStringLiteral("stage")).toString();
        CHECK_TRUE(stageIds.contains(exerciseStage));
        const QString difficulty = exercise.value(QStringLiteral("difficulty")).toString();
        CHECK_TRUE(difficultyRanks.contains(difficulty));
        const int difficultyRank = difficultyRanks.value(difficulty, -1);
        if (lastDifficultyRank.contains(exerciseStage))
            CHECK_TRUE(difficultyRank >= lastDifficultyRank.value(exerciseStage));
        lastDifficultyRank.insert(exerciseStage, difficultyRank);
        CHECK_TRUE(validTypes.contains(exercise.value(QStringLiteral("type")).toString()));
        CHECK_TRUE(!exercise.value(QStringLiteral("title")).toString().isEmpty());
        CHECK_TRUE(!exercise.value(QStringLiteral("prompt")).toString().isEmpty());
        CHECK_TRUE(exercise.value(QStringLiteral("hints")).toList().size() >= 2);
        CHECK_TRUE(!exercise.value(QStringLiteral("explanation")).toString().isEmpty());
        const QString type = exercise.value(QStringLiteral("type")).toString();
        if (type == QStringLiteral("code")) {
            CHECK_TRUE(!exercise.value(QStringLiteral("starter")).toString().isEmpty());
            CHECK_TRUE(!exercise.value(QStringLiteral("solution")).toString().isEmpty());
            const QVariantList tests = exercise.value(QStringLiteral("tests")).toList();
            CHECK_TRUE(tests.size() >= 3);
            for (const QVariant &testValue : tests) {
                const QVariantMap tests = testValue.toMap();
                CHECK_TRUE(!tests.value(QStringLiteral("name")).toString().isEmpty());
                CHECK_TRUE(tests.contains(QStringLiteral("input")));
                CHECK_TRUE(!tests.value(QStringLiteral("expected")).toString().isEmpty());
            }
        } else {
            const QVariantList options = exercise.value(QStringLiteral("options")).toList();
            CHECK_TRUE(options.size() >= 2);
            const int answer = exercise.value(QStringLiteral("answerIndex")).toInt();
            CHECK_TRUE(answer >= 0 && answer < options.size());
            if (type == QStringLiteral("predict") || type == QStringLiteral("bug"))
                CHECK_TRUE(!exercise.value(QStringLiteral("code")).toString().isEmpty());
        }
        CHECK_TRUE(!content.exercise(id).isEmpty());
    }
    CHECK_STR(exercises.first().toMap().value(QStringLiteral("id")).toString(), QStringLiteral("ex-s1-1"));
    CHECK_STR(exercises.first().toMap().value(QStringLiteral("difficulty")).toString(), QStringLiteral("easy"));
    CHECK_STR(exercises.last().toMap().value(QStringLiteral("id")).toString(), QStringLiteral("ex-s7-4"));
    CHECK_STR(exercises.last().toMap().value(QStringLiteral("difficulty")).toString(), QStringLiteral("hard"));
    CHECK_INT(lastDifficultyRank.size(), 7);

    QHash<QString, int> typeCounts;
    QHash<QString, int> stageExerciseCounts;
    for (const QVariant &exerciseValue : exercises) {
        const QVariantMap exercise = exerciseValue.toMap();
        typeCounts[exercise.value(QStringLiteral("type")).toString()] += 1;
        stageExerciseCounts[exercise.value(QStringLiteral("stage")).toString()] += 1;
    }
    for (const QString &type : validTypes)
        CHECK_INT(typeCounts.value(type), 7);
    for (const QVariant &stageValue : stages)
        CHECK_INT(stageExerciseCounts.value(stageValue.toMap().value(QStringLiteral("id")).toString()), 4);

    const QHash<QString, int> levelRanks = {
        {QStringLiteral("Beginner"), 0}, {QStringLiteral("Intermediate"), 1}, {QStringLiteral("Advanced"), 2}
    };
    int previousLevelRank = -1;
    int previousStageRank = 0;
    for (const QVariant &projectValue : content.projects()) {
        const QVariantMap project = projectValue.toMap();
        const QString id = project.value(QStringLiteral("id")).toString();
        CHECK_TRUE(!id.isEmpty());
        CHECK_TRUE(!projectIds.contains(id));
        projectIds.insert(id);
        const QString level = project.value(QStringLiteral("level")).toString();
        CHECK_TRUE(levelRanks.contains(level));
        const int levelRank = levelRanks.value(level, -1);
        CHECK_TRUE(levelRank >= previousLevelRank);
        previousLevelRank = levelRank;
        const QString projectStage = project.value(QStringLiteral("stage")).toString();
        CHECK_TRUE(stageIds.contains(projectStage));
        const int projectStageRank = projectStage.mid(5).toInt();
        CHECK_TRUE(projectStageRank >= previousStageRank);
        previousStageRank = projectStageRank;
        CHECK_TRUE(!project.value(QStringLiteral("title")).toString().isEmpty());
        CHECK_TRUE(!project.value(QStringLiteral("estimatedTime")).toString().isEmpty());
        CHECK_TRUE(!project.value(QStringLiteral("summary")).toString().isEmpty());
        CHECK_TRUE(!project.value(QStringLiteral("description")).toString().isEmpty());
        CHECK_TRUE(project.value(QStringLiteral("requirements")).toList().size() >= 3);
        CHECK_TRUE(project.value(QStringLiteral("constraints")).toList().size() >= 2);
        CHECK_TRUE(project.value(QStringLiteral("acceptance")).toList().size() >= 3);
        CHECK_TRUE(project.value(QStringLiteral("hints")).toList().size() >= 2);
        CHECK_TRUE(!project.value(QStringLiteral("starter")).toString().isEmpty());
        const QVariantList lessonRefs = project.value(QStringLiteral("lessons")).toList();
        CHECK_TRUE(lessonRefs.size() >= 3);
        for (const QVariant &ref : lessonRefs) {
            const QString lessonId = ref.toString();
            CHECK_TRUE(lessonIds.contains(lessonId));
        }
        CHECK_TRUE(!content.project(id).isEmpty());
    }
    const QVariantMap arrayVisualizer = content.project(QStringLiteral("proj-array-visualizer"));
    CHECK_STR(arrayVisualizer.value(QStringLiteral("title")).toString(), QStringLiteral("Array Visualizer"));
    CHECK_STR(arrayVisualizer.value(QStringLiteral("stage")).toString(), QStringLiteral("stage2"));
    CHECK_TRUE(arrayVisualizer.value(QStringLiteral("lessons")).toList().contains(QStringLiteral("s2-l4")));
    CHECK_INT(projectIds.size(), 13);

    for (const QVariant &exampleValue : content.examples()) {
        const QVariantMap example = exampleValue.toMap();
        const QString id = example.value(QStringLiteral("id")).toString();
        CHECK_TRUE(!id.isEmpty());
        CHECK_TRUE(!exampleIds.contains(id));
        exampleIds.insert(id);
        CHECK_TRUE(!example.value(QStringLiteral("name")).toString().isEmpty());
        CHECK_TRUE(!example.value(QStringLiteral("description")).toString().isEmpty());
        CHECK_TRUE(!example.value(QStringLiteral("code")).toString().isEmpty());
    }

    QSet<QString> demoIds;
    for (const QVariant &demoValue : content.demos()) {
        const QVariantMap demo = demoValue.toMap();
        const QString id = demo.value(QStringLiteral("id")).toString();
        CHECK_TRUE(!id.isEmpty());
        CHECK_TRUE(!demoIds.contains(id));
        demoIds.insert(id);
        const QString kind = demo.value(QStringLiteral("kind")).toString();
        static const QSet<QString> kinds = {
            QStringLiteral("cells"), QStringLiteral("callstack"), QStringLiteral("loop"), QStringLiteral("bits")
        };
        CHECK_TRUE(kinds.contains(kind));
        CHECK_TRUE(!demo.value(QStringLiteral("title")).toString().isEmpty());
        CHECK_TRUE(!demo.value(QStringLiteral("description")).toString().isEmpty());
        validateSteps(demo, kind);
    }
    const QVariantMap classesDemo = content.demo(QStringLiteral("demo-classes"));
    CHECK_TRUE(classesDemo.value(QStringLiteral("code")).toString().contains(QStringLiteral("~Rectangle()")));
    const QVariantList classSteps = classesDemo.value(QStringLiteral("steps")).toList();
    CHECK_INT(classSteps.size(), 5);
    CHECK_TRUE(classSteps.last().toMap().value(QStringLiteral("output")).toString()
                   .contains(QStringLiteral("Rectangle destroyed")));

    QSet<QString> memoryIds;
    for (const QVariant &programValue : content.memoryPrograms()) {
        const QVariantMap program = programValue.toMap();
        const QString id = program.value(QStringLiteral("id")).toString();
        CHECK_TRUE(!id.isEmpty());
        CHECK_TRUE(!memoryIds.contains(id));
        memoryIds.insert(id);
        CHECK_STR(program.value(QStringLiteral("kind")).toString(), QStringLiteral("cells"));
        CHECK_TRUE(!program.value(QStringLiteral("title")).toString().isEmpty());
        validateSteps(program, QStringLiteral("cells"));
    }

    if (compiler.ready() && compiler.cpp23Supported() && !compiler.compilerPath().isEmpty()) {
        QTemporaryDir tempDir;
        CHECK_TRUE(tempDir.isValid());
        const QString sourcePath = tempDir.filePath(QStringLiteral("syntax.cpp"));

        auto syntaxOnly = [&](const QString &code, const QString &label) {
            QFile file(sourcePath);
            if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
                reportFailure(__FILE__, __LINE__, QStringLiteral("cannot write syntax probe"));
                return;
            }
            file.write(code.toUtf8());
            file.close();
            QProcess process;
            process.start(compiler.compilerPath(),
                          {QStringLiteral("-std=c++23"), QStringLiteral("-fsyntax-only"), sourcePath});
            if (!process.waitForFinished(20000)) {
                process.kill();
                process.waitForFinished(1000);
                reportFailure(__FILE__, __LINE__, QStringLiteral("syntax check timed out for %1").arg(label));
                return;
            }
            ++gChecks;
            if (process.exitCode() != 0) {
                reportFailure(__FILE__, __LINE__, QStringLiteral("syntax check failed for %1:\n%2")
                                                     .arg(label, QString::fromLocal8Bit(process.readAllStandardError()).left(500)));
            }
        };

        int runnableLessons = 0;
        int nonRunnableCppLessons = 0;
        for (const QVariant &stageValue : stages) {
            const QVariantList lessons = stageValue.toMap().value(QStringLiteral("lessons")).toList();
            for (const QVariant &lessonValue : lessons) {
                const QVariantMap lesson = lessonValue.toMap();
                const QVariantMap code = lesson.value(QStringLiteral("code")).toMap();
                const QString source = code.value(QStringLiteral("source")).toString();
                const QString label = lesson.value(QStringLiteral("id")).toString();
                if (code.value(QStringLiteral("runnable")).toBool()) {
                    syntaxOnly(source, label);
                    ++runnableLessons;
                } else if (code.value(QStringLiteral("title")).toString().endsWith(QStringLiteral(".cpp"))) {
                    syntaxOnly(source, QStringLiteral("non-runnable ") + label);
                    ++nonRunnableCppLessons;
                }
            }
        }
        CHECK_INT(runnableLessons, 52);
        CHECK_INT(nonRunnableCppLessons, 5);
        for (const QVariant &exampleValue : content.examples()) {
            const QVariantMap example = exampleValue.toMap();
            syntaxOnly(example.value(QStringLiteral("code")).toString(),
                       QStringLiteral("example ") + example.value(QStringLiteral("id")).toString());
        }
        for (const QVariant &demoValue : content.demos()) {
            const QVariantMap demo = demoValue.toMap();
            syntaxOnly(demo.value(QStringLiteral("code")).toString(),
                       QStringLiteral("demo ") + demo.value(QStringLiteral("id")).toString());
        }
        for (const QVariant &programValue : content.memoryPrograms()) {
            const QVariantMap program = programValue.toMap();
            syntaxOnly(program.value(QStringLiteral("code")).toString(),
                       QStringLiteral("memory ") + program.value(QStringLiteral("id")).toString());
        }
        for (const QVariant &exerciseValue : exercises) {
            const QVariantMap exercise = exerciseValue.toMap();
            if (exercise.value(QStringLiteral("type")).toString() != QStringLiteral("code"))
                continue;
            syntaxOnly(exercise.value(QStringLiteral("solution")).toString(),
                       QStringLiteral("solution ") + exercise.value(QStringLiteral("id")).toString());
        }
    } else {
        std::fprintf(stderr, "SKIP syntax compilation checks: no verified C++23 compiler\n");
    }

    if (compiler.ready() && compiler.cpp23Supported() && !compiler.compilerPath().isEmpty()
        && compiler.sandboxAvailable()) {
        const QVariantMap syscallCode = content.lesson(QStringLiteral("s7-l5")).value(QStringLiteral("code")).toMap();
        bool ok = false;
        CHECK_TRUE(startAndAwait(&compiler, &CompilerService::runFinished,
                                 [&] { compiler.run(syscallCode.value(QStringLiteral("source")).toString(), QString()); },
                                 [&](bool passed) { ok = passed; }, 30000));
        CHECK_TRUE(ok);
        CHECK_TRUE(compiler.programOutput().contains(QStringLiteral("exit(0)")));
        CHECK_TRUE(compiler.programOutput().contains(QStringLiteral("returned 1024")));
        CHECK_TRUE(!compiler.programOutput().contains(QStringLiteral("-ENOSYS")));
    }
}

void testProgress()
{
    QTemporaryDir dir;
    CHECK_TRUE(dir.isValid());
    const QString dbPath = dir.filePath(QStringLiteral("progress.db"));

    ProgressBackend progress;
    CHECK_TRUE(progress.open(dbPath));
    CHECK_TRUE(progress.ready());
    CHECK_STR(progress.databasePath(), dbPath);
    CHECK_INT(progress.lessonsCompleted(), 0);
    CHECK_INT(progress.exercisesCompleted(), 0);

    progress.setLessonComplete(QStringLiteral("s1-l1"), true);
    CHECK_TRUE(progress.isLessonComplete(QStringLiteral("s1-l1")));
    CHECK_INT(progress.lessonsCompleted(), 1);
    progress.setLessonComplete(QStringLiteral("s1-l1"), true);
    CHECK_INT(progress.lessonsCompleted(), 1);
    progress.setLessonComplete(QStringLiteral("s1-l2"), true);
    CHECK_INT(progress.lessonsCompleted(), 2);
    progress.setLessonComplete(QStringLiteral("s1-l2"), false);
    CHECK_TRUE(!progress.isLessonComplete(QStringLiteral("s1-l2")));
    CHECK_INT(progress.lessonsCompleted(), 1);

    CHECK_INT(progress.checkState(QStringLiteral("s1-l1"), 0), 0);
    progress.recordCheck(QStringLiteral("s1-l1"), 0, true);
    CHECK_INT(progress.checkState(QStringLiteral("s1-l1"), 0), 1);
    progress.recordCheck(QStringLiteral("s1-l1"), 1, false);
    CHECK_INT(progress.checkState(QStringLiteral("s1-l1"), 1), 2);
    progress.recordCheck(QStringLiteral("s1-l1"), 1, true);
    CHECK_INT(progress.checkState(QStringLiteral("s1-l1"), 1), 1);

    progress.recordExercise(QStringLiteral("ex-s1-1"), false, true);
    QVariantMap stats = progress.exerciseStats(QStringLiteral("ex-s1-1"));
    CHECK_INT(stats.value(QStringLiteral("attempts")).toInt(), 1);
    CHECK_INT(stats.value(QStringLiteral("mistakes")).toInt(), 1);
    CHECK_TRUE(!stats.value(QStringLiteral("completed")).toBool());
    CHECK_INT(progress.exercisesCompleted(), 0);
    progress.recordExercise(QStringLiteral("ex-s1-1"), true, false);
    stats = progress.exerciseStats(QStringLiteral("ex-s1-1"));
    CHECK_TRUE(stats.value(QStringLiteral("completed")).toBool());
    CHECK_INT(stats.value(QStringLiteral("attempts")).toInt(), 2);
    CHECK_INT(stats.value(QStringLiteral("mistakes")).toInt(), 1);
    CHECK_TRUE(qAbs(stats.value(QStringLiteral("accuracy")).toDouble() - 0.5) < 0.001);
    CHECK_INT(progress.exercisesCompleted(), 1);
    CHECK_INT(progress.totalAttempts(), 2);
    CHECK_INT(progress.totalMistakes(), 1);

    progress.setProjectComplete(QStringLiteral("proj-guess-number"), true);
    CHECK_TRUE(progress.isProjectComplete(QStringLiteral("proj-guess-number")));
    CHECK_INT(progress.projectsCompleted(), 1);

    const int snippetId = progress.saveSnippet(QStringLiteral("Test snippet"), QStringLiteral("int main() {}"));
    CHECK_TRUE(snippetId > 0);
    CHECK_INT(progress.snippets().size(), 1);
    CHECK_TRUE(progress.updateSnippet(snippetId, QStringLiteral("Renamed snippet"), QStringLiteral("int main() { return 1; }")));
    CHECK_STR(progress.snippets().first().toMap().value(QStringLiteral("title")).toString(),
              QStringLiteral("Renamed snippet"));
    CHECK_INT(progress.saveSnippet(QStringLiteral("Second"), QStringLiteral("// second")), snippetId + 1);
    CHECK_INT(progress.snippets().size(), 2);
    CHECK_TRUE(progress.deleteSnippet(snippetId + 1));
    CHECK_INT(progress.snippets().size(), 1);

    const QVariantList heatmap = progress.activityHeatmap(84);
    CHECK_INT(heatmap.size(), 84);
    CHECK_TRUE(heatmap.last().toMap().value(QStringLiteral("isToday")).toBool());
    CHECK_TRUE(heatmap.last().toMap().value(QStringLiteral("count")).toInt() >= 1);
    CHECK_TRUE(progress.streakDays() >= 1);
    CHECK_TRUE(progress.recentActivity().size() >= 1);

    const QString exportPath = dir.filePath(QStringLiteral("export.json"));
    CHECK_STR(progress.exportJson(QUrl::fromLocalFile(exportPath)), QString());
    QFile exportFile(exportPath);
    CHECK_TRUE(exportFile.open(QIODevice::ReadOnly));
    QJsonParseError parseError;
    const QJsonDocument document = QJsonDocument::fromJson(exportFile.readAll(), &parseError);
    CHECK_TRUE(parseError.error == QJsonParseError::NoError);
    CHECK_STR(document.object().value(QStringLiteral("format")).toString(), QStringLiteral("cpp-academy-progress"));
    CHECK_INT(document.object().value(QStringLiteral("version")).toInt(), 1);
    CHECK_TRUE(document.object().value(QStringLiteral("lessons")).toArray().size() >= 1);
    CHECK_TRUE(document.object().value(QStringLiteral("snippets")).toArray().size() == 1);

    const QString backupPath = dir.filePath(QStringLiteral("backup.db"));
    CHECK_STR(progress.backupDatabase(QUrl::fromLocalFile(backupPath)), QString());
    CHECK_TRUE(QFile::exists(backupPath));
    {
        ProgressBackend backup;
        CHECK_TRUE(backup.open(backupPath));
        CHECK_TRUE(backup.isLessonComplete(QStringLiteral("s1-l1")));
        CHECK_TRUE(backup.isProjectComplete(QStringLiteral("proj-guess-number")));
    }

    const QString invalidImport = dir.filePath(QStringLiteral("invalid.json"));
    QFile invalid(invalidImport);
    CHECK_TRUE(invalid.open(QIODevice::WriteOnly));
    invalid.write("{\"format\":\"something-else\"}");
    invalid.close();
    CHECK_TRUE(!progress.importJson(QUrl::fromLocalFile(invalidImport)).isEmpty());

    ProgressBackend imported;
    CHECK_TRUE(imported.open(dir.filePath(QStringLiteral("imported.db"))));
    CHECK_STR(imported.importJson(QUrl::fromLocalFile(exportPath)), QString());
    CHECK_TRUE(imported.isLessonComplete(QStringLiteral("s1-l1")));
    CHECK_TRUE(!imported.isLessonComplete(QStringLiteral("s1-l2")));
    CHECK_INT(imported.checkState(QStringLiteral("s1-l1"), 0), 1);
    CHECK_INT(imported.checkState(QStringLiteral("s1-l1"), 1), 1);
    const QVariantMap importedStats = imported.exerciseStats(QStringLiteral("ex-s1-1"));
    CHECK_TRUE(importedStats.value(QStringLiteral("completed")).toBool());
    CHECK_INT(importedStats.value(QStringLiteral("attempts")).toInt(), 2);
    CHECK_INT(importedStats.value(QStringLiteral("mistakes")).toInt(), 1);
    CHECK_TRUE(imported.isProjectComplete(QStringLiteral("proj-guess-number")));
    CHECK_INT(imported.snippets().size(), 1);
    CHECK_STR(imported.snippets().first().toMap().value(QStringLiteral("title")).toString(),
              QStringLiteral("Renamed snippet"));

    CHECK_STR(progress.resetProgress(), QString());
    CHECK_INT(progress.lessonsCompleted(), 0);
    CHECK_INT(progress.exercisesCompleted(), 0);
    CHECK_INT(progress.projectsCompleted(), 0);
    CHECK_INT(progress.totalAttempts(), 0);
    CHECK_INT(progress.recentActivity().size(), 0);
    CHECK_INT(progress.snippets().size(), 1);
    CHECK_INT(progress.checkState(QStringLiteral("s1-l1"), 0), 0);
}

void testCompiler(CompilerService &compiler)
{
    CHECK_TRUE(compiler.ready());
    CHECK_TRUE(!compiler.compilers().isEmpty());
    for (const QVariant &entry : compiler.compilers()) {
        const QVariantMap info = entry.toMap();
        CHECK_TRUE(!info.value(QStringLiteral("path")).toString().isEmpty());
        CHECK_TRUE(!info.value(QStringLiteral("name")).toString().isEmpty());
        CHECK_TRUE(!info.value(QStringLiteral("version")).toString().isEmpty());
    }
    if (!compiler.cpp23Supported() || compiler.compilerPath().isEmpty()) {
        std::fprintf(stderr, "SKIP compiler tests: no verified C++23 compiler\n");
        return;
    }

    bool success = false;
    const QString cpp23Code = QStringLiteral(R"cpp(
#include <bit>
#include <cstddef>
#include <expected>
#include <iostream>
#include <utility>
int main()
{
    std::expected<int, int> value{42};
    auto underlying = std::to_underlying(std::byte{1});
    auto swapped = std::byteswap(2u);
    std::cout << *value << ' ' << static_cast<int>(underlying) << ' ' << swapped << '\n';
    return 0;
}
)cpp");
    CHECK_TRUE(compileCode(compiler, cpp23Code, success));
    CHECK_TRUE(success);
    CHECK_STR(compiler.statusMessage(), QStringLiteral("Compiled successfully with -std=c++23."));

    CHECK_TRUE(compileCode(compiler, QStringLiteral("int main() { return missing_name; }\n"), success));
    CHECK_TRUE(!success);
    CHECK_TRUE(compiler.diagnostics().contains(QStringLiteral("error")));
    CHECK_TRUE(compiler.statusMessage().contains(QStringLiteral("failed"), Qt::CaseInsensitive));

    CHECK_TRUE(compileCode(compiler, QStringLiteral("   \n"), success));
    CHECK_TRUE(!success);

    {
        bool allPassed = true;
        CHECK_TRUE(startAndAwait(&compiler, &CompilerService::testsFinished,
                                 [&] { compiler.runTests(QStringLiteral("int main() { return 0; }\n"), {}); },
                                 [&](bool passed) { allPassed = passed; }, 5000));
        CHECK_TRUE(!allPassed);
        CHECK_TRUE(!compiler.busy());
        CHECK_TRUE(compiler.statusMessage().contains(QStringLiteral("No test cases")));
        CHECK_TRUE(compiler.diagnostics().contains(QStringLiteral("No test cases")));
    }

    {
        QVariantList malformed{QVariantMap{{QStringLiteral("name"), QStringLiteral("missing expected output")}}};
        bool allPassed = true;
        CHECK_TRUE(startAndAwait(&compiler, &CompilerService::testsFinished,
                                 [&] { compiler.runTests(QStringLiteral("int main() { return 0; }\n"), malformed); },
                                 [&](bool passed) { allPassed = passed; }, 5000));
        CHECK_TRUE(!allPassed);
        CHECK_TRUE(compiler.statusMessage().contains(QStringLiteral("Invalid test case 1")));
    }

    if (!compiler.sandboxAvailable()) {
        std::fprintf(stderr, "SKIP execution tests: sandbox unavailable (%s)\n",
                     qPrintable(compiler.sandboxBackend()));
        const QString code = QStringLiteral("#include <iostream>\nint main(){ std::cout << 1; }\n");
        bool ran = startAndAwait(&compiler, &CompilerService::runFinished,
                                 [&] { compiler.run(code, QString()); }, [](bool) {}, 5000);
        CHECK_TRUE(ran);
        CHECK_TRUE(compiler.statusMessage().contains(QStringLiteral("Sandbox unavailable")));
        return;
    }

    const QString adder = QStringLiteral(R"cpp(
#include <iostream>
int main()
{
    long long a = 0;
    long long b = 0;
    if (!(std::cin >> a >> b))
        return 7;
    std::cout << (a + b) << '\n';
    return 0;
}
)cpp");

    {
        bool ok = false;
        CHECK_TRUE(startAndAwait(&compiler, &CompilerService::runFinished,
                                 [&] { compiler.run(adder, QStringLiteral("20 22\n")); },
                                 [&](bool passed) { ok = passed; }, 30000));
        CHECK_TRUE(ok);
        CHECK_STR(compiler.programOutput(), QStringLiteral("42\n"));
        CHECK_STR(compiler.statusMessage(), QStringLiteral("Program exited with code 0."));
        CHECK_INT(compiler.lastExitCode(), 0);
    }

    {
        bool ok = true;
        CHECK_TRUE(startAndAwait(&compiler, &CompilerService::runFinished,
                                 [&] {
                                     compiler.run(QStringLiteral("#include <iostream>\nint main() { std::cerr << \"boom\\n\"; return 3; }\n"),
                                                  QString());
                                 },
                                 [&](bool passed) { ok = passed; }, 30000));
        CHECK_TRUE(!ok);
        CHECK_INT(compiler.lastExitCode(), 3);
        CHECK_TRUE(compiler.programOutput().contains(QStringLiteral("boom")));
        CHECK_TRUE(compiler.statusMessage().contains(QStringLiteral("Exited with code 3")));
    }

    {
        bool ok = true;
        CHECK_TRUE(startAndAwait(&compiler, &CompilerService::compileFinished,
                                 [&] { compiler.compile(QStringLiteral("#include <iostream>\nint main() { std::cout << \"x\"; return 0; }\n")); },
                                 [&](bool passed) { ok = passed; }, 30000));
        CHECK_TRUE(ok);
        CHECK_TRUE(compiler.programOutput().isEmpty());
    }

    QVariantList tests;
    tests.append(QVariantMap{{QStringLiteral("name"), QStringLiteral("one")},
                             {QStringLiteral("input"), QStringLiteral("1 2\n")},
                             {QStringLiteral("expected"), QStringLiteral("3\n")},
                             {QStringLiteral("visible"), true}});
    tests.append(QVariantMap{{QStringLiteral("name"), QStringLiteral("two")},
                             {QStringLiteral("input"), QStringLiteral("100 23\n")},
                             {QStringLiteral("expected"), QStringLiteral("123\n")},
                             {QStringLiteral("visible"), true}});
    {
        bool allPassed = false;
        CHECK_TRUE(startAndAwait(&compiler, &CompilerService::testsFinished,
                                 [&] { compiler.runTests(adder, tests); },
                                 [&](bool passed) { allPassed = passed; }, 30000));
        CHECK_TRUE(allPassed);
        CHECK_INT(compiler.testResults().size(), 2);
        for (const QVariant &result : compiler.testResults())
            CHECK_TRUE(result.toMap().value(QStringLiteral("passed")).toBool());
    }

    {
        QVariantList failing = tests;
        QVariantMap bad = failing.last().toMap();
        bad[QStringLiteral("expected")] = QStringLiteral("999\n");
        failing[failing.size() - 1] = bad;
        bool allPassed = true;
        CHECK_TRUE(startAndAwait(&compiler, &CompilerService::testsFinished,
                                 [&] { compiler.runTests(adder, failing); },
                                 [&](bool passed) { allPassed = passed; }, 30000));
        CHECK_TRUE(!allPassed);
        CHECK_INT(compiler.testResults().size(), 2);
        CHECK_TRUE(!compiler.testResults().at(1).toMap().value(QStringLiteral("passed")).toBool());
    }

    {
        bool allPassed = true;
        CHECK_TRUE(startAndAwait(&compiler, &CompilerService::testsFinished,
                                 [&] { compiler.runTests(QStringLiteral("int main() { return missing; }\n"), tests); },
                                 [&](bool passed) { allPassed = passed; }, 30000));
        CHECK_TRUE(!allPassed);
        CHECK_TRUE(!compiler.diagnostics().isEmpty());
    }
}

void testExerciseSolutions(CompilerService &compiler)
{
    if (!compiler.ready() || !compiler.cpp23Supported() || !compiler.sandboxAvailable()) {
        std::fprintf(stderr, "SKIP exercise solution execution: compiler or sandbox unavailable\n");
        return;
    }
    ContentRepository content;
    const QVariantList exercises = content.exercises();
    int tested = 0;
    for (const QVariant &exerciseValue : exercises) {
        const QVariantMap exercise = exerciseValue.toMap();
        if (exercise.value(QStringLiteral("type")).toString() != QStringLiteral("code"))
            continue;
        const QString id = exercise.value(QStringLiteral("id")).toString();
        QVariantList tests;
        for (const QVariant &testValue : exercise.value(QStringLiteral("tests")).toList()) {
            const QVariantMap source = testValue.toMap();
            tests.append(QVariantMap{
                {QStringLiteral("name"), source.value(QStringLiteral("name"))},
                {QStringLiteral("input"), source.value(QStringLiteral("input"))},
                {QStringLiteral("expected"), source.value(QStringLiteral("expected"))},
                {QStringLiteral("visible"), source.value(QStringLiteral("visible"), true)}
            });
        }
        bool allPassed = false;
        const QString solution = exercise.value(QStringLiteral("solution")).toString();
        const bool finished = startAndAwait(&compiler, &CompilerService::testsFinished,
                                            [&] { compiler.runTests(solution, tests); },
                                            [&](bool passed) { allPassed = passed; }, 40000);
        CHECK_TRUE(finished);
        ++gChecks;
        if (!allPassed || compiler.testResults().size() != tests.size()) {
            reportFailure(__FILE__, __LINE__, QStringLiteral("solution for %1 failed: %2")
                                                 .arg(id, compiler.statusMessage()));
            for (const QVariant &result : compiler.testResults()) {
                const QVariantMap map = result.toMap();
                if (!map.value(QStringLiteral("passed")).toBool()) {
                    std::fprintf(stderr, "  test %s: expected '%s' got '%s' stderr '%s'\n",
                                 qPrintable(map.value(QStringLiteral("name")).toString()),
                                 qPrintable(map.value(QStringLiteral("expected")).toString()),
                                 qPrintable(map.value(QStringLiteral("actual")).toString()),
                                 qPrintable(map.value(QStringLiteral("stderr")).toString()));
                }
            }
        }
        ++tested;
    }
    CHECK_INT(tested, 7);
}

void testEditorSupport()
{
    QTextDocument document;
    document.setPlainText(QStringLiteral(
        "#include <iostream>\n"
        "int main() {\n"
        "    int value = 42; // answer\n"
        "    std::cout << value << \"!\";\n"
        "    return 0;\n"
        "}\n"));
    CppHighlighter highlighter(&document);
    highlighter.rehighlight();
    const QTextBlock firstBlock = document.firstBlock();
    CHECK_TRUE(firstBlock.isValid());
    const QList<QTextLayout::FormatRange> preprocessorFormats = firstBlock.layout()->formats();
    CHECK_TRUE(!preprocessorFormats.isEmpty());

    int formattedBlocks = 0;
    for (QTextBlock block = document.firstBlock(); block.isValid(); block = block.next()) {
        if (!block.layout()->formats().isEmpty())
            ++formattedBlocks;
    }
    CHECK_TRUE(formattedBlocks >= 4);

    QTextDocument emptyDocument;
    CppHighlighter emptyHighlighter(&emptyDocument);
    emptyHighlighter.rehighlight();
    CHECK_TRUE(emptyDocument.isEmpty());
}

} // namespace

int main(int argc, char **argv)
{
    QGuiApplication app(argc, argv);
    QCoreApplication::setOrganizationName(QStringLiteral("cpp-academy-tests"));
    QCoreApplication::setApplicationName(QStringLiteral("cpp-academy-tests"));
    QStandardPaths::setTestModeEnabled(true);

    CompilerService compiler;
    compiler.detect();

    testContent(compiler);
    testProgress();
    testCompiler(compiler);
    testExerciseSolutions(compiler);
    testEditorSupport();
    testIcons();

    if (gFailures == 0) {
        std::fprintf(stderr, "ALL TESTS PASSED (%d checks)\n", gChecks);
        return 0;
    }
    std::fprintf(stderr, "FAILURES: %d of %d checks failed\n", gFailures, gChecks);
    return 1;
}
