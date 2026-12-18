// SPDX-License-Identifier: AGPL-3.0-only
#pragma once

#include <QObject>
#include <QSqlDatabase>
#include <QString>
#include <QUrl>
#include <QVariantList>
#include <QVariantMap>

class ProgressBackend : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool ready READ ready NOTIFY readyChanged)
    Q_PROPERTY(QString databasePath READ databasePath NOTIFY readyChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY readyChanged)
    Q_PROPERTY(int lessonsCompleted READ lessonsCompleted NOTIFY statsChanged)
    Q_PROPERTY(int exercisesCompleted READ exercisesCompleted NOTIFY statsChanged)
    Q_PROPERTY(int projectsCompleted READ projectsCompleted NOTIFY statsChanged)
    Q_PROPERTY(int streakDays READ streakDays NOTIFY statsChanged)
    Q_PROPERTY(int totalAttempts READ totalAttempts NOTIFY statsChanged)
    Q_PROPERTY(int totalMistakes READ totalMistakes NOTIFY statsChanged)
    Q_PROPERTY(QVariantList completedLessonIds READ completedLessonIds NOTIFY statsChanged)
    Q_PROPERTY(QVariantList completedProjectIds READ completedProjectIds NOTIFY statsChanged)
    Q_PROPERTY(QVariantList recentActivity READ recentActivity NOTIFY statsChanged)
    Q_PROPERTY(QVariantList snippets READ snippets NOTIFY snippetsChanged)

public:
    explicit ProgressBackend(QObject *parent = nullptr);
    ~ProgressBackend() override;

    bool open(const QString &path = QString());
    bool ready() const { return m_ready; }
    QString databasePath() const { return m_databasePath; }
    QString lastError() const { return m_lastError; }
    int lessonsCompleted() const { return m_lessonsCompleted; }
    int exercisesCompleted() const { return m_exercisesCompleted; }
    int projectsCompleted() const { return m_projectsCompleted; }
    int streakDays() const { return m_streakDays; }
    int totalAttempts() const { return m_totalAttempts; }
    int totalMistakes() const { return m_totalMistakes; }
    QVariantList completedLessonIds() const { return m_completedLessonIds; }
    QVariantList completedProjectIds() const { return m_completedProjectIds; }
    QVariantList recentActivity() const { return m_recentActivity; }
    QVariantList snippets() const { return m_snippets; }

    Q_INVOKABLE bool isLessonComplete(const QString &id) const;
    Q_INVOKABLE void setLessonComplete(const QString &id, bool complete);
    Q_INVOKABLE bool isProjectComplete(const QString &id) const;
    Q_INVOKABLE void setProjectComplete(const QString &id, bool complete);
    Q_INVOKABLE void recordExercise(const QString &id, bool success, bool mistake);
    Q_INVOKABLE QVariantMap exerciseStats(const QString &id) const;
    Q_INVOKABLE void recordCheck(const QString &lessonId, int index, bool correct);
    Q_INVOKABLE int checkState(const QString &lessonId, int index) const;
    Q_INVOKABLE QVariantList activityHeatmap(int days) const;

    Q_INVOKABLE QString exportJson(const QUrl &url);
    Q_INVOKABLE QString backupDatabase(const QUrl &url);
    Q_INVOKABLE QString importJson(const QUrl &url);
    Q_INVOKABLE QString resetProgress();
    Q_INVOKABLE void openDataFolder();

    Q_INVOKABLE int saveSnippet(const QString &title, const QString &code);
    Q_INVOKABLE bool updateSnippet(int id, const QString &title, const QString &code);
    Q_INVOKABLE bool deleteSnippet(int id);

signals:
    void readyChanged();
    void statsChanged();
    void snippetsChanged();

private:
    bool createSchema();
    void refreshStats();
    void refreshSnippets();
    void logActivity(const QString &kind, const QString &ref, const QString &detail);
    bool logActivityIfNew(const QString &kind, const QString &ref, const QString &detail);
    QString nowIso() const;
    QString todayIso() const;
    void close();

    QString m_connectionName;
    QSqlDatabase m_db;
    bool m_ready = false;
    QString m_databasePath;
    QString m_lastError;

    int m_lessonsCompleted = 0;
    int m_exercisesCompleted = 0;
    int m_projectsCompleted = 0;
    int m_streakDays = 0;
    int m_totalAttempts = 0;
    int m_totalMistakes = 0;
    QVariantList m_completedLessonIds;
    QVariantList m_completedProjectIds;
    QVariantList m_recentActivity;
    QVariantList m_snippets;
};
