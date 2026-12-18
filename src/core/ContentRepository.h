// SPDX-License-Identifier: AGPL-3.0-only
#pragma once

#include <QHash>
#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>

class ContentRepository : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool loaded READ loaded CONSTANT)
    Q_PROPERTY(QStringList loadErrors READ loadErrors CONSTANT)
    Q_PROPERTY(QVariantList stages READ stages NOTIFY changed)
    Q_PROPERTY(QVariantList allLessons READ allLessons NOTIFY changed)
    Q_PROPERTY(QVariantList exercises READ exercises NOTIFY changed)
    Q_PROPERTY(QVariantList demos READ demos NOTIFY changed)
    Q_PROPERTY(QVariantList memoryPrograms READ memoryPrograms NOTIFY changed)
    Q_PROPERTY(QVariantList projects READ projects NOTIFY changed)
    Q_PROPERTY(QVariantList examples READ examples NOTIFY changed)
    Q_PROPERTY(int lessonCount READ lessonCount NOTIFY changed)
    Q_PROPERTY(int exerciseCount READ exerciseCount NOTIFY changed)

public:
    explicit ContentRepository(QObject *parent = nullptr);

    bool loaded() const { return m_loaded; }
    QStringList loadErrors() const { return m_loadErrors; }
    QVariantList stages() const { return m_stages; }
    QVariantList allLessons() const { return m_allLessons; }
    QVariantList exercises() const { return m_exercises; }
    QVariantList demos() const { return m_demos; }
    QVariantList memoryPrograms() const { return m_memoryPrograms; }
    QVariantList projects() const { return m_projects; }
    QVariantList examples() const { return m_examples; }
    int lessonCount() const { return static_cast<int>(m_allLessons.size()); }
    int exerciseCount() const { return static_cast<int>(m_exercises.size()); }

    Q_INVOKABLE QVariantMap lesson(const QString &id) const;
    Q_INVOKABLE QVariantMap stage(const QString &id) const;
    Q_INVOKABLE QVariantMap exercise(const QString &id) const;
    Q_INVOKABLE QVariantMap demo(const QString &id) const;
    Q_INVOKABLE QVariantMap memoryProgram(const QString &id) const;
    Q_INVOKABLE QVariantMap project(const QString &id) const;
    Q_INVOKABLE QVariantMap example(const QString &id) const;
    Q_INVOKABLE QVariantList lessonsForStage(const QString &stageId) const;
    Q_INVOKABLE int lessonIndex(const QString &id) const;
    Q_INVOKABLE QVariantMap adjacentLesson(const QString &id, int delta) const;
    Q_INVOKABLE QStringList stageIds() const;

    bool load();

signals:
    void changed();

private:
    QVariantMap readObjectFile(const QString &path, bool *ok);
    void loadStages();
    void loadExercises();
    void loadDemos();
    void loadMemoryPrograms();
    void loadProjects();
    void loadExamples();
    void validateLesson(const QVariantMap &lesson, const QString &stageId);

    bool m_loaded = false;
    QStringList m_loadErrors;
    QVariantList m_stages;
    QVariantList m_allLessons;
    QVariantList m_exercises;
    QVariantList m_demos;
    QVariantList m_memoryPrograms;
    QVariantList m_projects;
    QVariantList m_examples;
    QHash<QString, QVariantMap> m_stageById;
    QHash<QString, QVariantMap> m_lessonById;
    QHash<QString, QVariantMap> m_exerciseById;
    QHash<QString, QVariantMap> m_demoById;
    QHash<QString, QVariantMap> m_memoryById;
    QHash<QString, QVariantMap> m_projectById;
    QHash<QString, QVariantMap> m_exampleById;
    QHash<QString, QVariantList> m_lessonsByStage;
    QStringList m_stageOrder;
    QStringList m_lessonOrder;
};
