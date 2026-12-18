// SPDX-License-Identifier: AGPL-3.0-only
#include "ContentRepository.h"

#include <QDebug>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonParseError>

ContentRepository::ContentRepository(QObject *parent)
    : QObject(parent)
{
    load();
}

QVariantMap ContentRepository::readObjectFile(const QString &path, bool *ok)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        if (ok)
            *ok = false;
        m_loadErrors.append(QStringLiteral("Missing content file: %1").arg(path));
        return {};
    }
    QJsonParseError error;
    const QJsonDocument doc = QJsonDocument::fromJson(file.readAll(), &error);
    if (error.error != QJsonParseError::NoError || !doc.isObject()) {
        if (ok)
            *ok = false;
        m_loadErrors.append(QStringLiteral("Invalid JSON in %1: %2").arg(path, error.errorString()));
        return {};
    }
    if (ok)
        *ok = true;
    return doc.object().toVariantMap();
}

bool ContentRepository::load()
{
    m_loadErrors.clear();
    m_stages.clear();
    m_allLessons.clear();
    m_exercises.clear();
    m_demos.clear();
    m_memoryPrograms.clear();
    m_projects.clear();
    m_examples.clear();
    m_stageById.clear();
    m_lessonById.clear();
    m_exerciseById.clear();
    m_demoById.clear();
    m_memoryById.clear();
    m_projectById.clear();
    m_exampleById.clear();
    m_lessonsByStage.clear();
    m_stageOrder.clear();
    m_lessonOrder.clear();

    loadStages();
    loadExercises();
    loadDemos();
    loadMemoryPrograms();
    loadProjects();
    loadExamples();

    m_loaded = !m_stages.isEmpty() && !m_allLessons.isEmpty();
    for (const QString &err : std::as_const(m_loadErrors))
        qWarning().noquote() << "[content]" << err;
    emit changed();
    return m_loaded;
}

void ContentRepository::validateLesson(const QVariantMap &lesson, const QString &stageId)
{
    const QString id = lesson.value(QStringLiteral("id")).toString();
    if (id.isEmpty()) {
        m_loadErrors.append(QStringLiteral("Lesson without id in %1").arg(stageId));
        return;
    }
    const QStringList requiredStrings = {QStringLiteral("title"), QStringLiteral("summary")};
    for (const QString &key : requiredStrings) {
        if (lesson.value(key).toString().trimmed().isEmpty())
            m_loadErrors.append(QStringLiteral("Lesson %1: missing %2").arg(id, key));
    }
    if (lesson.value(QStringLiteral("objectives")).toList().isEmpty())
        m_loadErrors.append(QStringLiteral("Lesson %1: missing objectives").arg(id));
    if (lesson.value(QStringLiteral("sections")).toList().isEmpty())
        m_loadErrors.append(QStringLiteral("Lesson %1: missing sections").arg(id));
    if (lesson.value(QStringLiteral("code")).toMap().value(QStringLiteral("source")).toString().isEmpty())
        m_loadErrors.append(QStringLiteral("Lesson %1: missing code example").arg(id));
    if (lesson.value(QStringLiteral("practical")).toMap().isEmpty())
        m_loadErrors.append(QStringLiteral("Lesson %1: missing practical task").arg(id));
    if (lesson.value(QStringLiteral("checks")).toList().isEmpty())
        m_loadErrors.append(QStringLiteral("Lesson %1: missing knowledge checks").arg(id));
    if (lesson.value(QStringLiteral("summaryPoints")).toList().isEmpty())
        m_loadErrors.append(QStringLiteral("Lesson %1: missing summary points").arg(id));
}

void ContentRepository::loadStages()
{
    for (int index = 1; index <= 7; ++index) {
        bool ok = false;
        const QVariantMap raw = readObjectFile(QStringLiteral(":/content/stage%1.json").arg(index), &ok);
        if (!ok)
            continue;

        const QString stageId = raw.value(QStringLiteral("id")).toString();
        if (stageId.isEmpty()) {
            m_loadErrors.append(QStringLiteral("Stage file %1 has no id").arg(index));
            continue;
        }

        QVariantMap stage = raw;
        QVariantList enrichedLessons;
        const QVariantList lessons = raw.value(QStringLiteral("lessons")).toList();
        if (lessons.isEmpty())
            m_loadErrors.append(QStringLiteral("Stage %1 has no lessons").arg(stageId));

        int localIndex = 0;
        for (const QVariant &entry : lessons) {
            QVariantMap lesson = entry.toMap();
            validateLesson(lesson, stageId);
            const QString lessonId = lesson.value(QStringLiteral("id")).toString();
            if (lessonId.isEmpty())
                continue;

            lesson[QStringLiteral("stageId")] = stageId;
            lesson[QStringLiteral("stageTitle")] = raw.value(QStringLiteral("title"));
            lesson[QStringLiteral("stageNumber")] = raw.value(QStringLiteral("number"));
            lesson[QStringLiteral("stageColor")] = raw.value(QStringLiteral("color"));
            lesson[QStringLiteral("stageIndex")] = index - 1;
            lesson[QStringLiteral("localIndex")] = localIndex;
            lesson[QStringLiteral("flatIndex")] = static_cast<int>(m_allLessons.size());
            if (!lesson.contains(QStringLiteral("minutes")))
                lesson[QStringLiteral("minutes")] = 12;
            lesson[QStringLiteral("lessonNumber")] = localIndex + 1;

            enrichedLessons.append(lesson);
            m_lessonById.insert(lessonId, lesson);
            m_allLessons.append(lesson);
            m_lessonOrder.append(lessonId);
            ++localIndex;
        }
        stage[QStringLiteral("lessons")] = enrichedLessons;
        stage[QStringLiteral("lessonCount")] = enrichedLessons.size();
        m_stages.append(stage);
        m_stageById.insert(stageId, stage);
        m_lessonsByStage.insert(stageId, enrichedLessons);
        m_stageOrder.append(stageId);
    }
}

void ContentRepository::loadExercises()
{
    bool ok = false;
    const QVariantMap raw = readObjectFile(QStringLiteral(":/content/exercises.json"), &ok);
    if (!ok)
        return;
    m_exercises = raw.value(QStringLiteral("exercises")).toList();
    for (const QVariant &entry : std::as_const(m_exercises)) {
        const QVariantMap map = entry.toMap();
        const QString id = map.value(QStringLiteral("id")).toString();
        if (id.isEmpty()) {
            m_loadErrors.append(QStringLiteral("Exercise without id"));
            continue;
        }
        m_exerciseById.insert(id, map);
    }
}

void ContentRepository::loadDemos()
{
    bool ok = false;
    const QVariantMap raw = readObjectFile(QStringLiteral(":/content/animations.json"), &ok);
    if (!ok)
        return;
    m_demos = raw.value(QStringLiteral("demos")).toList();
    for (const QVariant &entry : std::as_const(m_demos)) {
        const QVariantMap map = entry.toMap();
        const QString id = map.value(QStringLiteral("id")).toString();
        if (!id.isEmpty())
            m_demoById.insert(id, map);
        else
            m_loadErrors.append(QStringLiteral("Animation demo without id"));
    }
}

void ContentRepository::loadMemoryPrograms()
{
    bool ok = false;
    const QVariantMap raw = readObjectFile(QStringLiteral(":/content/memory.json"), &ok);
    if (!ok)
        return;
    m_memoryPrograms = raw.value(QStringLiteral("programs")).toList();
    for (const QVariant &entry : std::as_const(m_memoryPrograms)) {
        const QVariantMap map = entry.toMap();
        const QString id = map.value(QStringLiteral("id")).toString();
        if (!id.isEmpty())
            m_memoryById.insert(id, map);
        else
            m_loadErrors.append(QStringLiteral("Memory program without id"));
    }
}

void ContentRepository::loadProjects()
{
    bool ok = false;
    const QVariantMap raw = readObjectFile(QStringLiteral(":/content/projects.json"), &ok);
    if (!ok)
        return;
    m_projects = raw.value(QStringLiteral("projects")).toList();
    for (const QVariant &entry : std::as_const(m_projects)) {
        const QVariantMap map = entry.toMap();
        const QString id = map.value(QStringLiteral("id")).toString();
        if (!id.isEmpty())
            m_projectById.insert(id, map);
        else
            m_loadErrors.append(QStringLiteral("Project without id"));
    }
}

void ContentRepository::loadExamples()
{
    bool ok = false;
    const QVariantMap raw = readObjectFile(QStringLiteral(":/content/examples.json"), &ok);
    if (!ok)
        return;
    m_examples = raw.value(QStringLiteral("examples")).toList();
    for (const QVariant &entry : std::as_const(m_examples)) {
        const QVariantMap map = entry.toMap();
        const QString id = map.value(QStringLiteral("id")).toString();
        if (!id.isEmpty())
            m_exampleById.insert(id, map);
        else
            m_loadErrors.append(QStringLiteral("Playground example without id"));
    }
}

QVariantMap ContentRepository::lesson(const QString &id) const
{
    return m_lessonById.value(id);
}

QVariantMap ContentRepository::stage(const QString &id) const
{
    return m_stageById.value(id);
}

QVariantMap ContentRepository::exercise(const QString &id) const
{
    return m_exerciseById.value(id);
}

QVariantMap ContentRepository::demo(const QString &id) const
{
    return m_demoById.value(id);
}

QVariantMap ContentRepository::memoryProgram(const QString &id) const
{
    return m_memoryById.value(id);
}

QVariantMap ContentRepository::project(const QString &id) const
{
    return m_projectById.value(id);
}

QVariantMap ContentRepository::example(const QString &id) const
{
    return m_exampleById.value(id);
}

QVariantList ContentRepository::lessonsForStage(const QString &stageId) const
{
    return m_lessonsByStage.value(stageId);
}

int ContentRepository::lessonIndex(const QString &id) const
{
    return m_lessonOrder.indexOf(id);
}

QVariantMap ContentRepository::adjacentLesson(const QString &id, int delta) const
{
    const int current = m_lessonOrder.indexOf(id);
    if (current < 0)
        return {};
    const int target = current + delta;
    if (target < 0 || target >= m_lessonOrder.size())
        return {};
    return m_lessonById.value(m_lessonOrder.at(target));
}

QStringList ContentRepository::stageIds() const
{
    return m_stageOrder;
}
